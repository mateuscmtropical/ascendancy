# previa_vila.py : desenha por software uma casa (ou o chao) com a conta do town_masonry, sem GPU
import sys,json,re,numpy as np
from pathlib import Path
from PIL import Image
R=Path('.');noise=np.asarray(Image.open('/tmp/ruido.png').convert('L'))/255.
def smp(t,uv):
    h,w=t.shape[:2];x=uv[...,0]%1*w-.5;y=uv[...,1]%1*h-.5;x0=np.floor(x).astype(int);y0=np.floor(y).astype(int);fx=x-x0;fy=y-y0
    if t.ndim==3: fx=fx[...,None];fy=fy[...,None]
    return (t[y0%h,x0%w]*(1-fx)+t[y0%h,(x0+1)%w]*fx)*(1-fy)+(t[(y0+1)%h,x0%w]*(1-fx)+t[(y0+1)%h,(x0+1)%w]*fx)*fy
def ss(a,b,x): x=np.clip((x-a)/(b-a),0,1);return x*x*(3-2*x)
def lin(c): c=np.asarray(c,float);return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def mix(a,b,t): return a+(b-a)*t
sh=open('art/shaders/town_masonry.gdshader').read()
D={}
for m in re.finditer(r'uniform (\w+) (\w+)[^=;]*= ([^;]+);',sh): D[m[2]]=m[3]
C={m[1]:m[2] for m in re.finditer(r'const \w+ (\w+) = ([^;]+);',sh)}
def val(s):
    s=s.strip()
    if s in('true','false'): return s=='true'
    m=re.match(r'\w+\((.*)\)',s);
    return np.array([float(v) for v in m[1].split(',')]) if m else float(s)
def mat(name):
    f=next(f for f in Path('art/materials/town').glob('*.tres') if f'"{name}"' in f.read_text());t=f.read_text()
    p={k:val(v) for k,v in D.items()};p.update({m[1]:val(m[2]) for m in re.finditer(r'shader_parameter/(\w+) = ((?!Ext).+)',t)})
    tex=re.search(r'path="res://(\S+)" id="3_color"',t)[1];im=Image.open(tex).convert('RGB').resize((512,512),Image.LANCZOS)
    p['tex']=lin(np.asarray(im)/255.);return p
def wear(p,uv,pos,n,col,px,old):
    t=smp(p['tex'],uv);tint=lin(p['tint'][:3]);
    if np.ndim(tint)==0 or tint.size!=3: tint=np.ones(3)
    c=t*tint*col
    if old: return c
    k={a:val(b) for a,b in C.items()};an=np.abs(n);flat=an[:,1]>.6
    spot=np.where(flat[:,None],pos[:,[0,2]],np.where((an[:,0]>an[:,2])[:,None],pos[:,[2,1]],pos[:,[0,1]]))
    side=1-ss(.35,.65,an[:,1]);broad=smp(noise,spot*k['BROAD_SCALE']);fine=smp(noise,spot*k['FINE_SCALE']+.37)
    patchy=ss(.4,.6,broad*.7+fine*.3)[:,None];c=c*mix(1,mix(k['COOL_TONE'],k['WARM_TONE'],patchy),p['tone_amount'])
    if p['tile_amount']>0:
        g=np.floor(uv*p['tile_grid']-np.array([0,p['tile_start']*p['tile_grid'][1]]));fr=lambda x:x-np.floor(x)
        m=fr(np.stack([g[:,0],g[:,1],g[:,0]],-1)*.1031);m=m+(m*(m[:,[1,2,0]]+33.33)).sum(-1,keepdims=True);o=fr((m[:,0]+m[:,1])*m[:,2])
        o=(o-.5)*(.5+(fr(o*7)>=.84));c=c*mix(1,np.stack([1+o,1+o*.8,1+o*.6],-1),p['tile_amount'])
    li=t@np.array([.3,.5,.2]);wa=(t[:,0]-t[:,2])/np.maximum(t[:,0],.001);jr=p['joint_range'];j=np.clip(((wa if p['joint_by_warmth'] else li)-jr[0])/(jr[1]-jr[0]),0,1)
    rise=pos[:,1];fh=p['foot_height'];e0=fh*(.15+.5*fine);e1=fh*(.5+fine);foot=side*(1-ss(0,1,(rise-e0)/(e1-e0)));st=ss(.52,.72,smp(noise,spot*np.array([.5,.03])))*side*p['streak_amount']
    c=c*mix(1,k['DAMP_TONE'],np.maximum(foot*p['foot_amount'],st*.35)[:,None]);reach=fine*.65+broad*.35+p['moss_reach']
    if p['foot_amount']>0: reach=reach+foot*p['foot_amount']*.12-(1-foot)*mix(.1,.6,side)
    mo=ss(.52,.6,reach)*j;mo=np.maximum(mo,ss(.66,.72,reach+j*.03))*p['moss_amount']
    return mix(c,mix(lin(p['moss_shade_color']),lin(p['moss_color']),fine[:,None])*np.clip(.4+.6*li/p['mean_light'],.4,1.5)[:,None],mo[:,None])
DT={5121:'u1',5123:'u2',5125:'u4',5126:'f4'};SZ={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def rd(d,b,i):
    a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];k=np.dtype(DT[a['componentType']]);w=SZ[a['type']]
    x=np.ndarray((a['count'],w),k,b[v['buffer']],v.get('byteOffset',0)+a.get('byteOffset',0),(v.get('byteStride') or k.itemsize*w,k.itemsize)).astype(float)
    return x/(65535. if k.itemsize==2 else 255.) if a.get('normalized') else x
def draw(path,eye,look,W=640,H=400,fov=55,old=False,off=(0,0)):
    p=Path(path);d=json.loads(p.read_text());b=[(p.parent/x['uri']).read_bytes() if not x['uri'].startswith('data:') else __import__('base64').b64decode(x['uri'].split(',')[1]) for x in d['buffers']]
    eye=np.array(eye,float);f=np.array(look,float)-eye;f/=np.linalg.norm(f);r=np.cross(f,[0,1,0]);r/=np.linalg.norm(r);u=np.cross(r,f);F=H/2/np.tan(np.radians(fov/2))
    im=np.ones((H,W,3))*lin([.5,.75,.95]);zb=np.full((H,W),1e9);sun=np.array([.5,.7,.5]);sun/=np.linalg.norm(sun)
    nodes=[(n['mesh'],np.array(n.get('translation',[0,0,0]))) for n in d['nodes'] if 'mesh' in n and 'colonly' not in n['name']]
    for mi,tr in nodes:
      for s in d['meshes'][mi]['primitives']:
        if 'material' not in s: continue
        n=d['materials'][s['material']];a=s['attributes'];P=rd(d,b,a['POSITION'])+tr;N=rd(d,b,a['NORMAL']);U=rd(d,b,a['TEXCOORD_0']) if 'TEXCOORD_0' in a else np.zeros((len(P),2));K=rd(d,b,a['COLOR_0'])[:,:3] if 'COLOR_0' in a else np.ones((len(P),3))
        try: M=mat(n['name'])
        except StopIteration: M=None
        base=lin([.35,.4,.5]) if 'Glass' in n['name'] else np.array(n.get('pbrMetallicRoughness',{}).get('baseColorFactor',[.6,.6,.6])[:3])
        Q=P-eye;V=np.stack([Q@r,Q@u,Q@f],-1)
        for t in rd(d,b,s['indices']).astype(int).reshape(-1,3):
            v=V[t]
            if (v[:,2]<.2).any(): continue
            x=v[:,0]/v[:,2]*F+W/2;y=H/2-v[:,1]/v[:,2]*F;x0,x1,y0,y1=int(max(x.min(),0)),int(min(x.max()+1,W-1)),int(max(y.min(),0)),int(min(y.max()+1,H-1))
            if x0>=x1 or y0>=y1: continue
            gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1));de=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2])
            if abs(de)<1e-6: continue
            w0=((y[1]-y[2])*(gx-x[2])+(x[2]-x[1])*(gy-y[2]))/de;w1=((y[2]-y[0])*(gx-x[2])+(x[0]-x[2])*(gy-y[2]))/de;w=np.stack([w0,w1,1-w0-w1],-1)/v[:,2];iz=w.sum(-1);z=1/np.maximum(iz,1e-9)
            ok=(w>=0).all(-1)&(z<zb[gy,gx])
            if not ok.any(): continue
            w=(w/iz[...,None])[ok];nn=w@N[t];po=w@P[t];kk=w@K[t]
            c=wear(M,w@U[t],po+np.array([off[0],0,off[1]]),nn,kk,0,old) if M else base*kk
            l=np.clip(nn@sun,0,1)[:,None]*np.array([1.5,1.35,1.15])+np.array([.42,.45,.62]);im[gy[ok],gx[ok]]=c*l;zb[gy[ok],gx[ok]]=z[ok]
    im=np.clip(im,0,1);return np.where(im<=.0031308,im*12.92,1.055*im**(1/2.4)-.055)
if __name__=='__main__':
    V=[('art/town/houses/pedra_w8_0.gltf',(5,2.2,8.5),(0,3,0),(31,7)),('art/town/houses/palacete_w10_0.gltf',(-7,2,11),(0,5,0),(3,57)),('art/town/houses/tudor_w12_0.gltf',(9,11,12),(0,4,-3),(90,12)),('art/town/ground.gltf',eval(sys.argv[1]) if len(sys.argv)>1 else (0,2.2,60),eval(sys.argv[2]) if len(sys.argv)>2 else (0,0,48),(0,0))]
    o=np.vstack([np.hstack([draw(a,e,l,old=True,off=q),draw(a,e,l,off=q)]) for a,e,l,q in V]);Image.fromarray((o*255).astype('u1')).save('/tmp/vila.png')
