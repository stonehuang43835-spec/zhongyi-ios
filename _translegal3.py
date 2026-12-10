import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
src=json.load(open(r'D:\DSH\zhongyi\_legal_en.json',encoding='utf-8')); keys=list(src); vals=[src[k] for k in keys]
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={}
for code,name in {'km':'Khmer','lo':'Lao','my':'Burmese'}.items():
 res={}
 for start in range(0,len(vals),3):
  batch=vals[start:start+3]
  payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':2200,'messages':[{'role':'system','content':f'Translate legal consent text to {name}. Preserve 120 and 12356 exactly and all legal meaning. Return ONLY a JSON object mapping numeric ids to translations; no markdown.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
  ok=False
  for a in range(4):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=75)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    m=json.loads(t)
    for j,v in enumerate(batch): res[keys[start+j]]=m.get(str(j)) or v
    ok=True; break
   except Exception as ex: print('retry',code,start,str(ex)[:40],flush=True); time.sleep(1)
  if not ok:
   for j,v in enumerate(batch): res[keys[start+j]]=v
  print(code,start+len(batch),'/',len(vals),flush=True)
 out[code]=res
p=r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\legal.ts'; s=io.open(p,encoding='utf-8').read()
for code in ['km','lo','my']:
 block=f'  "{code}": {{\n'+''.join(f'    {json.dumps(k,ensure_ascii=False)}: {json.dumps(v,ensure_ascii=False)},\n' for k,v in out[code].items())+'  },\n'
 s=s.replace('\n};', '\n'+block+'};',1)
io.open(p,'w',encoding='utf-8',newline='').write(s); print('LEGAL DONE')