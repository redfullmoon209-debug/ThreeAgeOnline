"""Exercise the DEX configuration with the real nginx, player bundle and Godot.
Use PLAYER_WEB=/path/to/web NGINX_BIN=/path/to/nginx python3 tests/dex.py.
All listeners are on loopback. The test CA and SQLite files are disposable.
"""
import asyncio
import io
import json
import os
from pathlib import Path
import secrets
import shutil
import signal
import socket
import sqlite3
import ssl
import subprocess
import sys
import tempfile
from websockets.asyncio.client import connect
from websockets.exceptions import InvalidStatus

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'deploy/dex'))
from state import snapshot,restore
from probe import probe


def port():
    with socket.socket() as s:
        s.bind(('127.0.0.1',0))
        return s.getsockname()[1]


async def main(work):
    web=Path(os.environ['PLAYER_WEB']).resolve()
    nginx=os.environ.get('NGINX_BIN','nginx')
    ports=set()
    while len(ports)<3:ports.add(port())
    http,https,upstream=ports
    origin=f'https://127.0.0.1:{https}'
    db=work/'world.sqlite'
    subprocess.run(['openssl','req','-newkey','rsa:2048','-x509','-nodes','-days','1','-subj','/CN=localhost',
                    '-addext','subjectAltName=IP:127.0.0.1,DNS:localhost','-keyout',work/'key.pem','-out',work/'cert.pem'],
                   stderr=subprocess.DEVNULL,check=True)
    conf=(ROOT/'deploy/dex/nginx.conf').read_text()
    conf=conf.replace('listen 80;',f'listen 127.0.0.1:{http};').replace('listen 443 ssl;',f'listen 127.0.0.1:{https} ssl;')
    conf=conf.replace('realm:8765',f'127.0.0.1:{upstream}')
    for original,name in [('fullchain','cert'),('privkey','key')]:
        conf=conf.replace(f'/etc/letsencrypt/live/threeage/{original}.pem',str(work/(name+'.pem')))
    (work/'nginx.conf').write_text('worker_processes 1; pid test.pid; error_log stderr; events {} http { access_log off; '
        'client_body_temp_path body; proxy_temp_path proxy; fastcgi_temp_path fastcgi; uwsgi_temp_path uwsgi; '
        'scgi_temp_path scgi;\n'+conf+'\n}')
    cmd=[nginx,'-p',str(work)+'/', '-c',str(work/'nginx.conf'),'-e','stderr']
    subprocess.run(cmd+['-t'],check=True)
    # Match the final Player.Dockerfile filesystem, including the stripped
    # scripts rather than loading the full editor and test tree in the realm.
    client=work/'client'
    game=work/'game'
    subprocess.run([sys.executable,'tools/player_project.py',str(client)],cwd=ROOT,check=True)
    (game/'server').mkdir(parents=True)
    for folder in ('scripts','data'):
        shutil.copytree(client/folder,game/folder)
    for file in ('project.godot','server/realm.gd','server/gateway.py','server/web.py','server/studio.py'):
        shutil.copyfile(ROOT/file,game/file)
    expected=None
    if (ROOT/'studio-build.json').exists():
        from ops import verified_build
        expected=verified_build(ROOT)
        (game/'studio-build.json').write_text(json.dumps(expected))
    proxy=subprocess.Popen(cmd+['-g','daemon off;'])
    env=dict(os.environ,GAME_DB=str(db),BIND='127.0.0.1',PORT=str(upstream),PLAYER_WEB=str(web),
             XDG_DATA_HOME=str(work),ALLOWED_ORIGIN=origin,TRUST_CADDY='1')
    env.pop('DEX_GAME_IP',None)
    ctx=ssl.create_default_context(cafile=str(work/'cert.pem'))
    async def boot():
        server=await asyncio.create_subprocess_exec(sys.executable,'-u','server/gateway.py',env=env,
                    cwd=game,start_new_session=True,stdout=asyncio.subprocess.PIPE)
        try:
            while line:=await asyncio.wait_for(server.stdout.readline(),35):
                if b'READY' in line:return server
            raise RuntimeError('realm stopped')
        except BaseException:
            if server.returncode is None:os.killpg(server.pid,signal.SIGTERM)
            await server.wait()
            raise
    async def stop(server):
        if server.returncode is None:os.killpg(server.pid,signal.SIGTERM)
        await server.wait()
    async def auth(op,account):
        async with connect(origin.replace('https:','wss:')+'/realm',ssl=ctx,origin=origin) as ws:
            await ws.send(json.dumps(dict(op=op,name=account,password=password)))
            packet=await asyncio.wait_for(ws.recv(),12)
            assert len(packet)>10
    async def players(restart):
        # Use the same real two Godot peers as the native online suite over
        # this temporary Nginx TLS endpoint. Keep certificate verification on.
        child=await asyncio.create_subprocess_exec('godot','--headless','-s','tests/online.gd',
            cwd=ROOT,env=dict(env,TEST_PASS=password,RECONNECT=str(restart),PORT=str(https),
                              DEX_TEST_CA=str(work/'cert.pem')),stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT)
        try:
            raw,_=await asyncio.wait_for(child.communicate(),45)
        finally:
            if child.returncode is None:
                child.kill()
                await child.wait()
        print(raw.decode(errors='replace')[:1200],flush=True)
        assert child.returncode==0 and b'PASS ' in raw and b'ERROR:' not in raw
    password=secrets.token_hex(16)
    try:
        server=await boot()
        try:
            await asyncio.to_thread(probe,origin,str(work/'cert.pem'),expected)
            if expected:
                try:
                    wrong={**expected,'revision':expected['revision']+1}
                    await asyncio.to_thread(probe,origin,str(work/'cert.pem'),wrong)
                except RuntimeError as err:
                    assert 'Wrong deployed revision' in str(err)
                    print('PASS rejected another revision on the same origin')
                else:raise AssertionError('Accepted stale build')
            try:
                async with connect(origin.replace('https:','wss:')+'/realm',ssl=ctx,origin='https://invalid.test'):
                    raise AssertionError('Foreign origin accepted')
            except InvalidStatus as e:assert e.response.status_code==403
            if '--browser' in sys.argv:
                from https_player import verify_browser
                await verify_browser(origin,db,disposable=False)
            await players(0)
            await auth('register','test_dex')
            data=io.BytesIO()
            snapshot(db,data)
            await auth('register','test_other')
        finally:
            await stop(server)
        def count():
            with sqlite3.connect(db) as conn:return conn.execute('select count(*) from accounts').fetchone()[0]
        expected=6 if '--browser' in sys.argv else 4
        assert count()==expected
        try:
            restore(db,io.BytesIO(b'invalid backup'))
            raise AssertionError('Invalid file accepted')
        except (sqlite3.DatabaseError,ValueError):pass
        assert count()==expected
        data.seek(0)
        restore(db,data)
        assert count()==expected-1
        server=await boot()
        try:
            await auth('login','test_dex')
            await players(1)
        finally:await stop(server)
        print('PASS nginx TLS, rejected foreign Origin, WSS registration, online snapshot, corrupt input rejection, offline restore and sign-in after restart')
    finally:
        proxy.terminate()
        proxy.wait(timeout=8)


if __name__=='__main__':
    with tempfile.TemporaryDirectory() as work:asyncio.run(main(Path(work)))
