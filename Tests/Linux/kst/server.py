# Podstawiony serwer ON4KST: monity jak w prawdziwym (pełne linie, CRLF), pokój 2 = 144/432 MHz.
import socket, sys, threading, time
PORT=int(sys.argv[1]); USER="SP5XTF"; PWD="tajne"; ROOM="144/432 MHz"
log=open("/tmp/kst-server.log","w",buffering=1)
def prompt(c): c.sendall(f"1200Z {USER} {ROOM} chat>\r\n".encode())
def session(c):
    f=c.makefile('rb')
    c.sendall(b"Welcome to ON4KST chat\r\nLogin:\r\n")
    raw=f.readline().decode(); log.write("login "+repr(raw)+"\n"); user=raw.strip()
    c.sendall(b"Password:\r\n")
    raw=f.readline().decode(); log.write("pass "+repr(raw)+"\n"); pw=raw.strip(); log.write("pass ok\n" if pw==PWD else "pass bad\n")
    if user!=USER: c.sendall(b"Unknown user\r\n"); c.close(); return
    if pw!=PWD: c.sendall(b"Wrong password!\r\n"); c.close(); return
    c.sendall(b"1 - 50/70 MHz\r\n2 - 144/432 MHz\r\nYour choice           :")   # bez nowej linii
    ch=f.readline().decode(); log.write("choice "+repr(ch)+"\n"); ch=ch.strip()
    if ch=="": return
    c.sendall(b"Hello SP5XTF, last login yesterday\r\n"); prompt(c)
    while True:
        line=f.readline()
        if not line: break
        cmd=line.decode('latin-1').strip(); log.write("cmd "+cmd+"\n"); log.flush()
        if cmd.lower().startswith("/set qra"): c.sendall(b"QRA set to KO02MF\r\n"); prompt(c)
        elif cmd.lower()=="/sh us":
            c.sendall(b"DL1ABC JO62QM Hans 2m\r\nOK1KZ JN79 Pavel\r\n(G4XYZ) IO91WM away\r\n"); prompt(c)
            # w trakcie: wiadomości od innych, jedna do mnie
            time.sleep(0.2)
            c.sendall(b"1201Z DL1ABC Hans> cq 144.300 cw\r\n1202Z OK1KZ Pavel> SP5XTF sked 432.200?\r\n")
        elif cmd.lower().startswith("/cq "):
            c.sendall(b"Message sent\r\n"); prompt(c)
        elif cmd.lower()=="/quit": break
        else:
            c.sendall(f"1203Z {USER} Tomasz> {cmd}\r\n".encode())
    c.close()
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR,1); s.bind(("127.0.0.1",PORT)); s.listen(5)
while True:
    c,_=s.accept(); threading.Thread(target=session,args=(c,),daemon=True).start()
