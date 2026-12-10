import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
src=json.load(open(r'D:\DSH\zhongyi\_en_dict.json',encoding='utf-8')); keys=list(src); vals=[src[k] for k in keys]
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
out={}; start=0
while start < len(vals):
 batch=vals[start:start+10]
 payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':900,'messages':[{'role':'system','content':'Translate health-app UI strings to Khmer. Return ONLY a JSON object mapping numeric ids to translations; no markdown; preserve placeholders, 120/12356, and product name Lingdong Kangyang Cloud.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
 ok=False; err=''
 for a in range(3):
  try:
   r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=50)
   t=r.json()['choices'][0]['message']['content'].strip()
   if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
   m=json.loads(t)
   for j,v in enumerate(batch): out[keys[start+j]]=m.get(str(j)) or v
   ok=True; break
  except Exception as ex: err=str(ex)[:60]; time.sleep(1)
 if not ok:
  print('FAIL',start,err,flush=True)
  for j,v in enumerate(batch): out[keys[start+j]]=v
 print('km',min(start+10,len(vals)),'/',len(vals),flush=True)
 start += 10
io.open(r'D:\DSH\zhongyi\_km_dict.json','w',encoding='utf-8').write(json.dumps(out,ensure_ascii=False,indent=2)); print('KM DONE',len(out))