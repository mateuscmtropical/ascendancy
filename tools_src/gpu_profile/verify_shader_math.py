"""QA de funções da GPU em GLSL/Mesa: não é a renderização nem os FPS do jogo."""
from pathlib import Path
import hashlib
import json
import argparse
import re
import moderngl
import numpy as np
args=argparse.ArgumentParser(description='Execute em Mesa/CPU com os includes originais e os do clone candidato.')
args.add_argument('base',type=Path)
args.add_argument('candidato',type=Path)
cfg=args.parse_args()
R=cfg.base/'art/shaders'
C=cfg.candidato/'art/shaders'
ctx=moderngl.create_standalone_context(require=430,backend='egl')
def source(where):
    code=(R/'sky_state.gdshaderinc').read_text()
    code+='\n'+(where/'cloud_shadow.gdshaderinc').read_text()+'\n'+(where/'distant_haze.gdshaderinc').read_text()
    code=re.sub(r'^#(?:include|ifdef|ifndef|define|endif).*','',code,flags=re.M)
    code=code.replace('global uniform','uniform')
    code=re.sub(r' : (source_color|hint_range\([^)]*\))','',code)
    return code
pre='''#version 430
layout(local_size_x=64) in;
layout(std430,binding=0) readonly buffer TestInput {vec4 data[];};
layout(std430,binding=1) writeonly buffer Output {vec4 values[];};
uniform float TIME;'''
post='''
void main() {
    uint i=gl_GlobalInvocationID.x;
    vec4 a=data[i];
    vec3 bg=vec3(0.03125 + abs(a.y)*.0001, .52, 1.0625);
    vec3 shade=cloud_shade(a.xz), hz=apply_distant_haze(bg,a.xyz,a.w);
    values[2*i]=vec4(shade,1);
    values[2*i+1]=vec4(hz,1);
}'''
before=ctx.compute_shader(pre+'\n'+source(R)+post)
after=ctx.compute_shader(pre+'\n'+source(C)+post)
rng=np.random.default_rng(20261231)
n=32768
p=np.empty((n,4),np.float32)
p[:,0]=rng.uniform(-2048,4096,n);p[:,1]=rng.uniform(-50,400,n);p[:,2]=rng.uniform(-4096,2048,n);p[:,3]=rng.uniform(0,2800,n)
p[:n//3,3]=rng.uniform(0,264,n//3)
for i,r in enumerate([0.,80.,130.,260.,400.,900.,2300.]):
    v=np.float32(r);p[i*3:i*3+3,3]=[np.nextafter(v,np.float32(-np.inf)),v,np.nextafter(v,np.float32(np.inf))]
for i,h in enumerate([18.,63.,140.]): p[i,1]=h
ibo=ctx.buffer(p.tobytes());ibo.bind_to_storage_buffer(0)
out=ctx.buffer(reserve=n*2*16);out.bind_to_storage_buffer(1)
nh=hashlib.sha256(); nc=hashlib.sha256()
count=0; mismatches=[0,0]; max_abs=[0.,0.]
for night,storm in [(0,0),(0,.56),(1,0),(1,.56),(0,1),(.7,1),(.5,.5),(.99999994,.99999994)]:
    for start,full in [(130.,2300.),(80.,900.),(400.,2300.),(350.,50.)]:
        for clock in [0.,.18,291.25]:
            outputs=[]
            for cs in [before,after]:
                for k,v in dict(TIME=clock,sun_direction=(.8,-.15,.3),night_glow=night,storm_amount=storm,haze_start=start,haze_full=full).items(): cs[k].value=v
                cs.run(group_x=n//64);ctx.memory_barrier();outputs.append(out.read())
            nh.update(outputs[0]); nc.update(outputs[1])
            a,b=[np.frombuffer(o,np.float32).reshape(-1,2,4) for o in outputs]
            for channel in [0,1]:
                mismatches[channel]+=int(np.count_nonzero(np.any(a[:,channel,:].view(np.uint32)!=b[:,channel,:].view(np.uint32),axis=1)))
                max_abs[channel]=max(max_abs[channel],float(np.max(np.abs(a[:,channel,:]-b[:,channel,:]))))
            count+=n
print(json.dumps(dict(renderer=ctx.info['GL_RENDERER'],positions_per_domain=count,domains=['cloud_shade','apply_distant_haze'],combinations=count//n,bitwise_different=mismatches,max_abs=max_abs,before_sha256=nh.hexdigest(),after_sha256=nc.hexdigest()),indent=2))
if any(mismatches): raise SystemExit(1)
