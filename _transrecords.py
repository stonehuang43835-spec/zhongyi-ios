import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
pairs = {
    'rec.back': '返回家庭档案',
    'rec.member': '成员档案',
    'rec.loading': '正在加载成员档案…',
    'rec.openFail': '无法打开该成员档案',
    'rec.openHint': '请返回家庭档案列表重新选择成员；若后端档案接口尚未部署完成，可稍后再试。',
    'rec.parsing': '正在解析上传文档',
    'rec.refresh': '刷新',
    'rec.setDefault': '设为默认',
    'rec.defaultMember': '对话默认成员',
    'rec.stat.allergy': '过敏',
    'rec.stat.medication': '用药',
    'rec.stat.past': '既往史',
    'rec.stat.checkup': '体检',
    'rec.stat.document': '文档',
    'rec.stat.pending': '待确认',
    'rec.tab.overview': '概览',
    'rec.tab.basic': '基本信息',
    'rec.tab.medical': '康养档案',
    'rec.tab.persona': '人物画像',
    'rec.tab.goals': '健康目标 / 任务',
    'rec.tab.trends': '健康趋势',
    'rec.tab.devices': '设备与数据',
    'rec.tab.checkups': '体检表',
    'rec.tab.documents': '文档',
    'rec.tab.timeline': '时间线',
    'rec.tab.updates': '待确认更新',
}
langs = {'en':'English','th-TH':'Thai','vi-VN':'Vietnamese','id-ID':'Indonesian','ms-MY':'Malay','fil-PH':'Filipino','km-KH':'Khmer','lo-LA':'Lao','my-MM':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={'zh-CN':pairs}
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':2000,'messages':[{'role':'system','content':f'Translate health records PC UI strings to {name}. Return ONLY JSON with exact keys.'},{'role':'user','content':json.dumps(pairs,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    out[code]={k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in pairs.items()}; print(code,'ok',flush=True)
json.dump(out,open(r'D:\DSH\zhongyi\_records_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('DONE')
