import paramiko,requests,json,io,re,os,hashlib,time,sys
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
uniq=json.load(open(r'D:\DSH\zhongyi\_harmony_ui_strings.json',encoding='utf-8'))
known=json.load(open(r'D:\DSH\zhongyi\_layout_i18n_map.json',encoding='utf-8'))['translations']
langs={'en':'English','th':'Thai','vi':'Vietnamese','id':'Indonesian','ms':'Malay','fil':'Filipino'}
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=20,look_for_keys=False,allow_agent=False)
i,o,e=c.exec_command("docker exec zhongyi-backend printenv OPENAI_API_KEY; docker exec zhongyi-backend printenv OPENAI_BASE_URL",timeout=20); lines=o.read().decode().splitlines(); key=lines[0].strip(); base=(lines[1].strip() if len(lines)>1 and lines[1].strip() else 'https://api.apiyi.com/v1'); c.close()
log=io.open(r'D:\DSH\zhongyi\_hprogress.log','w',encoding='utf-8')
def pr(s): log.write(s+'\n'); log.flush(); print(s,flush=True)
translated={}
for code,name in langs.items():
 out={v:known[code].get(v,v) for v in uniq if v in known.get(code,{})}
 for v in uniq:
  if v not in out: out[v]=v
 missing=[v for v in uniq if v not in known.get(code,{})]
 pr(f'{code}: known {len(uniq)-len(missing)}, need {len(missing)}')
 for start in range(0,len(missing),35):
  batch=missing[start:start+35]
  payload={'model':'deepseek-v4-flash','temperature':0.1,'messages':[{'role':'system','content':f'Translate mobile health app UI strings to {name}. Return pure JSON mapping IDs to translations; no markdown; keep numbers/medical terms; preserve newline as backslash-n.'},{'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
  ok=False
  for attempt in range(3):
   try:
    r=requests.post(base.rstrip('/')+'/chat/completions',headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},json=payload,timeout=90)
    t=r.json()['choices'][0]['message']['content'].strip()
    if t.startswith('```'): t=re.sub(r'^```[a-zA-Z]*\n?','',t); t=re.sub(r'\n?```$','',t)
    d=json.loads(t)
    for i,v in enumerate(batch): out[v]=d.get(str(i)) or v
    ok=True; break
   except Exception as ex:
    pr(f'fail {code} {start} {attempt} {str(ex)[:80]}')
    time.sleep(2)
  if not ok:
   for v in batch: out[v]=known.get(code,{}).get(v) or known.get('en',{}).get(v) or v
 translated[code]=out
 pr(f'{code} done')
json.dump(translated,io.open(r'D:\DSH\zhongyi\_harmony_translations.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
pr('all translations written')