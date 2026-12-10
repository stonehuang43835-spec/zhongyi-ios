import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
pairs = {
    'rec.recentActivity': '最近动态',
    'rec.noCheckups': '暂无体检记录',
    'rec.noDate': '未填日期',
    'rec.abnormalFmt': '{n} 项异常',
    'rec.normal': '无异常',
    'rec.noInstitution': '未填写机构',
    'rec.metricsFmt': '{n} 项指标',
    'rec.noDocuments': '暂无上传文档',
    'rec.unnamedDoc': '未命名文档',
    'rec.noEvents': '暂无事件；发起一次问询对话后会自动生成',
}
langs = {'en':'English','th-TH':'Thai','vi-VN':'Vietnamese','id-ID':'Indonesian','ms-MY':'Malay','fil-PH':'Filipino','km-KH':'Khmer','lo-LA':'Lao','my-MM':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={'zh-CN':pairs}
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':1000,'messages':[{'role':'system','content':f'Translate PC health record UI strings to {name}. Return ONLY JSON with exact keys; keep {{n}} placeholders.'},{'role':'user','content':json.dumps(pairs,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    out[code]={k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in pairs.items()}; print(code,'ok',flush=True)
json.dump(out,open(r'D:\DSH\zhongyi\_records3_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('DONE')
