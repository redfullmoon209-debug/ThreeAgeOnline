"""Serve an explicit Godot Web bundle alongside the WebSocket endpoint."""
import asyncio
import os
import hashlib
import json
import re
import struct
import datetime
import uuid
from http import HTTPStatus
from pathlib import Path
from websockets.http11 import Response
from websockets.datastructures import Headers

MIME={
    "index.html":"text/html; charset=utf-8", "index.js":"text/javascript",
    "index.wasm":"application/wasm", "index.pck":"application/octet-stream",
    "index.audio.worklet.js":"text/javascript", "index.audio.position.worklet.js":"text/javascript",
    "index.png":"image/png","index.icon.png":"image/png","index.apple-touch-icon.png":"image/png",
    "favicon.png":"image/png","favicon.ico":"image/x-icon","index.worker.js":"text/javascript",
}
root=Path(os.environ["PLAYER_WEB"]) if os.getenv("PLAYER_WEB") else None

def identity():
    # Inspect the exported pack itself. A staged file alone is insufficient.
    file=Path('studio-build.json')
    if not root or not file.is_file():return None
    raw=json.loads(file.read_text())
    if raw.get('project')!='threeage' or type(raw.get('revision')) is not int or raw['revision']<1:
        raise ValueError('Wrong DEX project')
    for k,n in [('source',40),('manifest',64),('buildId',64)]:
        if not re.fullmatch('[a-f0-9]{'+str(n)+'}',str(raw.get(k,''))):raise ValueError('Invalid DEX provenance')
    pack=(root/'index.pck').read_bytes()
    if struct.unpack_from('<4s5I',pack)!=(b'GDPC',3,4,5,1,2):raise ValueError('Expected a plain Godot 4.5.1 pack')
    base,index=struct.unpack_from('<QQ',pack,24)
    count,=struct.unpack_from('<I',pack,index)
    index+=4
    kits={}
    for _ in range(count):
        size,=struct.unpack_from('<I',pack,index)
        index+=4
        key=pack[index:index+size].decode().rstrip(chr(0))
        index+=size
        offset,size,_,flags=struct.unpack_from('<QQ16sI',pack,index)
        index+=36
        if key.startswith('assets/heroes/cross_') and key.endswith('.bin'):
            if flags or key in kits or base+offset+size>len(pack):raise ValueError('Invalid hero pack')
            kits[key]=hashlib.sha256(pack[base+offset:base+offset+size]).hexdigest()
    if kits!=raw['kits']:raise ValueError('Wrong fitted kits in exported player')
    build={k:raw[k] for k in ('project','revision','source','manifest','buildId')}
    build.update(environment='test',deploymentId=uuid.uuid4().hex,
                 startedAt=datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds'),
                 heroKits=len(kits),objects={name:hashlib.sha256((root/name).read_bytes()).hexdigest()
                 for name in ('index.wasm','index.pck','index.js')})
    return build


build=identity()


def response(data,kind):
    return Response(200,"OK",Headers({"Content-Length":str(len(data)),
        "Content-Type":kind,"Cache-Control":"no-store, max-age=0",
        "X-Content-Type-Options":"nosniff","Referrer-Policy":"no-referrer",
        "X-Frame-Options":"DENY","Connection":"close"}),data)


def stamp(page):
    if not build:return page
    badge=('<meta name="threeage-build" content="{buildId}">'
           '<details id="test-build" style="position:fixed;right:2px;bottom:max(2px,env(safe-area-inset-bottom));'
           'background:#101525dc;color:white;font:11px/1.5 monospace;z-index:30;padding:2px 5px;max-width:92vw;overflow-wrap:anywhere">'
           '<summary>TEST r{revision} / {buildId:.10}</summary>'
           'ThreeAgeOnline<br>Build {buildId}<br>Source {source}<br>Instance {deploymentId}<br>Started {startedAt} UTC</details>').format(**build)
    if b'</body>' not in page:raise ValueError('Missing game page')
    return page.replace(b'</body>',badge.encode()+b'</body>',1)


async def route(connection,request):
    path=request.path.partition("?")[0]
    if path=="/build.json" and build:
        return response(json.dumps(build,separators=(',',':')).encode(),"application/json")
    if path=="/healthz":
        return connection.respond(HTTPStatus.OK,"ready\n")
    if request.headers.get("Upgrade","").lower()=="websocket" and path in ("/realm","/","/studio"):
        return None
    name="index.html" if path=="/" else path.removeprefix("/")
    if root and name in MIME:
        file=root/name
        if file.is_file() and not file.is_symlink():
            data=await asyncio.to_thread(file.read_bytes)
            return response(stamp(data) if name=="index.html" else data,MIME[name])
    return connection.respond(HTTPStatus.NOT_FOUND,"not found\n")
