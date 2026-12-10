import io, json, re, time, sys, paramiko, requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
strings = {
    'permission_title': '授权康养功能权限',
    'permission_message': '为了正常使用语音问询、语音解读、拍照上传健康档案、消息提醒和康养手环连接，请允许以下权限：\n\n· 麦克风：语音问询/语音解读\n· 相机：拍摄健康档案\n· 通知：健康提醒与解析结果\n· 蓝牙：连接康养手环/戒指',
    'permission_allow': '开始授权',
    'permission_later': '稍后',
    'permission_later_toast': '可稍后在系统设置中开启权限',
    'permission_enabled': '权限已开启',
    'permission_denied_title': '部分权限未开启',
    'permission_denied_message': '语音问询、拍照上传、通知或手环连接可能无法使用。可以到系统设置中随时开启。',
    'permission_settings': '去设置',
    'permission_not_now': '暂不',
}
langs = {'en':'English','th':'Thai','vi':'Vietnamese','id':'Indonesian','ms':'Malay','fil':'Filipino','km':'Khmer','lo':'Lao','my':'Burmese'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
data=json.load(open(r'D:\DSH\zhongyi\_android_new_i18n.json',encoding='utf-8')); data['zh'].update(strings)
for code,name in langs.items():
    payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':1600,'messages':[{'role':'system','content':f'Translate Android permission dialog strings to {name}. Return ONLY JSON with exact keys; keep \\n line breaks and preserve all meaning.'},{'role':'user','content':json.dumps(strings,ensure_ascii=False)}]}
    tr=None
    for a in range(3):
        try:
            r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=60)
            text=re.sub(r'^```[a-zA-Z]*\s*|\s*```$','',r.json()['choices'][0]['message']['content'].strip()); tr=json.loads(re.search(r'\{.*\}',text,re.S).group(0)); break
        except Exception as ex: print('retry',code,str(ex)[:50],flush=True); time.sleep(1)
    data.setdefault(code,{}).update({k:(tr.get(k) if isinstance(tr,dict) else '') or v for k,v in strings.items()}); print(code,'ok',flush=True)
json.dump(data,open(r'D:\DSH\zhongyi\_android_new_i18n.json','w',encoding='utf-8'),ensure_ascii=False,indent=2); print('done')
