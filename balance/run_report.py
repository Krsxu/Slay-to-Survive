from statistics import median
from pathlib import Path
import json
p=Path(__file__).resolve().parent
import sys
r=list(map(json.loads,(p/(sys.argv[1] if len(sys.argv)>1 else 'final.jsonl')).open()))
for policy in ['priority','random']:
 a=[q for q in r if q[0][2]==policy]
 print(policy,len(a),'wins',sum(q[1]==3 for q in a))
 for s in range(1,4):
  b=[x[2] for q in a for x in q[4] if x[0]==s]
  t=[x[1]-next(z[1] for z in q[4] if z[0]==s) for q in a for x in q[5] if x[0]==s]
  print(s,'reach',len(b),'preboss',round(median(b),1) if b else None,'boss kill',len(t),round(median(t),1) if t else None)
