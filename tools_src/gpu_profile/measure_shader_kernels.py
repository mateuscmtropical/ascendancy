"""A/B/B/A isolado das quatro hipóteses de shader em T4, não FPS do Godot.
Usa exatamente os includes do jogo, adaptados da sintaxe gdshader para GLSL.
Teste de software apenas valida a entrada; não é aceito como medição NVIDIA.
"""
from pathlib import Path
import argparse,json,math,re,statistics
import moderngl
import numpy as np

PRE="""#version 430
layout(local_size_x=64) in;
layout(std430,binding=0) readonly buffer TestInput {vec4 points[];};
layout(std430,binding=1) writeonly buffer Result {vec4 colors[];};
layout(std430,binding=2) readonly buffer Mask {uint masks[];};
uniform float TIME;
"""
FIELDS={
    'cloud':('cloud_shadow.gdshaderinc','vec4(cloud_shade(a.xz),1)'),
    'haze':('distant_haze.gdshaderinc','vec4(apply_distant_haze(vec3(.13,.49,.82),a.xyz,a.w),1)'),
    'blast':('blast_wind.gdshaderinc','vec4(blast_push(a.xz),0,1)'),
    'cut':('grass_cuts.gdshaderinc','vec4(cut_share_masked(a.xz,masks[i]),0,1)')
}
SCENARIOS={
    'cloud':[('noite peso zero',{'night_glow':1.,'storm_amount':0.}),
             ('céu encoberto peso zero',{'night_glow':0.,'storm_amount':1.}),
             ('dia sombra ativa',{'night_glow':0.,'storm_amount':0.}),
             ('transição',{'night_glow':.43,'storm_amount':.56})],
    'haze':[('perto 0–130 m',{'distance':'near'}),
            ('longe 260–2.800 m',{'distance':'far'}),
            ('mistura em blocos',{'distance':'mixed'})],
    'blast':[('sem explosão',{'reach':0.}),('onda de 50 m',{'reach':50.})],
    'cut':[('corte reto — 32 faixas',{'kind':'straight','mask':'all'}),
           ('queimado — 32 faixas',{'kind':'burn','mask':'all'}),
           ('cortes/queimados — 32 faixas',{'kind':'mixed','mask':'all'}),
           ('máscaras esparsas',{'kind':'mixed','mask':'sparse'})]
}
def glsl(shader_path,domain):
    base,expr=FIELDS[domain]
    code=(shader_path/base).read_text()
    if '#include ' in code:
        code=(shader_path/'sky_state.gdshaderinc').read_text()+'\n'+code
    code=re.sub(r'^#(?:include|ifdef|ifndef|define|endif).*','',code,flags=re.M)
    code=re.sub(r' : (source_color|hint_range\([^)]*\))','',code.replace('global uniform','uniform'))
    return PRE+'\n'+code+'\nvoid main(){uint i=gl_GlobalInvocationID.x;vec4 a=points[i];colors[i]='+expr+';}'

def put(pr,key,value):
    if key not in pr:return
    if isinstance(value,np.ndarray):pr[key].write(value.tobytes())
    else:pr[key].value=value

def scenario_data(domain, settings, n):
    rng=np.random.default_rng(20261231)
    point=np.empty((n,4),dtype=np.float32)
    point[:,:3]=rng.uniform(-80,80,(n,3))
    # Distances/altitudes world-scale for cloud & haze, damage volumes for blast/cuts.
    if domain in ('cloud','haze'):
        point[:,0]=rng.uniform(-2048,4096,n);point[:,1]=rng.uniform(-50,400,n);point[:,2]=rng.uniform(-4096,2048,n)
    d=settings.get('distance','mixed')
    if d=='near':point[:,3]=rng.uniform(0,130,n)
    elif d=='far':point[:,3]=rng.uniform(260,2800,n)
    else:
        point[:n//2,3]=rng.uniform(0,130,n//2)
        point[n//2:,3]=rng.uniform(260,2800,n-n//2)
    mask=np.full(n,np.uint32(0xffffffff),dtype=np.uint32)
    if settings.get('mask')=='sparse':
        mask=(np.uint32(1)<<rng.integers(0,32,n,dtype=np.uint32))
    starts=rng.uniform(-35,35,(32,2));ends=rng.uniform(-40,40,(32,2))
    length=np.linalg.norm(ends-starts,axis=1)
    axes=np.column_stack([(ends-starts)/np.maximum(length[:,None],.001),length,rng.uniform(0,1,32)]).astype('f4')
    lines=np.column_stack([starts,ends]).astype('f4')
    widths=rng.uniform(.15,8,32).astype('f4')
    if settings.get('kind')=='burn':widths*= -1.
    if settings.get('kind')=='mixed': widths[::2]*= -1.
    uniforms=dict(TIME=291.25,sun_direction=(.8,-.15,.3),night_glow=settings.get('night_glow',0.),
                  storm_amount=settings.get('storm_amount',0.),haze_start=130.,haze_full=2300.,
                  cut_count=32,cut_axes=axes,cut_lines=lines,cut_half_widths=widths,
                  blast_wind=(0.,0.,0.,settings.get('reach',0.)),blast_wind_timing=(.8,1.2,.9,0.))
    return point,mask,uniforms

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('base',type=Path)
    ap.add_argument('candidate',type=Path)
    ap.add_argument('--software-check',action='store_true')
    args=ap.parse_args()
    ctx=moderngl.create_standalone_context(require=430,backend='egl')
    device=ctx.info['GL_RENDERER'];vendor=ctx.info['GL_VENDOR']
    real='NVIDIA' in vendor.upper() and 'T4' in device.upper()
    if not real and not args.software_check:
        raise SystemExit('NVIDIA T4 não selecionada; sem medição')
    n=8192 if args.software_check else 262144
    loops=1 if args.software_check else 6
    report=[]
    for domain,scenarios in SCENARIOS.items():
        programs=[ctx.compute_shader(glsl(root/'art/shaders',domain)) for root in [args.base,args.candidate]]
        for place,settings in scenarios:
            points,masks,uniforms=scenario_data(domain,settings,n)
            bi=ctx.buffer(points.tobytes());bi.bind_to_storage_buffer(0)
            out=ctx.buffer(reserve=n*16);out.bind_to_storage_buffer(1)
            mask=ctx.buffer(masks.tobytes());mask.bind_to_storage_buffer(2)
            for pr in programs:
                for key,value in uniforms.items():put(pr,key,value)
            data=[]
            for pr in programs:
                pr.run(group_x=n//64);ctx.memory_barrier();ctx.finish();data.append(out.read())
            a,b=[np.frombuffer(x,np.float32).reshape(-1,4) for x in data]
            differences=int(np.count_nonzero(np.any(a.view(np.uint32)!=b.view(np.uint32),axis=1)))
            delta=float(np.max(np.abs(a-b)))
            row=dict(domain=domain,scenario=place,points=n,different_bits=differences,max_absolute_error=delta,
                     before_ms=None,after_ms=None,gain_pct=None,pairs_pct=[])
            if real and not args.software_check and differences==0:
                durations=[[],[],[],[]]
                # A1/B1/B2/A2, mudar a ordem a cada etapa de 6 pares; só tempo GPU da consulta.
                for repetition in range(loops):
                    for slot,index in enumerate((0,1,1,0)):
                        pr=programs[index]
                        q=ctx.query(time=True)
                        with q:
                            pr.run(group_x=n//64)
                            ctx.memory_barrier()
                        ctx.finish()
                        durations[slot].append(q.elapsed/1e6)
                med=[statistics.median(x) for x in durations]
                base=(med[0]+med[3])/2;after=(med[1]+med[2])/2
                if not all(math.isfinite(v) and v>0 for v in med):
                    raise RuntimeError('contador GPU não disponível')
                row.update(before_ms=base,after_ms=after,gain_pct=(base-after)/base*100,
                           pairs_pct=[(med[0]-med[1])/med[0]*100,(med[3]-med[2])/med[3]*100],raw_ms=durations)
            report.append(row)
            bi.release();out.release();mask.release()
        for pr in programs:pr.release()
    print(json.dumps(dict(adapter=device,vendor=vendor,kind='gpu-compute-GLSL' if real and not args.software_check else 'software-check-only',
                        is_game_fps=False,rows=report),ensure_ascii=False,indent=2,allow_nan=False))
    if any(r['different_bits'] for r in report):raise SystemExit(2)
if __name__=='__main__':
    main()
