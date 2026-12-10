const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json(); const tab=tabs.find(t=>t.type==='page');
 const ws=new WebSocket(tab.webSocketDebuggerUrl); let id=0; const pending=new Map();
 ws.onmessage=(ev)=>{const m=JSON.parse(ev.data); if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);}};
 await new Promise(r=>ws.onopen=r); const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
 await send('Runtime.enable');
 const info=await send('Runtime.evaluate',{expression:`(()=>{const all=[...document.querySelectorAll('*')].filter(e=>e.children.length===0&&(e.textContent||'').includes('健康档案对话')); const p=all.map(e=>{let a=e; for(let i=0;i<4&&a;i++){ if(a.onclick||a.getAttribute('role')==='button'||a.tagName==='BUTTON') break; a=a.parentElement;} return {text:e.textContent.trim().slice(0,20),tag:e.tagName,parent:a?.tagName,cls:a?.className?.toString().slice(0,80),html:a?.outerHTML?.slice(0,300)}}); return JSON.stringify(p.slice(0,5));})()`,returnByValue:true});
 console.log(info.result?.result?.value); ws.close(); process.exit(0);
})().catch(e=>{console.error(e);process.exit(1)});