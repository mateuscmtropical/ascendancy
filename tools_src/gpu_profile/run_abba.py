"""Executa as quatro instâncias de um par ABBA com GPU e logs separados.
Entradas: árvores já importadas, mesmo Godot oficial, display aprovado pela sonda.
Não cria notebook, não transfere credenciais, não baixa o jogo nem altera as árvores.
"""
from __future__ import annotations
import argparse
import csv
import json
import os
from pathlib import Path
import selectors
import statistics as stats
import subprocess
import sys
import threading
import time
from compare_routes import compare, load, show
from kaggle_forward_probe import BAD, EXE_HASH, sha, terminate_own, proof_ok

QUERY = 'uuid,name,memory.used,memory.total,utilization.gpu'
ORDER = ('A1','B1','B2','A2')

def parse_row(line, at):
    uuid,name,used,total,util = [x.strip() for x in next(csv.reader([line]))]
    if not uuid.startswith('GPU-') or not name or 'T4' not in name:
        raise ValueError('GPU não é NVIDIA T4')
    used,total,util=map(float,(used,total,util))
    if not (0 <= used <= total and 0 <= util <= 100 and total>0):
        raise ValueError('telemetria inválida')
    return dict(t=at,uuid=uuid,name=name,used_mib=used,total_mib=total,util_pct=util)

def summarize_driver(rows, begin, end):
    """Ocupação total da placa, não contagem de alocações do Godot."""
    pre,active={},{}
    for r in rows:
        if r['t'] < begin:
            pre.setdefault(r['uuid'],[]).append(r['used_mib'])
        elif r['t']<end:
            active.setdefault(r['uuid'],[]).append(r['used_mib'])
    if not active or active.keys()!=pre.keys() or any(len(x)<2 for x in pre.values()):
        raise ValueError('amostras de VRAM antes/durante ausentes')
    return {k:dict(idle_mib=stats.median(pre[k]),peak_mib=max(v),
                   delta_idle_mib=max(v)-stats.median(pre[k]),samples=len(v))
            for k,v in active.items()}

def guard_render(cmd, env, path, timeout):
    p=subprocess.Popen(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,start_new_session=True)
    deadline=time.monotonic()+timeout
    reason=None
    with p.stdout, selectors.DefaultSelector() as sel, path.open('wb') as out:
        sel.register(p.stdout,selectors.EVENT_READ)
        tail=b''
        try:
            while True:
                remaining=deadline-time.monotonic()
                if remaining<=0 or not sel.select(remaining):
                    reason='timeout'
                    break
                chunk=os.read(p.stdout.fileno(),65536)
                if not chunk:
                    break
                out.write(chunk)
                if BAD.search(tail+chunk):
                    reason='erro de renderização; interrompido no primeiro'
                    break
                tail=(tail+chunk)[-256:]
            if not reason:
                try:p.wait(timeout=max(.01,deadline-time.monotonic()))
                except subprocess.TimeoutExpired:reason='timeout'
        finally:
            terminate_own(p)
    return dict(rc=p.returncode,reason=reason)

def trial(engine, project, out, params, driver, timeout):
    out.mkdir()
    homes=out/'home'
    env={**os.environ,'XDG_CONFIG_HOME':str(homes/'config'),'XDG_DATA_HOME':str(homes/'data'),
         'XDG_CACHE_HOME':str(homes/'cache'),'HOME':str(homes)}
    homes.mkdir()
    rows,errors=[],[]
    monitor=subprocess.Popen(['nvidia-smi','--query-gpu='+QUERY,'--format=csv,noheader,nounits',
                              '-lms','500'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,
                             text=True,start_new_session=True)
    def collect():
        with monitor.stdout:
            for line in monitor.stdout:
                try:rows.append(parse_row(line,time.monotonic()))
                except ValueError as exc:errors.append(str(exc));return
    reader=threading.Thread(target=collect,daemon=True)
    reader.start()
    result=dict(rc=None,reason=None)
    begin=end=time.monotonic()
    try:
        time.sleep(2.0)
        # O monitor é adicional ao preflight/identidade do motor. Se o driver não
        # expuser memory.used, continuar o ensaio e declarar a métrica indisponível.
        if not rows or errors or monitor.poll() is not None:
            errors.append('monitor NVIDIA sem amostras iniciais')
        begin=time.monotonic()
        result=guard_render([str(engine),'--path',str(project),'--audio-driver','Dummy',
                    '--display-driver',driver,'--rendering-driver','vulkan','--rendering-method','forward_plus',
                    '--disable-vsync','--resolution','1920x1080',
                    'res://tools_src/gpu_profile/route_profile.tscn','--',*params],
                   env,out/'godot.log',timeout)
        end=time.monotonic()
        result['engine_mode']='uncapped-real-time-not-movie'
    except (RuntimeError,OSError,ValueError) as exc:
        end=time.monotonic()
        result['reason']=str(exc)
    finally:
        terminate_own(monitor)
        reader.join(timeout=3)
        (out/'nvidia-smi.json').write_text(json.dumps(dict(begin=begin,end=end,samples=rows,errors=errors),indent=2))
        try:
            if errors:raise ValueError(errors[0])
            result['driver_vram']=summarize_driver(rows,begin,end)
        except ValueError as exc:
            result['driver_vram_error']=str(exc)
        (out/'receipt.json').write_text(json.dumps(result,indent=2)+'\n')
    if result['rc']!=0 or result['reason']:
        raise RuntimeError('Execução inválida. Consulte '+str(out/'receipt.json'))
    return load(out/'godot.log')

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--engine',required=True,type=Path)
    ap.add_argument('--base',required=True,type=Path)
    ap.add_argument('--candidate',required=True,type=Path)
    ap.add_argument('--preflight',required=True,type=Path)
    ap.add_argument('--out',required=True,type=Path)
    ap.add_argument('--timeout',type=int,default=300)
    ap.add_argument('--family',required=True,choices=['world','places','magic'])
    ap.add_argument('--only')
    ap.add_argument('--routes')
    args=ap.parse_args()
    if not 1<=args.timeout<=1200:
        ap.error('limite por processo de 1–1200 segundos')
    before=json.loads(args.preflight.read_text())
    if not before.get('valid') or not proof_ok(before.get('proof',{})):
        ap.error('sonda de renderização inválida')
    driver=before.get('display_driver')
    if driver not in ('x11','wayland'):
        ap.error('display sem prova')
    if sha(args.engine)!=EXE_HASH:
        ap.error('Godot diferente de 4.7.2 oficial')
    args.out.mkdir(parents=True,exist_ok=False)
    params=['--family='+args.family]
    if args.only:params.append('--only='+args.only)
    if args.routes:params.append('--routes='+args.routes)
    # Ambos os lados devem carregar os mesmos scripts de instrumentação.
    paths=('route_profile.gd','route_profile.tscn','route_recorder.gd','route_world.gd','route_places.gd','route_magic.gd')
    for p in paths:
        n=Path('tools_src/gpu_profile')/p
        if sha(args.base/n)!=sha(args.candidate/n):
            ap.error('instrumentação diferente: '+str(n))
    results=[]
    for name in ORDER:
        print('ASC_RUN',name,flush=True)
        # Nenhuma árvore de trabalho é escrita pelo coletor, exceto caches normais do motor.
        results.append(trial(args.engine.resolve(),(args.base if name[0]=='A' else args.candidate).resolve(),
                           args.out/name,params,driver,args.timeout))
    summary=compare(results)
    (args.out/'comparacao-bruta.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2,allow_nan=False))
    show(summary)

if __name__=='__main__':
    main()
