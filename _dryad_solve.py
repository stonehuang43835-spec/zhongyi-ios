import hashlib, json, re, sys, http.cookiejar, urllib.request, urllib.parse, time

UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
FILE="https://datadryad.org/downloads/file_stream/4540656"
cj=http.cookiejar.CookieJar()
opener=urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
opener.addheaders=[('User-Agent',UA),('Accept','text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8'),('Accept-Language','zh-CN,zh;q=0.9,en;q=0.8')]

r=opener.open(FILE, timeout=60)
html=r.read().decode('utf-8','replace')
print('initial', r.status, len(html))
m=re.search(r'id="anubis_challenge"[^>]*>(.*?)</script>', html, re.S)
if not m:
    print('no challenge; maybe direct file'); print(html[:200]); sys.exit(0)
d=json.loads(m.group(1))
ch=d['challenge']; diff=d['rules']['difficulty']; rd=ch['randomData']; cid=ch['id']
print('challenge', cid, 'difficulty', diff, 'randomData_len', len(rd))
t0=time.time()
nonce=0; prefix='0'*diff
while True:
    h=hashlib.sha256((rd+str(nonce)).encode()).hexdigest()
    if h.startswith(prefix):
        break
    nonce+=1
print('solved nonce', nonce, 'hash', h, 'elapsed', round(time.time()-t0,2))
params=urllib.parse.urlencode({'id':cid,'response':h,'nonce':nonce,'redir':FILE,'elapsedTime':int((time.time()-t0)*1000)})
pass_url='https://datadryad.org/.within.website/x/cmd/anubis/api/pass-challenge?'+params
try:
    r2=opener.open(pass_url, timeout=60)
    print('pass status', r2.status, r2.geturl()[:120])
    body=r2.read(200)
    print('pass body', body[:120])
except Exception as e:
    print('pass error', repr(e))
# now try file with range
req=urllib.request.Request(FILE, headers={'Range':'bytes=0-1023','User-Agent':UA})
try:
    r3=opener.open(req, timeout=120)
    print('file status', r3.status, 'ctype', r3.headers.get('Content-Type'), 'range', r3.headers.get('Content-Range'), 'len', r3.headers.get('Content-Length'))
    data=r3.read(1024)
    print('data head', data[:4])
except Exception as e:
    print('file error', repr(e))