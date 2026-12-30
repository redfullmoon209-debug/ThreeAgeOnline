"""Serve an explicit Godot Web bundle alongside the WebSocket endpoint."""
import asyncio
import os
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

async def route(connection,request):
    path=request.path.partition("?")[0]
    if path=="/healthz":
        return connection.respond(HTTPStatus.OK,"ready\n")
    if request.headers.get("Upgrade","").lower()=="websocket" and path in ("/realm","/","/studio"):
        return None
    name="index.html" if path=="/" else path.removeprefix("/")
    if root and name in MIME:
        file=root/name
        if file.is_file() and not file.is_symlink():
            data=await asyncio.to_thread(file.read_bytes)
            return Response(200,"OK",Headers({"Content-Length":str(len(data)),
                "Content-Type":MIME[name],"Cache-Control":"no-cache",
                "X-Content-Type-Options":"nosniff","Referrer-Policy":"no-referrer",
                "X-Frame-Options":"DENY","Connection":"close"}),data)
    return connection.respond(HTTPStatus.NOT_FOUND,"not found\n")
