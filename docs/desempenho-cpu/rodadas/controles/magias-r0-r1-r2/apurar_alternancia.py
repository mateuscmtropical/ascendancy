from pathlib import Path
from statistics import median
import math,json,hashlib
r=Path(__file__).resolve().parent
allsets={}
for src in [0,1]:
 target=None;members=[]
 lines=(r/('%d.log'%src)).read_text().splitlines()
 for line in lines:
  if line.startswith('TRATAMENTO '):
   q=line.split();target=(int(q[1]),int(q[3]))
  if target is None:continue
  if line.startswith('SPELL_REPLAY '):
   x=json.loads(line.split(' ',1)[1]);x['arm'],x['rep']=target;x['sha']=hashlib.sha256(json.dumps([x.pop('state'),x['burning'],x['chunks']],sort_keys=True).encode()).hexdigest();members.append(x)
 assert len(members)==100
 allsets[src]=members
rows=[]
for stage in dict.fromkeys(x['stage'] for x in allsets[1]):
 assert len({x['sha'] for xs in allsets.values() for x in xs if x['stage']==stage})==1
 for metric in ['elapsed_us','cpu_ms','submit_us','work_settle_us','fire_phase_us']:
  armvalues={}
  for treatment,ent in allsets.items():
   subset=[v for v in ent if v['stage']==stage]
   vals={a:[v[metric] for v in subset if v['arm']==a] for a in range(5)}
   assert all(len(v)==4 for v in vals.values())
   armvalues[treatment]={key:dict(median=median(v),blocks=v) for key,v in vals.items()}
  rows.append(dict(stage=stage,metric=metric,measures=armvalues))
(r/'resultado.json').write_text(json.dumps(dict(rows=rows,amostras=allsets),separators=(',',':')))
for x in rows:
 if x['metric'] in ['elapsed_us','cpu_ms','submit_us']:
  print(x['stage'],x['metric'],[(key,[v['median'] for v in val.values()]) for key,val in x['measures'].items()])
