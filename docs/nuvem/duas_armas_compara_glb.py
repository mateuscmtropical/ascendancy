"""compara_glb.py <antes.glb> <depois.glb>: clipe a clipe, duração e maior diferença de curva."""
import json,struct,sys
import numpy as np
T={5126:np.float32,5123:np.uint16,5122:np.int16,5121:np.uint8,5120:np.int8}; N={'SCALAR':1,'VEC3':3,'VEC4':4}
def le(p):
    b=open(p,'rb').read(); n=struct.unpack_from('<I',b,12)[0]; g=json.loads(b[20:20+n]); d=b[20+n+8:]
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); k=N[a['type']]
        x=np.frombuffer(d,T[a['componentType']],a['count']*k,o).reshape(-1,k)
        return x/np.iinfo(x.dtype).max if a.get('normalized') else x
    r={}
    for a in g['animations']:
        r[a['name']]={(g['nodes'][c['target']['node']]['name'],c['target']['path']):(acc(a['samplers'][c['sampler']]['input'])[:,0],acc(a['samplers'][c['sampler']]['output'])) for c in a['channels']}
    return r
a,b=le(sys.argv[1]),le(sys.argv[2]); print('CLIPES',len(a),len(b),'so antes',sorted(set(a)-set(b)),'so depois',sorted(set(b)-set(a)))
ruins=0; pior=(0,0)
for n in sorted(set(a)&set(b)):
    x,y=a[n],b[n]; dur=abs(max(t[-1] for t,_ in x.values())-max(t[-1] for t,_ in y.values())); rot=pos=0.0; onde=''; forma=len(set(x)^set(y))
    for k in set(x)&set(y):
        (tx,vx),(ty,vy)=x[k],y[k]
        # curva constante pode sair com menos chaves: compara nos instantes das duas
        t=np.union1d(tx,ty); fx=np.stack([np.interp(t,tx,vx[:,i]) for i in range(vx.shape[1])],1); fy=np.stack([np.interp(t,ty,vy[:,i]) for i in range(vy.shape[1])],1)
        if k[1]=='rotation':
            c=np.abs((fx*fy).sum(1))/(np.linalg.norm(fx,axis=1)*np.linalg.norm(fy,axis=1)); e=np.degrees(2*np.arccos(np.clip(c,0,1))).max()
            if e>rot: rot=e; onde=k[0]
        elif k[1]=='translation': pos=max(pos,np.abs(fx-fy).max())
    pior=(max(pior[0],rot),max(pior[1],pos))
    if dur>1e-4 or rot>0.1 or pos>1e-4 or forma: ruins+=1; print(f'DIFERE {n}: duracao {dur:.4f} s, giro {rot:.2f} graus ({onde}), posicao {pos*100:.3f} cm, canais {forma}')
print(f'TOTAL {len(set(a)&set(b))} clipes, {ruins} diferem; pior giro {pior[0]:.4f} graus, pior posicao {pior[1]*100:.5f} cm')
