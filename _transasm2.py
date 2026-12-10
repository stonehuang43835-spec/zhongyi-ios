import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
en=json.load(open(r'D:\DSH\zhongyi\_en_dict.json',encoding='utf-8'))
km=json.load(open(r'D:\DSH\zhongyi\_km_dict.json',encoding='utf-8'))
# find untranslated/identical values
missing=[k for k,v in km.items() if v==en.get(k)]
print('km missing',len(missing),flush=True)
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
def translate(vals, lang_name):
 out={}
 for start in range(0,len(vals),8):
  batch=vals[start:start+8]
  payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':800,'messages':[{'role':'system','content':f'Translate health-app UI strings to {lang_name}. Return ONLY a JSON object mapping numeric ids to translations; no markdown; preserve placeholders, 120/12356, product name Lingdong Kangyang Cloud.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
  ok=False
  for a in range(3):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=50)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    m=json.loads(t)
    for j,v in enumerate(batch): out[start+j]=m.get(str(j)) or v
    ok=True; break
   except Exception as ex: print('retry',lang_name,start,str(ex)[:50],flush=True); time.sleep(1)
  if not ok:
   for j,v in enumerate(batch): out[start+j]=v
  print(lang_name,start+len(batch),'/',len(vals),flush=True)
 return out
# retry km missing
if missing:
 vals=[en[k] for k in missing]; res=translate(vals,'Khmer')
 for idx,k in enumerate(missing): km[k]=res.get(idx,en[k])
io.open(r'D:\DSH\zhongyi\_km_dict.json','w',encoding='utf-8').write(json.dumps(km,ensure_ascii=False,indent=2)); print('km updated',flush=True)
# Lao full
keys=list(en); vals=[en[k] for k in keys]; res=translate(vals,'Lao')
lo={k:res.get(i,en[k]) for i,k in enumerate(keys)}
io.open(r'D:\DSH\zhongyi\_lo_dict.json','w',encoding='utf-8').write(json.dumps(lo,ensure_ascii=False,indent=2)); print('LO DONE',len(lo),flush=True)