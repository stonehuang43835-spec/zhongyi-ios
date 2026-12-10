import paramiko,sys,time
sys.stdout.reconfigure(encoding='utf-8',errors='replace')
c=paramiko.SSHClient(); c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
try:
 c.connect('43.142.53.224',22,'ubuntu','Huang@438350',timeout=30,look_for_keys=False,allow_agent=False)
 sftp=c.open_sftp(); print('connected')
 t=time.time(); sftp.put(r'D:\DSH\zhongyi\_tongue_part_0','/home/ubuntu/test_part_0',callback=lambda a,b: None if (a//(50*1048576))==(0) else None)
 print('put done',time.time()-t, sftp.stat('/home/ubuntu/test_part_0').st_size)
except Exception as e:
 print('ERROR',type(e).__name__,repr(e))
finally:
 try: c.close()
 except: pass