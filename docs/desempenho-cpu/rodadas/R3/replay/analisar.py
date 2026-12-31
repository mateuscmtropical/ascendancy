"""Fator pareado e equivalência de carga para os dois blocos de replay. Não altera jogo."""
from pathlib import Path
import json, statistics, hashlib
q=Path(__file__).resolve().parent;p=q.parent
assert (q/'fim').exists()
order='A1 B1 B2 A2 B3 A3 A4 B4'.split()
names={'primeiro_impacto_borda':'Primeiro impacto na borda','bola_de_fogo_sobre_dano':'Bola de fogo sobre terreno já danificado','explosao_sobreposta':'Explosão sobreposta','fronteira_dois_eixos':'Passagem entre quatro chunks','explosao_larga_frente':'Explosão larga de 136 m'}
metrics=[('fire_phase_us','avançar fogo',0.001),('elapsed_us','latência completa',0.001),('cpu_ms','CPU acumulada do processo',1.0)]
def pt(v,dec):return f'{v:.{dec}f}'.replace('.',',')
def pc(v):return ('+' if v>0 else '')+pt(v,2)+'%'
samples={}; states={}; result={}; sha={}; warnings={}
for lab in order:
 f=(p if int(lab[1:])<3 else q)/(lab+'.log')
 t=f.read_text(); assert 'SCRIPT ERROR' not in t and 'SPELL_REPLAY_SETUP (-64.0, 17.30071, -64.0) size=64.0 loaded=49' in t
 js=[json.loads(l.split(' ',1)[1])for l in t.splitlines() if l.startswith('SPELL_REPLAY {')]
 assert [x['stage'] for x in js]==list(names)
 samples[lab]={x['stage']:x for x in js};sha[lab]=hashlib.sha256(t.encode()).hexdigest()
 warnings[lab]=[l for l in t.splitlines() if l.startswith(('ERROR:','WARNING:'))]
for k in names:
 states[k]=[hashlib.sha256(json.dumps([samples[a][k][field] for field in ['state','chunks','burning']],sort_keys=True).encode()).hexdigest()for a in order]
 assert len(set(states[k]))==1,"diferença lógica "+k
rows=[];detail=[]
for key,title,scale in metrics:
 for k,name in names.items():
  vals={a:samples[a][k][key]*scale for a in order}; A=[vals[f'A{i}'] for i in range(1,5)];B=[vals[f'B{i}'] for i in range(1,5)]
  av,bv=statistics.mean(A),statistics.mean(B)
  diffs=[a-b for a,b in zip(A,B)]
  signs=['+' if diff>0 else '−' if diff<0 else '=' for diff in diffs]; pct=100*(1-bv/av) if av else None
  tag='4/4 na mesma direção' if len(set(signs))==1 and signs[0]!='=' else 'todos empatados' if len(set(signs))==1 else 'sinais alternados' if ('+' in signs and '−' in signs) else 'inclui empate'
  row=f'| {name}: {title} | {pt(av,3)} ms | {pt(bv,3)} ms | {pc(pct) if pct is not None else "—"} ({tag}) |'
  rows.append(row);detail.append(f'| {name}: {title} | '+ ' | '.join(f'{pt(a,3)} → {pt(b,3)}' for a,b in zip(A,B))+' |')
  result.setdefault(k,{})[key]={'R2':av,'R3':bv,'ganho_pct':pct,'pares':list(zip(A,B)),'sinais':signs}
m='''### R3: replay de magias e terreno (R2 → R3)

Godot 4.7.2, CPU interna, 49 chunks, semente 4.242. Dois blocos em ordem oposta: R2–R3–R3–R2 e R3–R2–R2–R3. Médias de quatro execuções por versão. O segundo bloco foi definido antes de executá-lo, para conferir a oscilação do primeiro, não para escolher os números mais favoráveis. **Nas oito execuções os cinco estados finais bateram em células em chamas, terreno, colisões e vegetação.** Não houve comparação de pixels renderizados nesses replays.

| Ensaio com Godot 4.7.2 | Antes (R2) | Depois (R3) | Ganho bruto (%) |
|---|---:|---:|---:|
'''+'\n'.join(rows)+'''

O avanço do fogo é uma fase interna medida com relógio de microssegundos. A latência completa inclui preparação, crateras e fila; a CPU acumulada soma o trabalho das threads e seu contador só distingue incrementos de 10 ms. Ganhos negativos indicam que a média depois foi mais lenta; “sinais alternados” não confirma uma regressão ou melhora causal. Estes números não são FPS.
'''
(q/'TABELA.md').write_text(m)
(q/'DETALHES.md').write_text(m+'\n| Pares R2 → R3 (ms) | A1 → B1 | A2 → B2 | A3 → B3 | A4 → B4 |\n|---|---:|---:|---:|---:|\n'+'\n'.join(detail)+'\n')
(q/'8-execucoes.json').write_text(json.dumps({'ordem':order,'medidas':result,'estado_sha256':states,'logs_sha256':sha,'diagnosticos_fechamento':warnings,'observacoes':samples},separators=(',',':'),ensure_ascii=False)+'\n')
print(m)
