import sys,json,numpy as np
sys.path.insert(0,'tools_src');import moss_trunks as M
from pathlib import Path
from PIL import Image
H=900;W=500;out=[]
pic=np.asarray(Image.open(M.NATURE/'Bark_NormalTree.png').convert('RGB'))/255.;lin=pic**2.2
for name in ['CommonTree_1','CommonTree_3','CommonTree_4','Pine_1']:
  p=M.NATURE/(name+'.gltf');d=json.loads(p.read_text());b=bytearray((p.parent/d['buffers'][0]['uri']).read_bytes())
  for ang in (0,2.6):
    im=np.zeros((H,W,3));zb=np.full((H,W),-1e9);im[:]=.5
    for s in [s for m in d['meshes'] for s in m['primitives'] if d['materials'][s['material']]['name']==M.BARK]:
      a=s['attributes'];P=np.array(M.column(d,b,a['POSITION'],'f4',3));N=np.array(M.column(d,b,a['NORMAL'],'f4',3));C=np.array(M.column(d,b,a['COLOR_0'],'u2',4))/65535.;U=np.array(M.column(d,b,a['TEXCOORD_0'],'f4',2))
      k='u2' if d['accessors'][s['indices']]['componentType']==5123 else 'u4'
      I=np.array(M.column(d,b,s['indices'],k,1)).reshape(-1,3)
      c,sn=np.cos(ang),np.sin(ang);R=np.array([[c,0,sn],[0,1,0],[-sn,0,c]]);P=P@R.T;N=N@R.T
      sc=H/4.2;X=P[:,0]*sc+W/2;Y=H-20-P[:,1]*sc
      for t in I:
        x,y=X[t],Y[t];x0,x1=int(max(x.min(),0)),int(min(x.max()+1,W-1));y0,y1=int(max(y.min(),0)),int(min(y.max()+1,H-1))
        if x0>=x1 or y0>=y1: continue
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1));den=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2])
        if abs(den)<1e-6: continue
        w0=((y[1]-y[2])*(gx-x[2])+(x[2]-x[1])*(gy-y[2]))/den;w1=((y[2]-y[0])*(gx-x[2])+(x[0]-x[2])*(gy-y[2]))/den;w2=1-w0-w1
        z=w0*P[t[0],2]+w1*P[t[1],2]+w2*P[t[2],2];ok=(w0>=0)&(w1>=0)&(w2>=0)&(z>zb[gy,gx])
        if not ok.any(): continue
        w=np.stack([w0,w1,w2],-1)[ok];uv=(w@U[t])%1;tx=lin[(uv[:,1]*(lin.shape[0]-1)).astype(int),(uv[:,0]*(lin.shape[1]-1)).astype(int)]
        n=w@N[t];l=np.clip(n@np.array([.45,.6,.66]),0,1)*1.6+.45
        im[gy[ok],gx[ok]]=(tx*(w@C[t][:,:3])*l[:,None]).clip(0,1)**(1/2.2);zb[gy[ok],gx[ok]]=z[ok]
    out.append(im)
Image.fromarray((np.hstack(out)*255).astype('u1')).resize((2000,450)).save('/tmp/tronco.png')
