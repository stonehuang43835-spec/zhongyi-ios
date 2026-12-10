import json, subprocess, time, sys, io
from pathlib import Path
import requests
sys.stdout.reconfigure(encoding='utf-8', errors='replace')

ADB = r'D:\DSH\zhongyi\.toolchain\android\sdk\platform-tools\adb.exe'
BASE = 'https://tend.ldityun.com'
LANG_BY_CODE = {
    'th': ('th-TH', 'th'), 'vi': ('vi-VN', 'vi'), 'id': ('id-ID', 'id'),
    'ms': ('ms-MY', 'ms'), 'fil': ('fil-PH', 'fil'), 'km': ('km-KH', 'km'),
    'lo': ('lo-LA', 'lo'), 'my': ('my-MM', 'my'),
}
tr = json.load(open(r'D:\DSH\zhongyi\_android_new_i18n.json', encoding='utf-8'))

def adb(*args, timeout=60):
    return subprocess.run([ADB, *args], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)

def login():
    r = requests.post(BASE + '/api/v1/users/login', headers={'Content-Type': 'application/json'},
                      json={'phone': '13900000001', 'password': 'Harmony123'}, timeout=20)
    return r.json()['Data']

def set_lang(token, code):
    r = requests.patch(BASE + '/api/v1/users/preferences',
                       headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'},
                       json={'language': code}, timeout=20)
    return r.status_code

result = {}
tok = login()['access_token']
for short, (code, resource) in LANG_BY_CODE.items():
    print('testing', code, flush=True)
    set_lang(tok, code)
    adb('shell', 'am', 'force-stop', 'com.lingdong.kangyang.voice')
    adb('shell', 'am', 'start', '-n', 'com.lingdong.kangyang.voice/.MainActivity')
    time.sleep(8)
    adb('shell', 'input', 'tap', '732', '2210')
    time.sleep(7)
    png = rf'D:\DSH\zhongyi\docs\android-lang-{short}.png'
    adb('shell', 'screencap', '-p', '/sdcard/lang.png')
    adb('pull', '/sdcard/lang.png', png)
    adb('shell', 'uiautomator', 'dump', '/sdcard/lang.xml')
    adb('pull', '/sdcard/lang.xml', rf'D:\DSH\zhongyi\_scratch\lang_{short}.xml')
    xml = Path(rf'D:\DSH\zhongyi\_scratch\lang_{short}.xml').read_text(encoding='utf-8', errors='replace')
    expected = tr.get(resource, {})
    checks = {}
    for key in ['care_overview_title', 'care_overview_refresh', 'care_overview_voice', 'care_overview_ai_title']:
        value = expected.get(key, '')
        checks[key] = value in xml if value else None
    result[code] = checks
    print(code, checks, flush=True)

# restore Chinese
set_lang(tok, 'zh-CN')
io.open(r'D:\DSH\zhongyi\_android_lang_verify.json', 'w', encoding='utf-8').write(json.dumps(result, ensure_ascii=False, indent=2))
print('DONE')
