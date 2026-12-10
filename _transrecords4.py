import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
pairs = {
    'rec.rel.self': '本人', 'rec.rel.spouse': '配偶', 'rec.rel.child': '子女',
    'rec.rel.parent': '父母', 'rec.rel.other': '其他亲属',
    'rec.gender.male': '男', 'rec.gender.female': '女', 'rec.gender.other': '其他', 'rec.gender.unknown': '未知',
    'rec.docType.exam': '体检报告', 'rec.docType.report': '检查报告', 'rec.docType.record': '病历',
    'rec.docType.prescription': '处方', 'rec.docType.discharge': '出院小结', 'rec.docType.vaccine': '疫苗记录', 'rec.docType.other': '其他',
    'rec.docStatus.uploaded': '已上传·排队解析', 'rec.docStatus.parsing': '解析中',
    'rec.docStatus.parsed': '已解析', 'rec.docStatus.failed': '解析失败', 'rec.docStatus.confirmed': '已确认',
    'rec.checkupType.physical': '健康体检', 'rec.checkupType.lab': '化验检查', 'rec.checkupType.imaging': '影像检查', 'rec.checkupType.other': '其他',
    'rec.eventType.conversation': '对话', 'rec.eventType.document': '文档', 'rec.eventType.exam': '体检',
    'rec.eventType.tongue': '舌象', 'rec.eventType.manual': '手动', 'rec.eventType.visit': '咨询',
}
langs = {'en':'English','th-TH':'Thai','vi-VN':'Vietnamese','id-ID':'Indonesian','ms-MY':'Malay','fil-PH':'Filipino','km-KH':'Khmer','lo-LA':'Lao','my-MM':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={'zh-CN':pairs}
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':2400,'messages':[{'role':'system','content':f'Translate PC health-record labels to {name}. Return ONLY JSON with exact keys.'},{'role':'user','content':json.dumps(pairs,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    out[code]={k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in pairs.items()}; print(code,'ok',flush=True)
json.dump(out,open(r'D:\DSH\zhongyi\_records4_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('DONE')
