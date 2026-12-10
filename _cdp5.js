const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map();
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);}};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Network.enable'); await send('Network.setCacheDisabled',{cacheDisabled:true}); await send('Page.enable');
 await send('Page.navigate',{url:'http://localhost:7641/public?v='+Date.now()}); await sleep(9000);
 const click=await send('Runtime.evaluate',{expression:`(()=>{const els=[...document.querySelectorAll('button,a,div')]; const el=els.find(e=>e.innerText&&e.innerText.includes('健康档案对话')); if(!el) return 'not found'; el.click(); return 'clicked:'+el.tagName;})()`,returnByValue:true});
 console.log('CLICK',click.result?.result?.value); await sleep(7000);
 const info=await send('Runtime.evaluate',{expression:`(()=>{const imgs=[...document.querySelectorAll('img')].filter(i=>i.src&&i.src.startsWith('data:image')); return JSON.stringify({imgs:imgs.length,widths:imgs.map(i=>i.naturalWidth+'x'+i.naturalHeight),text:document.body.innerText.includes('请看这张图片'),bad:['问诊','诊疗','医疗','治疗'].filter(w=>document.body.innerText.includes(w))})})()`,returnByValue:true});
 console.log('INFO',info.result?.result?.value);
 await send('Emulation.setDeviceMetricsOverride',{width:1440,height:900,deviceScaleFactor:1,mobile:false}); await sleep(800);
 const shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\image-history-test.png',Buffer.from(shot.result.data,'base64')); console.log('shot saved');}
 ws.close(); process.exit(0);
})().catch(e=>{console.error('ERR',e);process.exit(1)});