import io, json, re, time, sys
import paramiko, requests

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
pairs = {
    'ov.title': '健康档案综合概览',
    'ov.scoreUnit': '综合评分',
    'ov.refresh': '刷新分析',
    'ov.analyzing': '正在根据档案、体检、文档和日常记录生成概览…',
    'ov.empty': '暂无足够数据生成概览。',
    'ov.strengths': '优势',
    'ov.weaknesses': '短板 / 风险',
    'ov.advice': '康养建议',
    'ov.aiTitle': 'AI 综合解读',
    'ov.aiLoading': '正在结合档案、体检、文档和近期记录生成综合评析…',
    'ov.aiUnavailable': 'AI 解读暂不可用：',
    'ov.aiBody': '身体综合素质：',
    'ov.aiSituation': '当前情况与风险：',
    'ov.aiFindings': '关键发现',
    'ov.aiWatch': '需要重点关注',
    'ov.aiAdvice': '综合建议',
    'ov.aiRedo': '重新解读',
}
langs = {
    'en': 'English', 'th-TH': 'Thai', 'vi-VN': 'Vietnamese', 'id-ID': 'Indonesian',
    'ms-MY': 'Malay', 'fil-PH': 'Filipino', 'km-KH': 'Khmer', 'lo-LA': 'Lao', 'my-MM': 'Burmese',
}
c = paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
c.connect('43.142.53.224', 22, 'ubuntu', 'Huang@438350', timeout=20, look_for_keys=False, allow_agent=False)
i, o, e = c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL", timeout=20)
lines = o.read().decode().splitlines(); key = lines[0].strip(); base = (lines[1].strip() if len(lines) > 1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out = {'zh-CN': pairs}
for code, name in langs.items():
    payload = {
        'model': 'deepseek-v4-flash', 'temperature': 0, 'max_tokens': 3000,
        'messages': [
            {'role': 'system', 'content': f'Translate health-app UI strings to {name}. Return ONLY a JSON object mapping the exact keys to translations; no markdown. Keep it concise and natural for a care app.'},
            {'role': 'user', 'content': json.dumps(pairs, ensure_ascii=False)},
        ],
    }
    translated = None
    for attempt in range(3):
        try:
            r = requests.post(base.rstrip('/') + '/chat/completions', headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'}, json=payload, timeout=60)
            text = r.json()['choices'][0]['message']['content'].strip()
            text = re.sub(r'^```[a-zA-Z]*\s*|\s*```$', '', text)
            translated = json.loads(re.search(r'\{.*\}', text, re.S).group(0))
            break
        except Exception as exc:
            print('retry', code, str(exc)[:80], flush=True); time.sleep(1)
    out[code] = {k: (translated.get(k) if isinstance(translated, dict) else None) or v for k, v in pairs.items()}
    print(code, 'ok', flush=True)
io.open(r'D:\DSH\zhongyi\_overview_i18n.json', 'w', encoding='utf-8').write(json.dumps(out, ensure_ascii=False, indent=2))
print('DONE')
