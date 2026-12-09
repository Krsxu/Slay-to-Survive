"""Run identical scenarios against an explicit pre-change checkout and the workspace."""
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
before = Path(sys.argv[1]).resolve()
assert before != root and (before / 'watch.gd').is_file()
godot = '/Applications/Godot.app/Contents/MacOS/Godot'
routes = ['beam_combo', 'split_combo', 'melee_combo', 'orbit_combo', 'survival_combo', 'rapid_combo', 'chain_combo']
weapons = ['0','68','69','579','73','207','172','57','118','395','114','233','149']
sources = ['watch.gd','items.gd','smoke_test.gd','balance/dps.gd','balance/target.gd','balance/migration/boss.gd','balance/migration/run.gd']
(before / 'balance/migration').mkdir(exist_ok=True)
for name in ['boss.gd', 'run.gd']:
    shutil.copy2(root / 'balance/migration' / name, before / 'balance/migration' / name)
def hashes(path):
    return {name: hashlib.sha256((path/name).read_bytes()).hexdigest() for name in sources}
snapshots = {label: hashes(path) for label,path in [('before',before),('after',root)]}
for path in [before, root]:
    # The temporary baseline needs Godot's resource imports before script compilation.
    p = subprocess.run([godot,'--headless','--path',str(path),'--editor','--import'],capture_output=True,text=True,timeout=90)
    assert p.returncode == 0 and 'SCRIPT ERROR:' not in p.stderr, p.stderr

jobs = []
for label,path in [('before',before),('after',root)]:
    for seed in [104,731,5727]:
        jobs += [(label,path,'dps',seed,route) for route in routes+weapons]
        jobs += [(label,path,'boss',seed,route) for route in routes]
    jobs += [(label,path,'run',seed,'natural') for seed in [104,731,5727,42]]

def run(job):
    label,path,kind,seed,route = job
    script = 'balance/dps.gd' if kind == 'dps' else f'balance/migration/{kind}.gd'
    args = [str(seed),route] if kind != 'run' else ['natural',str(seed)]
    p = subprocess.run([godot,'--headless','--path',str(path),'--script','res://'+script,'--',*args],capture_output=True,text=True,timeout=300)
    assert p.returncode == 0 and 'ERROR:' not in p.stderr, (job,p.stderr[:2000])
    results = [json.loads(line[7:]) for line in p.stdout.splitlines() if line.startswith('RESULT ')]
    assert len(results) == (1 if kind == 'run' else 3), job
    return [{'version':label,'kind':kind,'data':result} for result in results]

rows = []
with ThreadPoolExecutor(5) as pool:
    for index, job in enumerate(as_completed([pool.submit(run,job) for job in jobs]),1):
        rows.extend(job.result())
        if index % 20 == 0: print(f'{index}/{len(jobs)} scenarios complete',flush=True)
assert snapshots == {label:hashes(path) for label,path in [('before',before),('after',root)]}
assert len(rows) == 494
out = root/'balance/migration'
(out/'results.tmp').write_text(''.join(json.dumps(row)+'\n' for row in rows))
(out/'results.tmp').replace(out/'results.jsonl')
(out/'sources.json').write_text(json.dumps(snapshots,indent=2))
print('Validated 720 DPS windows, 126 boss fights and 8 full runs')
