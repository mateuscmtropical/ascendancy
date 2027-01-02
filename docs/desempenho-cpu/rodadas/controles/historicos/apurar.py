"""Agrega as passadas R0/R1/R2; uma execução por vez, mesmos ensaios e opções."""
from pathlib import Path
import json,statistics,sys,math,itertools
p=Path(__file__).resolve().parent
data={}
for f in sorted(p.glob('[012][1234].log')):
 lines=f.read_text().splitlines()
 if not 'HIST-OK' in lines or any('SCRIPT ERROR' in l for l in lines):continue
 d={s.split(' ',2)[1]:json.loads(s.split(' ',2)[2]) for s in lines if s.startswith('HIST-STEP ')}
 assert len(d)==6
 data[f.stem]=d
assert set(data)==set('01 11 21 22 12 02 23 13 03 04 14 24'.split()),sorted(data)
def vals(d):
 return [d['vila']['us']/1000,d['campo']['us']/1000,d['corrida']['us']/1000,d['skyline']['size'],d['skyline']['p95'],statistics.median(d['fortaleza']['us'])/1000,d['acostamento']['p95']/1000,d['acostamento']['p99']/1000]
keys=['vila','campo','corrida','buffer','upload_p95','fortaleza','acost_p95','acost_p99']
assert all(d['skyline']['pronto'] and (d['skyline']['chunks'],d['skyline']['grupos'],d['skyline']['n'],d['skyline']['corners'],d['skyline']['size'])==(226,39,265,400872,7980560) for d in data.values())
assert all(len(set(json.dumps(d[key][field],sort_keys=True) for d in data.values()))==1 for key,field in [('vila','chunks'),('campo','chunks'),('corrida','chunks'),('skyline','digest'),('acostamento','sha')])
ss={k:v['fortaleza']['formas_motor'] for k,v in data.items() if 'formas_motor' in v['fortaleza']}
assert ss and len(set(ss.values()))==1,ss
means={}
for c in '012':
 rows=[vals(d) for n,d in sorted(data.items()) if n[0]==c]
 means[c]=dict(zip(keys,[statistics.median(col) for col in zip(*rows)]))
out={'amostras':data,'valores':means,'formas':ss,'metodo':'Mediana das quatro estatísticas por processo; mg de fortaleza: mediana das sete montagens quentes no processo; cada p95/p99 é calculado dentro do processo, nearest rank; bytes efetivos (ver instrumento).'}
(p/'historica.json').write_text(json.dumps(out,ensure_ascii=False,separators=(',',':')))
tsv=['rodada\tsessão\t'+'\t'.join(keys)]
for name,d in data.items():tsv.append('R'+name[0]+'\t'+name+'\t'+'\t'.join(str(x) for x in vals(d)))
(p/'historica.tsv').write_text('\n'.join(tsv)+'\n')
print(json.dumps({'valores':means,'formas':ss},ensure_ascii=False))
