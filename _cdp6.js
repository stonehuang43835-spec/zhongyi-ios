const fs=require('fs'); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map();
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);}};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable'); await send('Page.enable');
 const info=await send('Runtime.evaluate',{expression:`(()=>{const out=[]; document.querySelectorAll('button,a,[role=button]').forEach((e,i)=>{const t=(e.innerText||'').trim().replace(/\\s+/g,' ').slice(0,60); if(t) out.push(i+':'+e.tagName+':'+t)}); return JSON.stringify(out.slice(0,40));})()`,returnByValue:true});
 console.log('BUTTONS',info.result?.result?.value);
 const click=await send('Runtime.evaluate',{expression:`(()=>{const els=[...document.querySelectorAll('button,a,[role=button]')].filter(e=>(e.innerText||'').includes('健康档案对话')); if(!els.length) return 'none'; els[0].click(); return 'clicked '+els[0].tagName+' '+(els[0].innerText||'').slice(0,40);})()`,returnByValue:true});
 console.log('CLICK',click.result?.result?.value); await sleep(7000);
 const img=await send('Runtime.evaluate',{expression:`(()=>{const imgs=[...document.querySelectorAll('img')].filter(i=>i.src&&i.src.startsWith('data:image')); return JSON.stringify({imgs:imgs.length,widths:imgs.map(i=>i.naturalWidth+'x'+i.naturalHeight),text:document.body.innerText.includes('图片回看测试'),bodytext:document.body.innerText.slice(-500)})})()`,returnByValue:true});
 console.log('IMG',img.result?.result?.value);
 const shot=await send('Page.captureScreenshot',{format:'png'}); if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\image-history-test2.png',Buffer.from(shot.result.data,'base64'));}
 ws.close(); process.exit(0);
})().catch(e=>{console.error('ERR',e);process.exit(1)});