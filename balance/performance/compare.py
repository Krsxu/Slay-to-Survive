"""Compare identical workloads against a pre-optimization checkout, sequentially."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('before', type=Path)
parser.add_argument('--render', action='store_true')
args = parser.parse_args()
root = Path(__file__).resolve().parents[2]
before = args.before.resolve()
assert before != root and (before/'watch.gd').is_file()
folder = root/'balance/performance'
godot = '/Applications/Godot.app/Contents/MacOS/Godot'
(before/'balance/performance').mkdir(exist_ok=True)
for name in ['micro.gd','frames.gd','trace.gd','render.gd','loadout.gd']:
    shutil.copy2(folder/name,before/'balance/performance'/name)

def run(path,script,headless=True):
    command = [godot,'--path',str(path),'--script','res://balance/performance/'+script]
    command += ['--headless'] if headless else ['--disable-vsync','--max-fps','0']
    p = subprocess.run(command,capture_output=True,text=True,timeout=240)
    assert p.returncode == 0 and 'ERROR:' not in p.stderr, p.stderr
    return p.stdout.splitlines()

sources = ['watch.gd','watch_art.gd','items.gd','smoke_test.gd'] + ['balance/performance/'+p.name for p in folder.glob('*.gd')]
if args.render: sources.append('assets/dungeon.png')

def hashes(path):
    return {name:hashlib.sha256((path/name).read_bytes()).hexdigest() for name in sources if (path/name).exists()}
manifest = {version:hashes(path) for version,path in [('before',before),('after',root)]}
traces = {}
for version,path in [('before',before),('after',root)]:
    traces[version] = [line for line in run(path,'trace.gd') if line.startswith('TRACE ')]
    print(version,'trace frames',len(traces[version]),flush=True)
assert traces['before'] and traces['before'] == traces['after'], 'Combat trajectory changed'
rows = []
for repeat in range(3):
    versions = [('before',before),('after',root)]
    if repeat%2: versions.reverse()
    for version,path in versions:
        for script in ['micro.gd','frames.gd'] + (['render.gd'] if args.render else []):
            start = len(rows)
            for line in run(path,script,script != 'render.gd'):
                if line.startswith('RESULT '): line = line[7:]
                if not line.startswith('{'): continue
                rows.append({'version':version,'repeat':repeat,'suite':script.removesuffix('.gd'),'data':json.loads(line)})
            assert len(rows)-start == {'micro.gd':15,'frames.gd':6,'render.gd':2}[script],script
            print(repeat,version,script,'done',flush=True)
assert manifest == {version:hashes(path) for version,path in [('before',before),('after',root)]}
(folder/'results.jsonl').write_text(''.join(json.dumps(row)+'\n' for row in rows))
(folder/'sources.json').write_text(json.dumps(manifest,indent=2))
(folder/'equivalence.json').write_text(json.dumps({'frames':len(traces['before']),'identical':True,'trace_sha256':hashlib.sha256('\n'.join(traces['before']).encode()).hexdigest()},indent=2))
print('PASS: equivalent trajectories and sequential performance comparison',flush=True)
