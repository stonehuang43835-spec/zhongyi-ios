import paramiko
host='43.142.53.224'; user='ubuntu'; pw='Huang@438350'
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy()); c.connect(host,22,user,pw,timeout=20,look_for_keys=False,allow_agent=False)
def run(cmd,timeout=60):
    i,o,e=c.exec_command(cmd,timeout=timeout); return o.read().decode('utf-8','replace'), e.read().decode('utf-8','replace')
out,err=run('tail -40 /opt/zhongyi-agentic/deploy.log; echo ---; pgrep -af "docker compose" | head -3; echo ---; free -h | head -2')
print(out[-6000:]); print(err[:500]); c.close()