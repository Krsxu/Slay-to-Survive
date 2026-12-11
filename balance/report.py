from pathlib import Path
from statistics import mean,median
import json
p=Path(__file__).resolve().parent
rs=[json.loads(l) for l in (p/'dps.jsonl').read_text().splitlines()]
assert len(rs)==420
assert all(len(r[3])==[3,7,11][r[2]-1] for r in rs)
for policy in ['random','priority']+[str(x) for x in [0,68,69,579,73,207,172,57,118,395,114,233,149]]+['beam_combo','split_combo','melee_combo','orbit_combo','survival_combo','rapid_combo','chain_combo']:
 print(policy,[(s,round(mean(r[4] for r in rs if r[1]==policy and r[2]==s),1),round(mean(r[5] for r in rs if r[1]==policy and r[2]==s),1)) for s in [1,2,3]])
for policy in ['random','priority']:
 for s in [1,2,3]:
  a=sorted(r[4] for r in rs if r[1]==policy and r[2]==s)
  print('quantiles',policy,s,round(a[3],1),round(median(a),1),round(a[35],1))
