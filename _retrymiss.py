import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
en=json.load(open(r'D:\DSH\zhongyi\_en_dict.json',encoding='utf-8'))
files={'km':r'D:\DSH\zhongyi\_km_dict.json','lo':r'D:\DSH\zhongyi\_lo_dict.json'}; names={'km':'Khmer','lo':'Lao'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
for code,path in files.items():
 d=json.load(open(path,encoding='utf-8')); miss=[k for k,v in d.items() if v==en.get(k)]
 print(code,'missing',len(miss),flush=True)
 if not miss: continue
 vals=[en[k] for k in miss]; res={}
 for start in range(0,len(vals),5):
  batch=vals[start:start+5]
  payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':600,'messages':[{'role':'system','content':f'Translate these health-app UI strings to {names[code]}. Return ONLY a JSON object mapping numeric ids to translations; no markdown; preserve placeholders, 120/12356, product name Lingdong Kangyang Cloud.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
  for a in range(4):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=40)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    m=json.loads(t)
    for j,v in enumerate(batch): res[start+j]=m.get(str(j)) or v
    break
   except Exception as ex: print(code,'retry',start,str(ex)[:50],flush=True); time.sleep(1)
  for j,v in enumerate(batch): res.setdefault(start+j,v)
 for idx,k in enumerate(miss): d[k]=res.get(idx,en[k])
 io.open(path,'w',encoding='utf-8').write(json.dumps(d,ensure_ascii=False,indent=2)); print(code,'updated',flush=True)
print('DONE')