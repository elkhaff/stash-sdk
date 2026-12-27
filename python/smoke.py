import os,sys,tempfile,time
sys.path.insert(0,os.path.dirname(__file__))
import stashcc
assert stashcc.health().get('ok'), 'health not ok'
text=f'stash-sdk smoke python {time.time()}'
with tempfile.NamedTemporaryFile('w',suffix='.txt',delete=False) as f:
    f.write(text); path=f.name
res=stashcc.upload(path,expiry='5m')
try:
    got=stashcc.download(res['id'])
    if isinstance(got,bytes): got=got.decode()
    assert got==text, f'download mismatch: {got!r}'
    print('OK python',res['id'])
finally:
    stashcc.remove(res['id'],res['delete_token']); os.unlink(path)
