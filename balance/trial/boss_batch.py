from pathlib import Path
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib, json, subprocess

root = Path(__file__).resolve().parents[2]
sources = ['watch.gd', 'items.gd', 'smoke_test.gd', 'balance/trial/game.gd', 'balance/trial/boss.gd']
hashes = {s: hashlib.sha256((root / s).read_bytes()).hexdigest() for s in sources}

def run(job):
    variant, seed = job
    p = subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot', '--headless', '--path', str(root), '--script', 'res://balance/trial/boss.gd', '--', variant, str(seed)], capture_output=True, text=True, timeout=120)
    assert p.returncode == 0 and 'ERROR:' not in p.stderr, p.stderr
    rows = [json.loads(line[7:]) for line in p.stdout.splitlines() if line.startswith('RESULT ')]
    assert len(rows) == 2
    return rows

with ThreadPoolExecutor(2) as pool:
    rows = [row for job in as_completed([pool.submit(run, (v, n)) for v in ['base', 'rapid'] for n in [104, 731, 5727]]) for row in job.result()]
assert hashes == {s: hashlib.sha256((root / s).read_bytes()).hexdigest() for s in sources}
(root / 'balance/trial/boss.jsonl').write_text(''.join(json.dumps(r) + '\n' for r in rows))
(root / 'balance/trial/boss_sources.json').write_text(json.dumps(hashes, indent=2))
