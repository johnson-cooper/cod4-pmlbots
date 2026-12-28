import socket,select,sys,time
LP,SP=28961,28960
c=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); c.bind(('127.0.0.2',28960))
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
cli=None; t0=time.time(); log=open('server/run/proxy.log','w')
while time.time()-t0<float(sys.argv[1]):
    r,_,_=select.select([c,s],[],[],1)
    for x in r:
        d,a=x.recvfrom(65535)
        if x is c: cli=a; s.sendto(d,('127.0.0.1',SP)); log.write(f'C->S {d[:90]!r}\n')
        elif cli: c.sendto(d,cli); log.write(f'S->C {d[:90]!r}\n')
    log.flush()
