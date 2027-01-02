from pathlib import Path
import json
d=Path('asc-run-r3/atribuicao-7')
expected=["vila","largo_andando","largo_parado","canal_andando","canal_parado","viaduto_andando","viaduto_parado"]
counts={};states={};positive={}
for rev in (2,3):
 k=f'R{rev}'
 log=(d/f'{k}-routes.log').read_text().splitlines()
 counts[k]=[json.loads(x.split(' ',1)[1]) for x in log if x.startswith('EXEC_CENSUS ')]
 states[k]=[]
 for x in log:
  if x.startswith('PANEL '):
   obj=json.loads(x.split(' ',1)[1])
   states[k].append({a:obj[a] for a in ['stage','frames','before','after']})
 assert [x['stage']for x in counts[k]]==expected
 assert [x['stage']for x in states[k]]==expected
 for c,s in zip(counts[k],states[k]):
  assert c['frames']==s['frames']
  assert all(c['after'][key]-c['before'][key]==c['measured'][key]>=0 for key in c['measured'])
 assert not any('SCRIPT ERROR' in x for x in log)
 p=(d/f'{k}-positive.log').read_text().splitlines()
 positive[k]={}
 for x in p:
  if x.startswith('POSITIVE_'):
   name,val=x.split(' ',1);positive[k][name.lower()]=json.loads(val)
 assert positive[k]['positive_total']['ball_set_charge']>0
 assert positive[k]['positive_total']['levels_unlock_calls']>0
 assert positive[k]['positive_total']['levels_reached_calls']>0
 assert positive[k]['positive_total']['trail_ctor']>0
 assert positive[k]['positive_total']['charge_burn_ctor']>0
 assert positive[k]['positive_total']['fire_burn_calls']>0
 assert positive[k]['positive_total']['fire_light_calls']>0
 assert positive[k]['positive_total']['fire_burn_neighbor_math']>0
 assert positive[k]['positive_total']['fire_light_sample_math']>0
def compact(obj):
 xs=[f'{k}: {v}'for k,v in obj.items()if v]
 return ', '.join(xs) if xs else '0 (todas)'
rows=['| Etapa | Quadros R2/R3 | Chamadas/cálculos no preparo R2 | No preparo R3 | Nos quadros R2 | Nos quadros R3 |','|---|---:|---|---|---|---|']
for a,b in zip(counts['R2'],counts['R3']):
 rows.append(f"| {a['stage']} | {a['frames']}/{b['frames']} | {compact(a['preparation'])} | {compact(b['preparation'])} | {compact(a['measured'])} | {compact(b['measured'])} |")
has_nonzero={r:any(any(c['measured'].values())for c in cs)for r,cs in counts.items()}
total_frames={r:sum(c['frames']for c in cs)for r,cs in counts.items()}
diag={'counts':counts,'states':states,'positive':positive,'frames':total_frames,'any_measured_hit':has_nonzero,'sources':json.loads((d/'hashes.json').read_text())}
(d/'contagem-rotinas.json').write_text(json.dumps(diag,indent=2)+'\n')
doc='''# Atribuição R3 das sete etapas — contagem de execução, não medição de FPS

Objetivo: distinguir o sinal bruto de maior tempo das sete etapas já selecionadas por igualdade dos seis campos de estado do painel global, da execução efetiva das cinco rotinas/arquivos alterados da R3. Este controle não substitui o A/B oficial nem a regra de parada da série.

**Método:** duas cópias de QA independentes, R2 runtime 9372723c e R3 runtime 3413e50d, instrumentadas apenas em fire_cells.gd, fireball.gd, fireball_levels.gd, fireball_trail.gd e fireball_charge_burn.gd; os demais 898 scripts de runtime de features/core/world em cada QA foram conferidos byte a byte contra seu original. Contadores estáticos protegidos por Mutex (FireCells pode rodar em worker). Em painel.gd a captura é imediatamente antes/depois dos quadros do laço _record, e a diferença do último fim até o início da etapa seguinte é registrada como preparo. Só --routes=vila,largo,canal,viaduto, sete etapas. Godot 4.7.2 oficial, headless, render-thread safe, audio Dummy, fixed-fps 60, afinidade CPU0–2, nice +15, um processo de atribuição por vez. Executado em paralelo à validação funcional em núcleos 4–8; **não usar tempos desses processos como benchmark**, nenhuma GPU externa.
 
Os contadores medem o corpo efetivamente mudado: avanço de células, cálculo de vizinho, decisão de espalhar, cálculo de amostra do acendimento antes/depois do guard; avaliação do azul/cor dentro de Fireball.set_charge (não todo _process); entradas comparadas nos dois contadores de nível; passagens/entradas do grupo relevante em cada construtor. Não atribuímos toda a execução genérica de frame, outras ações de magia ou desenho a esses cinco arquivos.

## Contagens por etapa

'''+ '\n'.join(rows)+'''

Cada valor é delta de execução, não tempo. As capturas cumulativas pré/pós e os estados observados pela sonda acompanham o JSON; nomes/quadros seguem o roteiro original das sete etapas. A primeira coluna de preparo inclui o arranque do processo; nas seguintes inclui espera de carregamento/chegada e ações entre os _record. O roteiro reduzido não reproduz a ordem de visitas e histórico de simulação de todas outras 16 etapas do painel global; portanto a evidência é das sete rotas controladas, não de todos os históricos possíveis do jogo.

## Controle positivo

A ação verdadeira FireballSpell.begin_charge/190 passos/release do herói, e em seguida avanço da grade real FireGrid com 5 tiques, em cenário focal de chão físico, sem GPU. A grade é acesa explicitamente para testar as operações de propagação; o controle não pretende reproduzir uma área de mundo com WildsScars. As consultas de construção encontram o grupo real (dois membros da árvore do fixture). O número de chamadas fora dos tiques controlados pode variar pela ordem de agendamento do prewarm/lançamento; a instrumentação registra as chamadas realmente feitas.

| Contador no positivo | R2 | R3 |
|---|---:|---:|
'''
for key in ['ball_set_charge','ball_set_charge_positive','ball_blue_evals_in_charge','ball_glow_evals_in_charge','levels_unlock_calls','levels_unlock_entries','levels_reached_calls','levels_reached_entries','trail_ctor','trail_impact_passes','trail_impact_members','charge_burn_ctor','charge_burn_impact_passes','charge_burn_impact_members','fire_burn_calls','fire_burn_spread','fire_burn_no_spread','fire_burn_neighbor_math','fire_light_calls','fire_light_guard_reject','fire_light_sample_math']:
 doc+=f"| {key} | {positive['R2']['positive_total'][key]} | {positive['R3']['positive_total'][key]} |\n"
if not any(has_nonzero.values()):
 doc+='''
**Resultado de atribuição:** todos os contadores de código realmente alterado deram zero durante os quadros medidos das sete etapas nas duas revisões. Os tempos brutos do A/B global continuam registrados (incluindo as cinco etapas mais lentas), mas não demonstram regressão causal desses corpos: não há trabalho executado neles durante o trecho observado. O controle positivo mostra que os mesmos contadores registram trabalho quando a magia é de fato usada, inclusive a remoção real dos cálculos do caso rejeitado e da avaliação redundante de cor. Se houve chamada no preparo, ela está separada, não atribuída à janela medida. Não reivindicar ganho de FPS; o painel global permanece como medição independente.
'''
else:
 doc+='\n**Atenção:** pelo menos um contador alterado executou nos quadros de um cenário. Os valores brutos precisam de controle de custo causal focal; não usar o tempo instrumentado como evidência.\n'

# Compare the six official fields without silently equating reduced-route history.
keys=['census','chunks','stream','horizon','far','player']
official=json.loads((d.parent/'painel/painel-A1.json').read_text())['stages']
state_rows=['','## Contexto de equivalência dos cenários','','| Etapa | Campos iguais R2/R3 (dos 12: 6 antes + 6 depois) | Campos iguais R2 reduzida/oficial A1 | Nós R2 reduzida antes/depois | Nós R3 reduzida antes/depois |','|---|---:|---:|---:|---:|']
for a,b in zip(states['R2'],states['R3']):
 k=a['stage']
 m=sum(a[edge][field]==b[edge][field] for edge in ['before','after'] for field in keys)
 mo=sum(a[edge][field]==official[k][edge][field] for edge in ['before','after'] for field in keys)
 nn=lambda r:str(r['before']['nodes'])+'/'+str(r['after']['nodes'])
 state_rows.append(f'| {k} | {m}/12 | {mo}/12 | {nn(a)} | {nn(b)} |')
state_rows+=['','A instrumentação observa exatamente as chamadas dos quadros visitados. Onde esses campos não coincidem, não se deve tratar a sonda como repetição exata de toda a carga do painel original; ela discrimina execução, não estabelece equivalência de trajetórias nem estende zero chamadas a outros cenários.']
doc+='\n'.join(state_rows)+'\n'
doc+='\nFontes: counters.gd, instrument.py, positive.gd, positive.tscn, arquivos instrumentados R2/R3 e seus hashes em hashes.json; dados contagem-rotinas.json. Nenhum arquivo desses pertence ao runtime entregue.\n'
(d/'contagem-rotinas.md').write_text(doc)
print('any measured',has_nonzero,'frames',total_frames)
for row in rows:print(row)
