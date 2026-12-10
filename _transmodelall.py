import io, json, re, time, sys
import paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
strings = json.load(open(r'D:\DSH\zhongyi\_model_jsx.json', encoding='utf-8'))
existing = json.load(open(r'D:\DSH\zhongyi\_model_jsx_tr.json', encoding='utf-8'))
langs = {'th-TH': 'Thai', 'vi-VN': 'Vietnamese', 'id-ID': 'Indonesian', 'ms-MY': 'Malay', 'fil-PH': 'Filipino'}
c = paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
c.connect('43.142.53.224', 22, 'ubuntu', 'Huang@438350', timeout=20, look_for_keys=False, allow_agent=False)
i, o, e = c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL", timeout=20)
lines = o.read().decode().splitlines(); key = lines[0].strip(); base = (lines[1].strip() if len(lines) > 1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out = {'en': existing.get('en', {}), 'km-KH': existing.get('km', {}), 'lo-LA': existing.get('lo', {}), 'my-MM': existing.get('my', {})}
for code, name in langs.items():
    payload = {'model': 'deepseek-v4-flash', 'temperature': 0, 'max_tokens': 4000,
               'messages': [
                   {'role': 'system', 'content': f'Translate admin UI strings to {name}. Return ONLY a JSON object with exact keys. Keep product names/placeholders.'},
                   {'role': 'user', 'content': json.dumps({str(i): v for i, v in enumerate(strings)}, ensure_ascii=False)},
               ]}
    tr = None
    for attempt in range(3):
        try:
            r = requests.post(base.rstrip('/') + '/chat/completions', headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'}, json=payload, timeout=90)
            text = r.json()['choices'][0]['message']['content'].strip()
            text = re.sub(r'^```[a-zA-Z]*\s*|\s*```$', '', text)
            tr = json.loads(re.search(r'\{.*\}', text, re.S).group(0)); break
        except Exception as exc:
            print('retry', code, str(exc)[:80], flush=True); time.sleep(1)
    out[code] = {s: ((tr or {}).get(str(i)) or existing.get(code, {}).get(s) or s) for i, s in enumerate(strings)}
    print(code, 'ok', flush=True)
json.dump(out, open(r'D:\DSH\zhongyi\_model_jsx_all.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=2)
print('DONE')
