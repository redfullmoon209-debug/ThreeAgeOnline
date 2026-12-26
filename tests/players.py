"""Run against a disposable database on loopback. No production logins."""
import urllib.request, urllib.error
import os, subprocess, secrets, tempfile, socket, signal, sqlite3
from pathlib import Path
with tempfile.TemporaryDirectory() as path:
    with socket.socket() as s:
        s.bind(('127.0.0.1',0))
        port=s.getsockname()[1]
    env=dict(os.environ, GAME_DB=path+'/test.sqlite', BIND='127.0.0.1', PORT=str(port),
             TEST_PASS=secrets.token_urlsafe(16), XDG_DATA_HOME=path,
             GM_ACCOUNT='player0', TRUST_CADDY='0')
    web=Path(path)/"web"
    web.mkdir()
    (web/"index.html").write_text("player")
    (web/"index.wasm").write_bytes(b"sample")
    (web/"private.txt").write_text("blocked")
    env["PLAYER_WEB"]=str(web)
    proc=subprocess.Popen(['python3','-u','server/gateway.py'],env=env,start_new_session=True,stdout=subprocess.PIPE,text=True)
    try:
        while True:
            line=proc.stdout.readline()
            if not line:raise RuntimeError('startup')
            if 'READY' in line:break
        url=f"http://127.0.0.1:{port}"
        for suffix,body in (("/",b"player"),("/healthz",b"ready\n"),("/index.wasm",b"sample"),("/private.txt",None)):
            try:
                with urllib.request.urlopen(url+suffix,timeout=4) as response:
                    assert response.read()==body
                    if suffix=="/index.wasm":assert response.headers.get_content_type()=="application/wasm"
            except urllib.error.HTTPError as err:
                assert body is None and err.code==404
        print("PASS HTTP entry, health, WASM MIME and file allowlist")
        result=subprocess.run(['godot','--headless','--path',os.getenv('PLAYER_ROOT','.'),'-s',str(Path('tests/players.gd').resolve())],
                              timeout=60,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        print(result.stdout[:3500])
        result.check_returncode()
        assert 'PASS 3 scenes' in result.stdout and 'ERROR:' not in result.stdout
        with sqlite3.connect(env['GAME_DB']) as db:
            assert db.execute("SELECT count(*) FROM audit WHERE op='gm' AND result='denied'").fetchone()[0]==1
    finally:
        os.killpg(proc.pid,signal.SIGTERM)
        proc.wait(timeout=4)
