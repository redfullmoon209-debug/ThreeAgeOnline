"""Real TLS handshakes on loopback and the no-switch invariant of DEX updates."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import socket
import ssl
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'deploy/dex'))
import ops
from probe import verify_endpoint


class DEXTLS(unittest.TestCase):
    def handshake(self,san,trust=True):
        with tempfile.TemporaryDirectory() as tmp, socket.socket() as listener:
            key,cert=Path(tmp)/'key',Path(tmp)/'cert'
            subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-days','1',
                            '-subj','/CN=localhost','-addext','subjectAltName='+san,
                            '-keyout',key,'-out',cert],check=True,stderr=subprocess.DEVNULL)
            server=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            server.load_cert_chain(cert,key)
            listener.bind(('127.0.0.1',0))
            listener.listen(1)
            listener.settimeout(5)
            def accept():
                with listener.accept()[0] as raw:
                    raw.settimeout(5)
                    try:
                        with server.wrap_socket(raw,server_side=True) as tls:
                            self.assertEqual(tls.recv(1),b'')
                    except (ssl.SSLError,BrokenPipeError,ConnectionResetError):
                        pass  # a failing client sends a TLS alert
            with ThreadPoolExecutor(1) as pool:
                task=pool.submit(accept)
                try:return verify_endpoint('https://127.0.0.1:'+str(listener.getsockname()[1]),cert if trust else None)
                finally:task.result()

    def test_certificate(self):
        self.assertIn(self.handshake('IP:127.0.0.1'),('TLSv1.2','TLSv1.3'))
        with self.assertRaisesRegex(RuntimeError,'name/IP mismatch'):self.handshake('DNS:localhost')
        with self.assertRaisesRegex(RuntimeError,'chain verification'):self.handshake('IP:127.0.0.1',False)

    def test_invalid_origins(self):
        for url in ['http://localhost','https://@localhost','https://localhost:0','https://localhost/realm']:
            with self.assertRaises(RuntimeError):verify_endpoint(url)

    def test_inactive_on_tls_failure(self):
        for results in [[RuntimeError('bad TLS')],['TLSv1.3',RuntimeError('bad TLS')]]:
            with tempfile.TemporaryDirectory() as tmp, patch.object(ops,'snapshot_dir',return_value=Path(tmp)), \
                 patch.object(ops,'installed',return_value=('https://127.0.0.1','old')), \
                 patch.object(ops,'verify_endpoint',side_effect=results), patch.object(ops,'docker') as docker, \
                 patch.object(ops,'preflight'), patch.object(ops,'switch') as switch, patch.object(ops,'backup') as backup:
                with self.assertRaisesRegex(RuntimeError,'bad TLS'):ops.operate('update',None)
                switch.assert_not_called()
                self.assertEqual([c.args[0] for c in docker.call_args_list],[] if len(results)==1 else ['build'])
                backup.assert_not_called()
                ops.operate('backup',None)
                backup.assert_called_once()


if __name__=='__main__':unittest.main()
