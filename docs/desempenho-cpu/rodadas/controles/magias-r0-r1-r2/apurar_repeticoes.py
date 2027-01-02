from pathlib import Path
from collections import defaultdict
from statistics import median,mean
import json,hashlib
r=Path(__file__).resolve().parent
d={};stages=[]
for k in ['A1','B1','C1','C2','B2','A2']:
 lines=(r/('ctrl-'+k+'.log')).read_text().splitlines()
 assert 'CTRL-A-FIM 5' in lines
 ss=[json.loads(l[len('SPELL_REPLAY '):]) for l in lines if l.startswith('SPELL_REPLAY ')]
 assert len(ss)==30
 for it in ss:
  it['signature']=hashlib.sha256(json.dumps([it.pop('state'),it['burning'],it['chunks']],sort_keys=True).encode()).hexdigest()
  if it['stage'] not in stages:stages.append(it['stage'])
 d[k]=ss
def sample(k,stage,key):
 return [it[key] for it in d[k] if it['stage']==stage][1:]
table=[]
for stage in stages:
 hashes={item['signature'] for xs in d.values() for item in xs if item['stage']==stage}
 for key in ['submit_us','elapsed_us','fire_phase_us','work_settle_us','cpu_ms']:
  allsets=[sample(k,stage,key) for k in d]
  med=[median(a+b) for a,b in zip(allsets[:3],reversed(allsets[3:]))]
  pair=[median(x) for x in allsets]
  table.append({'stage':stage,'metric':key,'hashes':len(hashes),'R0':med[0],'R1':med[1],'R2':med[2],'median_per_session':pair})
(r/'controle-regressoes.json').write_text(json.dumps(dict(rows=table,raw=d),separators=(',',':')))
for r in table:
 if r['metric'] in ['elapsed_us','submit_us']:print(r['stage'],r['metric'],r['hashes'],r['R0'],r['R1'],r['R2'],r['median_per_session'])
