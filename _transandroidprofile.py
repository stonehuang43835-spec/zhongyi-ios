import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
strings = {
    'care_profile_suffix': '%1$s的康养档案',
    'care_relation_self': '本人',
    'care_relation_spouse': '配偶',
    'care_relation_child': '子女',
    'care_relation_parent': '父母',
    'care_relation_member': '成员',
    'care_gender_female': '女',
    'care_gender_male': '男',
    'care_gender_other': '其他',
    'care_gender_unknown': '性别未填',
    'care_age_years': '%1$d 岁',
    'care_age_unknown': '年龄未知',
    'care_constitution_unassessed': '体质未评估',
    'care_metric_synced': '已同步 %1$d 项数据',
    'care_device_disconnected': '未连接设备 · 点此添加',
    'care_checkup_record': '体检记录',
    'care_archived': '已归档',
    'care_family_space': '家庭空间',
    'care_member_count': '%1$d 人',
}
langs = {'en':'English','th':'Thai','vi':'Vietnamese','id':'Indonesian','ms':'Malay','fil':'Filipino','km':'Khmer','lo':'Lao','my':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
data=json.load(open(r'D:\DSH\zhongyi\_android_new_i18n.json',encoding='utf-8')); data['zh'].update(strings)
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':2000,'messages':[{'role':'system','content':f'Translate health app UI strings to {name}. Return ONLY JSON with exact keys; preserve format placeholders like %1$s and %1$d.'},{'role':'user','content':json.dumps(strings,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:60],flush=True); time.sleep(1)
    data.setdefault(code,{}).update({k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in strings.items()}); print(code,'ok',flush=True)
json.dump(data,open(r'D:\DSH\zhongyi\_android_new_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('done')
