"""One signed request per preview socket. No owner secret on the player host."""
import asyncio, ipaddress, base64, json, os, re, secrets, time
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
from cryptography.exceptions import InvalidSignature

ORIGIN="https://cross-studio-lab-209.admirablepark257.chatgpt.site"
VERIFY=Ed25519PublicKey.from_public_bytes(base64.b64decode("zRt6JnsyUPMOMBGulfnMao07fHo3Pqv1eC2IrufKd8A="))
LIMIT=65536
rules={
    "balance":{"speed":(.5,30),"pvp":(0,5),"initial_gold":(0,10000000),"death":(0,1)},
    "items":{"price":(0,100000000),"sell":(0,100000000)},
    "skills":{"cooldown":(.1,3600),"mult":(0,100),"mp":(0,100000),"fp":(0,100000)},
    "drop_tables":{"chance":(0,100)},
    "exp_curve":{"xp":(1,1000000000000)}
}
rules["monsters"]=rules["bosses"]={"hp":(1,1000000000),"defense":(0,100000000),"atk":(0,100000000),"exp":(0,100000000),"respawn":(1,86400)}
catalog={k:json.load(open("data/"+k+".json")) for k in rules}

catalog["balance"].update(autoHP=0,autoMP=0)
rules["balance"].update(autoHP=(0,100),autoMP=(0,100))

def verify_patch(rows):
    if type(rows)!=list or len(rows)>500:raise ValueError()
    seen=set()
    for path,value in rows:
        if type(path)!=list or not 2<=len(path)<=4 or tuple(path) in seen:raise ValueError()
        seen.add(tuple(path))
        table=path[0]
        if len(path)!={"exp_curve":2,"balance":2,"drop_tables":4}.get(table,3):raise ValueError()
        field="xp" if table=="exp_curve" else path[-1]
        low,high=rules[table][field]
        if type(value) not in (float,int) or not low<=value<=high:raise ValueError()
        if field not in ("chance","death","pvp","speed","mult","cooldown") and type(value)!=int:raise ValueError()
        node=catalog[table]
        for part in path[1:]:
            if type(node)==list and (type(part)!=int or part<0):raise ValueError()
            node=node[part]
        if type(node) not in (int,float) or (field=="xp" and path[1]==0):raise ValueError()

def preview_host():
    # No trust in Host or forwarded headers. A VPS must opt in by address,
    # with a matching HTTPS player origin supplied by its administrator.
    if not os.getenv("PLAYER_WEB"):return ""
    ip=os.getenv("DEX_GAME_IP","")
    if ip:
        addr=ipaddress.IPv4Address(ip)
        if str(addr)!=ip or os.getenv("ALLOWED_ORIGIN")!="https://"+ip:
            raise ValueError("expected the configured HTTPS game origin")
        return ip
    host=os.getenv("RENDER_EXTERNAL_HOSTNAME","")
    return host if re.fullmatch(r'[a-z0-9-]+\.onrender\.com',host) else ""

class Studio:
    def __init__(self,db):
        self.host=preview_host()
        self.lock=asyncio.Lock()
        self.todo=None
        db.execute("CREATE TABLE IF NOT EXISTS tuning(id INTEGER PRIMARY KEY CHECK(id=1), state TEXT)")
        row=db.execute("SELECT state FROM tuning WHERE id=1").fetchone()
        self.state=json.loads(row[0]) if row else {"generation":0,"active":{"rev":0,"rows":[]},"previous":None}
        verify_patch(self.state["active"]["rows"])

    def status(self):
        s=self.state
        return {"generation":s["generation"],"rev":s["active"]["rev"],"rows":s["active"]["rows"],
                "previous":s["previous"]["rev"] if s["previous"] else None}

    async def socket(self,ws):
        if ws.request.headers.get('Origin')!=ORIGIN or not self.host:
            return await ws.close(1008,"preview only")
        nonce=secrets.token_hex(24)
        await ws.send(json.dumps({"nonce":nonce,"host":self.host}))
        try:
            envelope=json.loads(await asyncio.wait_for(ws.recv(),40))
            payload=envelope["payload"].encode()
            VERIFY.verify(base64.b64decode(envelope["signature"],validate=True),payload)
            cmd=json.loads(payload)
            if (cmd["nonce"]!=nonce or cmd["host"]!=self.host or cmd["scope"]!="threeage-preview-v1"
                    or not 0<cmd["expires"]-time.time()<=45):raise ValueError()
            op=cmd["action"]
            async with self.lock:
                if op!="status":
                    if cmd["generation"]!=self.state["generation"] or self.todo:raise ValueError()
                    if op=="update":
                        verify_patch(cmd["rows"])
                        if type(cmd["rev"])!=int or cmd["rev"]<1:raise ValueError()
                        change={"rev":cmd["rev"],"rows":cmd["rows"]}
                    elif op=="rollback" and self.state["previous"] is not None:
                        change=self.state["previous"]
                    elif op in ("heal","gold") and isinstance(cmd["target"],str) and 1<=len(cmd["target"])<=64:
                        if op=="gold" and (type(cmd["amount"])!=int or not 1<=cmd["amount"]<=1000000):raise ValueError()
                        change=None
                    else:raise ValueError()
                    fut=asyncio.get_running_loop().create_future()
                    self.todo=(cmd,change,fut)
                    error=await fut
                    if error:return await ws.send(json.dumps({"error":error}))
                status=self.status()
            await ws.send(json.dumps(status))
        except (InvalidSignature,ValueError,TypeError,IndexError,KeyError,TimeoutError,AttributeError,RecursionError):
            await ws.close(1008,"check signature or refresh")

    def command(self):
        if not self.todo:return {}
        cmd,change,_=self.todo
        if change:return {"rows":change["rows"]}
        return {"action":cmd["action"],"target":cmd["target"],"amount":cmd.get("amount",0)}

    def finish(self,db,error):
        cmd,change,fut=self.todo
        if not error:
            if change:
                self.state["previous"]=self.state["active"]
                self.state["active"]=change
            self.state["generation"]+=1
            db.execute("INSERT OR REPLACE INTO tuning VALUES (1,?)",(json.dumps(self.state),))
        detail=error or (str(change["rev"]) if change else str([cmd["target"],cmd.get("amount",0)]))
        db.execute("INSERT INTO audit(stamp,account,op,result) VALUES(unixepoch(),'studio-owner',?,?)",("studio."+cmd["action"],detail))
        self.todo=None
        if not fut.done():fut.set_result(error)
