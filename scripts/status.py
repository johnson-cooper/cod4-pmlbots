import socket,sys
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.settimeout(3)
s.sendto(b'\xff\xff\xff\xffgetstatus',('127.0.0.1',28960))
d=s.recvfrom(8192)[0].decode('latin1').split('\n')
kv=d[1].strip('\\').split('\\'); kv=dict(zip(kv[::2],kv[1::2]))
print({k:kv.get(k) for k in ('mapname','g_gametype','fs_game','promod_mode','sv_maxclients')})
print('players:',d[2:-1] if len(d)>2 else [])
