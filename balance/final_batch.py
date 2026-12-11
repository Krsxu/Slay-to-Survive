from pathlib import Path
from concurrent.futures import ThreadPoolExecutor,as_completed
import subprocess,json
root=Path(__file__).resolve().parent.parent
def run(arg):
 n,policy=arg
 p=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/final.gd','--','three',str(n),policy],capture_output=True,text=True,timeout=240)
 assert p.returncode==0 and 'ERROR:' not in p.stderr,p.stderr[:1000]
 return json.loads(next(l[7:] for l in p.stdout.splitlines() if l.startswith('RESULT ')))
with ThreadPoolExecutor(6) as pool, (root/'balance/final.jsonl').open('w',buffering=1) as f:
 for job in as_completed([pool.submit(run,(n,p)) for n in [104,731,5727,7,17,42,123,307,2026,2718,29,71] for p in ['priority','random']]):f.write(json.dumps(job.result())+'\n')
