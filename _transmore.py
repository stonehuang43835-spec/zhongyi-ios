import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
src=json.load(open(r'D:\DSH\zhongyi\_android_more_en.json',encoding='utf-8')); pairs=[]
for fn,items in src.items():
 for k,v in items.items(): pairs.append((fn,k,v))
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={}
for code,name in {'km':'Khmer','lo':'Lao','my':'Burmese'}.items():
 res={}
 for start in range(0,len(pairs),15):
  batch=pairs[start:start+15]; vals=[v for _,_,v in batch]
  payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':1200,'messages':[{'role':'system','content':f'Translate Android app UI strings to {name}. Return ONLY a JSON object mapping numeric ids to translations; no markdown; preserve placeholders and \\n.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(vals)},ensure_ascii=False)}]}
  ok=False
  for a in range(4):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=50)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    m=json.loads(t)
    for j,(fn,k,v) in enumerate(batch): res[fn+'\0'+k]=m.get(str(j)) or v
    ok=True; break
   except Exception as ex: print('retry',code,start,str(ex)[:40],flush=True); time.sleep(1)
  if not ok:
   for j,(fn,k,v) in enumerate(batch): res[fn+'\0'+k]=v
  print(code,start+len(batch),'/',len(pairs),flush=True)
 out[code]=res
io.open(r'D:\DSH\zhongyi\_android_more_tr.json','w',encoding='utf-8').write(json.dumps(out,ensure_ascii=False,indent=2)); print('DONE')