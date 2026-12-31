"""Stream a consistent SQLite snapshot inside the DEX realm. Never log its contents."""
import contextlib
import os
from pathlib import Path
import shutil
import sqlite3
import sys
import tempfile


def validate(db):
    tables={r[0] for r in db.execute("select name from sqlite_master where type='table'")}
    if not {'world','accounts','audit','tuning'} <= tables:
        raise ValueError('Missing realm tables')
    for name,fields in [('accounts','name,salt,digest'),('world','id,data'),('audit','seq,stamp,account,op,result'),('tuning','id,state')]:
        db.execute(f'select {fields} from {name} limit 0')
    if db.execute('pragma integrity_check').fetchall()!=[('ok',)]:
        raise ValueError('Snapshot integrity check failed')


def snapshot(path,stream):
    with tempfile.TemporaryDirectory() as folder:
        saved=Path(folder)/'world.sqlite'
        with contextlib.closing(sqlite3.connect(path.as_uri()+'?mode=ro',uri=True)) as live:
            with contextlib.closing(sqlite3.connect(saved)) as copy:
                live.backup(copy,pages=256)
                validate(copy)
        with saved.open('rb') as f:
            shutil.copyfileobj(f,stream)


def restore(path,stream):
    # Only invoked with the realm stopped, on the named DEX volume. SQLite's
    # backup API commits the destination as a single transaction, including WAL.
    if not path.is_file() or path.is_symlink():
        raise ValueError('No installed realm database')
    with tempfile.TemporaryDirectory() as folder:
        saved=Path(folder)/'restore.sqlite'
        with saved.open('xb') as f:
            shutil.copyfileobj(stream,f)
        with contextlib.closing(sqlite3.connect(saved.as_uri()+'?mode=ro',uri=True)) as src:
            validate(src)
            with contextlib.closing(sqlite3.connect(path.as_uri()+'?mode=rw',uri=True)) as dst:
                src.backup(dst)
                validate(dst)


if __name__=='__main__':
    path=Path('/state/world.sqlite')
    if sys.argv[1:]==['backup']:
        snapshot(path,sys.stdout.buffer)
    elif sys.argv[1:]==['restore-offline']:
        restore(path,sys.stdin.buffer)
    else:
        sys.exit('Expected backup or restore-offline')
