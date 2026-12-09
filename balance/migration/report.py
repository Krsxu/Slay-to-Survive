from pathlib import Path
import hashlib
import json
import statistics as stats

root = Path(__file__).resolve().parents[2]
folder = Path(__file__).resolve().parent
manifest = json.loads((folder/'sources.json').read_text())
for name,digest in manifest['after'].items():
    assert hashlib.sha256((root/name).read_bytes()).hexdigest() == digest, name
rows = [json.loads(line) for line in (folder/'results.jsonl').read_text().splitlines()]
assert len(rows) == 494
for kind,expected in [('dps',360),('boss',126),('run',8)]:
    assert sum(row['kind'] == kind for row in rows) == expected

summary = {}
for version in ['before','after']:
    data = [r for r in rows if r['version'] == version]
    dps = [r['data'] for r in data if r['kind'] == 'dps']
    bosses = [r['data'] for r in data if r['kind'] == 'boss']
    runs = [r['data'] for r in data if r['kind'] == 'run']
    summary[version] = {'routes':{}, 'runs':[{k:r[k] for k in ['seed','phase','stage','elapsed','timeout']} for r in runs]}
    for route in sorted({r[1] for r in dps}):
        stages = []
        for stage in [1,2,3]:
            targets = [r for r in dps if r[1] == route and r[2] == stage]
            trials = [r for r in bosses if r[1] == route and r[2] == stage]
            wins = [r[5] for r in trials if r[4] == 2]
            stages.append({'single_dps':round(stats.mean(r[4] for r in targets),1),
                           'group_dps':round(stats.mean(r[5] for r in targets),1),
                           'boss_wins':len(wins), 'boss_trials':len(trials),
                           'boss_win_seconds_median':round(stats.median(wins),2) if wins else None,
                           'boss_deaths':sum(r[4] == 4 for r in trials),
                           'boss_timeouts':sum(r[4] == 0 for r in trials)})
        summary[version]['routes'][route] = stages
print(json.dumps(summary,ensure_ascii=False,indent=2))
