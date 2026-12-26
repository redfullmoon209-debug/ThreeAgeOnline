"""Use a disposable signing key on loopback. The real owner's key stays in Studio."""
import asyncio, base64, json, os, secrets, signal, socket, tempfile, time, sys
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed
sys.path.insert(0,"server")
from studio import ORIGIN
host="192.0.2.8" if "--vps" in sys.argv else "example.onrender.com"
key=Ed25519PrivateKey.generate()
pub=key.public_key().public_bytes_raw().hex()
launch=f"""import sys,asyncio
sys.path.insert(0,'server')
import studio
studio.VERIFY=studio.Ed25519PublicKey.from_public_bytes(bytes.fromhex('{pub}'))
import gateway
asyncio.run(gateway.world())
"""
rows=[[["balance","autoHP"],50],[["balance","autoMP"],30],[["items","hp","price"],23],[["monsters","m00_0","hp"],140],[["drop_tables","m00_0",0,"chance"],18]]

async def wait(p,label):
    while True:
        line=await asyncio.wait_for(p.stdout.readline(),21)
        if not line:raise RuntimeError(label)
        if label in line.decode():return

async def call(action,denied=False,**kwargs):
    async with connect(url,origin=ORIGIN) as ws:
        hello=json.loads(await ws.recv())
        assert hello["host"]==host
        cmd=dict(hello,scope='threeage-preview-v1',action=action,expires=int(time.time())+30)
        cmd.update(kwargs)
        data=json.dumps(cmd)
        signed=base64.b64encode(key.sign(data.encode())).decode()
        await ws.send(json.dumps(dict(payload=data,signature=signed)))
        try:
            result=json.loads(await asyncio.wait_for(ws.recv(),4))
            assert not denied
            return result
        except ConnectionClosed:
            assert denied

async def main():
    global url
    with socket.socket() as s:
        s.bind(('127.0.0.1',0))
        port=s.getsockname()[1]
    url=f"ws://127.0.0.1:{port}/studio"
    with tempfile.TemporaryDirectory() as path:
        env=dict(os.environ,GAME_DB=path+'/test.sqlite',BIND='127.0.0.1',PORT=str(port),
                 TEST_PASS=secrets.token_urlsafe(16),XDG_DATA_HOME=path,PLAYER_WEB=path,RENDER_EXTERNAL_HOSTNAME=host)
        if "--vps" in sys.argv:
            env.pop("RENDER_EXTERNAL_HOSTNAME")
            env.update(DEX_GAME_IP=host,ALLOWED_ORIGIN="https://"+host)
        async def spawn(*args):
            return await asyncio.create_subprocess_exec(*args,env=env,stdout=asyncio.subprocess.PIPE,start_new_session=True)
        for stage in range(2):
            server=await spawn(sys.executable,'-u','-c',launch)
            player=None
            try:
                await wait(server,"READY")
                if stage==1:
                    assert (await call('status'))['rows']==rows
                    assert (await call('rollback',generation=4))['rows']==[]
                    print("PASS persisted settings and previous revision on restart")
                    continue
                await call('status',True,nonce='stale')
                await call('status',True,host='other.onrender.com')
                await call('update',True,generation=0,rows=[[['balance','slots'],7]],rev=7)
                await call('update',True,generation=0,rows=[[['drop_tables','m00_0',0,'chance'],101]],rev=7)
                async with connect(url,origin=ORIGIN) as ws:
                    await ws.recv()
                    await ws.send('{"payload":"{}","signature":"AA=="}')
                    try:await ws.recv();raise AssertionError()
                    except ConnectionClosed:pass
                player=await spawn('godot','--headless','-s','tests/studio.gd')
                await wait(player,'ENTERED')
                assert (await call('update',generation=0,rows=rows,rev=7))['rev']==7
                await call('rollback',True,generation=0)
                assert 'error' in await call('heal',target='offline',generation=1)
                assert (await call('gold',target='สายลม',amount=19,generation=1))['generation']==2
                await wait(player,'UPDATED')
                assert (await call('rollback',generation=2))['rev']==0
                await wait(player,'REVERTED')
                assert await player.wait()==0
                assert (await call('update',generation=3,rows=rows,rev=7))['rev']==7
                print("PASS connected Godot player, echo, update, gold, rollback, stale and invalid requests rejected")
            finally:
                for p in (player,server):
                    if p and p.returncode is None:
                        os.killpg(p.pid,signal.SIGTERM)
                        await p.wait()

asyncio.run(main())
