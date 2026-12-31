"""Verifica vento de explosão e faixas de chão/grama cortadas/queimadas.
Mesa/Software GLSL em contexto EGL: mede igualdade numérica, não FPS.
Dependências: ModernGL 5.12, NumPy 2.x; chamadas via duas raízes de checkout."""
from pathlib import Path
import argparse, hashlib, json
import moderngl
import numpy as np

ap=argparse.ArgumentParser()
ap.add_argument("base",type=Path)
ap.add_argument("candidate",type=Path)
args=ap.parse_args()
N=32768
ctx=moderngl.create_standalone_context(require=430,backend='egl')
pre="""#version 430
layout(local_size_x=64) in;
layout (std430, binding=0) readonly buffer Input {vec2 points[];};
layout (std430, binding=1) writeonly buffer Result {vec4 values[];};
layout (std430, binding=2) readonly buffer Mask {uint masks[];};
"""
post="""
void main() {
    uint i=gl_GlobalInvocationID.x;
    values[i]=vec4(blast_push(points[i]),cut_share_masked(points[i],masks[i]));
}"""
def compile_version(base):
    shaders=base/'art/shaders'
    code='\n'.join((shaders/name).read_text() for name in ('blast_wind.gdshaderinc','grass_cuts.gdshaderinc'))
    return ctx.compute_shader(pre+code.replace('global uniform','uniform')+post)
programs=[compile_version(args.base),compile_version(args.candidate)]
rng=np.random.default_rng(20261231)
points=rng.uniform(-80,80,(N,2)).astype('f4')
# Borda da onda e pontos junto à linha, ao centro ou à ponta.
for i,z in enumerate([0,1,8,12,40,50,65,80]):
    z=np.float32(z)
    points[i*3:i*3+3]=[[np.nextafter(z,np.float32(-np.inf)),0],[z,0],[np.nextafter(z,np.float32(np.inf)),0]]
bitmask=rng.integers(0,2**32,N,dtype=np.uint32)
bitmask[N//4:N//2]=np.uint32(0)
bitmask[N//2:3*N//4]=np.uint32(0xffffffff)
for i in range(32):bitmask[i]=np.uint32(1<<i)
buf=ctx.buffer(points.tobytes());buf.bind_to_storage_buffer(0)
mask=ctx.buffer(bitmask.tobytes());mask.bind_to_storage_buffer(2)
out=ctx.buffer(reserve=N*16);out.bind_to_storage_buffer(1)
starts=rng.uniform(-35,35,(32,2))
ends=rng.uniform(-40,40,(32,2))
ends[0]=starts[0]
distance=np.linalg.norm(ends-starts,axis=1)
axis=np.column_stack([(ends-starts)/np.maximum(distance[:,None],.001),distance,rng.uniform(0,1,32)]).astype('f4')
axis[1,2]=-1 # fallback já presente no shader
lines=np.column_stack([starts,ends]).astype('f4')
widths=rng.uniform(.15,8,32).astype('f4')
ha=hashlib.sha256(); hb=hashlib.sha256()
mismatch=[0,0]; max_abs=[0.,0.]; samples=0
for count in [0,1,7,16,31,32,33]:
    for burn in ['none','all','mix']:
        half=widths.copy() if burn=='none' else -widths if burn=='all' else widths*np.where(np.arange(32)%2,1,-1).astype('f4')
        for reach,elapsed in [(0,0),(0,2),(50,0),(50,.1),(50,.8),(50,2)]:
            results=[]
            for pr in programs:
                pr['cut_count'].value=count
                pr['cut_lines'].write(lines.tobytes())
                pr['cut_axes'].write(axis.tobytes())
                pr['cut_half_widths'].write(half.tobytes())
                pr['blast_wind'].value=(0.,0.,0.,reach)
                pr['blast_wind_timing'].value=(elapsed,1.2,.9,0.)
                pr.run(group_x=N//64);ctx.memory_barrier();results.append(out.read())
            ha.update(results[0]);hb.update(results[1])
            a,b=[np.frombuffer(o,np.float32).reshape(-1,4) for o in results]
            for i in [0,1]:
                left,right=a[:,2*i:2*i+2],b[:,2*i:2*i+2]
                # +0 e -0 produzem o mesmo vértice/cor; contabilizar diferenças em bits e números.
                mismatch[i]+=int(np.count_nonzero(np.any(left.view(np.uint32)!=right.view(np.uint32),axis=1)))
                max_abs[i]=max(max_abs[i],float(np.max(np.abs(left-right))))
            samples+=N
print(json.dumps(dict(renderer=ctx.info['GL_RENDERER'],domains=['blast_push','cut_share_masked'],
    points_per_domain=samples,combinations=samples//N,bitwise_different=mismatch,max_abs=max_abs,
    before_sha256=ha.hexdigest(),after_sha256=hb.hexdigest()),indent=2))
if any(max_abs): raise SystemExit(1)
