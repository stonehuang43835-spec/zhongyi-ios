import json,re,glob,io,os,hashlib,time,urllib.request
cred=json.load(open(r'D:\DSH\zhongyi\_apikey.json',encoding='utf-8')); key=cred['key']; base=cred['base']
langs={'en':'English','th':'Thai','vi':'Vietnamese','id':'Indonesian','ms':'Malay','fil':'Filipino'}
base_java=r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice'
res_dir=r'D:\DSH\zhongyi\hardware\android\app\src\main\res'
# patterns with capture prefix
patterns=[
 ('toast', re.compile(r'(Toast\.makeText\([^,\n]+,\s*)"((?:[^"\\]|\\.)*)"')),
 ('setText', re.compile(r'(\.setText\(\s*)"((?:[^"\\]|\\.)*)"')),
 ('setTitle', re.compile(r'(\.setTitle\(\s*)"((?:[^"\\]|\\.)*)"')),
 ('setMessage', re.compile(r'(\.setMessage\(\s*)"((?:[^"\\]|\\.)*)"')),
 ('setHint', re.compile(r'(\.setHint\(\s*)"((?:[^"\\]|\\.)*)"')),
]
for b in ['Positive','Negative','Neutral']:
 patterns.append(('dialog'+b, re.compile(r'(\.set'+b+r'Button\(\s*)"((?:[^"\\]|\\.)*)"')))
items=[]
for p in glob.glob(base_java+r'\*.java'):
 text=io.open(p,encoding='utf-8',errors='replace').read()
 for name,pat in patterns:
  for m in pat.finditer(text):
   v=m.group(2)
   if re.search('[\u4e00-\u9fff]',v): items.append(v)
uniq=[]; seen=set()
for v in items:
 if v not in seen: seen.add(v); uniq.append(v)
print('unique',len(uniq),flush=True)
def api_translate(vals, lang_name):
 out={}
 for start in range(0,len(vals),25):
  batch=vals[start:start+25]
  payload={'model':'deepseek-v4-flash','temperature':0.1,'messages':[
    {'role':'system','content':f'Translate mobile app UI strings to {lang_name}. Preserve newline markers as the two characters backslash-n. Return pure JSON mapping IDs to translations. Keep numbers/medical terms accurate, no markdown.'},
    {'role':'user','content':json.dumps({str(i):v for i,v in enumerate(batch)},ensure_ascii=False)}]}
  data=None
  for attempt in range(3):
   try:
    req=urllib.request.Request(base.rstrip('/')+'/chat/completions',data=json.dumps(payload).encode('utf-8'),headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'})
    with urllib.request.urlopen(req,timeout=120) as resp: raw=resp.read().decode('utf-8')
    obj=json.loads(raw); text=obj['choices'][0]['message']['content'].strip()
    if text.startswith('```'):
     text=re.sub(r'^```[a-zA-Z]*\n?','',text); text=re.sub(r'\n?```$','',text)
    data=json.loads(text); break
   except Exception as ex:
    print('fail',lang_name,start,attempt,str(ex)[:80],flush=True); time.sleep(2)
  if not data:
   for v in batch: out[str(v)]=v
   continue
  for i,v in enumerate(batch):
   t=data.get(str(i),v); out[str(v)]=t if isinstance(t,str) and t.strip() else v
 return out
translated={}
for code,name in langs.items():
 print('translating',code,flush=True); translated[code]=api_translate(uniq,name); print('done',code,flush=True)
keymap={v:'uj_'+hashlib.sha1(v.encode('utf-8')).hexdigest()[:12] for v in uniq}
def esc(s):
 s=s.replace('&','&amp;').replace('<','&lt;').replace('>','&gt;').replace('\r','').replace('\n','\\n').replace("'","\\'").replace('"','\\"')
 return s
def write_res(path,lang):
 vals=[f'    <string name="{keymap[v]}">{esc(translated.get(lang,{}).get(v,v) if lang else v)}</string>' for v in uniq]
 io.open(path,'w',encoding='utf-8',newline='').write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'+'\n'.join(vals)+'\n</resources>\n')
for lang in [None]+list(langs):
 d=os.path.join(res_dir,'values' if lang is None else 'values-'+lang); os.makedirs(d,exist_ok=True); write_res(os.path.join(d,'ui_java_strings.xml'),lang)
# modify java
for p in glob.glob(base_java+r'\*.java'):
 s=io.open(p,encoding='utf-8',errors='replace').read(); orig=s
 for name,pat in patterns:
  def repl(m):
   v=m.group(2)
   if v in keymap:
    key='R.string.'+keymap[v]
    if name=='toast': return m.group(1)+'getString('+key+')'
    return m.group(1)+key
   return m.group(0)
  s=pat.sub(repl,s)
 if s!=orig:
  io.open(p,'w',encoding='utf-8',newline='').write(s)
io.open(r'D:\DSH\zhongyi\_java_i18n_map.json','w',encoding='utf-8').write(json.dumps({'keys':keymap,'translations':translated},ensure_ascii=False,indent=2))
print('written')