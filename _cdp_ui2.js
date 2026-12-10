const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9223/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); let errors=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);} if(m.method==='Runtime.exceptionThrown') errors.push((m.params.exceptionDetails?.exception?.description||m.params.exceptionDetails?.text||'').slice(0,300));};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Page.enable'); await send('Network.enable'); await send('Network.setCacheDisabled',{cacheDisabled:true});
 await send('Emulation.setDeviceMetricsOverride',{width:1440,height:1000,deviceScaleFactor:1,mobile:false});
 await send('Page.navigate',{url:'http://localhost:7641/public?v='+Date.now()}); await sleep(7000);
 let shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\ui-portal-v3.png',Buffer.from(shot.result.data,'base64'));}
 const check=await send('Runtime.evaluate',{expression:`JSON.stringify({h:document.body.scrollHeight,links:[...document.querySelectorAll('a')].filter(a=>a.innerText.includes('舌象数据集')||a.innerText.includes('关于')).map(a=>({t:a.innerText.trim(),r:a.getBoundingClientRect().top,b:a.getBoundingClientRect().bottom}))})`,returnByValue:true});
 console.log('CHECK',check.result?.result?.value); console.log('ERR',JSON.stringify(errors.slice(0,3)));
 await send('Page.navigate',{url:'http://localhost:7641/records?v='+Date.now()}); await sleep(7000);
 shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\ui-records-v2.png',Buffer.from(shot.result.data,'base64'));}
 console.log('RECORDS done');
 ws.close(); process.exit(0);
})().catch(e=>{console.error(e);process.exit(1)});