from pathlib import Path
from concurrent.futures import ThreadPoolExecutor,as_completed
import subprocess,json,hashlib
root=Path(__file__).resolve().parents[2]
sources=['watch.gd','items.gd','smoke_test.gd','balance/trial/game.gd','balance/trial/target.gd','balance/trial/dps.gd']
hashes={s:hashlib.sha256((root/s).read_bytes()).hexdigest() for s in sources}
check=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/trial/dps.gd','--check-only'],capture_output=True,text=True,timeout=30)
assert check.returncode==0 and 'ERROR:' not in check.stderr,check.stderr
def run(job):
 v,n=job
 p=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/trial/dps.gd','--',v,str(n)],capture_output=True,text=True,timeout=180)
 assert p.returncode==0 and 'ERROR:' not in p.stderr,p.stderr[:1000]
 rows=[json.loads(l[7:]) for l in p.stdout.splitlines() if l.startswith('RESULT ')]
 assert len(rows)==7
 return rows
with ThreadPoolExecutor(2) as pool,(root/'balance/trial/dps.tmp').open('w',buffering=1) as f:
 for job in as_completed([pool.submit(run,(v,n)) for n in [104,731,5727] for v in ['base','rapid']]):
  for r in job.result():f.write(json.dumps(r)+'\n')
assert hashes=={s:hashlib.sha256((root/s).read_bytes()).hexdigest() for s in sources}
(root/'balance/trial/dps.tmp').replace(root/'balance/trial/dps.jsonl')
(root/'balance/trial/dps_sources.json').write_text(json.dumps(hashes,indent=2))
