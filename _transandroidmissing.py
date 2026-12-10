import io, json, re, time, sys
import paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
extra = {'care_overview_ai_unavailable': 'AI 解读暂不可用：', 'care_overview_ai_failed': 'AI 解读生成失败：'}
langs = {'en':'English','th':'Thai','vi':'Vietnamese','id':'Indonesian','ms':'Malay','fil':'Filipino','km':'Khmer','lo':'Lao','my':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
data=json.load(open(r'D:\DSH\zhongyi\_android_new_i18n.json',encoding='utf-8'))
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':1000,'messages':[{'role':'system','content':f'Translate these health app UI strings to {name}. Return ONLY JSON with exact keys.'},{'role':'user','content':json.dumps(extra,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip())
            tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    data.setdefault(code,{}).update({k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in extra.items()})
    print(code,'ok',flush=True)
data['zh'].update(extra)
io.open(r'D:\DSH\zhongyi\_android_new_i18n.json','w',encoding='utf-8').write(json.dumps(data,ensure_ascii=False,indent=2))
print('done')
