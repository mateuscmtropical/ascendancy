"""Assassin's Black Mantle: a fitted dark leather costume with an articulated
hollow mask, constructed from the player-supplied cloak/hood reference.
No reference image, external mesh, face or weapon is stored in the GLB.
Usage: python tools_src/build_living_armor_assassin.py [WARRIOR.glb] [OUTPUT.glb]
Dependencies: NumPy and Pillow. Coordinates are metres; original glTF X-right Y-up Z-front.
"""
from __future__ import annotations
import copy
import io
from PIL import Image
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parents[1]
BASE = HERE / "art/creatures/living_armor/living_armor_body.glb"
DEST = BASE.with_name("living_armor_assassin.glb")
TAU=2*math.pi
PI=math.pi
P,R,L,V,E,C = range(6)  # plate, binding, leather, empty sockets, sparks, woven veil
# Linear base-color factors. Black leather uses an independent vertex tint from
# the chest X-harness and belt; they share the very same material/texture.
# Bright enough to read in the dark of the keep at fighting distance (28/12): plum cloth, pale straps and
# silver over charcoal leather. At the first values (cloth 0.009) she was one black shape.
RGB = [(0.42,0.43,0.46),(0.55,0.50,0.44),(0.30,0.285,0.285),
       (0.002,0.002,0.003),(0.08,0.32,1.),(0.112,0.046,0.098)]
METAL=[.83,.77,0.,0.,0.,0.]
ROUGH=[.32,.43,.74,1.,.5,.91]
v3=lambda x:np.array(x,dtype=float)
unit=lambda a:a/max(float(np.linalg.norm(a)),1e-12)
def read(path):
    raw=Path(path).read_bytes(); n=struct.unpack_from("<I",raw,12)[0]
    return json.loads(raw[20:20+n]),raw[28+n:]
def access(j,b,k):
    a=j["accessors"][k];vw=j["bufferViews"][a["bufferView"]]
    dim={"MAT4":16,"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1}[a["type"]]
    dt={5126:"<f4",5123:"<u2",5121:"u1",5125:"<u4"}[a["componentType"]]
    return np.frombuffer(b,dt,count=a["count"]*dim,offset=vw.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,dim)

class Atelier:
    def __init__(self,src):
        self.j,self.old=read(src); sk=self.j["skins"][0]
        self.ib=access(self.j,self.old,sk["inverseBindMatrices"])
        self.J={self.j["nodes"][n]["name"]:i for i,n in enumerate(sk["joints"])}
        mats=np.linalg.inv(self.ib.reshape(-1,4,4).transpose(0,2,1))
        self.B={n:mats[i,:3,3].copy() for n,i in self.J.items()}
        self.geos=[[] for _ in range(6)]
    def mesh(self,m,pts,faces,bone,shade=1.,name=""):
        # Keep piece-level continuity, never welding across overlapping metal plates.
        p=np.array(pts,float); faces=np.array(faces,np.int32)
        if len(faces)==0:return
        a,b,c=p[faces].transpose(1,0,2);cross=np.cross(b-a,c-a)
        valid=np.linalg.norm(cross,axis=1)>1e-10;faces=faces[valid];cross=cross[valid]
        used,remap=np.unique(faces,return_inverse=True)
        if len(used)!=len(p):
            p=p[used];faces=remap.reshape(-1,3)
            if not isinstance(bone,(str,dict)) and not callable(bone):bone=[bone[ix] for ix in used]
        normals=np.zeros_like(p)
        for k in range(3): np.add.at(normals,faces[:,k],cross)
        normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
        # A fitted black-leather costume. The seams and grain are deliberately
        # subordinate to broad continuous highlights; no high-contrast dots.
        f1=np.sin(p[:,0]*33+p[:,1]*14+p[:,2]*29)
        f2=np.cos(73*p[:,2]-81*p[:,1]+17*p[:,0])
        highs=np.clip(.90+.055*normals[:,1]+.025*f1+.018*f2,.60,1.07)
        if m==P:
            dark=.21 if "mask base" in name else .65
            colors=np.tile(np.array((dark*.93,dark*.99,dark)),(len(p),1))*highs[:,None]*shade
        elif m==R:
            v=.69 if "rivet" in name or "buckle" in name else .43
            colors=np.tile(np.array((v*1.04,v*.96,v*.86)),(len(p),1))*highs[:,None]*shade
        elif m==L:
            # Vertex colour in linear space (common leather tint shared).
            # The chest cross straps and waist harness stay visibly pale.
            tint=(.60,.53,.46) if any(x in name for x in ("harness","belt","hanger")) else (.134,.141,.145)
            if "glove" in name: tint=(.084,.079,.073)
            if "sleeve" in name or "forearm" in name: tint=(.079,.084,.088)
            if "boot" in name: tint=(.096,.101,.107)
            if "welt" in name or "sole" in name: tint=(.090,.074,.056)
            if "cloak edge" in name: tint=(.74,.68,.62)
            vv=highs*shade
            colors=np.array(tint)[None,:]*vv[:,None]
        elif m==C:
            block=.40 if "lining" in name else .78
            if "hood" in name: block=.71
            if "trousers" in name: block=.91
            if "cloak" in name: block=.74
            if "stitch" in name: block*=1.28
            colors=np.tile(np.array([block*.98,block*.99,block]),(len(p),1))*highs[:,None]*shade
            if "trousers" in name:
                # Charcoal hose under the plum cloak.
                colors*=np.array((.45,1.,.56))
                k=np.exp(-((p[:,1]-.641)/.085)**2)
                crease=.055*np.sin(97*p[:,1]+4.2*np.sin(p[:,2]*31))*k
                colors*=np.clip(.93+crease+.10*normals[:,1],.72,1.04)[:,None]
        else:
            colors=np.ones_like(p)*shade
        tex=np.stack(((p[:,0]+.35*p[:,2])/.42,(p[:,1]+.15*p[:,2])/.42),axis=1)
        if isinstance(bone,str):bones=[{bone:1.}]*len(p)
        elif isinstance(bone,dict):bones=[bone]*len(p)
        elif callable(bone):bones=[bone(pt) for pt in p]
        else:bones=bone
        joints=np.zeros((len(p),4),"u1");weights=np.zeros((len(p),4),"<f4")
        for i,weights_i in enumerate(bones):
            sm=sum(weights_i.values())
            for k,(n,w) in enumerate(weights_i.items()): joints[i,k]=self.J[n]; weights[i,k]=w/sm
        self.geos[m].append((p,normals,tex,colors,joints,weights,faces,name))
    def grid(self,m,rows,bone,inside=None,wrap=False,flip=False,thick=0.,shade=1.,name=""):
        grid=np.array(rows,float); nh,nw,_=grid.shape; pts=grid.reshape(-1,3)
        fs=[]; edges=[]
        pairs=range(nw) if wrap else range(nw-1)
        for i in range(nh-1):
            for j in pairs:
                j1=(j+1)%nw;a=i*nw+j;b=i*nw+j1;c=(i+1)*nw+j1;d=(i+1)*nw+j
                fs.extend(((a,b,c),(a,c,d)))
        if inside is not None:
            a,b,c=fs[len(fs)//2];cen=(pts[a]+pts[b]+pts[c])/3
            if np.dot(np.cross(pts[b]-pts[a],pts[c]-pts[a]),cen-inside)<0: flip=not flip
        if flip: fs=[(a,c,b) for a,b,c in fs]
        self.mesh(m,pts,fs,bone,shade,name)
        if thick<=0:return
        dirs=np.zeros_like(pts)
        for ia,ib,ic in fs:
            no=np.cross(pts[ib]-pts[ia],pts[ic]-pts[ia])
            dirs[[ia,ib,ic]]+=no
        dirs/=np.maximum(np.linalg.norm(dirs,axis=1,keepdims=True),1e-10)
        back=pts-thick*dirs
        # The return lip is actual geometry; do not duplicate the unseen inside wall.
        # Keep only the hood inner wall, whose inside can be seen through the face.
        # The wool already imports double-sided. Only the turned rim has thickness;
        # a redundant coplanar lining would cost triangles and shimmer through.
        paths=[list(range(nw)),list(range((nh-1)*nw,nh*nw))[::-1]]
        if wrap: paths=[v+[v[0]] for v in paths]
        else:paths.extend(([i*nw for i in reversed(range(nh))],[i*nw+nw-1 for i in range(nh)]))
        for path in paths:
            ix=np.array(path); q=np.vstack((pts[ix],back[ix]));k=len(ix); edges=[]
            for i in range(k-1):edges.extend(((i,i+1,k+i+1),(i,k+i+1,k+i)))
            if flip:edges=[(a,c,b) for a,b,c in edges]
            self.mesh(m,q,edges,bone,shade*.86,name)
    def hoop(self,m,bone,rows,n=20,t0=-PI,t1=PI,warp=None,thick=0.,name="",shade=1.,cx=0.):
        closed=abs(t1-t0-TAU)<.001
        angles=np.linspace(t0,t1,n,endpoint=not closed); rings=[]
        for i,(y,rx,rz,cz) in enumerate(rows):
            ring=[]
            for t in angles:
                p=v3((cx+rx*np.sin(t),y,cz+rz*np.cos(t)))
                if warp is not None: p=warp(p,float(t),i,len(rows))
                ring.append(p)
            rings.append(ring)
        self.grid(m,rings,bone,wrap=closed,thick=thick,shade=shade,name=name)
    def tube(self,m,bone,start,end,profiles,ref=(0,0,1),n=12,t0=-PI,t1=PI,warp=None,thick=0.,shade=1.,name=""):
        a,b=v3(start),v3(end); d=unit(b-a); ref=v3(ref); v=unit(ref-d*np.dot(ref,d)); u=np.cross(d,v)
        closed=abs(t1-t0-TAU)<.001
        ang=np.linspace(t0,t1,n,endpoint=not closed); rings=[]
        for i,(t,ru,rv) in enumerate(profiles):
            ring=[]
            for ang_i in ang:
                p=a+t*(b-a)+ru*u*math.sin(ang_i)+rv*v*math.cos(ang_i)
                if warp is not None:p=warp(p,float(ang_i),i,len(profiles))
                ring.append(p)
            rings.append(ring)
        self.grid(m,rings,bone,wrap=closed,thick=thick,shade=shade,name=name)
    def panel(self,m,bone,poly,normal,bulge=.008,bevel=.105,thick=.003,shade=1.,name=""):
        # A forged leaf/polygon: inset rolled edge, unequal raised planes and real rim thickness.
        p=np.array(poly,float); no=unit(v3(normal));center=np.mean(p,axis=0)
        if np.dot(np.sum(np.cross(p-center,np.roll(p,-1,axis=0)-center),axis=0),no)<0:p=p[::-1]
        q=center+(p-center)*(1.-bevel)+no*max(bulge*.35,.002); top=center+no*bulge
        if name in ("hinge rivet","temple rivet","tasset rivet","recessed cheek vent","recessed spark","chin chasing","bracer pin"):
            vv=np.vstack((p,top));k=len(p)
            self.mesh(m,vv,[(i,(i+1)%k,k) for i in range(k)],bone,shade,name)
            return
        self.grid(m,[p,q],bone,wrap=True,shade=shade,name=name)
        verts=np.vstack((q,top));n=len(p);self.mesh(m,verts,[(i,(i+1)%n,n) for i in range(n)],bone,shade,name)
        self.grid(m,[p-no*thick,p],bone,wrap=True,shade=shade*.82,name=name)
    def bead(self,m,bone,a,b,radius=.0022,n=5,shade=1.,name="rolled edge"):
        self.tube(m,bone,a,b,[(0.,radius*.86,radius*.86),(1.,radius*.86,radius*.86)],ref=(0,1,0) if abs(unit(v3(b)-a)[1])<.88 else (1,0,0),n=n,shade=shade,name=name)
    def stitch(self,m,bone,pts,radius=.0022,shade=1.,name="seam"):
        for a,b in zip(pts,pts[1:]): self.bead(m,bone,v3(a),v3(b),radius,n=5,shade=shade,name=name)
    def export(self,out):
        j=copy.deepcopy(self.j);j["accessors"]=[];j["bufferViews"]=[];raw=bytearray()
        def put(a,typ,comp,norm=False,ext=False):
            while len(raw)%4:raw.append(0)
            start=len(raw);p=np.ascontiguousarray(a).tobytes();raw.extend(p)
            vi=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":start,"byteLength":len(p)})
            acc={"bufferView":vi,"componentType":comp,"count":len(a),"type":typ}
            if norm:acc["normalized"]=True
            if ext:acc.update(min=np.min(a,axis=0).tolist(),max=np.max(a,axis=0).tolist())
            j["accessors"].append(acc);return len(j["accessors"])-1
        j["skins"][0]["inverseBindMatrices"]=put(self.ib.astype("<f4"),"MAT4",5126)
        prim=[]
        for mi,parts in enumerate(self.geos):
            pp,nn,tt,cc,jj,ww,ff,_=zip(*parts);off=np.cumsum([0]+[len(a) for a in pp[:-1]])
            pos=np.concatenate(pp);normal=np.concatenate(nn);uv=np.concatenate(tt)
            color=np.concatenate(cc);joints=np.concatenate(jj);weights=np.concatenate(ww)
            faces=np.concatenate([f+k for f,k in zip(ff,off)])
            if mi in (P,R,L,C):
                a,b,c=pos[faces].transpose(1,0,2);fn=np.cross(b-a,c-a)
                major=np.argmax(abs(fn),axis=1)
                sign=(fn[np.arange(len(fn)),major]<0).astype(int)
                keys,inv=np.unique(faces*6+(2*major+sign)[:,None],return_inverse=True)
                ids=keys//6;choice=(keys%6)//2;sg=np.where(keys%2,-1.,1.)
                pos,normal,color,joints,weights=(z[ids] for z in (pos,normal,color,joints,weights))
                across=(choice+1)%3;up=(choice+2)%3;ixyz=np.arange(len(ids))
                uv=np.column_stack((pos[ixyz,across]*sg,pos[ixyz,up]))/(.60 if mi in (P,R) else .19)
                faces=inv.reshape(-1,3)
            if len(pos)>65535:raise ValueError("Primitive exceeds portable 16-bit index limit")
            ix=faces.reshape(-1).astype("<u2")
            c=color.clip(0,1);c=np.column_stack((c,np.ones(len(c))))
            attrs=dict(POSITION=put(pos.astype("<f4"),"VEC3",5126,ext=True),
                       NORMAL=put(normal.astype("<f4"),"VEC3",5126),
                       TEXCOORD_0=put(uv.astype("<f4"),"VEC2",5126),
                       COLOR_0=put((c*255).round().astype("u1"),"VEC4",5121,True),
                       JOINTS_0=put(joints,"VEC4",5121),
                       WEIGHTS_0=put(weights.astype("<f4"),"VEC4",5126))
            prim.append(dict(attributes=attrs,indices=put(ix,"SCALAR",5123),material=mi))
            pm=j["materials"][mi]["pbrMetallicRoughness"]
            pm.update(baseColorFactor=[*RGB[mi],1.],metallicFactor=METAL[mi],roughnessFactor=ROUGH[mi])
        # All eight generated maps are native embedded tile textures, no borrowed art.
        # A set of 256x256 maps per fabric type (normal, packed roughness and albedo) is enough
        # for close-up pore detail; world scale is 19 cm/tile. Repeat wraps remain exact.
        size=256
        def attribute(data):
            while len(raw)%4:raw.append(0)
            v=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":len(raw),"byteLength":len(data)})
            raw.extend(data);return v
        def tile(rgb,label):
            buf=io.BytesIO();Image.fromarray(np.clip(rgb,0,255).astype("u1"),"RGB").save(buf,format="PNG",compress_level=9)
            k=len(j["images"]);j["images"].append({"name":label,"mimeType":"image/png","bufferView":attribute(buf.getvalue())})
            t=len(j["textures"]);j["textures"].append({"name":label,"sampler":0,"source":k});return t
        j["images"]=[];j["textures"]=[];j["samplers"]=[{"wrapS":10497,"wrapT":10497,"magFilter":9729,"minFilter":9987}]
        y,x=np.mgrid[:size,:size]/size; tau=2*math.pi
        def wave(a,b,c=0):return np.sin(tau*(a*x+b*y)+c)
        def noise(nx,ny,seed):
            rr=np.random.default_rng(seed).uniform(-1,1,(ny,nx));u=x*nx;v=y*ny
            p=np.floor(u).astype(int);q=np.floor(v).astype(int);a=u-p;b=v-q
            a=a*a*(3-2*a);b=b*b*(3-2*b)
            return ((1-a)*(1-b)*rr[q%ny,p%nx]+a*(1-b)*rr[q%ny,(p+1)%nx]+
                    (1-a)*b*rr[(q+1)%ny,p%nx]+a*b*rr[(q+1)%ny,(p+1)%nx])
        def pebble(seed):
            # Periodic cellular fields. Vary each pore's outline and spacing.
            n=38;xx=x*n;yy=y*n;ix=np.floor(xx).astype(int);iy=np.floor(yy).astype(int)
            rng=np.random.default_rng(seed);cx=rng.uniform(.12,.88,(n,n));cy=rng.uniform(.12,.88,(n,n))
            d1=np.full_like(x,1e4);d2=d1.copy()
            for sx in (-1,0,1):
                for sy in (-1,0,1):
                    a=ix+sx;b=iy+sy
                    dx=xx-a-cx[b%n,a%n];dy=yy-b-cy[b%n,a%n];d=dx*dx+dy*dy
                    old=d1;d1=np.minimum(d1,d);d2=np.minimum(d2,np.maximum(old,d))
            return 1-np.exp(-np.clip((d2-d1)*2.8,0.,4.))

        for mi in (L,C):
            if mi==L:
                # Multi-frequency irregular natural pebble grain, amplitude less than
                # a real seam. The normal slope is moderate and roughness remains satin.
                cells=pebble(83);cloud=noise(11,13,41);micro=noise(91,97,13);medium=noise(29,31,57)
                h=.084*cells+.024*medium+.014*micro+.026*cloud
                rough=np.clip(.64-.078*cells+.058*cloud+.034*micro,.49,.81)
                luminance=np.clip(.952+.031*cloud+.020*medium+.015*micro-.038*(1-cells),.852,.997)
                amplitude=.51
            else:
                # Subtle warp/weft crossing, irregular tension and soft low
                # frequency variation. No broad stripes printed on the garment.
                t1=noise(7,11,71);t2=noise(13,7,29)
                j1=.5+.5*wave(73,0,.25*t1)
                j2=.5+.5*wave(0,67,.19*t2)
                weave=.5+.5*wave(36,33,.12*t1)
                h=.034*(j1*(.61+.39*weave)+j2*(1.-.38*weave))+.020*noise(29,23,61)+.024*noise(8,9,18)
                rough=np.clip(.89+.025*weave+.027*noise(23,21,7),.82,.97)
                luminance=np.clip(.961+.025*noise(12,13,79)-.016*weave+.011*noise(31,39,27),.898,.997)
                amplitude=.29
            gx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*amplitude*2.6
            gy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*amplitude*2.6
            nrm=np.stack((-gx,-gy,np.ones_like(h)),axis=-1);nrm/=np.linalg.norm(nrm,axis=-1,keepdims=True)
            norm=tile((.5*nrm+.5)*255,("Leather" if mi==L else "Cloak")+"FineNormal")
            packed=tile(np.stack((np.ones_like(h),rough,np.ones_like(h)),axis=-1)*255,("Leather" if mi==L else "Cloak")+"Roughness")
            basecolor=tile(np.stack((luminance,luminance,luminance),axis=-1)*255,("Leather" if mi==L else "Cloak")+"SubtleAlbedo")

            mat=j["materials"][mi];mat["normalTexture"]={"index":norm,"scale":.8 if mi==L else .65}
            mat["pbrMetallicRoughness"].update(roughnessFactor=1.,metallicRoughnessTexture={"index":packed},baseColorTexture={"index":basecolor})
            mat.setdefault("extensions",{})["KHR_materials_specular"]={"specularFactor":.39 if mi==L else .18}
        # Matte blackened iron under a rubbed central brow/edge. A single
        # authored iron normal+roughness pair is shared by plate and buckle.
        # Fine etched wear (not the town's coarse plaster pattern).
        grain=.36*wave(71,5,.2)+.22*wave(103,-11,1.5)+.47*noise(51,67,37)+.27*noise(97,81,63)
        h=.014*grain+.022*wave(13,17,1)
        gx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.65
        gy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.65
        norm=np.stack((-gx,-gy,np.ones_like(h)),axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
        a=tile((.5*norm+.5)*255,"BlackenedIronFineNormal")
        r0=np.clip(.36+.057*noise(15,13,52)+.029*np.sin(grain),.26,.49)
        r=tile(np.stack((np.ones_like(h),r0,np.ones_like(h)),axis=-1)*255,"BlackenedIronRoughness")
        for mi in (P,R):
            j["materials"][mi]["normalTexture"]={"index":a,"scale":.58}
            j["materials"][mi]["pbrMetallicRoughness"].update(roughnessFactor=1.,metallicRoughnessTexture={"index":r})
        j["meshes"]=[dict(name="BlackMantle",primitives=prim)]
        # Object node stays LivingArmor; animations / script paths and bone names remain unchanged.
        j["asset"]["generator"]="Ascendancy • Black Mantle • original shell and materials"
        while len(raw)%4:raw.append(0)
        j["buffers"]=[dict(byteLength=len(raw))]
        st=json.dumps(j,separators=(",",":"),ensure_ascii=True).encode();st+=b" "*((-len(st))%4)
        out.parent.mkdir(parents=True,exist_ok=True);out.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(st)+len(raw))+struct.pack("<I4s",len(st),b"JSON")+st+struct.pack("<I4s",len(raw),b"BIN\0")+raw)
        counts=[sum(len(piece[6]) for piece in parts) for parts in self.geos]
        print("Black Mantle",sum(counts),"triangles",counts,len(out.read_bytes()),"bytes")

def interp(values, x):
    """Smooth monotonic piecewise cubic interpolation of a tailored profile."""
    arr=np.array(values,float);a=arr[:,0];v=arr[:,1:]
    tangent=np.empty_like(v)
    sl=np.diff(v,axis=0)/np.diff(a)[:,None]
    tangent[0]=sl[0];tangent[-1]=sl[-1]
    for i in range(1,len(a)-1):
        q,p=sl[i-1],sl[i];good=q*p>0.
        tangent[i]=np.where(good,2*q*p/np.where(abs(q+p)>1e-12,q+p,1),0.)
    i=max(0,min(len(a)-2,int(np.searchsorted(a,x)-1)))
    dt=a[i+1]-a[i];t=np.clip((x-a[i])/dt,0,1)
    return (2*t**3-3*t*t+1)*v[i]+(t**3-2*t*t+t)*dt*tangent[i]+(-2*t**3+3*t*t)*v[i+1]+(t**3-t*t)*dt*tangent[i+1]

def mix_weights(*parts):
    total={}
    for weights,factor in parts:
        for name,w in weights.items(): total[name]=total.get(name,0.)+float(factor*w)
    keep=sorted(((n,q)for n,q in total.items()if q>1e-6),key=lambda z:-z[1])[:4]
    sm=sum(v for _,v in keep);return dict((n,v/sm)for n,v in keep)

def body_weight(p):
    y=float(p[1]);a=[(.96,"pelvis"),(1.077,"spine_01"),(1.185,"spine_02"),(1.385,"spine_03")]
    if y<a[0][0]:return {a[0][1]:1.}
    for (x,b),(xx,c) in zip(a,a[1:]):
        if y<=xx:
            t=(y-x)/(xx-x);return {b:1.-t,c:t}
    return {"spine_03":1.}

def shoulder_weight(p):
    x,y,z=p;s="l" if x>0 else "r"
    t=np.clip((1.52-y)/.17,0,1);outer=np.clip((abs(x)-.075)/.19,0.,1.)
    # Keep the cape independent of the elbow. Only the shoulder cape nearest the
    # humeral joint follows the clavicle, so a dart or stab doesn't pull a sleeve.
    h=outer**1.23*.83
    return mix_weights(({"spine_03":1},1.-outer*.17-h),({"clavicle_"+s:1},outer*.17),({"upperarm_"+s:1},h))

def rounded_strip(g,idx,rows,weights,inside,shade=1.,name='',thickness=.002,edges=True):
    q=np.array(rows,float);g.grid(idx,q,weights,inside=inside,thick=thickness,shade=shade,name=name)
    if not edges:return
    # Discreet bevel stitch/turned edges: relief, not unrelated metal piping.
    for k in (0,q.shape[1]-2):
        qside=np.array([q[:,k],q[:,k]*.28+q[:,k+1]*.72]).transpose(1,0,2)
        normal=np.array(qside)-v3(inside);normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-8)
        qside+=normal*.0012
        g.grid(idx,qside,weights,inside=inside,shade=shade*.76,name=name+" seam")

def hood(g):
    b="Head"
    inner=[(0,0,1.526,.066),(.15,.064,1.535,.093),(.30,.099,1.576,.106),(.43,.107,1.643,.107),(.57,.098,1.716,.116),(.72,.075,1.767,.125),(.85,.043,1.797,.133),(1,0,1.810,.134)]
    outer=[(0,0,1.500,.048),(.15,.099,1.514,.082),(.30,.127,1.557,.089),(.43,.120,1.643,.086),(.57,.117,1.726,.090),(.72,.082,1.800,.102),(.85,.043,1.854,.099),(.955,.0128,1.886,.080),(1,0,1.890,.076)]
    # Mirrored meridian from the throat to the pointed crown, then back down
    # to the throat on the other cheek. More vertices around the turned aperture.
    us=np.r_[np.linspace(0,1,22,endpoint=False),np.linspace(1,0,22,endpoint=False)]
    signs=np.r_[np.ones(22),-np.ones(22)]
    mouth=[];skirt=[]
    for u,s in zip(us,signs):
        p=interp(inner,u);p[0]*=s;mouth.append(p)
        p=interp(outer,u);p[0]*=s;skirt.append(p)
    mouth=np.array(mouth);skirt=np.array(skirt)
    for arr in (mouth,skirt):
        q=np.exp(-((arr[:,1]-1.618)/.048)**2)*np.clip((-arr[:,0]-.030)/.076,0,1)
        arr[:,0]*=(1.-.205*q)
        arr[:,2]-=.043*q
    c=v3((0,1.700,-.035))
    # A real dark rolled edge tucked back at the opening reveals the mask
    # suspended inside a hollow. The long outside seam lifts to the peak.
    q1=mouth.copy();q1[:,0]*=.953;q1[:,2]-=.017
    q2=mouth*.72+skirt*.28;q2[:,2]+=.0026
    q3=mouth*.28+skirt*.72;q3[:,2]+=.0029
    def hoodw(p):
        f=np.clip((1.576-p[1])/.070,0.,1.)
        return mix_weights(({"Head":1},1.-f),({"neck_01":1},f*.72),({"spine_03":1},f*.28))
    g.grid(C,[q1,mouth,q2,q3,skirt],hoodw,wrap=True,inside=c,shade=.78,name="hood turned opening")
    # Folded lip slightly polished at its outer turn; a fine dark seam strip
    # shares the actual edge and follows the neck when the head bows.
    ridge0=mouth*.60+skirt*.40;ridge1=mouth*.55+skirt*.45;ridge2=mouth*.50+skirt*.50
    for k,ring in enumerate((ridge0,ridge1,ridge2)):
        ring[:,2]+=.0033+(.0009 if k==1 else .0)
    g.grid(C,[ridge0,ridge1,ridge2],hoodw,wrap=True,inside=c,shade=.75,name="hood folded lip stitch")

    hoodrows=[]
    # A rear cap built over the skull volume. A high apex slopes softly back,
    # instead of forming a conical helmet or a bulb with a seam in the middle.
    profile=[(0,1.,1.,.100,0.),(.12,1.02,1.003,.062,.002),(.26,1.04,.995,.019,-.002),
             (.43,1.025,.94,-.036,-.009),(.58,.97,.84,-.078,-.026),
             (.74,.79,.69,-.117,-.039),(.87,.53,.50,-.138,-.053),
             (.96,.23,.26,-.151,-.070),(1,.055,.07,-.162,-.079)]
    for f,rx,ry,z,dy in profile:
        row=[]
        for i,(u,s) in enumerate(zip(us,signs)):
            p=skirt[i].copy()
            # Deep crown shadows on the sides, shaped tension folds around cheeks
            # and throat. A small intentional offset keeps the seam handmade.
            lobes=.0046*np.sin(7*PI*u+3.4*f)*np.sin(PI*f)**.7
            fold=(.0115*np.sin(4.5*PI*u-f)+.0047*np.sin(10.7*PI*u-4.0*f))*np.exp(-((u-.21)/.22)**2)*np.sin(PI*f)
            p[0]=s*(abs(p[0])*rx*(1.-.04*np.sin(PI*f))+lobes*abs(np.sin(PI*u))+fold)
            p[1]=1.698+(p[1]-1.698)*ry+dy+.0056*np.cos(6.4*PI*u+.5*f)*np.sin(PI*f)
            p[2]=z+(p[2]-.100)*np.exp(-4*f)+.005*np.cos(6.3*PI*u+.2*f)*np.sin(PI*f)
            if f==0:p=skirt[i]
            row.append(p)
        hoodrows.append(np.array(row))
    g.grid(C,hoodrows,hoodw,wrap=True,inside=c,shade=.95,name="hood crown and swept folds")
    cap=hoodrows[-1];cen=cap.mean(0);pts=np.vstack((cap,cen+v3((0,0,-.003))))
    fs=[(i,(i+1)%len(cap),len(cap))for i in range(len(cap))]
    if np.cross(pts[fs[0][1]]-pts[fs[0][0]],pts[fs[0][2]]-pts[fs[0][0]])[2]>0:fs=[(a,c,b)for a,b,c in fs]
    g.mesh(C,pts,fs,b,shade=.98,name="hood nape crown closure")
    # Crown seam relief in the directions of the cloth, not a detached tube.
    ridge=np.array([r[22]for r in hoodrows[:-1]])
    seam=[]
    for point in ridge:seam.append([point+[-.0027,.0014,0],point+[0,.0025,0],point+[.0027,.0014,0]])
    g.grid(C,seam,b,shade=.80,name="hood crown sewn seam")
    # Deep opening has a dark fabric facing to the skull: never show a fabricated face.
    deep=mouth.copy();deep[:,0]*=.71;deep[:,1]=1.674+(deep[:,1]-1.674)*.82;deep[:,2]-=.076
    g.grid(V,[q1,deep],hoodw,wrap=True,inside=c,shade=.85,name="hood deep lining")
    g.hoop(V,b,[(1.548,.042,.043,-.004),(1.604,.057,.066,.005),(1.704,.081,.078,.001),
                (1.774,.066,.071,-.005),(1.806,.030,.034,-.006)],n=18,name="face inner void")

def black_mask(g):
    b="Head";inside=(0,1.682,.018)
    # A slim shield-like blackened steel visor, cut from a single folded surface.
    # Small chased metallic edges catch the reference photograph's silver flash.
    def chin(x,u):
        ax=abs(x)
        return 1.571+.071*u**1.2
    def top(u):
        return 1.793-.027*u**1.7
    def surf(s,u,y,extra=0):
        x=s*.082*u
        z=.103+.016*np.exp(-(u/.18)**1.35)-.054*u**1.9-.014*(abs(y-1.706)/.134)**1.28
        # cheek planes and long vertical central keel.
        z+=.0065*np.exp(-((u-.38)/.18)**2)*np.sin(np.clip((y-1.61)/.13,0,1)*PI)
        return v3((x,y,z+extra))
    us=np.linspace(0,1,22)
    vs=[0,.07,.18,.28,.37,.46,.54,.59,.63,.70,.77,.90,1.]
    for s in (-1,1):
        def pt(u,v):
            low=chin(s*.082*u,u);high=top(u);return surf(s,u,low+(high-low)*v)
        q=np.array([[pt(u,v)for u in us]for v in vs]);faces=[];w=len(us)
        # Eye aperture physically cut across the upper cheek. The inset eye
        # uses the same emissive material and gameplay awakening as the warrior.
        for i in range(len(vs)-1):
            for j in range(w-1):
                vm=(vs[i]+vs[i+1])/2.;um=(us[j]+us[j+1])/2.
                slit=(i in (8,9) and .20<um<.76 and abs(vm-(.69+.085*um))<.065)
                pores=(i==5 and .72<um<.82) or (i==3 and .65<um<.70)
                if slit or pores:continue
                a=i*w+j;faces.extend(((a,a+w,a+w+1),(a,a+w+1,a+1)))
        if s>0:faces=[(a,c,b)for a,b,c in faces]
        g.mesh(P,q.reshape(-1,3),faces,b,.83,"mask base")
        # Recessed bright blue eye: narrow, shadowed; wakes from the same material.
        eye=[]
        for v in (0.,.34,1.):
            row=[]
            for u in np.linspace(.24,.75,12):
                yy=chin(0,u)+(top(u)-chin(0,u))*(.655+.085*u)+(.006+.0032*np.sin(PI*(u-.24)/.51))*v
                row.append(surf(s,u,yy,-.0055))
            eye.append(row)
        g.grid(E,eye,b,inside=inside,shade=1.,name="inset living eye")
        # Formed cheek blades taper away from the long crest, geometrical accents,
        # not a foreground bright full-face helmet.
        for k,start in enumerate([.16,.37,.54]):
            row=[]
            for f in (0,.15,.36,.64,.84,1.):
                uu=start+.21*f
                y=1.645+.018*k+.052*f-.005*f*f
                wd=.010+.016*np.sin(PI*f)
                row.append([surf(s,uu+u*wd,y-u*.0022,.0025+.0047*(1-abs(u)))for u in (-1,-.45,0,.45,1)])
            g.grid(P,row,b,inside=inside,shade=.96+.08*k,name="mask chased cheek edge")
        # Short pressed brow cap pairs catch a little cold light exactly
        # above the eye; an etched narrow pattern remains blackened metal.
        cap=[]
        for f in (0,.16,.42,.68,.86,1.):
            u=.044+.31*f;y=1.783-.018*f+.008*np.sin(PI*f)
            width=.005+.008*np.sin(PI*f)
            cap.append([surf(s,u+j*.021,y+j*width,.0028+.005*(1-j*j))for j in (-1,-.5,0,.5,1)])
        g.grid(P,cap,b,inside=inside,shade=1.25,name="mask short stamped brow")
        # Small raised forehead wings. No copied motif; two dark ridges guiding
        # reflected light toward the crown point and framing the aperture.
        for k in (0,1):
            rr=[]
            for f in (0,.19,.42,.72,1.):
                u=.025+(.35+.20*k)*f;y=1.792-.028*f+.009*k*np.sin(f*PI)
                rr.append([surf(s,u,y-.007*(1-f)+.002,.0014),surf(s,u,y,.007*(1-.42*f)),surf(s,u+.022,y+.004,.001)])
            g.grid(P,rr,b,inside=inside,shade=1.52,name="mask chased brow crest")
    # Long straight folded nose-crest through the center of the mask.
    ridge=[]
    for y,width in [(1.576,.002),(1.60,.008),(1.653,.010),(1.70,.013),(1.749,.012),(1.786,.009),(1.794,.0018)]:
        p=surf(1,0,y,0);ridge.append([p+[-width,0,-.0004],p+[0,0,.0043],p+[width,0,-.0004]])
    g.grid(P,ridge,b,inside=inside,shade=.83,name="mask folded nose ridge")

def neck(g):
    def w(p):
        y=p[1];a=np.clip((y-1.451)/.065,0,1);h=np.clip((y-1.53)/.072,0,1)
        return mix_weights(({"spine_03":1},1-a),({"neck_01":1},a*(1-h)),({"Head":1},a*h))
    def nape(p,t,i,n):
        f=i/(n-1)
        p[1]+=.006*np.sin(2*t-.63)+.010*np.sin(t+.2*i)*(1-f)
        p[2]+=.0025*np.cos(3*t+i*.8);return p
    g.hoop(C,w,[(1.447,.112,.076,-.028),(1.476,.113,.085,-.028),(1.515,.106,.087,-.026),
                (1.533,.096,.084,-.025),(1.570,.089,.081,-.021),(1.614,.063,.062,-.018)],n=30,warp=nape,shade=.94,name="hood high neck lining")
    # Two broad wrap folds gathered toward the sternum, visible just underneath the hood.
    for k in range(3):
        yy=1.498+.021*k
        def fold(p,t,i,n):
            p[1]+=.011*np.sin(2*t+k*.6)+.012*(max(0,np.cos(t))-.4)*(.6+k*.08)
            p[2]+=.003*np.sin(5*t+k*.3)
            return p
        g.hoop(C,w,[(yy,.113-.005*k,.09-.002*k,-.024),(yy+.011,.119-.005*k,.094-.003*k,-.02),
                     (yy+.023,.108-.005*k,.088-.003*k,-.023)],n=27,warp=fold,shade=.87+.055*k,name="gathered hood neck fold")

TORSO_PROFILE=[(.927,.132,.099,-.032),(.990,.148,.111,-.028),(1.04,.144,.113,-.026),
               (1.10,.131,.103,-.023),(1.16,.142,.109,-.020),(1.23,.160,.119,-.017),
               (1.31,.174,.126,-.016),(1.38,.183,.130,-.014),(1.435,.181,.113,-.022),
               (1.477,.151,.095,-.026),(1.496,.092,.069,-.026)]
def torso_pos(y,t,offset=0.):
    w,d,center=interp(TORSO_PROFILE,y)
    front=max(0.,np.cos(t));side=abs(np.sin(t))
    # Folded leather tension reading across the dark rib cage: broad creases
    # linked to the central seam, not unrelated stripes of sheet metal.
    f=np.clip((y-1.10)/.30,0,1)
    central=.009*np.exp(-(np.sin(t)/.26)**2)*front
    ribs=.0055*np.cos(11*t+1.7*y)*np.sin(PI*f)**.6*front
    horizontal=.0033*np.sin(49*(y-1.07)-3.5*side)*np.sin(PI*f)**2*front
    return v3(((w+offset)*np.sin(t),y,center+(d+offset+central+ribs+horizontal)*np.cos(t)))

def chest(g):
    # Fitted hollow doublet: fully wrapped and sculpted, no human anatomy.
    ystep=np.linspace(.950,1.494,23);angles=np.linspace(-PI,PI,38,endpoint=False)
    rows=[np.array([torso_pos(y,t,0)for t in angles])for y in ystep]
    g.grid(L,rows,body_weight,wrap=True,inside=(0,1.23,-.025),shade=.89,name="black tailored doublet")
    # Six converging pairs of pressed chevrons follow the actual fitted
    # surface, creating dark shallow gussets and slight reflective ridge.
    for i in range(5):
        h=1.161+i*.054
        for s in (-1,1):
            r=[]
            for f in (0,.11,.28,.50,.73,.9,1.):
                t=s*(.037+.47*f)
                y=h+.037*f-.010*np.sin(PI*f)
                # A broad low diamond, bevelled panel. Fades towards the outer ribs.
                width=.011-.005*f;off=.0035*np.sin(PI*f)**.7+.0012
                r.append([torso_pos(y-width,t,offset=.0013),torso_pos(y-.001,t,offset=off+.002),torso_pos(y+width,t,offset=.0018)])
            g.grid(L,r,body_weight,inside=(0,1.24,0),shade=.62+.026*i,name="tucked chevron seam")
    # Long central welt into the chest apex. The center is leather, not a metal
    # spine; it catches a restrained sheen at the seam edge.
    seam=[]
    for y in np.linspace(1.124,1.447,24):
        seam.append([torso_pos(y,t,o)for t,o in [(-.034,.0016),(0,.0053),(.034,.0016)]])
    g.grid(L,seam,body_weight,inside=(0,1.29,0),shade=.72,name="black center welt")
    # Side/princess seam from the gusset under the clavicle to the belt.
    for s in (-1,1):
        for front in (1,-1):
            rr=[]
            dreg=np.linspace(1.110,1.455,18)
            for y in dreg:
                f=np.clip((y-1.11)/.345,0,1)
                t=s*(.68+.31*f-.12*np.sin(f*PI)) if front==1 else PI+s*(.54+.31*f)
                rr.append([torso_pos(y,t+v,o)for v,o in [(-.035,.001),(-.013,.0037),(.022,.001)]])
            g.grid(L,rr,body_weight,inside=(0,1.26,-.02),shade=.73,name="side tailoring welt")
    # The obvious X across the chest, as in the supplied image. Actual broad
    # brown leather bands follow the surface with underpass and overpass.
    for s in (-1,1):
        rr=[]
        for f in np.linspace(0,1,24):
            a=s*(-1.07+2.15*f)
            y=1.288+.174*f+.021*np.sin(PI*f)
            crosslift=.011*np.exp(-((f-.48)/.16)**2) if s==1 else 0.
            forwad=.009+.0035*np.sin(PI*f)+crosslift
            row=[]
            for u in (-1,-.86,-.54,0,.54,.86,1):
                # width approximates 48mm at the middle of the chest.
                t=a+s*u*.108
                yy=y-u*.021
                off=forwad+.0029*(1-abs(u))+.0016*np.exp(-((abs(u)-.86)/.12)**2)
                row.append(torso_pos(yy,t,off))
            rr.append(row)
        rounded_strip(g,L,rr,body_weight,(0,1.29,0),shade=.84,name="crossing chest harness",thickness=.0031)
        # Tiny insets of thread follow the turned edges. Stitches are darkened
        # relief and evenly spaced on physically plausible leather, not studs.
        q=np.array(rr)
        for i in range(1,len(q)-2,2):
            for j in (1,5):
                a=q[i,j];bb=q[i+1,j];direction=unit(bb-a)
                extra=unit(a-v3((0,a[1],-.02)))*.0014
                g.bead(L,body_weight,a+extra,a+extra+.0050*direction,.00085,n=4,shade=1.15,name="harness edge stitch")
    # Rear anchoring of the waist harness is minimal under the real cape.
    for s in (-1,1):
        q=[]
        for f in (0,.18,.37,.64,1):
            t=PI+s*(.45-.73*f);y=1.265+.20*f
            q.append([torso_pos(y-u*.017,t+s*.105*u,.008+.002*(1-u*u))for u in (-1,-.70,0,.70,1)])
        rounded_strip(g,L,q,body_weight,(0,1.30,-.02),shade=.71,name="rear harness",thickness=.002,edges=False)

def belt(g):
    def band_pos(t,y,offset=0.):
        w,d,cz=interp(TORSO_PROFILE,y)
        front=np.cos(t)
        return v3(((w+.009+offset)*np.sin(t),
                   y+.010*np.sin(2*t)+.006*front,
                   cz+(d+.010+offset)*front))
    def belt_weight(p):return mix_weights(({"pelvis":1.},.82),({"spine_01":1.},.18))
    angles=np.linspace(-PI,PI,40,endpoint=False)
    core=[]
    for j,y in enumerate([1.012,1.019,1.073,1.129,1.154]):
        core.append([band_pos(t,y,.002*np.sin(j/6*PI)) for t in angles])
    g.grid(L,core,belt_weight,inside=(0,1.077,0),wrap=True,shade=.61,name="wide belt foundation")
    # Two straps embracing the wide leather corset. The central buckles are
    # separate closed oval rectangular forgings with real holes and tongues.
    for k,base_y in enumerate([1.050,1.116]):
        rr=[]
        for f in np.linspace(0,1,25):
            t=-PI+.12+f*(TAU-.21)
            yy=base_y+.006*np.sin(t)+.004*np.sin(3*t+.5*k)
            rr.append([band_pos(t,yy+u*.0245,.007+.003*np.cos(PI*u*.5))for u in (-1,-.86,-.55,0,.55,.86,1)])
        rounded_strip(g,L,rr,belt_weight,(0,base_y,0),shade=.91,name="rolled belt strap",thickness=.0032)
        # The actual buckle is not a painted rectangle; bevelled bent metal with a
        # hollow center. Position supported just above the leather outer face.
        cy=base_y+.012;cx=-.024-.008*k;cz=band_pos(0.,cy,.014)[2]+.002
        w=.025;h=.021
        shape=[(-w+.005,-h),(w-.005,-h),(w,-h+.006),(w,h-.006),(w-.005,h),(-w+.005,h),(-w,h-.006),(-w,-h+.006)]
        for (x,y),(xx,yy) in zip(shape,shape[1:]+shape[:1]):
            g.bead(R,belt_weight,v3((cx+x,cy+y,cz)),v3((cx+xx,cy+yy,cz)),.0039,n=7,shade=.84,name="aged belt buckle")
        g.bead(R,belt_weight,v3((cx+w*.75,cy+.000,cz-.0008)),v3((cx-w*.75,cy+.003,cz+.0036)),.0023,n=6,shade=.76,name="buckle tongue")
        # Counter-folded leather keeper with belt end continuing below.
        for x in [cx-.061,cx-.051]:
            q=[band_pos(-.36+x,cy+v,.0095)for v in (-.022,.022)]
            g.bead(L,belt_weight,q[0],q[1],.0021,n=5,shade=.77,name="belt keeper edge")
        for i in range(4):
            t=-.55-i*.12;c=band_pos(t,base_y,.0090);n=unit(v3((c[0],.005,c[2]+.025)))
            d=unit(np.cross((0,1,0),n))
            # Embossed indentation of each pin hole; tiny dark leather circles.
            pts=[c+.0023*(d*np.cos(a)+v3((0,1,0))*np.sin(a))for a in np.linspace(0,TAU,7,endpoint=False)]
            p=np.vstack((pts,c+n*.0005));faces=[(i,(i+1)%len(pts),len(pts))for i in range(len(pts))]
            if np.dot(np.cross(p[1]-p[0],p[len(pts)]-p[0]),n)<0:faces=[(a,c,b)for a,b,c in faces]
            g.mesh(V,p,faces,belt_weight,.6,"punched leather hole")

def tunic(g):
    # Separate two short skirt-panels in the waist construction, fitted at belt
    # and diagonally cut near the thighs. The reference's lower chevron is
    # geometry, not a white triangular decoration.
    for s,side in ((1,"l"),(-1,"r")):
        def weights(p):
            t=np.clip((1.033-p[1])/.255,0.,1.)
            return mix_weights(({"pelvis":1},1-t),({"thigh_"+side:1},t))
        def p(f,u):
            # Front goes from center to hip; at u > .64, the side rounds
            # to the back. A center vent opens as the existing legs stride.
            x_top,z_top=interp([(0.,.000,.091),(.16,.050,.101),(.35,.094,.087),(.56,.140,.050),(.72,.150,.010),(1.,.097,-.104)],u)
            x_bot,z_bot=interp([(0.,.007,.089),(.15,.055,.094),(.37,.127,.096),(.59,.183,.065),
                               (.76,.197,-.018),(1.,.113,-.119)],u)
            if side=="r":
                x_bot*=.94+.06*(1-u)
            # The central leaf is longer and forms the reference's long
            # V-point underneath the belt. Asymmetric underlap is subtle.
            top_y=1.038+.005*np.sin(2*PI*u)
            bot_y=.741+.106*u**.84+.008*np.sin(PI*u)
            y=top_y+(bot_y-top_y)*f
            x=x_top+(x_bot-x_top)*f
            z=z_top+(z_bot-z_top)*f
            folds=(.004+.010*f)*np.sin(4.4*PI*u+.4*f)+.0032*np.sin(8.1*PI*u+1.8*f)*np.sin(PI*f)
            x+=folds*np.sin(PI*u);z+=folds*np.cos(PI*u)
            z+=(.005 if side=="l" else 0.)*np.exp(-(u/.17)**2)
            if side=='r':
                z-=.009*np.exp(-((u-.19)/.16)**2)*f
                # The dagger is close to the right hip in *the original*
                # Sword_Idle_Free, shield recoil and wind-up. Give that fitted
                # leather coat a shallow inset around the real path, not a
                # hole in the front or an animated movement change.
                tuck=.030*np.exp(-((x-.168)/.064)**2-((y-.853)/.086)**2)
                w,d,cz=interp([(.70,.066,.076,-.034),(.79,.072,.083,-.034),
                               (.873,.071,.079,-.035),(.948,.065,.072,-.037)],np.clip(y,.70,.948))
                outer=.0906+w*np.sqrt(max(0.,1.-((z-cz)/d)**2))
                x=max(x-tuck,min(x,outer+.0045) if abs(x-.0906)<w+.035 and abs(z-cz)<d else x-tuck)
                # In the old seated guard the right dagger crosses the middle
                # hem. Both actual fabric panel and its sewn belt end use
                # this local inward fold together.
                z-=.026*np.exp(-((x-.060)/.054)**2-((y-.786)/.045)**2)
            return v3((s*x,y+.009*np.sin(PI*f)*np.sin(5.7*u),z))
        rows=[[p(f,u)for u in np.linspace(0,1,26)]for f in np.r_[np.linspace(0,.96,13),1.]]
        rounded_strip(g,L,rows,weights,(s*.075,.91,-.020),shade=.92,name="tailored dagger tunic flap",thickness=.0031)
        # A softly polished hem and seam allowance turns under the true chevron.
        lower=[]
        for f in (.942,.972,.991):
            lower.append([p(f,u)+v3((s*.0006,0,.0014*np.cos(-.62+2.72*u)))for u in np.linspace(0,1,26)])
        g.grid(L,lower,weights,inside=(s*.075,.89,-.02),shade=.74,name="tunic turned hem")
        for u0 in (.43,.73):
            q=[]
            for f in np.linspace(.04,.93,13):
                q.append([p(f,u0+j*.007)+v3((s*.0011*np.sin(PI*u0),0,.0014*(1-j*j)+.001))for j in (-1,0,1)])
            g.grid(L,q,weights,inside=(s*.073,.89,-.025),shade=.76,name="tunic leather stitched princess seam")
        if side=="r":
            rr=[]
            for f in np.linspace(-.035,1.075,23):
                ff=np.clip(f,0.,1.)
                u0=.154+.026*np.sin(PI*ff)+.008*ff
                row=[]
                for u in np.linspace(-1,1,7):
                    q=p(ff,u0+.048*u)
                    bump=.005+.0021*(1-u*u)
                    q[2]+=bump
                    if f<0.:q[1]-=f*.37
                    if f>1.:q[1]-=(f-1.)*.20;q[2]+=.001
                    row.append(q)
                rr.append(row)
            rounded_strip(g,L,rr,weights,(s*.070,.90,-.025),shade=.84,name="hanging belt end",thickness=.0026)
    # Rear slit panels properly cover the pelvis when the long cape is lifted.
    for s,side in ((1,"l"),(-1,"r")):
        def w(p):
            f=np.clip((1.035-p[1])/.204,0,1);return mix_weights(({"pelvis":1.},1-f),({"thigh_"+side:1},f))
        q=[]
        for f in (0,.07,.24,.42,.61,.8,1.):
            row=[]
            for u in np.linspace(0,1,16):
                a=1.55+u*1.73
                y=1.043-.207*f+.015*np.sin(3*u)*f
                x=.081+.090*np.sin(a)+.005*f*np.sin(6*u)
                z=-.034+.111*np.cos(a)-.009*np.sin(PI*f)
                row.append((s*x,y,z))
            q.append(row)
        g.grid(L,q,w,inside=(s*.07,.90,-.03),shade=.78,name="rear split coat skirt")

# Art-calibration dimensions, sampled from the unmodified Godot Idle@0
# skeleton at 5f2333ad. These values *only* let us tailor the capelet around
# the actual protagonist-sized shoulder silhouette, then invert it back to
# bind-pose coordinates. They do not author or modify an animation, skin
# inverse bind matrix, weapon attachment, actor scale, socket or collider.
MANTLE_IDLE = {name:np.array(value,float) for name,value in {'spine_03': [[0.9732702374458313, -0.09403645992279053, -0.20952792465686798, 0.1257210671901703], [0.0010682200081646442, 0.9141736030578613, -0.4053206145763397, 0.047501079738140106], [0.22965994477272034, 0.39426273107528687, 0.889838695526123, -0.5915430188179016]], 'spine_02': [[0.9731393456459045, 0.0033456699457019567, -0.23019249737262726, -0.0017946299631148577], [0.0004945800174027681, 0.9998614192008972, 0.01662313938140869, -0.06773842126131058], [0.23021632432937622, -0.016290420666337013, 0.9730029702186584, -0.053922560065984726]], 'spine_01': [[0.9730812907218933, 0.02909228950738907, -0.22861866652965546, -0.032125141471624374], [-2.999999892949745e-08, 0.9920003414154053, 0.12623442709445953, -0.0589069202542305], [0.23046228289604187, -0.12283627688884735, 0.9652968645095825, 0.07159724086523056]], 'pelvis': [[0.9730811715126038, 0.029092280194163322, -0.22861863672733307, -0.032125141471624374], [-2.999999892949745e-08, 0.992000162601471, 0.12623444199562073, -0.058906860649585724], [0.23046228289604187, -0.12283624708652496, 0.965296745300293, 0.07159720361232758]], 'clavicle_l': [[0.9536898136138916, -0.013151629827916622, -0.3005039691925049, 0.00843643955886364], [-0.046075668185949326, 0.9808654189109802, -0.18915493786334991, -0.05798447132110596], [0.2972416579723358, 0.19424112141132355, 0.9348354935646057, -0.296080082654953]], 'clavicle_r': [[0.9340030550956726, -0.07382556051015854, -0.3495539724826813, 0.09895758330821991], [0.0058455499820411205, 0.9814435243606567, -0.19166098535060883, -0.06009531021118164], [0.3572169542312622, 0.17696869373321533, 0.9171028733253479, -0.26353129744529724]], 'upperarm_l': [[0.357685387134552, 0.9063912034034729, -0.22475698590278625, -1.2106317281723022], [-0.9227847456932068, 0.3061322569847107, -0.23398995399475098, 1.0893985033035278], [-0.14328114688396454, 0.29109710454940796, 0.9459030628204346, -0.3517938256263733]], 'upperarm_r': [[0.23447827994823456, -0.8591588735580444, -0.45482468605041504, 1.1008869409561157], [0.8874172568321228, 0.38018518686294556, -0.2606707215309143, 0.9796964526176453], [0.3968752920627594, -0.3424975574016571, 0.8515777587890625, 0.49587690830230713]], 'lowerarm_l': [[0.1760053038597107, 0.8795249462127686, -0.4421057105064392, -1.1069282293319702], [-0.9296550154685974, 0.29618382453918457, 0.21912641823291779, 1.1399987936019897], [0.3236716091632843, 0.37243837118148804, 0.8697848916053772, -0.6825560927391052]], 'lowerarm_r': [[0.26826709508895874, -0.9628322124481201, 0.03140687942504883, 1.3022434711456299], [0.9185865521430969, 0.26548904180526733, 0.29276934266090393, 1.2008428573608398], [-0.2902260720729828, -0.04969029128551483, 0.9556666612625122, -0.2270226925611496]], 'neck_01': [[0.9731873869895935, 0.014706860296428204, -0.22954267263412476, -0.0404517687857151], [0.0004956600023433566, 0.9978170990943909, 0.06603199243545532, -0.060164809226989746], [0.23001283407211304, -0.06437517702579498, 0.9710559248924255, 0.10917829722166061]], 'Head': [[0.9983305335044861, -0.04576354846358299, -0.03523655980825424, 0.05966974049806595], [0.038189440965652466, 0.9807087182998657, -0.19170540571212769, -0.03727937117218971], [0.043329980224370956, 0.1900397539138794, 0.9808194637298584, -0.29766491055488586]]}.items()}
MANTLE_POINTS = {name:np.array(value,float) for name,value in {'upperarm_l': [0.19196024537086487, 1.373194932937622, -0.017459629103541374], 'upperarm_r': [-0.16486981511116028, 1.3798086643218994, -0.13448187708854675], 'lowerarm_l': [0.2834477722644806, 1.1433544158935547, -0.060612019151449203], 'lowerarm_r': [-0.22026729583740234, 1.1590481996536255, -0.240569606423378]}.items()}

# Art pattern depth allowances, in millimetres, sampled as a smooth 5.2cm
# lattice. Derived from the original native Death/Death01 pose matrices at
# 60Hz, plus the native fallen-statue wake blend; reference is the original body's minimum y for each frame. Only the REAR
# cloak's rest geometry is pressed closer where cloth exceeded the fallen
# body envelope; no runtime correction, altered animation or actor lift.
# The centre stays weighted to both thighs and the riding vents stay open.
CLOAK_FALL_ALLOWANCE_MM = np.array([[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 20, 20, 20, 20, 9, 0, 0, 0, 0, 12, 20, 20, 20, 20, 0, 0, 0], [0, 17, 17, 21, 59, 59, 25, 9, 2, 2, 2, 2, 12, 37, 58, 58, 22, 21, 0, 0], [0, 19, 51, 51, 62, 62, 25, 11, 4, 5, 5, 4, 14, 37, 66, 66, 64, 21, 0, 0], [0, 19, 57, 57, 62, 62, 21, 12, 6, 11, 11, 6, 15, 35, 66, 66, 64, 21, 0, 0], [0, 19, 57, 57, 47, 39, 21, 15, 9, 14, 14, 8, 15, 22, 35, 43, 43, 21, 0, 0], [0, 19, 42, 42, 38, 36, 36, 17, 13, 17, 17, 11, 8, 12, 19, 19, 15, 15, 0, 0], [0, 14, 36, 38, 48, 48, 42, 25, 30, 23, 22, 8, 6, 8, 8, 7, 7, 0, 0, 0], [0, 12, 30, 40, 48, 67, 67, 62, 29, 18, 17, 7, 5, 3, 3, 3, 0, 0, 0, 0], [0, 10, 30, 40, 40, 67, 75, 75, 28, 14, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0], [0, 10, 14, 35, 41, 57, 75, 75, 34, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 12, 14, 41, 44, 75, 75, 34, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 14, 19, 56, 56, 43, 27, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 6, 19, 56, 59, 59, 22, 14, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 19, 32, 59, 59, 41, 15, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 28, 32, 95, 95, 43, 21, 11, 6, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 32, 82, 95, 95, 62, 33, 16, 7, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 15, 32, 96, 96, 76, 62, 33, 20, 7, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 15, 43, 96, 96, 55, 53, 21, 20, 7, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 15, 43, 46, 46, 37, 18, 18, 7, 7, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 15, 37, 37, 22, 22, 18, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 12, 12, 12, 12, 8, 8, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]],dtype=float)

def fallen_depth_fit(p):
    u=np.clip((p[0]+.48)/.052,0,CLOAK_FALL_ALLOWANCE_MM.shape[1]-1.000001)
    v=np.clip((p[1]-.32)/.052,0,CLOAK_FALL_ALLOWANCE_MM.shape[0]-1.000001)
    i,j=int(u),int(v);fu=u-i;fv=v-j
    fu=fu*fu*(3.-2.*fu);fv=fv*fv*(3.-2.*fv)
    a=CLOAK_FALL_ALLOWANCE_MM[j:j+2,i:i+2]
    return .001*((1-fv)*((1-fu)*a[0,0]+fu*a[0,1])+fv*((1-fu)*a[1,0]+fu*a[1,1]))


def cloak(g):
    """Sewn three-panel riding cloak and a separately folded shoulder capelet,
    fitted in the real native standing posture with inverse weighted skinning."""
    m=MANTLE_IDLE["spine_03"]
    ex=unit(m[:,0]);ey=unit(m[:,1]);ez=unit(m[:,2])
    world=lambda p:m[:,:3]@v3(p)+m[:,3]
    # Exact native posed underlying leather surface, used as the cutting
    # mannequin for the shoulder cape. No bulky round dome hiding protrusions.
    include={"black tailored doublet","crossing chest harness","crossing chest harness seam",
             "harness edge stitch","fitted black sleeve","side tailoring welt","rear harness"}
    transforms=np.stack([MANTLE_IDLE.get(name,np.column_stack((np.eye(3),np.zeros(3)))) for name in g.J])
    support=[]
    for piece in g.geos[L]:
        pos,_,_,_,j,w,f,name=piece
        if name not in include:continue
        local=np.column_stack((pos,np.ones(len(pos))))
        deformed=np.einsum("vskl,vl,vs->vk",transforms[j],local,w)
        chosen=f
        if name=="fitted black sleeve":chosen=f[np.abs(pos[f].mean(1)[:,0])<.413]
        support.append(deformed[chosen])
    tri=np.concatenate(support,axis=0);ta,tb,tc=tri.transpose(1,0,2);te1=tb-ta;te2=tc-ta
    def fit_outside(point,dir):
        dir=unit(dir);o=point-dir*.18;ray=np.broadcast_to(dir,te2.shape)
        h=np.cross(ray,te2);det=(te1*h).sum(1);mask=abs(det)>1e-9
        inv=np.divide(1.,det,out=np.zeros_like(det),where=mask)
        d=o-ta;u=(d*h).sum(1)*inv;q=np.cross(d,te1)
        v=(q*dir).sum(1)*inv;along=(te2*q).sum(1)*inv
        ok=mask&(u>=-.001)&(v>=-.001)&(u+v<=1.001)&(along>.12)&(along<.255)
        if ok.any():
            clearance=np.clip(float(along[ok].max())-.18+.0125,0.,.060)
            return point+dir*clearance
        return point
    def pelerin_weights(f,t):
        side="l" if np.sin(t)>0 else "r"
        lateral=abs(np.sin(t))**2.2
        a=np.clip((f-.11)/.73,0.,1.);a=a*a*(3.-2.*a)*lateral
        return mix_weights(({"spine_03":1},1.-a),({"clavicle_"+side:1},a*.17),({"upperarm_"+side:1},a*.83))
    def pelerine_pt(f,t):
        sn=np.sin(t);cs=np.cos(t);front=max(0.,cs);side=abs(sn);side_name="l" if sn>=0 else "r";sg=1 if sn>=0 else -1
        top=world((.104*sn,1.522+.009*cs+.006*np.sin(t*3),-.035+.080*cs))
        rest_edge=(.202*sn,1.346+.117*front**1.8-.012*max(0.,-cs),-.036+.158*cs)
        centeredge=world(rest_edge)
        A=MANTLE_POINTS["upperarm_"+side_name];B=MANTLE_POINTS["lowerarm_"+side_name]
        # Actual garment tip descends over upper arm in standing posture,
        # while the top settles just above the shoulder, like the photograph.
        side_edge=A+(B-A)*(.46+.025*side**3)+sg*ex*.058+ez*(.041*cs)
        side_saddle=A+(B-A)*.037+sg*ex*.032+v3((0,.055,0))+ez*.051*cs
        u=side**2.8
        edge=centeredge*(1-u)+side_edge*u
        base_saddle=top*.48+centeredge*.52+ez*.016*cs+ey*.009
        saddle=base_saddle*(1-u)+side_saddle*u
        # Lay the woven/soft leather sheet over a shoulder in an angled line;
        # it is neither a torus nor a round padded pauldron.
        point=interp([(0,*top),(.26,*(top*.47+saddle*.53)),(.52,*saddle),
                    (.76,*(saddle*.48+edge*.52)),(1,*edge)], f)
        # Broad, real folds gather under the throat and spread across the
        # side of the shoulders. The cloth has a long descending diagonal hem.
        fold=0.
        for k in (0,1,2):
            loc=.18+.225*k+.074*np.sin(abs(t)*1.4)+.041*np.sin(2*t+.3*k)
            fold+=(.0118-.0023*k)*np.exp(-((f-loc)/.079)**2)
        fold*=front**1.3*np.clip(f/.14,0,1)
        point+=ez*fold+ey*fold*.28
        point+=ey*.0052*np.sin(5*t+2.7*f)*np.sin(PI*f)**1.4
        # The ray is radial from the torso on the breast/back and up/out
        # over the tailored shoulder. It maintains a real overlap/clearance,
        # instead of allowing the chest X or the top of a sleeve to emerge.
        outward=ex*sn+ez*cs+ey*(.24+.35*side*np.sin(PI*f))
        if f>.07:
            point=fit_outside(point,outward)
            arc=0.
            for k in (0,1,2):
                pos=.17+.23*k+.109*np.sin(abs(t)*.92)+.027*np.sin(t*2.4+.4*k)
                arc+=(.019-.0038*k)*np.exp(-((f-pos)/.070)**2)
            start=np.clip((f-.13)/.20,0.,1.);start=start*start*(3.-2.*start)
            arc*=front**1.55*(.60+.40*np.sin(PI*f))*start
            point+=ez*arc+ey*(.28*arc+.0035*np.sin(PI*f)*side)
            flap=np.exp(-((np.sin(t)+.85)/.40)**2)*np.clip((f-.42)/.54,0,1)
            point+=unit(outward)*(.0093*flap)
            point+=ez*(.0037*flap*front)


        w=pelerin_weights(f,t);transform=sum((MANTLE_IDLE[n]*q for n,q in w.items()),np.zeros((3,4)))
        return np.linalg.solve(transform[:,:3],point-transform[:,3])
    angles=np.linspace(-PI,PI,56,endpoint=False)
    fsteps=[0,.06,.12,.19,.27,.35,.43,.51,.60,.70,.81,.91,1.]
    mantle=np.array([[pelerine_pt(f,t)for t in angles]for f in fsteps])
    copied=mantle.copy()
    for i in range(1,len(fsteps)-1):
        if .32<=fsteps[i]<=.63:
            strength=(.09+.15*np.maximum(0.,np.cos(angles))**4)[:,None]
            mid=(copied[i-1]+copied[i+1])*.5
            mantle[i]=copied[i]+strength*(mid-copied[i])
    grid=np.array(mantle)
    def sample_mantle(f,t):
        u=(t+PI)%TAU/TAU*len(angles);j=int(np.floor(u))%len(angles);r=u-np.floor(u)
        i=max(0,min(len(fsteps)-2,int(np.searchsorted(fsteps,f)-1)));w=(f-fsteps[i])/(fsteps[i+1]-fsteps[i])
        k=(j+1)%len(angles)
        return (grid[i,j]*(1-r)+grid[i,k]*r)*(1-w)+(grid[i+1,j]*(1-r)+grid[i+1,k]*r)*w
    flat=np.array(mantle).reshape(-1,3)
    binds=[pelerin_weights(f,t)for f in fsteps for t in angles]
    def capew(p):
        return binds[int(np.argmin(np.sum((flat-p)**2,axis=1)))]
    g.grid(C,mantle,capew,inside=(0,1.47,-.025),wrap=True,thick=.0036,shade=.86,name="cloak shoulder pelerine")
    for index,(pp,no,uv,col,jj,ww,ff,name) in enumerate(g.geos[C]):
        if name!="cloak shoulder pelerine":continue
        front=np.clip(pp[:,2]+.055,0,.17)/.17
        t=np.arctan2(pp[:,0],pp[:,2]+.037)
        fold=.965+.10*np.sin((pp[:,1]-.01*np.cos(t))*102.+2*np.sin(t))*front**1.6
        g.geos[C][index]=(pp,no,uv,col*fold[:,None],jj,ww,ff,name)
    # Turned edge on the pelerine, a narrow seam in the same fabric.
    q=np.asarray(mantle);out=q[-1].copy();out[:,1]-=.0036;inside=q[-1]*.76+q[-2]*.24
    n=inside-v3((0,1.46,-.02));n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-8)
    inside+=n*.0013
    # Reinforce the hem on the same main fabric vertices (a turned dark welt)
    # instead of a second strip that can sparkle when shoulder flexes.
    for k,(pp,no,uv,col,jj,ww,ff,name) in enumerate(g.geos[C]):
        if name!="cloak shoulder pelerine":continue
        distance=np.min(np.linalg.norm(pp[:,None,:]-q[-1][None,:,:],axis=2),axis=1)
        shade=.80+.20*np.clip(distance/.015,0,1)
        g.geos[C][k]=(pp,no,uv,col*shade[:,None],jj,ww,ff,name)
    c=sample_mantle(.33,0.)+v3((0,.001,.005))
    for sgn in (-1,1):
        rr=[]
        for f in (0,.22,.45,.76,1.):
            pos=sample_mantle(.29+.096*f,sgn*(.035+.185*f))
            row=[]
            for u in (-1,0,1):
                q=pos+v3((.005*u,.0055*u*np.clip(f+.3,0,1),.0042+.003*(1-u*u)*np.sin(PI*f)))
                row.append(q)
            rr.append(row)
        g.grid(L,rr,capew,inside=(0,1.47,0),shade=.73,name="cloaked fastening folded tab")
    # A tiny dull steel tongue clasps the leather tabs. Subtle at the
    # throat, not a gold medallion or a detached decorative ring.
    sq=np.array([c+[-.008,.006,.001],c+[.008,.006,.001],c+[.009,-.004,.003],c+[-.009,-.004,.003]])
    for aa,bb in zip(sq,np.roll(sq,1,axis=0)):
        g.bead(R,capew,aa,bb,.0018,n=5,shade=.74,name="black clasp buckle")
    # The actual cloak is a long continuous piece, not a flat trapezoid. Its
    # upper rail physically meets the underside of the pelerine. Lower cloth
    # follows pelvis and a little of the legs to stay outside their gait arc.
    n=43;us=np.linspace(-1,1,n);fs=np.r_[0,.035,.08,.15,.23,.32,.41,.50,.59,.68,.77,.85,.91,.952,.978,1.]
    def cape_profile(f,u):
        knife=max(0.,u)
        open_right=(.85 if u>0 else 0.)*np.exp(-((f-.35)/.38)**2)
        t=(1.85-open_right)*u
        # Under-edge of mantle around the back, from outer shoulder to other side.
        q=np.clip((abs(u)-.63)/.37,0.,1.)
        theta=PI+t
        top=sample_mantle(.72+.10*q,theta);top[1]-=.004;top[2]-=.006*(1.-q)
        # Wider cuff at the hem, broad and heavy vertical folds. The frontmost
        # two edges stay to the sides/rear of the arms in their in-game stance.
        width=.364;depth=.182
        bottom=v3((width*np.sin(theta), .471+.035*abs(u)**1.35+.016*np.cos(3.4*PI*u+.35),-.044+depth*np.cos(theta)+.019*abs(u)**4))
        p=top*(1-f)+bottom*f
        p[0]+=.020*np.sin(PI*f)*np.sin(theta)
        p[0]*=1.-.31*min(max(0.,u*1.8),1.)*np.exp(-((f-.35)/.30)**2)
        p[2]-=.057*np.sin(PI*f)*max(0.,-np.cos(theta))+.018*f+.073*knife*np.exp(-((f-.34)/.30)**2)
        # Long creases from tension points. Amplitudes broaden toward the hem;
        # phase slowly drifts, creating natural unequal hanging panels.
        fold=.0055+.0312*f**.82
        lobe=(.92*np.cos(4.95*PI*u+.85*f+.38*np.sin(2*PI*u))+.20*np.sin(9.7*PI*u-.65*f))
        p[0]+=fold*lobe*np.sin(theta)
        p[2]+=fold*lobe*np.cos(theta)
        p[1]+=.009*np.sin(4.2*PI*u+.6*f)*f**2.9
        return p
    def cw(p,panel):
        y=p[1];x=p[0]
        upper=np.clip((y-1.04)/.273,0,1)
        leg=np.clip((.970-y)/.43,0,1)
        leg=leg*leg*(3.-2.*leg)*( .82-.61*np.clip((abs(x)-.105)/.20,0,1.)**.82 )
        calf_mix=np.clip((.760-y)/.290,0.,1.)
        calf_mix=calf_mix*calf_mix*(3.-2.*calf_mix)*(.72-.47*np.clip((abs(x)-.105)/.20,0.,1.))
        s=panel
        # Keep the rear vent closed while neutral, follow each calf just at
        # the hem when a heel kicks backward in Run_Armed_Free. Not cloth
        # physics, new bones, or a change to the original movement.
        return mix_weights(({"spine_03":1},upper*.76),({"spine_02":1},upper*.24),
                           ({"pelvis":1},(1-upper)*(1-leg)),
                           ({"thigh_"+s:1},(1-upper)*leg*(1-calf_mix)),
                           ({"calf_"+s:1},(1-upper)*leg*calf_mix))
    # A central fall and two side panels form a heavy riding cloak. The
    # real boot paths lie around x=+/-0.12m in the lower cloth, *not* at the
    # center crease. Three panels make those vents deliberate, rather than
    # feet breaking through solid fabric. The lower outer tails stay long.
    patches=((-1,0,"l"),(0,1,"center"),(1,2,"r"))
    for patch,(_,_,panel) in enumerate(patches):
        rows=[];params=[]
        for f in fs:
            # Closest u to x=+/-12 cm, smoothed by the same continuous cut.
            uv=np.linspace(0.,1.,161)
            posL=np.array([cape_profile(f,-u)[0]for u in uv])
            posR=-np.array([cape_profile(f,u)[0]for u in uv])
            split_l=uv[np.argmin(abs(posL-.126))];split_r=uv[np.argmin(abs(posR-.126))]
            split_l=np.clip(split_l,.12,.57);split_r=np.clip(split_r,.12,.59)
            if patch==0:us=np.linspace(-1,-split_l,23)
            elif patch==1:us=np.linspace(-split_l,split_r,22)
            else:us=np.linspace(split_r,1,23)
            vent=np.clip((f-.48)/.52,0,1);openv=vent*vent*(3-2*vent)
            row=[]
            for k,u in enumerate(us):
                q=cape_profile(f,u)
                side=1 if u<0 else -1
                if patch==1:
                    # Narrow, slightly deeper central panel. The rear edges
                    # overlap the side panels while standing, releasing down
                    # the last third of the cloak. Its hem is a little higher.
                    edge=(abs(u)/max(split_l if u<0 else split_r,1e-6))**1.7
                    q[0]-=side*(.038*vent+.024*openv)*edge
                    q[1]+=(.035+.060*edge)*openv
                    q[2]-=.031*openv+.009*vent*edge
                    q[2]+=.088*np.exp(-((q[1]-1.085)/.171)**2-(q[0]/.182)**2)+.017*np.exp(-((q[1]-.845)/.115)**2-(q[0]/.16)**2)
                else:
                    t=k/(len(us)-1)
                    inside=(t if patch==0 else 1-t)
                    edge=inside**3.7
                    q[0]+=side*(.025*vent+.019*openv)*edge
                    q[2]+=.013*openv*edge
                    q[2]+=.074*np.exp(-((q[1]-1.102)/.142)**2-((abs(q[0])-.143)/.094)**2)*edge**.35
                    # Knife-side outer lower tail pulls above the shin in the
                    # deepest dash, without removing its long hanging profile.
                    if patch==2:
                        q[1]+=.046*openv*(1-edge)**1.3
                        q[0]+=.015*openv*(1-edge)**1.4
                if patch==2:
                    tuck=.056*np.exp(-((q[1]-1.063)/.113)**2)*np.exp(-((q[0]+.212)/.096)**2)
                    q[0]+=tuck;q[2]-=.0042*np.exp(-((q[1]-1.063)/.12)**2)
                    walk=.042*np.exp(-((q[0]+.256)/.059)**2-((q[1]-.905)/.089)**2-((q[2]+.136)/.10)**2)
                    q[0]+=walk;q[2]-=.019*np.exp(-((q[1]-.915)/.084)**2-((q[0]+.224)/.076)**2)
                q[2]+=fallen_depth_fit(q)
                row.append(q);params.append((f,u))
            rows.append(row)
        positions=np.array(rows).reshape(-1,3)
        fractions=np.array(params)[:,0]
        usall=np.array(params)[:,1]
        def bind(p,s=panel):
            i=int(np.argmin(np.sum((positions-p)**2,axis=1)));f=fractions[i]
            a=np.clip(1.-f/.19,0,1);a=a*a*(3.-2.*a)
            if s=="center":
                y=positions[i,1];upper=np.clip((y-1.04)/.273,0,1)
                leg=np.clip((1.015-y)/.265,0.,1.);leg=leg*leg*(3.-2.*leg)*.82
                # Central fall shares the swing of both thighs symmetrically;
                # the hanging middle of the cape no longer stays rigidly
                # fixed to the pelvis when the native Death01 pose folds the
                # legs up. This introduces no new bone or movement controller.
                low=mix_weights(({"pelvis":1},(1-upper)*(1-leg)),
                                ({"thigh_l":1},(1-upper)*leg*.50),
                                ({"thigh_r":1},(1-upper)*leg*.50),
                                ({"spine_03":1},upper))
            else:
                low=cw(p,s)
            u=usall[i];t=(1.85-(.85 if u>0 else 0.)*np.exp(-((f-.35)/.38)**2))*u
            topf=.72+.10*np.clip((abs(u)-.63)/.37,0,1)
            return mix_weights((pelerin_weights(topf,PI+t),a),(low,1.-a))
        g.grid(C,rows,bind,inside=(0,.96,-.015),thick=.0033,shade=.88,name="cloak long weighted drape")
        bind_edges(g,np.array(rows),bind)
    # Color the last row of the very same cloth instead of layering a strip.
    for n in range(len(g.geos[C])):
        pp,no,uv,col,jj,ww,ff,name=g.geos[C][n]
        if name!="cloak long weighted drape":continue
        hem=np.clip((.526-pp[:,1])/.047,0.,1.)
        edge=np.clip((np.abs(pp[:,0])-.333)/.034,0.,1.)
        fac=np.clip(1.-.19*hem-.095*edge,.65,1.)
        g.geos[C][n]=(pp,no,uv,col*fac[:,None],jj,ww,ff,name)
    regalia(g,sample_mantle,capew)


def bind_edges(g,q,bind):
    """A worn grey braid down both edges and the hem of a cloak panel: from behind and from afar the
    three falls read as cloth, not as one black shape."""
    for near,far in ((q[2:,0],q[2:,1]),(q[2:,-1],q[2:,-2])):
        way=far-near;way/=np.maximum(np.linalg.norm(way,axis=1,keepdims=True),1e-9)
        strip=np.stack((near,near+way*.007,near+way*.014),axis=1);strip[:,:,2]-=.0030;strip[:,1,2]-=.0022
        g.grid(L,strip,bind,inside=(0,.96,-.015),shade=1.0,name="cloak edge stitch")
    low,up=q[-1],q[-2];way=up-low;way/=np.maximum(np.linalg.norm(way,axis=1,keepdims=True),1e-9)
    strip=np.stack((low,low+way*.008,low+way*.016));strip[:,:,2]-=.0030
    g.grid(L,strip,bind,inside=(0,.96,-.015),shade=.95,name="cloak edge stitch")


def on_the_cloak(g):
    """Where a point (x, y) falls on the outside of the cloak seen from behind, and the weights there."""
    parts=[piece for piece in g.geos[C] if piece[7] in ("cloak long weighted drape","cloak shoulder pelerine")]
    tris=[];binds=[];bones=[]
    names={i:n for n,i in g.J.items()}
    for p,_,_,_,j,w,f,_ in parts:
        tris.append(p[f]);binds.append(w[f]);bones.append(j[f])
    tri=np.concatenate(tris);w3=np.concatenate(binds);j3=np.concatenate(bones)
    a,b,c=tri.transpose(1,0,2)
    det=(b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b[:,1]-a[:,1])
    good=abs(det)>1e-10
    def hit(x,y):
        with np.errstate(divide="ignore",invalid="ignore"):
            u=((x-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(y-a[:,1]))/det
            v=((b[:,0]-a[:,0])*(y-a[:,1])-(x-a[:,0])*(b[:,1]-a[:,1]))/det
        ok=good&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)
        z=np.where(ok,a[:,2]+u*(b[:,2]-a[:,2])+v*(c[:,2]-a[:,2]),np.inf)
        k=int(np.argmin(z))
        if not np.isfinite(z[k]):return None
        share=np.array((1-u[k]-v[k],u[k],v[k]));mixed={}
        for corner in range(3):
            for joint,weight in zip(j3[k,corner],w3[k,corner]):
                if weight>0:mixed[names[int(joint)]]=mixed.get(names[int(joint)],0.)+share[corner]*float(weight)
        return v3((x,y,z[k])),mix_weights((mixed,1.))
    return hit


def regalia(g,sample_mantle,capew):
    """What tells her from behind and from afar: steel on the shoulders, the broken lozenge of the oath in
    tarnished silver, and two sheathed knives crossed at the small of the back."""
    for s in (-1,1):
        for index,(f0,f1,wide) in enumerate(((.24,.50,.64),(.43,.68,.56),(.61,.87,.46))):
            rows=[]
            for d in np.linspace(0,1,5):
                row=[]
                for u in np.linspace(-1,1,9):
                    # Each lame ends in a blunt point over the arm.
                    f=f0+(f1-f0)*d*(1.-.34*abs(u)**1.5)
                    q=sample_mantle(f,s*(PI*.53+u*wide*(1.-.12*d)))
                    away=unit(q-v3((s*.10,1.40,-.03)))
                    row.append(q+away*(.0095+.0065*d+.0045*(1-abs(u))-.0010*index))
                rows.append(row)
            rows=np.array(rows)
            g.grid(P,rows,capew,inside=(s*.08,1.36,-.03),thick=.0045,shade=1.55,name="shoulder lame")
            lip=np.stack((rows[-1],rows[-1]*.80+rows[-2]*.20))
            lip+=np.array([[unit(q-v3((s*.10,1.40,-.03)))*.0022 for q in line] for line in lip])
            g.grid(R,lip,capew,inside=(s*.08,1.36,-.03),shade=1.35,name="shoulder lame buckle edge")
            for u in (-.72,.72):
                q=sample_mantle(f0+.07,s*(PI*.53+u*wide));away=unit(q-v3((s*.10,1.40,-.03)))
                g.panel(R,capew,[q+away*.013+.0055*(np.cos(a)*v3((0,.6,.8))+np.sin(a)*v3((0,-.8,.6)))for a in np.linspace(0,TAU,6,endpoint=False)],away,bulge=.004,name="hinge rivet")
    hit=on_the_cloak(g);middle=1.168;tall=.118;wide=.080
    corners=[(0,middle+tall),(wide,middle),(0,middle-tall),(-wide,middle)]
    # The outer thread is silver; the inner one wakes with the eyes (M_ArmorEyes), so she reads from behind and far.
    for size,thread,cut,metal in ((1.,.0082,(3,.30,.62),R),(.60,.0058,(1,.38,.60),E)):
        for side,(a,b) in enumerate(zip(corners,corners[1:]+corners[:1])):
            shares=np.linspace(0,1,11);run=[]
            for share in list(shares)+[None]:
                gone=share is not None and side==cut[0] and cut[1]<share<cut[2]
                if share is None or gone:
                    if len(run)>1:
                        q=np.array([r[0] for r in run]);binds=[r[1] for r in run]
                        g.grid(metal,q,[w for w in binds for _ in range(3)],inside=(0,middle,.1),shade=1.25 if metal==R else 1.,name="oath buckle thread")
                    run=[];continue
                x=(a[0]+(b[0]-a[0])*share)*size;y=middle+(a[1]+(b[1]-a[1])*share-middle)*size
                found=hit(x,y)
                if found is None:continue
                q,w=found;across=unit(v3((b[1]-a[1],-(b[0]-a[0]),0)))*thread
                run.append(([q-across+v3((0,0,-.0030)),q+v3((0,0,-.0075)),q+across+v3((0,0,-.0030))],w))
    hold={"spine_01":.62,"pelvis":.38}
    for s in (-1,1):
        a=v3((-s*.150,.946,0));b=v3((s*.118,1.075,0));c=v3((s*.206,1.117,0))
        deep=min(found[0][2] for found in (hit(*(a+(c-a)*t)[:2]) for t in np.linspace(.05,.85,14)) if found is not None)
        z=v3((0,0,deep-.016-(.017 if s>0 else 0.)))
        a+=z;b+=z;c+=z
        g.tube(L,hold,a,b,[(0,.006,.005),(.05,.014,.009),(.55,.020,.011),(1,.022,.012)],n=8,shade=1.5,name="harness sheath")
        g.tube(R,hold,a-(b-a)*.03,a+(b-a)*.12,[(0,.004,.004),(.3,.012,.009),(1,.019,.012)],n=8,shade=1.2,name="sheath buckle chape")
        g.tube(R,hold,b-(b-a)*.07,b+(b-a)*.01,[(0,.024,.014),(1,.024,.014)],n=8,shade=1.2,name="sheath buckle mouth")
        way=unit(b-a);cross=unit(np.cross(way,v3((0,0,1))))
        g.tube(R,hold,b+way*.012-cross*.046,b+way*.012+cross*.046,[(0,.005,.006),(.5,.009,.009),(1,.005,.006)],n=6,shade=1.35,name="knife buckle guard")
        g.tube(L,hold,b+way*.014,c-way*.006,[(0,.010,.009),(.5,.013,.011),(1,.010,.009)],n=8,shade=1.0,name="knife glove grip")
        g.tube(R,hold,c-way*.010,c+way*.016,[(0,.011,.010),(.45,.017,.015),(1,.006,.006)],n=8,shade=1.45,name="knife buckle pommel")


def arms(g):
    radii=[(.130,.044,.045),(.180,.048,.049),(.244,.051,.052),(.300,.052,.052),(.360,.057,.053),
           (.405,.048,.046),(.435,.044,.044),(.461,.043,.043),(.497,.050,.049),
           (.545,.049,.046),(.602,.041,.039),(.641,.032,.036),(.672,.028,.032),(.705,.026,.034)]
    for s,side in ((1,"l"),(-1,"r")):
        shoulder="upperarm_"+side;elbow="lowerarm_"+side;hand="hand_"+side;clav="clavicle_"+side
        c=g.B[hand]
        def wt(p):
            x=abs(p[0])
            q=np.clip((x-.171)/.06,0,1);a=np.clip((x-.400)/.076,0,1);b=np.clip((x-.639)/.056,0,1)
            return mix_weights(({clav:1},(1-q)*.7),({shoulder:1},(1-a)*(.3+.7*q)),({elbow:1},a*(1-b)),({hand:1},a*b))
        def sleeve(x,t,off=0.,folds=True):
            up,rear=interp(radii,x);y=1.455+.0018*np.cos(x*14);z=-.066-.008*np.exp(-((x-.45)/.14)**2)
            d=0.
            if folds:
                # Compressed folds gather around the bent elbow, not corrugated
                # uniform rings; ordinary seams follow the outside upper arm.
                d+=.0055*np.sin(88*x+3.6*np.sin(t+.4))*np.exp(-((x-.452)/.077)**2)
                d+=.0024*np.sin(43*x-2.5*t)*np.exp(-((x-.24)/.11)**2)
                d+=.0019*np.cos(4*t-2*x)+.0013*np.sin(6*t+13*x)
            if side=="l" and x>.640:
                taper=np.clip((x-.64)/.056,0.,1.)
                rear*=1.-.26*taper
                z-=.016*taper
            return v3((s*x,y+(up+off+d)*np.cos(t),z+(rear+off+d)*np.sin(t)))
        xx=np.linspace(.143,.705,25);ang=np.linspace(-PI,PI,20,endpoint=False)
        g.grid(L,[[sleeve(x,t)for t in ang]for x in xx],wt,wrap=True,
               inside=(s*.4,1.453,-.070),shade=.75,name="fitted black sleeve")
        for t0 in (-.96,1.26):
            q=[]
            for f in np.linspace(0.,1.,15):
                x=.243+.189*f
                t=t0+.12*np.sin(1.9*PI*f+.2)
                q.append([sleeve(x,t+u*.030,.0014+.0012*(1-u*u))for u in (-1,0,1)])
            g.grid(L,q,wt,inside=(s*.34,1.455,-.072),shade=.72,name="upper sleeve leather stitched seam")
        # Supple, shaped leather vambrace: long narrow panel with softly pointed
        # cuff. It is not metallic plate or a floating gauntlet.
        q=[]
        for f in np.linspace(0,1,11):
            row=[]
            for u in np.linspace(-1,1,16):
                t=-.17+u*2.11
                x=(.472+.019*abs(u)**1.4)*(1-f)+(.647-.017*u*u)*f
                off=.006+.006*np.cos(u*1.26)*np.sin(PI*f)**.8+.0043*np.exp(-((f-.1)/.14)**2)
                row.append(sleeve(x,t,off,folds=False))
            q.append(row)
        rounded_strip(g,L,q,wt,(s*.56,1.455,-.07),shade=1.19,name="closed shaped leather forearm",thickness=.0028)
        # Bias-cut forearm seam on the actual curved panel.
        for uu in (-.47,.46):
            r=[]
            for f in np.linspace(.08,.93,15):
                t=-.17+uu*2.11+.16*np.sin(PI*f)
                x=(.472+.019*abs(uu)**1.4)*(1-f)+(.647-.017*uu*uu)*f
                off=.008+.0063*np.cos(uu*1.26)*np.sin(PI*f)**.8
                r.append([sleeve(x,t+j*.025,off+.0014*(1-j*j),folds=False)for j in (-1,0,1)])
            g.grid(L,r,wt,inside=(s*.55,1.455,-.067),shade=.73,name="forearm shallow topstitch")
        # Broad closures in the leather, with real depressed seam and a modest
        # hammered clasp on the outside. They do not issue another weapon.
        for x in (.496,.628):
            rows=[[sleeve(x+u,t,.005,folds=False)for t in ang]for u in (-.012,-.010,.010,.012)]
            g.grid(L,rows,wt,inside=(s*x,1.455,-.068),wrap=True,shade=.91,name="forearm leather welt")
        # Palm and every finger connected to their existing native joints.
        end=v3((s*.799,1.448,-.074))
        def palmw(p):
            t=np.clip((abs(p[0])-.650)/.035,0,1)
            return {elbow:1-t,hand:t}
        if side=="l":
            start=c+v3((s*.002,0,-.010));g.tube(L,hand,start,end,[(0,.021,.025),(.22,.027,.033),
              (.47,.029,.048),(.73,.026,.049),(.96,.020,.042)],n=14,name="dark glove palm")
            a=c+v3((-s*.030,0,-.028));b=c+v3((s*.034,0,-.026))
            def gusset(p):
                t=np.clip((abs(p[0])-.650)/.060,0,1);return {elbow:1-t,hand:t}
            g.tube(L,gusset,a,b,[(0,.021,.012),(.35,.024,.013),(.70,.022,.012),(1,.023,.013)],n=9,
                   name="glove underside leather wrist gusset")
        else:
            g.tube(L,palmw,c-v3((s*.023,0,0)),end,[(0,.025,.031),(.22,.028,.037),(.48,.03,.052),(.73,.027,.050),(.96,.021,.043)],n=14,
                   name="dark glove palm")
        # Back of glove is the result of a sewn surface, not a second metal plate.
        q=[]
        for f in np.linspace(0,1,10):
            row=[]
            for u in np.linspace(-1,1,10):
                x=.692+f*(.777-.692)
                y=1.476+.007*np.sin(PI*f)*(1-u*u)-.009*abs(u)**1.6
                z=-.074+(.034+.014*np.sin(PI*f))*u
                row.append((s*x,y,z))
            q.append(row)
        g.grid(L,q,hand,inside=(s*.74,1.452,-.071),shade=1.16,name="stitched glove knuckle shell")
        for k,rad in (("thumb",.015),("index",.012),("middle",.0124),("ring",.0115),("pinky",.010)):
            for i in (1,2,3):
                j=f"{k}_0{i}_{side}";jj=f"{k}_0{i+1}"+("_leaf" if i==3 else "")+"_"+side
                a,b=g.B[j],g.B[jj];r=rad*(1-.09*(i-1));d=unit(b-a)
                # Connected ends and soft bend zones respect finger rotations.
                def fw(p):
                    t=np.clip(np.dot(p-a,d)/np.linalg.norm(b-a),0,1)
                    prev=hand if i==1 else f"{k}_0{i-1}_{side}"
                    f0=.18*max(0.,1-t*3.9);f1=.24*max(0.,(t-.7)/.3)
                    return mix_weights(({prev:1},f0),({j:1},1-f0-f1),({jj:1},f1))
                g.tube(L,fw,a,b,[(-.14,r*.69,r*.72),(.04,r*.86,r*.87),(.5,r,r),(1.10,r*.73,r*.77)],
                       ref=(0,1,0),n=7,shade=.95,name="articulated glove finger")
                if i==3:
                    g.tube(V,j,b-d*.002,b+d*.0015,[(0,r*.7,r*.72),(1,r*.17,r*.17)],ref=(0,1,0),n=6,name="glove dark opening")

def legs(g):
    for s,side in ((1,"l"),(-1,"r")):
        hip,calf,foot,ball=[q+"_"+side for q in ("thigh","calf","foot","ball")]
        center_x=s*.0906
        def lw(p):
            y=p[1];f=np.clip((y-.465)/.165,0.,1.);h=np.clip((y-.884)/.093,0.,1.)
            return mix_weights(({calf:1},1-f),({hip:1},f*(1-h*.39)),({"pelvis":1},f*h*.39))
        def trousers(y,t,off=0.):
            w,d,z=interp([(.428,.047,.055,-.038),(.504,.052,.059,-.033),(.560,.052,.060,-.033),
                          (.620,.061,.068,-.036),(.700,.066,.076,-.034),(.790,.072,.083,-.034),
                          (.873,.071,.079,-.035),(.948,.065,.072,-.037),(.988,.058,.068,-.033)],y)
            # Cloth bunches in shallow crossed creases at the knee of fitted
            # trousers, rendered without artificial segment breaks.
            knee=np.exp(-((y-.62)/.095)**2)
            front=max(0.,np.cos(t))
            wr=.0036*np.sin(5.4*t+56*y)*knee+.0033*np.sin(82*y-3.5*np.sin(t))*knee
            compression=.0065*np.sin((y-.60)*113+3.0*np.cos(t)+.5*np.sin(3*t))*np.exp(-((y-.641)/.076)**2)
            wr+=compression*(.27+.73*front)+.0035*np.sin(7*t+42*y)*np.exp(-((y-.795)/.092)**2)

            wr+=.0024*np.sin(4.8*t-9*y)*np.sin(np.clip((y-.59)/.4,0,1)*PI)
            taper=.70+.30*np.clip((y-.520)/.101,0.,1.)
            return v3((center_x+(w+wr+off)*taper*np.sin(t),y,z+(d+wr+off)*taper*np.cos(t)))
        angles=np.linspace(-PI,PI,23,endpoint=False)
        g.grid(C,[[trousers(y,t)for t in angles]for y in np.linspace(.455,.989,18)],lw,wrap=True,
               inside=(center_x,.74,-.035),shade=.73,name="fitted black trousers folds")
        # Slim back and outer seam, passes under the tunic hem and down to the
        # boot. Small arcs make the bent knee visible against the long cape.
        for t0 in (-1.6,1.65):
            rr=[]
            for y in np.linspace(.505,.923,22):
                t=t0+.09*np.sin(16*y+.3)
                rr.append([trousers(y,t+u*.030,.0015+.0007*(1-u*u))for u in (-1,0,1)])
            g.grid(C,rr,lw,inside=(center_x,.77,-.035),shade=.63,name="trouser overlock stitch")
        # Tall leather boot profile, broad at calf and tapers just above the ankle.
        # No plate greave or bright silver sabaton. The top has the subtle downward V
        # catching the line of the knee in the reference.
        profile=[(.071,.032,.046,-.087),(.120,.034,.043,-.083),(.165,.037,.044,-.079),
                 (.225,.040,.048,-.071),(.310,.050,.055,-.062),(.392,.053,.058,-.049),
                 (.470,.055,.064,-.039),(.510,.057,.066,-.036),(.546,.0555,.067,-.035)]
        def bw(p):
            y=p[1];s0=np.clip((y-.085)/.07,0.,1.)
            k=np.clip((y-.465)/.083,0.,1.)*.49
            return {foot:1-s0,calf:s0*(1-k),hip:s0*k}
        def boot(y,t,off=0.,crease=True):
            w,d,z=interp(profile,y)
            front=max(0.,np.cos(t))
            rip=0.
            if crease:
                rip=.0029*np.sin(85*y+2.4*np.sin(t))*np.exp(-((y-.19)/.073)**2)+.0026*np.sin(64*y+1.3*np.cos(t))*np.exp(-((y-.364)/.07)**2)
                rip+=.0028*np.cos(5*t+3.5*y)
            # At the turned top only, V-notch down on the front, subtle lift
            # at the outside, rather than uniform gold hoop around a boot.
            w0=np.clip((y-.460)/.086,0,1)
            yy=y+(.011*abs(np.sin(t))-.040*front**8)*w0
            return v3((center_x+(w+off+rip)*np.sin(t),yy,z+(d+off+rip)*np.cos(t)))
        g.grid(L,[[boot(y,t)for t in angles]for y in np.linspace(.073,.546,21)],bw,
               inside=(center_x,.31,-.064),wrap=True,shade=1.15,name="high fitted black leather boot")
        q=[[boot(y,t,depth,False)for t in angles]for y,depth in [(.508,.0045),(.518,.0060),(.534,.0052),(.546,.0040)]]
        g.grid(L,q,bw,inside=(center_x,.48,-.039),wrap=True,thick=.0029,shade=.91,name="turned high boot cuff")
        inner=np.array([boot(.546,t,.004,False)for t in angles]);under=inner.copy()
        under[:,0]=center_x+(under[:,0]-center_x)*.77
        under[:,2]=-.038+(under[:,2]+.038)*.76
        under[:,1]-=.020
        g.grid(L,[inner,under],bw,inside=(center_x,.50,-.037),wrap=True,shade=.68,name="boot turned lining at cuff")
        # Rear and outer welt seams remain curved and connected down to the actual
        # shape of the leather shoe.
        for a in (PI,1.12):
            rows=[]
            for y in np.linspace(.115,.523,23):
                t=a+.035*np.sin(11*y)
                rows.append([boot(y,t+u*.04,.0036+.0022*(1-u*u),True)for u in (-1,0,1)])
            g.grid(L,rows,bw,inside=(center_x,.36,-.063),shade=.79,name="boot long sewn welt")
        for side in (-1,1):
            rows=[]
            for y in np.linspace(.177,.491,17):
                f=(y-.177)/.314;t=side*(.37+.33*f+.10*np.sin(PI*f))
                rows.append([boot(y,t+u*.020,.002+.0014*(1-u*u))for u in (-1,0,1)])
            g.grid(L,rows,bw,inside=(center_x,.32,-.06),shade=.84,name="leather boot frontal stitched welt")
        # Anatomical leather shod foot continuous with the boot, real heel and sole.
        last=[(-.148,.032,.063),(-.134,.046,.097),(-.099,.049,.122),(-.061,.047,.112),(-.027,.043,.093),
              (.018,.052,.070),(.063,.050,.051),(.103,.034,.038),(.137,.010,.023)]
        section=[(-.76,.04),(-.99,.16),(-.985,.38),(-.82,.58),(-.61,.78),(-.33,.94),(0,1),
                 (.33,.94),(.61,.78),(.82,.58),(.985,.38),(.99,.16),(.76,.04)]
        def fw(p):
            a=np.clip((p[2]-.016)/.061,0,1);return {foot:1-a,ball:a}
        def row(z,w,h):return np.array([(center_x+q*w,.01+k*(h-.01),z)for q,k in section])
        rr=np.array([row(*l)for l in last]);g.grid(L,rr,fw,inside=(center_x,.028,0),shade=1.12,name="leather foot last")
        top=np.array([r[-1]for r in rr]+[r[0]for r in rr[::-1]])
        sole0=np.array([(center_x+.98*w,.0075+.025*(h-.01),z)for z,w,h in last]+[(center_x-.98*w,.0075+.025*(h-.01),z)for z,w,h in last[::-1]])
        sole1=sole0.copy();sole1[:,1]=-.0090+.0022*np.maximum(0.,(abs(sole1[:,2])-.11)/.035);sole1[:,0]=center_x+.94*(sole1[:,0]-center_x)
        g.grid(L,[top,sole0,sole1],fw,inside=(center_x,.033,0),wrap=True,shade=1.01,name="sole and heel welt")
        p=sole1;mid=p.mean(0);order=sum((np.cross(a-mid,bb-mid)for a,bb in zip(p,np.roll(p,-1,axis=0))),np.zeros(3))
        if order[1]>0:p=p[::-1]
        g.mesh(L,np.vstack((p,mid)),[(i,(i+1)%len(p),len(p))for i in range(len(p))],fw,.71,"ground contact sole")
        # Rounded closed toe and heel, never a separated set of triangular plates.
        for r,sign in ((rr[0],-1),(rr[-1],1)):
            c=r.mean(0);n=sum((np.cross(a-c,b-c)for a,b in zip(r,np.roll(r,-1,axis=0))),np.zeros(3))
            if n[2]*sign<0:r=r[::-1]
            g.mesh(L,np.vstack((r,c)),[(i,(i+1)%len(r),len(r))for i in range(len(r))],fw,.95,"smooth boot toe and heel")
        # A real raised vamp and discrete heel counter fitted to the same last.
        zs,ws,hs=np.array(last).T
        def sole_row(z,offset=0):
            w=np.interp(z,zs,ws);h=np.interp(z,zs,hs)
            return row(z,w+offset,h+offset*.67)
        # Leather toe asym naturally rounds over the last and its true bone bend.
        q=[]
        for f in (0.,.18,.44,.73,1.):
            z=.047+.089*f;r=sole_row(z,.0018+.0026*np.sin(PI*f))
            q.append(r)
        g.grid(L,q,fw,inside=(center_x,.025,.08),shade=.91,name="fitted boot toe vamp")
        for z in (.044,.052):
            q=[sole_row(z-.0022,.0020),sole_row(z+.0022,.0021)]
            g.grid(L,q,fw,inside=(center_x,.024,z),shade=.76,name="toe leather seam")
        c=np.array([sole_row(z,.0015+.002*np.sin(PI*f))for f,z in [(0,-.146),(.25,-.127),(.56,-.106),(1,-.083)]])
        g.grid(L,c,fw,inside=(center_x,.029,-.120),shade=.86,name="leather heel counter")
        # Ankle boot interior bridges leather last to mid-calf through flexion.
        g.hoop(L,bw,[(.067,.031,.038,-.08),(.099,.033,.042,-.086),(.140,.029,.039,-.082)],n=18,cx=center_x,shade=.88,name="ankle boot lining")

def build_geometry(src):
    g=Atelier(src)
    hood(g);black_mask(g);neck(g);chest(g);belt(g);tunic(g);arms(g);cloak(g);legs(g)
    return g

def build(src,out):
    build_geometry(src).export(out)

if __name__=="__main__":
    build(Path(sys.argv[1])if len(sys.argv)>1 else BASE,Path(sys.argv[2])if len(sys.argv)>2 else DEST)
