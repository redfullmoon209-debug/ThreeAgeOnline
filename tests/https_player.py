"""A real player-only Web build over loopback TLS. Requires Playwright, openssl and Godot.
Use PLAYER_WEB=/absolute/web and optionally CHROMIUM=/path/to/browser.
No public listener, admin hook, external database or Game Ticket.
"""
import asyncio, contextlib, os, secrets, signal, socket, sqlite3, ssl, subprocess, sys, tempfile, time
from pathlib import Path
from playwright.async_api import async_playwright

ROOT = Path(__file__).resolve().parents[1]

async def bridge(reader, writer, port):
    async def copy(src, dest):
        while data := await src.read(65536):
            dest.write(data)
            await dest.drain()
    upstream, backend = await asyncio.open_connection('127.0.0.1', port)
    jobs = [asyncio.create_task(copy(reader,backend)),asyncio.create_task(copy(upstream,writer))]
    try:
        await asyncio.wait(jobs,return_when=asyncio.FIRST_COMPLETED)
    finally:
        for job in jobs:
            job.cancel()
        await asyncio.gather(*jobs,return_exceptions=True)
        backend.close()
        writer.close()

async def verify_browser(url,db,disposable):
    async with async_playwright() as play:
        browser=await play.chromium.launch(executable_path=os.getenv('CHROMIUM'),
            args=['--enable-unsafe-swiftshader','--use-angle=swiftshader'])
        for mobile in [True,False]:
            c=await browser.new_context(ignore_https_errors=True,has_touch=mobile,is_mobile=mobile,
                viewport={'width':844,'height':390})
            p=await c.new_page()
            errors=[];received=[];loaded={}
            p.on('pageerror',lambda e:errors.append(str(e)))
            p.on('console',lambda m:errors.append(m.text[:140]) if 'SCRIPT ERROR' in m.text else None)
            p.on('response',lambda r:loaded.update({r.url.rsplit('/',1)[-1]:r.status}))
            def track(ws):
                assert ws.url==url.replace('https:','wss:')+'/realm'
                ws.on('framereceived',lambda packet:received.append(len(packet)))
            p.on('websocket',track)
            start=time.monotonic()
            await p.goto(url,wait_until='domcontentloaded')
            await p.wait_for_function("!document.querySelector('#status') && document.querySelector('canvas')?.width>0",timeout=90000)
            await p.wait_for_timeout(3000)
            assert loaded.get('index.wasm')==200 and loaded.get('index.pck')==200,loaded
            if (ROOT/'studio-build.json').exists():
                import json
                expected=json.loads((ROOT/'studio-build.json').read_text())
                stamp=await p.locator('#test-build summary').inner_text()
                assert stamp=='TEST r'+str(expected['revision'])+' / '+expected['buildId'][:10],stamp
                await p.locator('#test-build summary').click()
                assert expected['source'] in await p.locator('#test-build').inner_text()
                await p.locator('#test-build summary').click()
                print('PASS visible player identity',stamp)
            print('Web ready',mobile,round(time.monotonic()-start,2),flush=True)
            action=p.touchscreen.tap if mobile else p.mouse.click
            name='qa'+secrets.token_hex(4)
            if os.getenv('QA_SCREENSHOTS'):
                await p.screenshot(path=str(Path(os.environ['QA_SCREENSHOTS'])/'entry.png'))
                if not disposable:
                    # The login preview starts on the child, which does not wear adult CFK1.
                    await action(590,22)
                    await p.wait_for_timeout(1600)
                    await p.screenshot(path=str(Path(os.environ['QA_SCREENSHOTS'])/('adult-touch.png' if mobile else 'adult-mouse.png')))
            offset=0 if disposable else 36
            for y,value in [(176,name),(209,secrets.token_hex(10))]:
                await action(115,y-offset)
                await p.wait_for_timeout(500)
                await p.keyboard.type(value,delay=45)
                await p.wait_for_timeout(350)
            await action(189,239-offset)
            for _ in range(40):
                await p.wait_for_timeout(300)
                if received:break
            if os.getenv('QA_SCREENSHOTS'):
                await p.wait_for_timeout(1200)
                await p.screenshot(path=str(Path(os.environ['QA_SCREENSHOTS'])/('touch.png' if mobile else 'mouse.png')))
            assert not errors,errors
            with sqlite3.connect(db) as conn:
                assert conn.execute('select count(*) from accounts where name=?',(name,)).fetchone()[0]==1
            assert received and received[0]>10,received
            print('PASS Godot auth UI, WSS lobby and persisted registration', 'touch' if mobile else 'mouse',flush=True)
            await c.close()
        await browser.close()

async def run(work):
    web=Path(os.environ['PLAYER_WEB']).resolve()
    assert (web/'index.wasm').is_file() and (web/'index.pck').is_file()
    subprocess.run(['openssl','req','-newkey','rsa:2048','-x509','-nodes','-days','1',
        '-subj','/CN=localhost','-keyout',work/'tls.key','-out',work/'tls.crt'],
        check=True,stderr=subprocess.DEVNULL)
    ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(work/'tls.crt',work/'tls.key')
    with socket.socket() as probe:
        probe.bind(('127.0.0.1',0))
        port=probe.getsockname()[1]
    proxy=await asyncio.start_server(lambda r,w:bridge(r,w,port),'127.0.0.1',0,ssl=ctx)
    url=f'https://127.0.0.1:{proxy.sockets[0].getsockname()[1]}'
    db=work/'world.sqlite'
    env=dict(os.environ,GAME_DB=str(db),BIND='127.0.0.1',PORT=str(port),PLAYER_WEB=str(web),
        ALLOWED_ORIGIN=url,TRUST_CADDY='0',XDG_DATA_HOME=str(work))
    child=await asyncio.create_subprocess_exec(sys.executable,'-u','server/gateway.py',
        cwd=ROOT,env=env,stdout=asyncio.subprocess.PIPE,start_new_session=True)
    try:
        while True:
            line=await asyncio.wait_for(child.stdout.readline(),20)
            if b'READY' in line:break
            if not line:raise RuntimeError('gateway failed')
        await verify_browser(url,db,disposable=True)
    finally:
        proxy.close()
        await proxy.wait_closed()
        with contextlib.suppress(ProcessLookupError):os.killpg(child.pid,signal.SIGTERM)
        await child.wait()

if __name__=='__main__':
    with tempfile.TemporaryDirectory() as d:asyncio.run(run(Path(d)))
