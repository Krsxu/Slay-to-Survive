from pathlib import Path
from concurrent.futures import ThreadPoolExecutor,as_completed
import subprocess,json,hashlib
root=Path(__file__).resolve().parents[2]
sources=['watch.gd','items.gd','smoke_test.gd','balance/trial/game.gd','balance/trial/run.gd']
hashes={s:hashlib.sha256((root/s).read_bytes()).hexdigest() for s in sources}
check=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/trial/run.gd','--check-only'],capture_output=True,text=True,timeout=30)
assert check.returncode==0 and 'ERROR:' not in check.stderr,check.stderr
def run(job):
 variant,seed=job
 p=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/trial/run.gd','--',variant,str(seed)],capture_output=True,text=True,timeout=300)
 assert p.returncode==0 and 'ERROR:' not in p.stderr,p.stderr[:2000]
 return json.loads(next(l[7:] for l in p.stdout.splitlines() if l.startswith('RESULT ')))
jobs=[(v,n) for n in [104,731,5727,7,17,42,123,307,2026,2718,29,71] for v in ['base','hp','rapid','both']]
with ThreadPoolExecutor(6) as pool,(root/'balance/trial/runs.jsonl').open('w',buffering=1) as f:
 for job in as_completed([pool.submit(run,j) for j in jobs]):f.write(json.dumps(job.result())+'\n')
assert hashes=={s:hashlib.sha256((root/s).read_bytes()).hexdigest() for s in sources}
(root/'balance/trial/sources.json').write_text(json.dumps(hashes,indent=2))
print('Completed 48 paired runs')
