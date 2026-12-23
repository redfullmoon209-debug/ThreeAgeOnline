"""One Godot world and SQLite writer. Put behind the supplied TLS proxy on a private host."""
import asyncio, hashlib, hmac, json, os, re, secrets, sqlite3, time
from pathlib import Path
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

DB=Path(os.getenv("GAME_DB","realm.sqlite"))
DB.parent.mkdir(exist_ok=True,parents=True)
db=sqlite3.connect(DB)
db.executescript("""
PRAGMA journal_mode=WAL;
PRAGMA synchronous=FULL;
CREATE TABLE IF NOT EXISTS accounts(name TEXT PRIMARY KEY,salt BLOB NOT NULL,digest BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS world(id INTEGER PRIMARY KEY CHECK(id=1), data TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS audit(seq INTEGER PRIMARY KEY,stamp INTEGER,account TEXT,op TEXT,result TEXT);
""")
clients={}
pending=[]
attempts={}
key=secrets.token_hex(32)
test=os.getenv("GAME_REALM")=="test"
gm_name=os.getenv("GM_ACCOUNT","") if test else ""
origin=os.getenv("ALLOWED_ORIGIN","https://redfullmoon209-debug.github.io")
limits=asyncio.Semaphore(4)

def derive(password,salt):
    return hashlib.scrypt(password.encode(),salt=salt,n=2**15,r=8,p=2,maxmem=64*1024*1024)

async def auth(socket):
    msg=json.loads(await asyncio.wait_for(socket.recv(),12))
    name=msg.get("name","")
    pwd=msg.get("password","")
    if msg.get('op') not in ('login','register') or not re.fullmatch(r'[a-zA-Z0-9_]{3,28}',name) or not isinstance(pwd,str) or not 10<=len(pwd)<=128:return
    addr=socket.remote_address[0]
    now=time.monotonic()
    attempts[addr]=[t for t in attempts.get(addr,()) if now-t<60]
    if len(attempts[addr])>=20:return
    attempts[addr].append(now)
    row=db.execute('SELECT salt,digest FROM accounts WHERE name=?',(name,)).fetchone()
    salt=row[0] if row else os.urandom(16)
    async with limits: digest=await asyncio.to_thread(derive,pwd,salt)
    if msg['op']=='register':
        if row or gm_name==name:return
        with db: db.execute('INSERT INTO accounts VALUES (?,?,?)',(name,salt,digest))
    elif not row or not hmac.compare_digest(digest,row[1]):return
    return name

async def client(ws):
    name=None
    try:
        name=await auth(ws)
        if not name or name in clients or (test and name!=gm_name):
            await ws.close(1008,"บัญชีหรือรหัสไม่ถูกต้อง")
            return
        clients[name]=ws
        session=secrets.token_hex(16)
        seq=0
        pending.append([name,{"op":"lobby","session":session},name==gm_name])
        last=time.monotonic()
        credit=35.
        async for data in ws:
            now=time.monotonic()
            credit=min(35.,credit+(now-last)*24)-1
            last=now
            if credit<0: await ws.close(1008,"ส่งคำสั่งถี่เกินไป");break
            msg=json.loads(data)
            if not isinstance(msg,dict) or not isinstance(msg.get("op"),str) or msg['op'] in ('lobby','disconnect'):continue
            # WebSocket delivers frames in order. Never dispatch a stale frame,
            # even after reconnect, and consume sequence numbers for denied ops.
            if (msg.get("session")!=session or type(msg.get("seq")) is not int
                    or msg["seq"]!=seq+1):
                with db:
                    db.execute("INSERT INTO audit(stamp,account,op,result) VALUES (unixepoch(),?,?,?)",(name,"sequence","denied"))
                continue
            seq+=1
            if msg["op"]=="gm" and not (test and name==gm_name):
                with db:
                    db.execute("INSERT INTO audit(stamp,account,op,result) VALUES (unixepoch(),?,?,?)",(name,"gm","denied"))
                continue
            if msg["op"]=="move":
                if not all(type(msg.get(k)) in (int,float) and -1<=msg[k]<=1 for k in ('x','z')):continue
            elif msg["op"]=="create":
                look=msg.get("look")
                if not isinstance(look,list) or len(look) not in (5,6) or not all(type(i) is int and 0<=i<cap for i,cap in zip(look,[2,4,5,4,3,5])):continue
            if not all(isinstance(msg.get(k,''),str) and len(msg.get(k,''))<=160 for k in ('a','c','op')):continue
            if type(msg.get('b',0)) is not int or abs(msg.get('b',0))>100000000:continue
            pending.append([name,{k:v for k,v in msg.items() if k in ('op','a','b','c','look','x','z')},name==gm_name])
    except (TimeoutError,ConnectionClosed,ValueError,TypeError,AttributeError,sqlite3.IntegrityError,RecursionError):
        await ws.close(1008,"ข้อมูลไม่ถูกต้อง")
    finally:
        if name and clients.get(name) is ws:
            clients.pop(name)
            pending.append([name,{'op':'disconnect'},False])

async def world():
    loop=asyncio.get_running_loop()
    bridge=loop.create_future()
    async def attach(reader,writer):
        if not bridge.done() and (await asyncio.wait_for(reader.readline(),5)).strip()==key.encode():
            bridge.set_result((reader,writer))
        else:writer.close()
    local=await asyncio.start_server(attach,'127.0.0.1',0,limit=32*1024**2)
    proc=await asyncio.create_subprocess_exec(os.getenv("GODOT","godot"),"--headless","-s","server/realm.gd",env={**os.environ,'BRIDGE_PORT':str(local.sockets[0].getsockname()[1]),'BRIDGE_KEY':key})
    try:
        reader,writer=await asyncio.wait_for(bridge,20)
        local.close()
        snapshot=db.execute('SELECT data FROM world WHERE id=1').fetchone()
        writer.write(json.dumps({'load':snapshot[0] if snapshot else ''}).encode()+b'\n')
        await writer.drain()
        async with serve(client,os.getenv('BIND','127.0.0.1'),int(os.getenv('PORT','8765')),origins=[None,origin],max_size=2048,max_queue=16,compression=None):
            print("READY",flush=True)
            while True:
                start=time.monotonic()
                batch=pending[:]
                pending.clear()
                writer.write(json.dumps({'batch':batch},allow_nan=False).encode()+b'\n')
                await writer.drain()
                result=json.loads(await asyncio.wait_for(reader.readline(),15))
                if result['data'] or result['audit']:
                    with db:
                        if result['data']: db.execute('INSERT OR REPLACE INTO world VALUES (1,?)',(result['data'],))
                        db.executemany('INSERT INTO audit(stamp,account,op,result) VALUES (unixepoch(),?,?,?)',result['audit'])
                # Acknowledge only after the transaction commits.
                sends=[asyncio.wait_for(clients[name].send(packet),.35) for name,packet in result['packets'].items() if name in clients]
                if sends: await asyncio.gather(*sends,return_exceptions=True)
                await asyncio.sleep(max(0,.10-(time.monotonic()-start)))
    finally:
        if proc.returncode is None:proc.terminate()
        await proc.wait()
        db.close()

if __name__=="__main__":
    import sys
    if sys.argv[1:]==['--init-gm']:
        import getpass
        assert test and re.fullmatch(r'[a-zA-Z0-9_]{3,28}',gm_name)
        pwd=getpass.getpass()
        if not 10<=len(pwd)<=128:raise ValueError('password length')
        salt=os.urandom(16)
        with db:db.execute('INSERT INTO accounts VALUES(?,?,?)',(gm_name,salt,derive(pwd,salt)))
    else:asyncio.run(world())
