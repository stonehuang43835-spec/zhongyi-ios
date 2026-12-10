const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const token='eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJiYjk5NDk3My0xMWI3LTRkMzgtOWEwNi00NDhjYWE4ZmRiNzgiLCJleHAiOjE3OTU0ODkxNzgsImlhdCI6MTc5NTQwMjc3OCwidHlwZSI6ImFjY2VzcyJ9.QTJSdvpnC6PY9_6XrTSz18uO6ATm15-M8NGrc8WS3wU';
 const uid='bb994973-11b7-4d38-9a06-448caa8fdb78';
 const tabs=await (await fetch('http://127.0.0.1:9223/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); let errors=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data);if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);}if(m.method==='Runtime.exceptionThrown')errors.push((m.params.exceptionDetails?.exception?.description||m.params.exceptionDetails?.text||'').slice(0,400));};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable');await send('Page.enable');await send('Network.enable');await send('Network.setCacheDisabled',{cacheDisabled:true});await send('Emulation.setDeviceMetricsOverride',{width:1440,height:1000,deviceScaleFactor:1,mobile:false});
 await send('Page.navigate',{url:'http://localhost:7641/?v='+Date.now()});await sleep(2000);
 await send('Runtime.evaluate',{expression:`localStorage.setItem('user_access_token',${JSON.stringify(token)});localStorage.setItem('user_user_id',${JSON.stringify(uid)});localStorage.setItem('user_user',${JSON.stringify(JSON.stringify({id:uid,name:'向导测试',role:'PUBLIC'}))});'ok'`});
 await send('Page.navigate',{url:'http://localhost:7641/onboarding?v='+Date.now()});await sleep(7000);
 const info=await send('Runtime.evaluate',{expression:`JSON.stringify({text:(document.body.innerText||'').slice(0,500),len:document.body.innerText.length})`,returnByValue:true});console.log('INFO',info.result?.result?.value);console.log('ERRORS',JSON.stringify(errors.slice(0,3)));
 const shot=await send('Page.captureScreenshot',{format:'png'});if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\ui-onboarding-wizard.png',Buffer.from(shot.result.data,'base64'));console.log('shot');}
 ws.close();process.exit(0);
})().catch(e=>{console.error(e);process.exit(1)});