const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const login=await (await fetch('http://localhost:7640/api/v1/users/login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email:'records_demo@example.com',password:'Demo123456'})})).json();
 const token=(login.Data||login.data||{}).access_token; const uid=(login.Data||login.data||{}).user_id;
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); let errors=[]; const logs=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);} if(m.method==='Runtime.exceptionThrown'){const e=m.params.exceptionDetails; errors.push((e.exception?.description||e.text||'').slice(0,800));} if(m.method==='Runtime.consoleAPICalled'&&['error'].includes(m.params.type)){logs.push((m.params.args||[]).map(x=>x.value||x.description||'').join(' ').slice(0,500));}};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Network.enable'); await send('Network.setCacheDisabled',{cacheDisabled:true}); await send('Page.enable');
 await send('Page.navigate',{url:'http://localhost:7641/?v='+Date.now()}); await sleep(2500);
 const u={id:uid||'3a862501-eff3-4f9f-8f4f-036b8896d115',name:'records_demo',role:'PUBLIC',avatar:'https://api.dicebear.com/7.x/avataaars/svg?seed=User'};
 await send('Runtime.evaluate',{expression:`localStorage.setItem('user_access_token',${JSON.stringify(token)});localStorage.setItem('user_user_id',${JSON.stringify(uid||'')});localStorage.setItem('user_user',${JSON.stringify(JSON.stringify(u))});'ok'`});
 errors=[]; logs.length=0;
 await send('Page.navigate',{url:'http://localhost:7641/public?v='+Date.now()}); await sleep(9000);
 const r=await send('Runtime.evaluate',{expression:`JSON.stringify({url:location.href,len:document.body?.innerHTML?.length||0,text:(document.body?.innerText||'').slice(0,250),scripts:[...document.scripts].map(s=>s.src).filter(Boolean).slice(-2)})`,returnByValue:true});
 console.log('PAGE',r.result?.result?.value); console.log('ERRORS',JSON.stringify(errors.slice(0,4),null,1)); console.log('CONSOLE_ERRORS',JSON.stringify(logs.slice(0,5),null,1));
 await send('Emulation.setDeviceMetricsOverride',{width:1440,height:900,deviceScaleFactor:1,mobile:false});
 await sleep(1000); const shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\public-after-fix.png',Buffer.from(shot.result.data,'base64')); console.log('shot saved');}
 ws.close(); process.exit(0);
})().catch(e=>{console.error('ERR',e);process.exit(1)});