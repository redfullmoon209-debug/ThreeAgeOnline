import os, subprocess, secrets, tempfile, socket, signal, sqlite3
with tempfile.TemporaryDirectory() as path:
    with socket.socket() as s:
        s.bind(('127.0.0.1',0))
        port=s.getsockname()[1]
    env=dict(os.environ,GAME_DB=path+'/test.sqlite',PORT=str(port),TEST_PASS=secrets.token_urlsafe(16))
    for stage in ('0','1'):
        proc=subprocess.Popen(['python3','-u','server/gateway.py'],env=env,start_new_session=True,stdout=subprocess.PIPE,text=True)
        try:
            while True:
                line=proc.stdout.readline()
                if not line:raise RuntimeError('startup')
                if 'READY' in line:break
            subprocess.run(['godot','--headless','-s','tests/online.gd'],check=True,timeout=18,env=dict(env,RECONNECT=stage))
        finally:
            os.killpg(proc.pid,signal.SIGTERM)
            proc.wait(timeout=4)
    with sqlite3.connect(env['GAME_DB']) as db:
        assert db.execute("SELECT count(*) FROM audit WHERE op='gm'").fetchone()[0]==1
        assert db.execute("SELECT count(*) FROM audit WHERE op='sequence' AND result='denied'").fetchone()[0]==2
        print('PASS audit, duplicate confirmation and stale connection rejected')
