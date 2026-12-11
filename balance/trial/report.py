from pathlib import Path
import collections
import hashlib
import json
import statistics as stats

root = Path(__file__).resolve().parents[2]
folder = root / 'balance/trial'
rows = [json.loads(line) for line in (folder / 'runs.jsonl').read_text().splitlines()]
assert len(rows) == 48 and len({(r['variant'], r['seed']) for r in rows}) == 48
for r in rows:
    assert r['phase'] in [0,3,4] and r['timeout'] == (r['phase'] == 0)
    for b in r['bosses']:
        assert sum(p[0] == b[0] for p in r['picks']) == 3
for manifest in ['sources.json', 'dps_sources.json', 'boss_sources.json']:
    for name, digest in json.loads((folder / manifest).read_text()).items():
        assert hashlib.sha256((root / name).read_bytes()).hexdigest() == digest, name

def median(values):
    return round(stats.median(values), 2) if values else None

def stage_metrics(runs, stage):
    bosses = [(r, b) for r in runs for b in r['bosses'] if b[0] == stage]
    if stage == 3:
        kills = [r['elapsed'] - boss[1] for r, boss in bosses if r['phase'] == 3]  # VICTORY
    else:
        kills = [reward[1] - boss[1] for r, boss in bosses for reward in r['rewards'] if reward[0] == stage]
    pick_times = [[], [], []]
    intervals = [[], [], []]
    for r in runs:
        picks = [p for p in r['picks'] if p[0] == stage]
        previous = 0
        for index, pick in enumerate(picks):
            pick_times[index].append(pick[2])
            intervals[index].append(pick[2] - previous)
            previous = pick[2]
    populations = [[s[2] for s in r['samples'] if s[0] == stage and not s[3]] for r in runs]
    waves = []
    wave_count = 0
    for r in runs:
        end = next((b[1] for b in r['bosses'] if b[0] == stage), r['elapsed'])
        for wave in r['waves']:
            if wave[0] != stage: continue
            wave_count += 1
            if wave[3] >= 0 and wave[1] + wave[3] <= end:
                waves.append(wave[3])
    return {
        'entered': sum(r['stage'] >= stage for r in runs),
        'boss_reached': len(bosses), 'boss_killed': len(kills),
        'boss_seconds_median': median(kills),
        'pick_time_median': [median(t) for t in pick_times],
        'pick_interval_median': [median(t) for t in intervals],
        'population_mean_median': median([stats.mean(p) for p in populations if p]),
        'population_peak_median': median([max(p) for p in populations if p]),
        'damage_events_per_entry': round(sum(sum(d[0] == stage for d in r['damage']) for r in runs) / sum(r['stage'] >= stage for r in runs), 2),
        'wave_lifetime_median_cleared_only': median(waves),
        'waves_cleared_before_boss_or_end': len(waves), 'waves_spawned': wave_count,
        'rapid_blood_at_boss': sum(118 in b[4] and 330 in b[4] for _, b in bosses),
    }

output = {}
for variant in ['base', 'hp', 'rapid', 'both']:
    runs = [r for r in rows if r['variant'] == variant]
    assert len(runs) == 12
    output[variant] = {
        'wins': sum(r['phase'] == 3 for r in runs),
        'timeouts': sum(r['timeout'] for r in runs),
        'death_stage': dict(collections.Counter(r['stage'] for r in runs if r['phase'] == 4)),
        'stages': [stage_metrics(runs, stage) for stage in [1, 2, 3]],
    }
base = {r['seed']: r for r in rows if r['variant'] == 'base'}
output['paired_hp_minus_base_boss_arrival'] = {}
for stage in [1, 2, 3]:
    deltas = []
    for r in rows:
        if r['variant'] != 'hp': continue
        before = next((b for b in base[r['seed']]['bosses'] if b[0] == stage), None)
        after = next((b for b in r['bosses'] if b[0] == stage), None)
        if before and after: deltas.append(after[2] - before[2])
    output['paired_hp_minus_base_boss_arrival'][stage] = {'n': len(deltas), 'median_delta_seconds': median(deltas)}
dps = [json.loads(line) for line in (folder / 'dps.jsonl').read_text().splitlines()]
assert len(dps) == 42 and len({tuple(r[:3]) for r in dps}) == 42
output['dps_means'] = {
    name: {variant: [round(stats.mean(r[index] for r in dps if r[0] == variant and r[2] == name),2) for index in [4,5]] for variant in ['base','rapid']}
    for name in sorted({r[2] for r in dps})
}
boss_trials = [json.loads(line) for line in (folder / 'boss.jsonl').read_text().splitlines()]
assert len(boss_trials) == 12 and len({tuple(r[:3]) for r in boss_trials}) == 12
assert all(r[3] == 2 and r[7] == 0 for r in boss_trials)
output['fixed_boss_seconds_median'] = {
    variant: [median([r[4] for r in boss_trials if r[0] == variant and r[2] == stage]) for stage in [2,3]]
    for variant in ['base','rapid']
}
print(json.dumps(output, indent=2, ensure_ascii=False))
