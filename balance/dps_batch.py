from pathlib import Path
import os, tempfile, hashlib
from concurrent.futures import ThreadPoolExecutor,as_completed
import json,subprocess
root=Path(__file__).resolve().parent.parent
def run(arg):
 n,policy=arg
 p=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--headless','--path',str(root),'--script','res://balance/dps.gd','--',str(n),str(policy)],capture_output=True,text=True,timeout=180)
 assert not p.returncode and 'ERROR:' not in p.stderr,p.stderr[:2000]
 return [json.loads(l[7:]) for l in p.stdout.splitlines() if l.startswith('RESULT ')]
jobs=[(n,p) for n in range(1,41) for p in ['random','priority']]+[(n,p) for n in [104,731,5727] for p in [0,68,69,579,73,207,172,57,118,395,114,233,149]]
jobs += [(n,p) for n in [104,731,5727] for p in ['beam_combo','split_combo','melee_combo','orbit_combo','survival_combo','rapid_combo','chain_combo']]
sources = ['watch.gd','items.gd','smoke_test.gd','balance/dps.gd','balance/target.gd']
hashes = {name:hashlib.sha256((root/name).read_bytes()).hexdigest() for name in sources}
rows = []
with ThreadPoolExecutor(5) as pool:
 for job in as_completed([pool.submit(run,a) for a in jobs]): rows.extend(job.result())
assert len(rows) == len(jobs)*3
assert len({(r[0],r[1],r[2]) for r in rows}) == len(rows)
assert hashes == {name:hashlib.sha256((root/name).read_bytes()).hexdigest() for name in sources}
rows.sort(key=lambda r:(r[1],r[0],r[2]))
with tempfile.NamedTemporaryFile(mode='w',dir=root/'balance',delete=False) as f:
 for row in rows:f.write(json.dumps(row)+'\n')
 temp_path = f.name
os.replace(temp_path,root/'balance/dps.jsonl')
(root/'balance/dps_sources.json').write_text(json.dumps(hashes,indent=2)+'\n')
print(f'Validated {len(rows)} builds, {len(rows)*2} damage measurements')
