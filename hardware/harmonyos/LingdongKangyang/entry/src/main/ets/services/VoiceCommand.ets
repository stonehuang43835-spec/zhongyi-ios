/**
 * 语音指令服务（契约：docs/voice-command-contract.md）
 * - submit(input): 提交转写文本与时间戳，返回解析结果/确认文案/存档状态
 * - undo(utteranceId): 撤销刚刚的语音记录
 * - speakResult(result, language): 播报 confirmation_text（或 audio_url 优先，后续接入）
 * - handler: 成功回调（UI 可选接入）
 *
 * 当前后端 /voice/command 正在实现，submit 返回 mock=true 且 saved=false：
 * 不解析食物/时间、不写档案，UI 需显示「演示/未存档」。后端就绪后仅改本文件实现即可，
 * UI/类型不变。
 */
import { http } from '@kit.NetworkKit';
import { Tts } from './Tts';
import { getBaseUrl } from './Api';

export interface VoiceCommandInput {
  text: string;
  member_id: string;
  language: string;
  spoken_at: string;
  ended_at: string;
  voice_utterance_id?: string;
}

export interface VoiceCommandParsed {
  occurred_at?: string;
  meal?: string;
  foods?: string[];
  items?: string[];
  symptoms?: string[];
}

export interface VoiceCommandResult {
  ok: boolean;
  utterance_id?: string;
  record_id?: string;
  parsed?: VoiceCommandParsed;
  confirmation_text?: string;
  audio_url?: string;
  audio_base64?: string;
  saved?: boolean;
  error?: string;
  mock?: boolean;
}

interface VoiceCommandData {
  saved?: boolean;
  utterance_id?: string;
  record_id?: string;
  confirmation_text?: string;
  reply_text?: string;
  occurred_at?: string;
  meal_period?: string;
  period?: string;
  items?: Object[];
  symptoms?: string[];
}

interface VoiceCommandBody {
  text: string;
  member_id: string;
  language: string;
  spoken_at: string;
  ended_at: string;
}

export class VoiceCommand {
  /** 成功回调（UI 可选：设置后每次 submit 成功会收到结果）。 */
  static handler: ((result: VoiceCommandResult) => void) | null = null;
  static token: string = '';
  static baseUrl: string = '';

  static configure(token: string, baseUrl: string): void {
    VoiceCommand.token = token ?? '';
    VoiceCommand.baseUrl = (baseUrl ?? '').replace(/\/+$/, '');
  }

  /** 提交语音指令：真实 API /api/v1/voice/command。 */
  static async submit(input: VoiceCommandInput): Promise<VoiceCommandResult> {
    const text = (input.text ?? '').trim();
    if (text.length === 0) {
      return { ok: false, saved: false, error: '未识别到语音内容，请重新按住说话' };
    }
    if (VoiceCommand.token.length === 0) {
      return { ok: false, saved: false, error: '未登录，无法提交语音指令' };
    }
    const request = http.createHttp();
    try {
      const body: VoiceCommandBody = {
        text: text,
        member_id: input.member_id,
        language: input.language,
        spoken_at: input.spoken_at,
        ended_at: input.ended_at
      };
      const response = await request.request(
        (VoiceCommand.baseUrl.length > 0 ? VoiceCommand.baseUrl : getBaseUrl()) + '/api/v1/voice/command',
        {
          method: http.RequestMethod.POST,
          header: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer ' + VoiceCommand.token
          },
          extraData: JSON.stringify(body),
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 15000,
          readTimeout: 60000
        }
      );
      if (response.responseCode < 200 || response.responseCode >= 300) {
        return { ok: false, saved: false, error: `HTTP ${response.responseCode}` };
      }
      const envelope = JSON.parse(response.result as string) as Record<string, Object>;
      const data = (envelope.Data ?? envelope.data) as VoiceCommandData;
      if (data === undefined || data === null) {
        return { ok: false, saved: false, error: '语音服务返回为空' };
      }
      const parsed: VoiceCommandParsed = {};
      parsed.occurred_at = (data.occurred_at as string) ?? '';
      parsed.meal = (data.meal_period as string) ?? (data.period as string) ?? '';
      const items: Object[] = data.items ?? [];
      const foods: string[] = [];
      for (let i = 0; i < items.length; i++) {
        const item: Object = items[i];
        if (typeof item === 'string') foods.push(item as string);
      }
      parsed.foods = foods;
      const symptomsRaw: string[] = data.symptoms ?? [];
      parsed.symptoms = symptomsRaw;
      const result: VoiceCommandResult = {
        ok: true,
        saved: (data.saved as boolean) ?? false,
        mock: false,
        utterance_id: (data.utterance_id as string) ?? '',
        record_id: (data.record_id as string) ?? '',
        confirmation_text: (data.confirmation_text as string) ?? (data.reply_text as string) ?? '',
        parsed: parsed
      };
      if (VoiceCommand.handler !== null) VoiceCommand.handler(result);
      return result;
    } catch (e) {
      return { ok: false, saved: false, error: `语音指令失败：${e}` };
    } finally {
      request.destroy();
    }
  }

  /** 撤销语音记录：mock 阶段无可撤销记录，返回 false（UI 不谎称撤销成功）。 */
  static async undo(utteranceId: string): Promise<boolean> {
    if (utteranceId.length === 0 || VoiceCommand.token.length === 0) return false;
    const request = http.createHttp();
    try {
      const response = await request.request(
        (VoiceCommand.baseUrl.length > 0 ? VoiceCommand.baseUrl : getBaseUrl()) +
          `/api/v1/voice/utterances/${utteranceId}/undo`,
        {
          method: http.RequestMethod.POST,
          header: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ' + VoiceCommand.token
          },
          extraData: '{}',
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 15000,
          readTimeout: 30000
        }
      );
      if (response.responseCode < 200 || response.responseCode >= 300) return false;
      const envelope = JSON.parse(response.result as string) as Record<string, Object>;
      const data = (envelope.Data ?? envelope.data) as Record<string, Object>;
      return (data.undone as boolean) === true;
    } catch (e) {
      return false;
    } finally {
      request.destroy();
    }
  }

  /** 播报确认文案（audio_url 优先接入后扩展，当前用 TTS）。 */
  static async speakResult(result: VoiceCommandResult, language: string): Promise<void> {
    if ((result.audio_url ?? '').length > 0) {
      // 预留：音频 URL 播放接入处（后端就绪后实现）
    }
    const text = (result.confirmation_text ?? '').trim();
    if (text.length > 0) {
      try {
        await Tts.speak(text, language);
      } catch (e) {
        // 播报失败不阻塞主流程
      }
    }
  }
}
