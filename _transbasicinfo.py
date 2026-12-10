import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
pairs = {
    'bi.name':'姓名','bi.relation':'与本人关系','bi.gender':'性别','bi.birth':'出生日期',
    'bi.phone':'手机号','bi.blood':'血型','bi.idMasked':'脱敏证件号','bi.avatar':'头像 URL',
    'bi.address':'常住地址','bi.marital':'婚姻状况','bi.occupation':'职业',
    'bi.emergency':'紧急联系人','bi.emergencyPhone':'紧急联系人电话',
    'bi.height':'身高（cm）','bi.weight':'体重（kg）',
    'bi.save':'保存','bi.saved':'基本信息已保存','bi.nameTooLong':'姓名不能超过 50 个字符',
    'bi.optional':'可选','bi.idHint':'如：310***********1234',
    'bi.idPlaceholder':'仅填脱敏后的号码','bi.avatarHint':'可选，用于成员卡片展示',
}
langs = {'en':'English','th-TH':'Thai','vi-VN':'Vietnamese','id-ID':'Indonesian','ms-MY':'Malay','fil-PH':'Filipino','km-KH':'Khmer','lo-LA':'Lao','my-MM':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={'zh-CN':pairs}
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':1800,'messages':[{'role':'system','content':f'Translate PC health basic-info form labels to {name}. Return ONLY JSON with exact keys.'},{'role':'user','content':json.dumps(pairs,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    out[code]={k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in pairs.items()}; print(code,'ok',flush=True)
json.dump(out,open(r'D:\DSH\zhongyi\_basicinfo_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('DONE')
