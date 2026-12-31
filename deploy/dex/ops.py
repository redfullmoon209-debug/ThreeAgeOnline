"""Operate the existing dedicated DEX test VPS. Use only the on-host Docker socket."""
import argparse
import contextlib
import datetime
import fcntl
import ipaddress
import hashlib
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
import time
from probe import probe,verify_endpoint
from state import validate

SOURCE=Path(__file__).resolve().parent
ROOT=SOURCE.parents[1]
RUNTIME=Path('/opt/threeage-dex-runtime')
IMAGE='threeage-local:preview'
VOLUME='threeage-dex_world'
ENV={'PATH':'/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin','HOME':'/root','LANG':'C.UTF-8'}


def run(*args,output=True,**kwargs):
    return subprocess.run(args,check=True,env=ENV,cwd=RUNTIME,stdout=subprocess.PIPE if output else kwargs.pop('stdout',None),
                          **kwargs).stdout


def docker(*args,**kwargs):
    return run('docker','--host','unix:///var/run/docker.sock',*args,**kwargs)


def compose(*args,**kwargs):
    return docker('compose','--project-name','threeage-dex','--file','compose.yaml',*args,**kwargs)


def require(test,reason):
    if not test:raise RuntimeError(reason)


def installed():
    ip=(RUNTIME/'.env').read_text().strip()
    require(re.fullmatch(r'GAME_IP=[0-9.]+',ip),'Expected the original single-address .env')
    ip=ip.split('=')[1]
    address=ipaddress.IPv4Address(ip)
    require(address.is_global and not address.is_multicast and str(address)==ip,'Invalid DEX address')
    addresses=json.loads(run('ip','-j','-4','addr','show'))
    require(any(a.get('local')==ip for dev in addresses for a in dev.get('addr_info',[])),'VPS address mismatch')
    cfg=json.loads(compose('config','--format','json'))
    realm=cfg['services']['realm']
    require(realm['image']==IMAGE and not realm.get('ports') and not realm.get('privileged'),'Unexpected realm service')
    volumes=realm.get('volumes',[])
    require(len(volumes)==1 and volumes[0].get('target')=='/state' and volumes[0].get('type')=='volume'
            and cfg['volumes'][volumes[0]['source']]['name']==VOLUME,'Unexpected deployment volume')
    env=realm['environment']
    require(env['DEX_GAME_IP']==ip and env['ALLOWED_ORIGIN']=='https://'+ip and env['GAME_DB']=='/state/world.sqlite','Wrong game target')
    cid=compose('ps','-q','realm').decode().strip()
    require(bool(re.fullmatch(r'[a-f0-9]{12,64}',cid)),'Expected one running DEX realm')
    info=json.loads(docker('inspect',cid))[0]
    require(any(m.get('Name')==VOLUME and m.get('Destination')=='/state' for m in info['Mounts']),'Wrong SQLite volume')
    require(info['Config']['Labels'].get('com.docker.compose.project')=='threeage-dex','Wrong Compose project')
    return 'https://'+ip,info['Image']


def stamp():
    return datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d-%H%M%S-%f')


def backup(folder,offline_image=None):
    path=folder/('world-'+stamp()+'.sqlite')
    tmp=path.with_suffix('.partial')
    with tmp.open('xb') as f:
        cmd=('exec','-T','realm','python','-','backup')
        invoke=compose
        if offline_image:
            invoke=docker
            cmd=('run','--rm','-i','--network','none','--entrypoint','python',
                 '-v',VOLUME+':/state',offline_image,'-','backup')
        invoke(*cmd,input=(SOURCE/'state.py').read_bytes(),output=False,stdout=f,timeout=240)
        f.flush()
        os.fsync(f.fileno())
    with contextlib.closing(sqlite3.connect(tmp.as_uri()+'?mode=ro',uri=True)) as db:validate(db)
    tmp.rename(path)
    print('Verified backup',path.name,flush=True)
    return path


def preflight(image,ip):
    # No external network, host ports, credentials or persistent volume.
    cid=docker('run','-d','--network','none','--tmpfs','/state:rw,mode=1777',
               '-e','DEX_GAME_IP='+ip,'-e','ALLOWED_ORIGIN=https://'+ip,
               '-e','GAME_DB=/state/world.sqlite',image).decode().strip()
    try:
        for _ in range(40):
            status=docker('inspect','--format','{{.State.Running}}',cid).strip()
            require(status==b'true','Candidate did not boot')
            try:
                docker('exec',cid,'python','-c',
                       "import urllib.request as u; get=lambda k:u.urlopen('http://127.0.0.1:8765/'+k,timeout=5); "
                       "assert get('healthz').read().strip()==b'ready'; assert b'<canvas' in get('').read(); "
                       "assert get('index.pck').read(4)==b'GDPC'; assert get('index.wasm').read(4)==bytes([0,97,115,109])",
                       stderr=subprocess.DEVNULL)
                return
            except subprocess.CalledProcessError:time.sleep(1)
        raise RuntimeError('Candidate health timeout')
    finally:
        docker('rm','-f',cid)


def verified_build(root):
    # Only accept the exact staged ThreeAge test tree. Never build from a
    # mutable checkout and silently label it with another revision.
    meta=json.loads((root/'studio-build.json').read_text())
    require(meta.get('project')=='threeage' and meta.get('scope')=='DEX test only'
            and meta.get('tables')==24 and type(meta.get('revision')) is int and meta['revision']>0,
            'Wrong test project or revision')
    for key,n in [('source',40),('manifest',64),('inputs',64),('buildId',64)]:
        require(re.fullmatch('[a-f0-9]{'+str(n)+'}',str(meta.get(key,''))),'Invalid build identity')
    files=meta['files']
    actual={}
    for f in sorted(root.rglob('*')):
        rel=f.relative_to(root)
        if any(a in ('.godot','__pycache__','.git') for a in rel.parts):continue
        require(not f.is_symlink(),'Unexpected symlink in stage')
        if not f.is_file() or rel.as_posix()=='studio-build.json':continue
        if f.suffix in ('.uid','.import','.pyc'):continue
        actual[rel.as_posix()]=hashlib.sha256(f.read_bytes()).hexdigest()
    require(actual==files and sum(k.startswith('data/') for k in actual)==24,'DEX stage file set or digest mismatch')
    digest=hashlib.sha256(json.dumps(actual,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    require(meta['buildId']==hashlib.sha256((meta['manifest']+':'+digest).encode()).hexdigest(),'Build ID mismatch')
    result={k:meta[k] for k in ('project','revision','source','manifest','buildId')}
    result['kits']={k:v for k,v in actual.items() if re.fullmatch('assets/heroes/cross_[a-zA-Z0-9_-]+[.]bin',k)}
    require(len(result['kits'])<=64,'Review large hero catalog before staging')
    return result


def switch(image,origin,expected=None):
    docker('image','tag',image,IMAGE)
    compose('up','-d','--no-build','--no-deps','--pull','never','--force-recreate',
            '--wait','--wait-timeout','150','realm',output=False)
    compose('exec','-T','edge','nginx','-t')
    compose('exec','-T','edge','nginx','-s','reload')
    for n in range(6):
        try:
            probe(origin,expected=expected)
            return
        except Exception:
            if n==5:raise
            time.sleep(3)


def restore_offline(path,image):
    # Supply the program separately from stdin. Only the verified snapshot
    # travels over stdin. Do not mount any host path into the container.
    with path.open('rb') as src:
        docker('run','--rm','-i','--network','none','--entrypoint','python','-v',VOLUME+':/state',
               image,'-c',(SOURCE/'state.py').read_text(),'restore-offline',stdin=src,timeout=240)


def snapshot_dir():
    folder=RUNTIME/'snapshots'
    folder.mkdir(mode=0o700,exist_ok=True)
    require(not folder.is_symlink() and folder.stat().st_uid==0 and not folder.stat().st_mode&0o077,'Unsafe backup directory')
    return folder


def operate(action,name):
    origin,old=installed()
    if action in ('status','update','tls'):
        # A TLS failure would also break the automatic post-switch rollback probe.
        # Keep backups, explicit rollback and recovery available during an outage.
        print('PASS TLS endpoint',verify_endpoint(origin),flush=True)
        if action=='tls':return
    if action=='status':
        compose('ps',output=False)
        probe(origin)
        return
    folder=snapshot_dir()
    if action=='backup':
        backup(folder)
        return
    target=old
    expected=None
    if action=='update':
        target='threeage-local:candidate-'+stamp()
        expected=verified_build(ROOT)
        print('Candidate',expected['buildId'],'revision',expected['revision'],flush=True)
        docker('build','--build-arg','PLAYER_MODE=','--build-arg','DEX_BUILD_JSON='+json.dumps(expected,separators=(',',':')),
               '-f',str(ROOT/'server/Player.Dockerfile'),'-t',target,str(ROOT),output=False)
        require(verified_build(ROOT)==expected,'DEX stage changed while building')
    elif action=='rollback':
        require(re.fullmatch(r'threeage-local:previous-[0-9-]+',name or ''),'Use the recorded previous image tag')
        target=name
    elif action=='restore':
        require(re.fullmatch(r'world-[0-9-]+\.sqlite',name or ''),'Use a verified DEX snapshot filename')
        chosen=folder/name
        require(chosen.is_file() and not chosen.is_symlink(),'Missing backup')
        with contextlib.closing(sqlite3.connect(chosen.as_uri()+'?mode=ro',uri=True)) as db:validate(db)
    preflight(target,origin.split('//')[1])
    require(installed()==(origin,old),'Realm changed while preparing')
    if action=='update':verify_endpoint(origin)
    previous='threeage-local:previous-'+stamp()
    docker('image','tag',old,previous)
    print('Rollback image',previous,flush=True)
    backup(folder)
    recovery=None
    try:
        if action=='restore':
            compose('stop','realm',output=False)
            # Preserve any writes made between the online backup and final shutdown.
            recovery=backup(folder,old)
            restore_offline(chosen,old)
        switch(target,origin,expected)
    except BaseException:
        print('Activation failed. Recovering previous DEX image.',file=sys.stderr)
        if recovery is not None:
            compose('stop','realm',output=False)
            restore_offline(recovery,old)
        switch(previous,origin)
        raise
    print('READY',origin+'/')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('action',choices=['status','tls','backup','update','rollback','restore'])
    parser.add_argument('name',nargs='?')
    args=parser.parse_args()
    require(os.geteuid()==0 and RUNTIME.is_dir() and not RUNTIME.is_symlink(),'Run on the installed DEX VPS with sudo')
    require((RUNTIME.stat().st_mode&0o077)==0 and RUNTIME.stat().st_uid==0,'Expected a private root runtime directory')
    os.umask(0o077)
    with (RUNTIME/'.update.lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        try:operate(args.action,args.name)
        except (RuntimeError,OSError,ValueError) as e:parser.exit(1,str(e)+'\n')
