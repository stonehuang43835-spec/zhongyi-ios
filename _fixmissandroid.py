import paramiko,requests,json,io,re,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
en1=json.load(open(r'D:\DSH\zhongyi\_android_en_strings.json',encoding='utf-8')); tr1=json.load(open(r'D:\DSH\zhongyi\_android_second_strings.json',encoding='utf-8'))
enui=json.load(open(r'D:\DSH\zhongyi\_android_ui_en.json',encoding='utf-8')); trui=json.load(open(r'D:\DSH\zhongyi\_android_ui_second.json',encoding='utf-8'))
en2=json.load(open(r'D:\DSH\zhongyi\_android_more_en.json',encoding='utf-8')); tr2=json.load(open(r'D:\DSH\zhongyi\_android_more_tr.json',encoding='utf-8'))
# collect missing entries per code as (target_store,key,source)
miss={c:[] for c in ['lo','my']}
for c in miss:
 for k,v in en1.items():
  if tr1[c].get(k)==v: miss[c].append(('s',k,v))
 for k,v in enui.items():
  if trui[c].get(k)==v: miss[c].append(('u',k,v))
 for fn,items in en2.items():
  for k,v in items.items():
   if tr2[c].get(fn+'\0'+k)==v: miss[c].append(('m',fn+'\0'+k,v))
 print(c,'missing',len(miss[c]))
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
for code,name in {'lo':'Lao','my':'Burmese'}.items():
 for start in range(0,len(miss[code]),5):
  batch=miss[code][start:start+5]; vals=[v for _,_,v in batch]
  payload={'model':'deepseek-v4-flash','temperature':0,'max_tokens':500,'messages':[{'role':'system','content':f'Translate to {name}. Return ONLY JSON mapping numeric ids to translations; no markdown; preserve placeholders.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(vals)},ensure_ascii=False)}]}
  res={}
  for a in range(5):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=40)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    m=json.loads(t); res={int(k):v for k,v in m.items()}; break
   except Exception as ex: time.sleep(1)
  for j,(typ,k,v) in enumerate(batch):
   val=res.get(j) or v
   if typ=='s': tr1[code][k]=val
   elif typ=='u': trui[code][k]=val
   else: tr2[code][k]=val
  print(code,start+len(batch),'/',len(miss[code]),flush=True)
json.dump(tr1,open(r'D:\DSH\zhongyi\_android_second_strings.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
json.dump(trui,open(r'D:\DSH\zhongyi\_android_ui_second.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
json.dump(tr2,open(r'D:\DSH\zhongyi\_android_more_tr.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
print('DONE')