"""Health, real Web payloads and a WebSocket upgrade. No player account is created."""
import argparse
import base64
import hashlib
import http.client
import os
import socket
import ssl
from urllib.parse import urlsplit


def check(ok,reason):
    if not ok:
        raise RuntimeError(reason)


def probe(origin,ca=None):
    url=urlsplit(origin)
    check(url.scheme=='https' and url.hostname and not url.username and not url.password
          and url.path in ('','/') and not url.query and not url.fragment,'Use the exact HTTPS game origin')
    context=ssl.create_default_context(cafile=ca)
    host,port=url.hostname,url.port or 443
    def get(path,kind,prefix):
        c=http.client.HTTPSConnection(host,port,context=context,timeout=30)
        try:
            c.request('GET',path,headers={'Accept-Encoding':'identity'})
            r=c.getresponse()
            check(r.status==200 and r.getheader('Content-Type','').startswith(kind),path+' status or MIME')
            length=int(r.getheader('Content-Length','0'))
            check(0<length<=256*1024*1024,path+' invalid size')
            start=r.read(min(length,16384))
            check(start.startswith(prefix),path+' unexpected header')
            size=len(start)
            while chunk:=r.read(131072):size+=len(chunk)
            check(size==length,path+' truncated')
            return start,size
        finally:
            c.close()
    check(get('/healthz','text/plain',b'ready')[0].strip()==b'ready','Health check failed')
    page,_=get('/','text/html',b'')
    check(b'<canvas' in page and b'index.js' in page,'No Godot canvas')
    get('/index.js','text/javascript',b'')
    _,wasm=get('/index.wasm','application/wasm',b'\0asm')
    _,pck=get('/index.pck','application/octet-stream',b'GDPC')
    check(wasm>1000000 and pck>100000,'Empty game build')
    key=base64.b64encode(os.urandom(16)).decode()
    hello=(f'GET /realm HTTP/1.1\r\nHost: {url.netloc}\r\nOrigin: https://{url.netloc}\r\n'
           f'Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\n'
           'Sec-WebSocket-Version: 13\r\n\r\n')
    with socket.create_connection((host,port),timeout=10) as raw:
        with context.wrap_socket(raw,server_hostname=host) as ws:
            ws.sendall(hello.encode('ascii'))
            response=http.client.HTTPResponse(ws)
            response.begin()
            accept=base64.b64encode(hashlib.sha1((key+'258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest()).decode()
            check(response.status==101 and response.getheader('Sec-WebSocket-Accept')==accept,
                  'Same-origin WebSocket upgrade failed')
            ws.sendall(b'\x88\x80'+os.urandom(4))
    print('PASS HTTPS health, Godot canvas, WASM',wasm,'PCK',pck,'WSS /realm')


if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('origin')
    args.add_argument('--ca',help='Local test CA file. Always verify the TLS hostname.')
    options=args.parse_args()
    probe(options.origin,options.ca)
