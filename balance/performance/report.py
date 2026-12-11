"""Summarize median trial results; refuse stale source measurements."""
from pathlib import Path
import hashlib
import json
import statistics
root = Path(__file__).resolve().parents[2]
folder = Path(__file__).resolve().parent
sources = json.loads((folder/'sources.json').read_text())
for name,digest in sources['after'].items():
    assert hashlib.sha256((root/name).read_bytes()).hexdigest() == digest,name
rows = [json.loads(line) for line in (folder/'results.jsonl').read_text().splitlines()]
summary = {}
for suite,case in sorted({(r['suite'],r['data']['case']) for r in rows}):
    pair = {}
    for version in ['before','after']:
        tests = [r['data'] for r in rows if r['version']==version and r['suite']==suite and r['data']['case']==case]
        assert len(tests)==3,(suite,case,version)
        pair[version]={k:round(statistics.median(t[k] for t in tests),4) for k, value in tests[0].items() if isinstance(value, (int, float))}
    metric = 'frame_median_ms' if suite=='render' else 'median_ms'
    pair['speedup']=round(pair['before'][metric]/pair['after'][metric],2)
    summary[f'{suite}/{case}']=pair
print(json.dumps(summary,indent=2))
