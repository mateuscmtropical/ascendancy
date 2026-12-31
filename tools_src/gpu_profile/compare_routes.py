#!/usr/bin/env python3
"""Compara dois pares A/B no mesmo bloco físico. Não confunde medição do jogo com FPS de gravação."""
from __future__ import annotations
import argparse
import json
import math
from pathlib import Path
import statistics as stats

MARK = 'ASC_STAGE '
LOWER = {
    'FPS médio': False, 'p50 de quadro (ms)': True, 'p95 de quadro (ms)': True,
    'p99 de quadro (ms)': True, 'quadros >16,67 ms/1.000': True, 'quadros >33,3 ms/1.000': True, 'quadros >50 ms/1.000': True,
    'GPU de desenho p50 (ms)': True, 'CPU de desenho p50 (ms)': True,
    'pico amostrado Godot (MiB)': True,
}
MATCH = ('v','stage','seed','adapter','vendor','method','driver','size','scale_3d','msaa_3d','ssaa','taa','max_fps','vsync')
def quantile(s,q):
    # nearest rank: não impõe uma distribuição normal; p99 utiliza o quadro observado.
    return sorted(s)[math.ceil(q*len(s))-1]

def metrics(r):
    us, gp, cp, mem = (r[k] for k in ('wall_us','gpu_ms','draw_cpu_ms','engine_vram_bytes'))
    if len(us)<120 or not (len(us)==len(gp)==len(cp)) or not mem:
        raise ValueError('amostra insuficiente; exigidos >=120 quadros e telemetria')
    if not all(math.isfinite(x) and x>0 for x in us) or not all(math.isfinite(x) and x>=0 for xs in (gp,cp,mem) for x in xs):
        raise ValueError('tempo ou memória inválidos')
    sim = r.get('simulation_us')
    if sim is None or len(sim)!=len(us) or not all(math.isfinite(x) and x>0 for x in sim):
        raise ValueError('delta real da simulação ausente')
    # Passo fixo 60 disfarçado de FPS: delta idêntico e tempo de parede variável.
    # A invocação de medição controlada não passa --fixed-fps.
    if max(sim)-min(sim)<.05 and quantile(us,.95)-quantile(us,.50)>500:
        raise ValueError('delta constante com tempo de parede variável; FPS não qualificado')
    if not (r['v']==1 and r['method']=='forward_plus' and r['driver']=='vulkan' and
            'nvidia' in (r['vendor']+r['adapter']).lower() and 't4' in r['adapter'].lower() and
            r['size']==[1920,1080] and r['max_fps']==0 and r['vsync']==0 and r['end_primitives']>0 and r['end_draws']>0):
        raise ValueError('renderizador, resolução ou desenho inválido')
    return dict(zip(LOWER,[1e6*len(us)/sum(us),quantile(us,.50)/1000,quantile(us,.95)/1000,
                           quantile(us,.99)/1000,1000*sum(x>1e6/60 for x in us)/len(us),
                           1000*sum(x>1e6/30 for x in us)/len(us),
                           1000*sum(x>50000 for x in us)/len(us),
                           stats.median(gp) or None, stats.median(cp) or None,
                           max(mem)/1048576 or None],strict=True))

def load(path):
    stages={}
    for line in Path(path).read_text(errors='replace').splitlines():
        if 'SCRIPT ERROR:' in line or 'ERROR:' in line or 'VkResult error' in line:
            raise ValueError(f'{path}: erro do motor; ensaio recusado')
        if not line.startswith(MARK):
            continue
        row=json.loads(line[len(MARK):])
        if row['stage'] in stages:
            raise ValueError(f'{path}: etapa duplicada')
        stages[row['stage']]=row
    if not stages:
        raise ValueError(f'{path}: sem estágios')
    return stages

def relative(a,b,lower):
    if a is None or b is None or a<=0:
        return None
    return (100*(a-b)/a) if lower else (100*(b-a)/a)

def compare(logs):
    if len(logs)!=4 or any(set(run)!=set(logs[0]) for run in logs):
        raise ValueError('obrigatório A1 B1 B2 A2 com as mesmas etapas')
    result={}
    for stage in logs[0]:
        rows=[run[stage] for run in logs]
        if any(any(x[k]!=rows[0][k] for k in MATCH) for x in rows[1:]):
            raise ValueError(f'{stage}: driver, qualidade, resolução ou semente mudou')
        checks = [{'início':r['start_pos'],'fim':r['stop_pos'],'câmera inicial':r['start_camera'],
                   'câmera final':r['stop_camera'],'ticks':r['ticks'],'primitivas finais':r['end_primitives'],
                   'draws finais':r['end_draws'],'nós finais':r['end_node_count'],
                   'estado inicial':r.get('state_start'),'estado final':r.get('state_stop')} for r in rows]
        vals=[metrics(row) for row in rows]
        data={}
        for k,lower in LOWER.items():
            a,b,b2,a2=[x[k] for x in vals]
            ma = None if a is None or a2 is None else (a+a2)/2
            mb = None if b is None or b2 is None else (b+b2)/2
            data[k] = dict(antes=ma,depois=mb,ganho_pct=relative(ma,mb,lower),
                           pares_pct=[relative(a,b,lower),relative(a2,b2,lower)])
        result[stage]={'métricas':data,'controles_por_execução':checks,
                       'quadros':[len(row['wall_us']) for row in rows]}
    return result

def show(data):
    def fmt(x):
        return '—' if x is None else f'{x:.3f}'.replace('.',',')
    for stage,stage_data in data.items():
        print(f'### {stage}\n\n| Ensaio com Godot 4.7.2 | Antes | Depois | Ganho (%) |\n|---|---:|---:|---:|')
        for k,values in stage_data['métricas'].items():
            print(f"| {k} | {fmt(values['antes'])} | {fmt(values['depois'])} | {fmt(values['ganho_pct'])} |")
        print()
    print('Resultado bruto. Conferir pares, população, câmeras, ações, carga concorrente e imagens antes de atribuir ganho. — = sem denominador ou contador não disponível.')

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('logs',nargs=4,metavar='LOG',help='ordem: A1 B1 B2 A2')
    ap.add_argument('--json',action='store_true')
    args=ap.parse_args()
    try:
        data=compare([load(p) for p in args.logs])
    except (OSError,ValueError,KeyError,TypeError) as exc:
        ap.exit(2,str(exc)+'\n')
    if args.json:
        print(json.dumps(data,indent=2,ensure_ascii=False,allow_nan=False))
    else:
        show(data)
