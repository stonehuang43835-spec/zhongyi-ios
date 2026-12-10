const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const login=await (await fetch('http://localhost:7640/api/v1/users/login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email:'records_demo@example.com',password:'Demo123456'})})).json();
 const token=(login.Data||login.data||{}).access_token; const uid=(login.Data||login.data||{}).user_id;
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); const errors=[]; const logs=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);} if(m.method==='Runtime.exceptionThrown'){const e=m.params.exceptionDetails; errors.push({text:e.text,desc:e.exception?.description,url:e.url,line:e.lineNumber,column:e.columnNumber,stack:e.stackTrace?.callFrames?.slice(0,3)});} if(m.method==='Runtime.consoleAPICalled'){const a=(m.params.args||[]).map(x=>x.value||x.description||'').join(' '); if(['error','warning'].includes(m.params.type)) logs.push(m.params.type+': '+a.slice(0,600));} if(m.method==='Log.entryAdded'&&['error','warning'].includes(m.params.entry.level)) logs.push('log '+m.params.entry.level+': '+m.params.entry.text.slice(0,400));};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Log.enable'); await send('Page.enable');
 await send('Page.navigate',{url:'http://localhost:7641/'}); await sleep(2500);
 const u={id:uid||'3a862501-eff3-4f9f-8f4f-036b8896d115',name:'records_demo',role:'PUBLIC',avatar:'https://api.dicebear.com/7.x/avataaars/svg?seed=User'};
 const expr=`localStorage.setItem('user_access_token',${JSON.stringify(token)});localStorage.setItem('user_user_id',${JSON.stringify(uid||'')});localStorage.setItem('user_user',${JSON.stringify(JSON.stringify(u))});'ok'`;
 await send('Runtime.evaluate',{expression:expr});
 await send('Page.navigate',{url:'http://localhost:7641/public'}); await sleep(9000);
 const r=await send('Runtime.evaluate',{expression:`JSON.stringify({url:location.href,len:document.body?.innerHTML?.length||0,text:(document.body?.innerText||'').slice(0,500)})`,returnByValue:true});
 console.log('PAGE',r.result?.result?.value); console.log('ERRORS',JSON.stringify(errors.slice(0,6),null,1)); console.log('LOGS',JSON.stringify(logs.slice(-15),null,1));
 const shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\public-blank2.png',Buffer.from(shot.result.data,'base64'));console.log('shot');}
 ws.close(); process.exit(0);
})().catch(e=>{console.error('ERR',e);process.exit(1)});