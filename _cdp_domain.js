const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map(); const errors=[];
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);} if(m.method==='Runtime.exceptionThrown') errors.push((m.params.exceptionDetails?.exception?.description||m.params.exceptionDetails?.text||'').slice(0,300));};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Page.enable'); await send('Network.enable'); await send('Network.setCacheDisabled',{cacheDisabled:true});
 await send('Page.navigate',{url:'http://tend.ldityun.com/'}); await sleep(8000);
 const info=await send('Runtime.evaluate',{expression:`JSON.stringify({url:location.href,title:document.title,len:document.body?.innerHTML?.length||0,text:(document.body?.innerText||'').slice(0,200)})`,returnByValue:true});
 console.log('INFO',info.result?.result?.value); console.log('ERRORS',JSON.stringify(errors.slice(0,3)));
 await send('Emulation.setDeviceMetricsOverride',{width:1440,height:1000,deviceScaleFactor:1,mobile:false}); await sleep(500);
 const shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\server-domain2.png',Buffer.from(shot.result.data,'base64')); console.log('shot');}
 ws.close(); process.exit(0);
})().catch(e=>{console.error(e);process.exit(1)});