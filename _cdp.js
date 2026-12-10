const fs=require('fs');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
  const login=await (await fetch('http://localhost:7640/api/v1/users/login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email:'records_demo@example.com',password:'Demo123456'})})).json();
  const token=(login.Data||login.data||{}).access_token;
  if(!token) throw new Error('no token '+JSON.stringify(login).slice(0,200));
  const tabs=await (await fetch('http://127.0.0.1:9222/json/list')).json();
  const tab=tabs.find(t=>t.type==='page');
  const ws=new WebSocket(tab.webSocketDebuggerUrl);
  let id=0; const pending=new Map(); const errors=[]; const logs=[];
  ws.onmessage=(ev)=>{
    const msg=JSON.parse(ev.data);
    if(msg.id && pending.has(msg.id)){pending.get(msg.id)(msg); pending.delete(msg.id);}
    if(msg.method==='Runtime.exceptionThrown') errors.push(JSON.stringify(msg.params.exceptionDetails).slice(0,1000));
    if(msg.method==='Runtime.consoleAPICalled'){ const args=(msg.params.args||[]).map(a=>a.value||a.description||'').join(' '); logs.push(msg.params.type+': '+args.slice(0,500)); }
    if(msg.method==='Log.entryAdded') logs.push('log '+msg.params.entry.level+': '+msg.params.entry.text.slice(0,500));
  };
  await new Promise(r=>ws.onopen=r);
  const send=(method,params={})=>new Promise(res=>{const n=++id;pending.set(n,res);ws.send(JSON.stringify({id:n,method,params}));});
  await send('Runtime.enable'); await send('Log.enable'); await send('Page.enable');
  await send('Page.navigate',{url:'http://localhost:7641/'}); await sleep(3000);
  await send('Runtime.evaluate',{expression:`localStorage.setItem('user_access_token',${JSON.stringify(token)}); localStorage.setItem('user_token',${JSON.stringify(token)}); 'ok'`});
  await send('Page.navigate',{url:'http://localhost:7641/public'}); await sleep(8000);
  const evalRes=await send('Runtime.evaluate',{expression:`JSON.stringify({url:location.href,title:document.title,len:document.body?.innerHTML?.length||0,text:(document.body?.innerText||'').slice(0,400),keys:Object.keys(localStorage)})`,returnByValue:true});
  console.log('PAGE', evalRes.result?.result?.value);
  console.log('ERRORS', JSON.stringify(errors.slice(0,5),null,1));
  console.log('LOGS', JSON.stringify(logs.slice(-20),null,1));
  const shot=await send('Page.captureScreenshot',{format:'png'});
  if(shot.result?.data){fs.writeFileSync('D:\\DSH\\zhongyi\\docs\\public-blank.png',Buffer.from(shot.result.data,'base64')); console.log('screenshot saved');}
  ws.close(); process.exit(0);
})().catch(e=>{console.error('ERR',e);process.exit(1)});