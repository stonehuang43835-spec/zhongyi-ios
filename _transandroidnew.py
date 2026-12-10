import io, json, re, time, sys, html
import paramiko, requests

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
strings = {
    'care_overview_title': '健康综合概览',
    'care_overview_loading': '正在根据档案、体检、文档和日常记录生成概览…',
    'care_overview_refresh': '刷新分析',
    'care_overview_ai_title': 'AI 综合解读',
    'care_overview_ai_loading': '正在结合档案、体检、文档和近期记录生成评析…',
    'care_overview_voice': '语音解读',
    'care_overview_stop_voice': '停止解读',
    'care_overview_ai_not_ready': 'AI 解读还未生成，请稍候',
    'care_overview_voice_unavailable': '语音服务不可用',
    'care_overview_strengths': '优势',
    'care_overview_weaknesses': '短板 / 风险',
    'care_overview_advice': '康养建议',
    'care_overview_ai_body': '身体综合素质',
    'care_overview_ai_situation': '当前情况与风险',
    'care_overview_ai_findings': '关键发现',
    'care_overview_ai_watch': '需要重点关注',
    'care_overview_ai_advice': '综合建议',
    'care_upload_type_title': '选择文档类型',
    'care_upload_type_exam': '体检报告',
    'care_upload_type_report': '检查报告',
    'care_upload_type_record': '就诊记录',
    'care_upload_type_medication': '用药记录',
    'care_upload_type_other': '其他',
    'records_upload_archive': '上传健康档案',
}
langs = {
    'en': 'English', 'th': 'Thai', 'vi': 'Vietnamese', 'id': 'Indonesian',
    'ms': 'Malay', 'fil': 'Filipino', 'km': 'Khmer', 'lo': 'Lao', 'my': 'Burmese',
}
c = paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
c.connect('43.142.53.224', 22, 'ubuntu', 'Huang@438350', timeout=20, look_for_keys=False, allow_agent=False)
i, o, e = c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL", timeout=20)
lines = o.read().decode().splitlines(); key = lines[0].strip(); base = (lines[1].strip() if len(lines) > 1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out = {'zh': strings}
for code, name in langs.items():
    payload = {'model': 'deepseek-v4-flash', 'temperature': 0, 'max_tokens': 4000,
               'messages': [
                   {'role': 'system', 'content': f'Translate health app UI strings to {name}. Return ONLY a JSON object with the exact keys. Keep it concise and natural. Preserve placeholders.'},
                   {'role': 'user', 'content': json.dumps(strings, ensure_ascii=False)},
               ]}
    tr = None
    for attempt in range(3):
        try:
            r = requests.post(base.rstrip('/') + '/chat/completions', headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'}, json=payload, timeout=70)
            text = r.json()['choices'][0]['message']['content'].strip()
            text = re.sub(r'^```[a-zA-Z]*\s*|\s*```$', '', text)
            tr = json.loads(re.search(r'\{.*\}', text, re.S).group(0)); break
        except Exception as exc:
            print('retry', code, str(exc)[:80], flush=True); time.sleep(1)
    out[code] = {k: (tr.get(k) if isinstance(tr, dict) else '') or v for k, v in strings.items()}
    print(code, 'ok', flush=True)
io.open(r'D:\DSH\zhongyi\_android_new_i18n.json', 'w', encoding='utf-8').write(json.dumps(out, ensure_ascii=False, indent=2))
print('DONE')
