const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9223/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); let errors=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);} if(m.method==='Runtime.exceptionThrown') errors.push((m.params.exceptionDetails?.exception?.description||m.params.exceptionDetails?.text||'').slice(0,180));};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Page.enable'); await send('Network.enable'); await send('Network.setCacheDisabled',{cacheDisabled:true}); await send('Emulation.setDeviceMetricsOverride',{width:1440,height:1000,deviceScaleFactor:1,mobile:false});
 const routes=['/','/login/public','/register/public','/public','/records','/membership','/clinical/consultation','/coaches','/records/history'];
 for(const r of routes){ errors=[]; await send('Page.navigate',{url:'http://localhost:7641'+r+'?v='+Date.now()}); await sleep(4500); const res=await send('Runtime.evaluate',{expression:`JSON.stringify({url:location.pathname,len:document.body.innerText.length})`,returnByValue:true}); console.log(r,res.result?.result?.value,'errors',JSON.stringify(errors.slice(0,2))); }
 ws.close(); process.exit(0);
})().catch(e=>{console.error(e);process.exit(1)});