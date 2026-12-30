"""Fixed diagnostic lighting on meshes and lamps extracted from the actual dungeon factory. Not Forward+ screenshots."""
import sys,ctypes as ct,json,math,hashlib
from pathlib import Path
from PIL import Image
import numpy as np
root=Path(sys.argv[1]).resolve()
C=ct.CDLL(str(root/'raster.so')); vp=ct.c_void_p
C.draw.argtypes=[vp,vp,ct.c_int,vp,vp,ct.c_int,ct.c_int,ct.c_float]; C.draw.restype=None
def unit(v):return v/np.maximum(1e-12,np.linalg.norm(v,axis=-1,keepdims=True))
# Positions are in the same local metres for both source revisions. Exact camera matrix & RGB comparison can be reproduced.
shots={'mini_island':[('entrada',(0,3,-20),(0,1,5)),('colunas',(1,-6.5,28),(1,-8,48)),('santuario',(2,-18,99),(0,-17.5,119))],
       'floor_boss':[('muralha',(4,3,-26),(-1,1,10)),('forja',(-15,-5,49),(5,-5,64)),('trono',(14,0,88),(19,0,110))],
       'boss_2':[('entrada',(30,24.2,28),(-2,23,30)),('viaduto',(123,15,185),(165,15,188)),('sala',(156,3,302),(156,2,325))]}
if len(sys.argv)>2 and sys.argv[2]=='glasshaven':
 shots={'glasshaven':[('portao',(1,4,14),(0,4,-11)),('ladeiras',(8,11,-33),(4,15,-61)),('largo',(1.77,15.6,-66.23),(-5,15,-76))]}
def render(which,place):
 p=root/f'{which}-{place}';data=json.loads(p.with_suffix('.json').read_text());buf=p.with_suffix('.bin').read_bytes()
 def arr(span,typ,n):return np.frombuffer(buf,dtype=typ,count=span[1]//4,offset=span[0]).reshape(-1,n)
 surfaces=[]
 for mesh in data['meshes']:
  ss=[]
  for vs,ns,cs,ids,mat in mesh:
   v=arr(vs,'<f4',3);n=arr(ns,'<f4',3);col=arr(cs,'<f4',4);ix=arr(ids,'<i4',1).ravel() if ids[1] else np.arange(len(v),dtype=np.int32)
   if not ix.size or ix.size%3 or ix.min()<0 or ix.max()>=len(v):continue
   if not len(n): n=np.zeros_like(v);n[:,1]=1
   c=np.array(col[:,:3] if len(col) else np.ones_like(v),np.float32)
   ss.append((v,n,c,ix,mat))
  surfaces.append(ss)
 lights=data['point_lights']; stats={}
 for label,eye,aim in shots[place]:
  W,H=960,540; eye=np.array(eye);front=unit(np.array(aim)-eye);side=unit(np.cross(front,np.array([0.,1.,0.])));up=np.cross(side,front);camera=np.array([side,up,front]).T
  depth=np.zeros((H,W),np.float32);pixels=np.broadcast_to(np.linspace([43,55,70],[83,93,97],H,dtype=np.uint8)[:,None,:],(H,W,3)).copy()
  draws,tris=0,0; transparent_draws=0
  for resource,xform,range_end,override in data['instances']:
   m=np.array(xform);basis=m[:3];pos=m[3]
   if abs(np.linalg.det(basis))<1e-12:continue
   inv=np.linalg.inv(basis).T
   for v,n,col,idx,basemat in surfaces[resource]:
    mat=override or basemat;
    if not mat.get("opaque",True): transparent_draws+=1;continue
    w=v@basis+pos;cam=(w-eye)@camera; x,y,z=cam.T
    # Frustum reject using actual vertex bounds, not the pivot of the mesh.
    if z.max()<.15 or np.all(x>z*1.25) or np.all(-x>z*1.25) or np.all(y>z*.72) or np.all(-y>z*.72):continue
    nn=unit(n@inv)
    # A soft inspection rig stays fixed on A & B. Game's authored lamp positions/colours contribute.
    d=nn@unit(np.array([-.34,.84,-.44]));illum=np.repeat((.23+np.clip(d,0,1)*.61)[:,None],3,axis=1)
    for lp,reach,energy,rgb in lights:
     if reach<=.01 or energy<=0:continue
     toward=np.asarray(lp)-w;dist=np.linalg.norm(toward,axis=1);active=dist<reach
     if not active.any():continue
     lam=np.maximum(0.,np.einsum('ij,ij->i',toward[active],nn[active])/np.maximum(dist[active],1.e-8))
     power=min(energy,16)*(.15+.85*lam)*(1-dist[active]/reach)**2*.65
     illum[active]+=power[:,None]*np.asarray(rgb)
    albedo=np.clip((np.ones_like(col) if mat.get("mask") else col)*np.asarray(mat.get("tint",[.65,.65,.65])),0.,1.);rgb=np.clip((albedo*illum)**(1./2.2),0,1)*255
    venc=np.ascontiguousarray(np.hstack((cam,rgb)),np.float32);ix=np.ascontiguousarray(idx,np.int32)
    C.draw(venc.ctypes.data,ix.ctypes.data,ix.size,depth.ctypes.data,pixels.ctypes.data,W,H,H*.5/math.tan(math.radians(65/2)))
    draws+=1;tris+=idx.size//3
  result=root/f'{which}-{place}-{label}.png';Image.fromarray(pixels).save(result)
  stats[label]={'eye':eye.tolist(),'aim':aim,'fov_y':65,'resolution':[W,H],'meshes_drawn':draws,'triangles_sent':tris,'covered_pixels':int((depth>0).sum()),'skipped_transparency_draws':transparent_draws,'rgb_sha256':hashlib.sha256(pixels.tobytes()).hexdigest()}
 print(which,place,stats,flush=True);return stats
if __name__=='__main__':
 res={}
 for place in shots:
  for t in ['benchmark-base','qa-final']:res[t+'-'+place]=render(t,place)
 (root/'pictures.json').write_text(json.dumps(res,indent=2))
