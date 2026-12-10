import { rcp } from '@kit.RemoteCommunicationKit';

export interface WeatherInfo {
  city: string;
  temperature: number;
  apparent: number;
  high: number;
  low: number;
  description: string;
  advice: string;
  rain: number;
  air: string;
}

function codeText(code: number): string {
  if (code === 0) return '晴';
  if (code <= 3) return '多云';
  if (code <= 48) return '雾';
  if (code <= 57) return '毛毛雨';
  if (code <= 67) return '雨';
  if (code <= 77) return '雪';
  if (code <= 82) return '阵雨';
  if (code <= 86) return '阵雪';
  return '雷雨';
}

async function getJson(url: string): Promise<Record<string, Object>> {
  const session = rcp.createSession();
  try {
    const headers: Record<string, string> = {
      'User-Agent': 'Mozilla/5.0 (Linux; HarmonyOS) AppleWebKit/537.36 Kangyang/1.2.47',
      'Accept': 'application/json'
    };
    const request = new rcp.Request(url, 'GET', headers);
    const response = await session.fetch(request);
    const text = response.toString() ?? '';
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`HTTP ${response.statusCode}`);
    }
    return JSON.parse(text) as Record<string, Object>;
  } finally {
    session.close();
  }
}

function num(value: Object | undefined): number {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function describeWttr(raw: string): string {  const text = (raw || '').toLowerCase();
  if (text.includes('thunder')) return '雷雨';
  if (text.includes('snow') || text.includes('sleet')) return '雪';
  if (text.includes('drizzle')) return '毛毛雨';
  if (text.includes('rain') || text.includes('shower')) return '雨';
  if (text.includes('fog') || text.includes('mist')) return '雾';
  if (text.includes('overcast')) return '阴';
  if (text.includes('cloud')) return '多云';
  if (text.includes('sun') || text.includes('clear')) return '晴';
  return raw || '天气变化';
}

async function fetchAir(lat: number, lon: number): Promise<string> {
  if (lat === 0 || lon === 0) return '';
  try {
    const data = await getJson(`https://air-quality-api.open-meteo.com/v1/air-quality?latitude=${lat}&longitude=${lon}&current=european_aqi,pm2_5&timezone=auto`);
    const current = (data['current'] ?? {}) as Record<string, Object>;
    const aqi = num(current['european_aqi']);
    if (aqi <= 0) return '';
    let label = '优';
    if (aqi > 80) label = '差';
    else if (aqi > 60) label = '轻度污染';
    else if (aqi > 40) label = '良';
    else if (aqi > 20) label = '较好';
    return `空气 ${label}(${Math.round(aqi)})`;
  } catch (e) {
    return '';
  }
}

function adviceFor(temp: number, rain: number, wind: number): string {  let text = '';
  if (temp >= 30) text = '天气偏热，穿轻薄透气衣物，注意补水';
  else if (temp >= 24) text = '体感舒适，短袖/薄长袖即可';
  else if (temp >= 17) text = '早晚偏凉，建议薄外套';
  else if (temp >= 10) text = '天气偏凉，注意保暖外套';
  else text = '天气寒冷，穿厚外套并注意手脚保暖';
  if (rain >= 40) text += '；可能有雨，带伞';
  if (wind >= 6) text += '；风大，注意防风';
  return text;
}

/** 轻量天气：IP 定位（ipwho.is）→ Open-Meteo 当前/今日高低温。失败返回 null，不伪造。 */
export async function fetchWeather(): Promise<WeatherInfo | null> {
  // 国内网络优先：myip.ipip.net 取城市 → wttr.in 按城市取天气（单请求，避免境外 IP API 被拦）。
  try {
    const ip = await getJson('https://myip.ipip.net/json');
    const data = (ip['data'] ?? {}) as Record<string, Object>;
    const location = (data['location'] ?? []) as Object[];
    const city = location.length >= 3 ? String(location[2] ?? '') : '';
    if (city) {
      const url = `https://wttr.in/${encodeURIComponent(city)}?format=j1&lang=zh`;
      const w = await getJson(url);
      const currentList = (w['current_condition'] ?? []) as Object[];
      const days = (w['weather'] ?? []) as Object[];
      if (currentList.length > 0) {
        const current = currentList[0] as Record<string, Object>;
        const day = days.length > 0 ? days[0] as Record<string, Object> : {} as Record<string, Object>;
        const descList = (current['weatherDesc'] ?? []) as Object[];
        const desc = descList.length > 0 ? String((descList[0] as Record<string, Object>)['value'] ?? '') : '';
        const temp = num(current['temp_C']);
        const rain = num(current['precipMM']) > 0 ? 80 : 0;
        const areas = (w['nearest_area'] ?? []) as Object[];
        let air = '';
        if (areas.length > 0) {
          const area = areas[0] as Record<string, Object>;
          air = await fetchAir(num(area['latitude']), num(area['longitude']));
        }
        return {
          city: city,
          temperature: temp,
          apparent: num(current['FeelsLikeC']),
          high: num(day['maxtempC']),
          low: num(day['mintempC']),
          description: describeWttr(desc),
          advice: adviceFor(temp, rain, num(current['windspeedKmph'])),
          rain: rain,
          air: air
        };
      }
    }
  } catch (e) {
    console.warn(`[Weather] wttr failed: ${e}`);
  }
  return fetchFromOpenMeteo();
}

async function fetchFromOpenMeteo(): Promise<WeatherInfo | null> {
  try {
    let city = '';
    let lat = 0;
    let lon = 0;
    try {
      const ip = await getJson('https://ipwho.is/');
      city = String(ip['city'] ?? '');
      lat = num(ip['latitude']);
      lon = num(ip['longitude']);
      console.info(`[Weather] ipwho city=${city} lat=${lat} lon=${lon}`);
    } catch (e) {
      console.warn(`[Weather] ipwho failed: ${e}`);
    }
    if (!city || lat === 0 || lon === 0) {
      try {
        const ip = await getJson('https://ipinfo.io/json');
        city = String(ip['city'] ?? '');
        const loc = String(ip['loc'] ?? '');
        const parts = loc.split(',');
        if (parts.length === 2) {
          lat = Number(parts[0]);
          lon = Number(parts[1]);
        }
        console.info(`[Weather] ipinfo city=${city} lat=${lat} lon=${lon}`);
      } catch (e) {
        console.warn(`[Weather] ipinfo failed: ${e}`);
      }
    }
    if (!city || lat === 0 || lon === 0) return null;
    const url = `https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}`
      + '&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,precipitation'
      + '&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code'
      + '&timezone=auto&forecast_days=1';
    const data = await getJson(url);
    const current = (data['current'] ?? {}) as Record<string, Object>;
    const daily = (data['daily'] ?? {}) as Record<string, Object>;
    const highs = (daily['temperature_2m_max'] ?? []) as Object[];
    const lows = (daily['temperature_2m_min'] ?? []) as Object[];
    const rains = (daily['precipitation_probability_max'] ?? []) as Object[];
    const temp = num(current['temperature_2m']);
    const rain = num(rains[0]);
    const info: WeatherInfo = {
      city: city,
      temperature: temp,
      apparent: num(current['apparent_temperature']),
      high: num(highs[0]),
      low: num(lows[0]),
      description: codeText(num(current['weather_code'])),
      advice: adviceFor(temp, rain, num(current['wind_speed_10m'])),
      rain: rain,
      air: await fetchAir(lat, lon)
    };
    return info;
  } catch (e) {
    return null;
  }
}
