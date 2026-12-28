import socket,sys
def rcon(cmd,port=28961,pw='localtest'):
    s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.settimeout(2)
    s.sendto(b'\xff\xff\xff\xffrcon '+pw.encode()+b' '+cmd.encode(),('127.0.0.1',port))
    out=b''
    try:
        while True: out+=s.recvfrom(65535)[0][4:]
    except socket.timeout: pass
    return out.decode('latin1')
if __name__=='__main__': print(rcon(' '.join(sys.argv[1:])))
