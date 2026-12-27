"""Build the Hollow Vesper: the assassin shell, not a reskin of the warrior.

Usage: python tools_src/build_living_armor_assassin.py [ORIGINAL_WARRIOR.glb] [OUTPUT.glb]
Requires NumPy; consumes only the warrior's unmodified nodes, materials schema and
inverse bind matrices. All shell geometry below is new. No animation or sockets
are created here. Coordinates are metres in glTF: Y up, +Z toward the face.

Four construction references; no external geometry, imagery or heraldry is used:
- Nuremberg sallet, The Met #25388: a low swept profile and negative-space sightline.
  https://www.metmuseum.org/art/collection/search/25388
- Dō-maru, The Met #22498: divide and close body protection on the side, leaving
  a short dagger-side cut with a three-leaf tasset on the opposite thigh.
  https://www.metmuseum.org/art/collection/search/22498
- Folding armor, The Met #22439: short articulated units over a flexible carrier.
  https://www.metmuseum.org/art/collection/search/22439
- Greaves and sabatons, The Met #23285: the rounded, stepped foot lames follow
  the actual last/heel, with a continuous welt and a reinforced ankle.
  https://www.metmuseum.org/art/collection/search/23285
"""
from __future__ import annotations
import copy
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
RGB = [(0.120,0.168,0.193),(0.429,0.300,0.169),(0.074,0.040,0.031),
       (0.002,0.002,0.003),(0.08,0.32,1.),(0.038,0.034,0.074)]
METAL = [.71,.64,0,0,0,0]
ROUGH = [.40,.48,.76,1,.5,.92]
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
            if not isinstance(bone,str) and not callable(bone):bone=[bone[ix] for ix in used]
        normals=np.zeros_like(p)
        for k in range(3): np.add.at(normals,faces[:,k],cross)
        normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
        # Coherent wear, not random bright specks. No textures/samplers besides the original runtime normal.
        if m in (P,R):
            wave=(np.sin(p[:,0]*43+p[:,1]*18+p[:,2]*33)*.032+
                  np.sin(p[:,0]*9-p[:,1]*28)*.020+
                  np.sin(p[:,2]*155-p[:,1]*71)*.010)
            val=np.clip(.77+wave+(normals[:,1]+.4)*.13,.56,1.)
            # Dark oxide gathers at low edges, brighter hammered crests show bare steel.
            grain=.5*np.sin(p[:,0]*37+p[:,2]*21)*np.cos(p[:,1]*43)+.27*np.sin(p[:,2]*52-p[:,0]*19+p[:,1]*31)
            oxide=np.clip((grain-.22)*.72,0,.32)
            if name in ("swept brow","cheek visor","mask keel","lower visor lamina"):oxide*=.55
            colors=np.stack((val*.95+oxide*.05,val*.989-oxide*.52,val-oxide*.73),axis=1)
            if name in ("lower visor lamina","shoulder fan","folded greave keel","chased falcon lames","overlapping diagonal breast lames"):
                colors*=np.clip(.95+.18*normals[:,1]+.045*np.sin(p[:,1]*73+p[:,2]*25),.76,1.12)[:,None]
            colors*=shade
        elif m in (C,L):
            # Anisotropic ribs in the weave and low-contrast grading from the cowl down.
            weave=.91+.062*np.sin(p[:,1]*54.+p[:,0]*43.+p[:,2]*21.)+.025*np.cos(p[:,1]*132-p[:,2]*34)
            if m==C:
                weave+=.055*normals[:,1]; colors=np.stack((weave*1.015,weave*.975,weave),axis=1)*shade
            else:colors=np.stack((weave*.99,weave*.974,weave*.955),axis=1)*shade
            if name in ("quilted lining","soft cuissard gaiter","slashed arming sleeve","hollow padded doublet","pauldron lining","quilted elbow"):
                colors*=np.array([.53,.56,.42])
            elif name in ("hollow bias-wrapped neck","folded high collar","dropped hood skirts"):
                colors*=np.array([.82,.87,.98])
            elif name in ("anatomical leather last","jointed glove finger","wrist backing"):
                colors*=np.array([.64,.67,.71])
        else:colors=np.ones_like(p)*shade
        tex=np.stack(((p[:,0]+.35*p[:,2])/.42,(p[:,1]+.15*p[:,2])/.42),axis=1)
        if isinstance(bone,str):bones=[{bone:1.}]*len(p)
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
            if mi in (P,R):
                a,b,c=pos[faces].transpose(1,0,2);fn=np.cross(b-a,c-a)
                major=np.argmax(abs(fn),axis=1)
                sign=(fn[np.arange(len(fn)),major]<0).astype(int)
                keys,inv=np.unique(faces*6+(2*major+sign)[:,None],return_inverse=True)
                ids=keys//6;choice=(keys%6)//2;sg=np.where(keys%2,-1.,1.)
                pos,normal,color,joints,weights=(z[ids] for z in (pos,normal,color,joints,weights))
                across=(choice+1)%3;up=(choice+2)%3;ixyz=np.arange(len(ids))
                uv=np.column_stack((pos[ixyz,across]*sg,pos[ixyz,up]))/.60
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
        j["meshes"]=[dict(name="Vesper",primitives=prim)]
        # Object node stays LivingArmor; animations / script paths and bone names remain unchanged.
        j["asset"]["generator"]="Ascendancy • Hollow Vesper • original procedural shell"
        while len(raw)%4:raw.append(0)
        j["buffers"]=[dict(byteLength=len(raw))]
        st=json.dumps(j,separators=(",",":"),ensure_ascii=True).encode();st+=b" "*((-len(st))%4)
        out.parent.mkdir(parents=True,exist_ok=True);out.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(st)+len(raw))+struct.pack("<I4s",len(st),b"JSON")+st+struct.pack("<I4s",len(raw),b"BIN\0")+raw)
        counts=[sum(len(piece[6]) for piece in parts) for parts in self.geos]
        print("Hollow Vesper",sum(counts),"triangles",counts,len(out.read_bytes()),"bytes")

def torso_weights(p):
    y=p[1]
    keys=[(.99,"pelvis"),(1.12,"spine_01"),(1.245,"spine_02"),(1.38,"spine_03")]
    if y<=keys[0][0]:return {keys[0][1]:1.}
    for (lo,a),(hi,b) in zip(keys,keys[1:]):
        if y<=hi:
            t=(y-lo)/(hi-lo);return {a:1.-t,b:t}
    return {"spine_03":1.}

def head(g):
    b="Head"
    # Cross sections around the face aperture (not lathed round the neck). The deep cut
    # under the brow reveals black air, with a swept pointed tail viewed in profile.
    arch=np.array([(-.075,1.637),(-.101,1.678),(-.104,1.721),(-.086,1.765),
                   (-.057,1.796),(-.020,1.822),(.009,1.832),(.055,1.801),
                   (.084,1.769),(.098,1.728),(.097,1.681),(.071,1.642),
                   (.043,1.617),(.008,1.604),(-.039,1.618)])
    center=np.array([0.,1.714]); hood=[]
    for layer,(sx,sy,z) in enumerate([(1.,1.,.097),(1.075,1.03,.083),
            (1.12,1.075,.051),(1.17,1.105,.010),(1.12,1.06,-.042),
            (.99,.95,-.093),(.82,.80,-.129),(.65,.61,-.154),
            (.42,.44,-.170),(.26,.31,-.190),(.075,.085,-.211)]):
        ring=[]
        for i,(x,y) in enumerate(arch):
            drift=layer/10
            px=x*sx-.028*drift**1.4
            slash=np.clip((1.705-y)/.068,0.,1.)*max(0.,1.-layer/4.8)*max(0.,-x/.104)
            px*=1.-.24*slash
            # The point drops over the nape; no tall conical cap.
            py=center[1]+(y-center[1])*sy-.068*drift**1.3
            if y<1.70: py-=.045*((1.7-y)/.1)*(1.-drift*.68)
            pz=z+(.04*max(0,(y-1.705)/.13)-.012*abs(x)/.105)*max(0,1.-layer/6)
            pz-=.020*slash
            pz+=.034*math.exp(-((y-1.824)/.046)**2-(x/.057)**2)*max(0.,1-layer/3.6)
            fold=.005*math.sin(i*2.4+.73*layer)*math.sin(PI*drift)
            ring.append([px+np.sign(x)*fold,py+fold,pz])
        hood.append(ring)
    g.grid(C,hood,b,inside=(0,1.716,-.019),wrap=True,thick=.003,name="bias cut hood")
    # The rolled dark lining at the entry; no floating rings.
    lip=np.array(hood[0]);inner=lip.copy();inner[:,0]*=.953;inner[:,1]=1.714+(inner[:,1]-1.714)*.955;inner[:,2]-=.006
    g.grid(L,[inner,lip,hood[1]],b,inside=(0,1.714,.0),wrap=True,name="burnished hood edge")
    top=6
    g.stitch(C,b,[v3(r[top])+v3((0,.0018,0)) for r in hood[1:8]],.0025,1.12,"crown seam")
    # Fold lines taper into the nape, not tech piping, and are only visible at close distance.
    for idx in (4,8):
        pts=[v3(r[idx]) for r in hood[1:7]]
        g.stitch(C,b,pts,.0016,1.10,"cowl turn")
    # Deep hollow behind the eye slit; no human face, solid dome or neck mannequin.
    g.hoop(V,b,[(1.647,.053,.041,.009),(1.693,.078,.064,.008),
                 (1.746,.08,.064,.008),(1.780,.054,.046,.002)],n=10)
def forged_mask(g):
    """One embossed face plate with real slit cutouts. Recesses are missing
    triangles backed by the deep empty shell, not decals or overlapping faces."""
    b="Head"
    def half(s,x,y):
        # Spring the width/throat into four large facets, with a ridge down the
        # centre. The temple sits back INSIDE the rolled opening of the hood.
        z=.119-.042*abs(x/.085)**1.68-.012*min(1,abs(y-1.708)/.095)
        z+=.0060*max(0.,1.-abs(x/.027))
        return v3((s*x,y,z))
    for s in (-1,1):
        us=np.array([.017,.12,.23,.32,.42,.50,.60,.68,.77,.87,1.])
        vs=np.array([0,.14,.28,.335,.43,.485,.62,.83,.955,1.])
        def point(u,v):
            x=.083*u
            low=1.64+.046*u**1.65
            hi=1.706+.031*np.sin(u*1.52)
            y=low+(hi-low)*v +.004*np.sin(PI*u)*np.sin(PI*v)
            p=half(s,x,y);p[2]+=.002*np.sin(PI*v)*np.sin(PI*u)
            p[2]-=.003*max(0,1-abs(v-.962)*22)
            return p
        pts=[point(u,v) for v in vs for u in us];fs=[]
        nu=len(us)
        for i in range(len(vs)-1):
            for j in range(nu-1):
                # Three staggered openings per cheek. One may see the void through them.
                if (i==2 and 2<=j<=4) or (i==4 and 4<=j<=6) or (i==6 and j==8):continue
                q=i*nu+j;fs.extend(((q,q+1,q+nu+1),(q,q+nu+1,q+nu)))
        if s<0:fs=[(x,z,y) for x,y,z in fs]
        g.mesh(P,pts,fs,b,.94,"forged pierced cheek")
        q=np.array([[point(u,v)+v3((0,0,.0015)) for u in us[::2]]for v in (.92,.946)])
        g.grid(P,q,b,inside=(0,1.69,0),shade=1.20,name="visor turned edge")
        # A single clean pressed brow, not several intersecting plates over the eye.
        rr=[]
        for v in (0,.10,.48,.84,1.):
            row=[]
            for u in us:
                xl=.086*u;lo=1.719+.027*np.sin(u*1.53)
                hi=1.794-.018*u**1.2
                pp=half(s,xl,lo+(hi-lo)*v);pp[2]+=.009*(1.-v)-.015*v
                pp[2]+=.008*np.sin(PI*v)*np.sin(PI*u)
                pp[1]+=.008*(1.-u)**3*v
                row.append(pp)
            rr.append(row)
        g.grid(P,rr,b,inside=(0,1.72,0),shade=.94,name="sallet brow")
        # The top half of the folded ridge catches the torchlight; narrow eyes are
        # inset, so most of the opening stays dark when the armour wakes.
        spark=[]
        for v in (0.,1.):
            row=[]
            for u in (.15,.28,.52,.70):
                y=1.708+.030*np.sin(u*1.52)
                pt=half(s,.083*u,y);pt[1]+=(.001+.005*np.sin(PI*(u-.1)/.69))*v
                pt[2]-=.005;row.append(pt)
            spark.append(row)
        g.grid(E,spark,b,inside=(0,1.69,0),name="inset ember")
        # Real stamped fastener proud of the temple.
        u=.86;cv=half(s,.081*u,1.753);cv[2]+=.008
        pts=[cv+v3((s*np.cos(t)*.0048,np.sin(t)*.005,.0003))for t in np.linspace(0,TAU,6,endpoint=False)]
        g.panel(R,b,pts,(s*.56,.04,.82),bulge=.0017,thick=.001,name="temple rivet")
    # A solid turned ridge directly joins the two halves.
    q=[(0.,1.637,.115),(-.008,1.650,.118),(-.005,1.704,.122),(0.,1.707,.126),
       (.005,1.704,.122),(.008,1.650,.118)]
    g.panel(P,b,q,(0,-.06,.998),bulge=.003,thick=.001,shade=.96,name="folded nose keel")


def trunk(g):
    # The padded carrier is a supple hollow shell; the false diagonally stitched breast
    # buckles over it. The waist flexes rather than moving with the entire chest.
    g.hoop(C,torso_weights,[(.968,.128,.088,-.034),(1.014,.141,.101,-.030),
        (1.079,.114,.088,-.023),(1.160,.119,.087,-.022),(1.25,.130,.095,-.022),
        (1.345,.150,.092,-.022),(1.43,.151,.087,-.022),(1.482,.125,.079,-.029),
        (1.495,.076,.063,-.030)],n=8,thick=0.,name="hollow padded doublet")
    # Three long, broad overlapping breast leaves curve around the ribs, notch to
    # one side and are neither concentric bands nor a borrowed warrior breastplate.
    for i,(lo,h,w,zrad,del_y) in enumerate([(1.125,.116,.141,.116,.026),(1.195,.133,.154,.124,.032),
        (1.276,.151,.175,.127,.032),(1.366,.109,.183,.122,.026)]):
        def breast_warp(p,t,j,n):
            top=1.-j/(n-1.)
            front=max(0.,math.cos(t))
            p[1]+=.033*math.sin(t)+.014*max(0.,-math.cos(t))-.042*(front**4)*top
            p[2]+=.015*front**5*(1.-abs(2*j/(n-1)-1))
            if i==3:
                # The neckline of the breastplate is lowered locally at the
                # off-arm scye. A high square corner here pokes through the
                # shoulder cape when the clavicle falls in the native idle.
                rise=j/(n-1.)
                arch=max(0.,math.sin(t))**1.2*rise
                p[0]*=1.-.175*arch
                p[2]=-.019+(p[2]+.019)*(1.-.080*arch)
                p[1]-=.030*arch
            return p
        rr=[(lo,wid,zr,-.019) for wid,zr in [(w*.98,zrad*1.01)]]
        rr+=[(lo+.010,w*1.014,zrad*1.027,-.019),(lo+h*.49,w*1.025,zrad*1.04,-.019),
             (lo+h,w*1.012,zrad*.92,-.02)]
        g.hoop(P,["spine_01","spine_02","spine_03","spine_03"][i],rr,n=18,warp=breast_warp,thick=0.,shade=.90+.038*i,name="overlapping diagonal breast lames")
        # Chamfered leading lip catches the light, same steel, not gold hoops.
        def lip(p,t,j,n):
            p[1]+=.033*np.sin(t)+.014*max(0.,-np.cos(t))-.042*max(0.,np.cos(t))**4
            return p
        g.hoop(P,["spine_01","spine_02","spine_03","spine_03"][i],[(lo+.001,w*.984,zrad*1.028,-.019),(lo+.006,w*1.012,zrad*1.035,-.019)],n=18,
               warp=lip,shade=1.10,name="turned plate edge")
    # Visible waist construction in front and rear; turned edge, single offset clasp.
    g.hoop(L,torso_weights,[(1.025,.143,.107,-.025),(1.034,.150,.114,-.025),
             (1.076,.147,.111,-.024),(1.086,.141,.103,-.024)],n=16,thick=0.,name="waist belt")
    def badge(cx,y,z,s):
        diamond=[(cx-.018*s,y,z),(cx-.004*s,y+.022*s,z+.001),(cx+.022*s,y+.009*s,z),
                 (cx+.019*s,y-.012*s,z),(cx-.003*s,y-.023*s,z)]
        g.panel(R,torso_weights,diamond,(0,0,1),bulge=.004*s,thick=.004*s,name="aged clasp")
        inn=[(cx+(x-cx)*.55,y+(yy-y)*.55,z+.004*s) for x,yy,zz in diamond]
        g.panel(P,torso_weights,inn,(0,0,1),bulge=.002*s,name="clasp inlay")
    badge(.070,1.05,.074,1.1)  # the high collar already carries its full cast brooch
def arms(g):
    for s,side in [(1,"l"),(-1,"r")]:
        pre="upperarm_"+side; fore="lowerarm_"+side; hand="hand_"+side
        a,b,c=(g.B[n].copy() for n in (pre,fore,hand))
        # Strips following the arm are templated in signed local right-handed units.
        def pos(x,y,z):return v3((s*x,y,z))
        def panel(m,bone,pts,no,**kw):
            g.panel(m,bone,[pos(*pt) for pt in pts],(s*no[0],no[1],no[2]),**kw)
        # Under-collar ends toward the clavicle; a cut-out between the arming pad
        # and articulated elbow is deliberately empty. No undersuit, ball-socket or
        # pumpkin-shaped pauldron.
        g.tube(C,pre,a,b,[(-.065,.052,.058),(.045,.055,.060),(.255,.049,.052),(.335,.043,.050)],n=8,
               name="pauldron lining")
        # Elbow cops have a wing, short on the knife side; only the top joint is enclosed.
        g.tube(C,fore,b,c,[(-.12,.034,.038),(-.02,.040,.040),(.11,.040,.040),(.19,.039,.039),(.31,.037,.037)],
               n=8,name="quilted elbow")
        for back in (1,-1):
            z=b[2]+back*.049
            panel(P,fore,[(.402,1.464,z),(.426,1.486,z+back*.002),(.459,1.493,z),
                  (.484,1.468,z),(.478,1.439,z+back*.006),(.448,1.415,z+back*.002),
                  (.420,1.429,z)],(0,.05,back),bulge=.011,name="faceted cop")
        # Thumb-side openings of the bracers and two diagonal laps differ from thigh plates.
        g.tube(L,fore,b,c,[(.061,.031,.031),(.13,.038,.039),(.22,.041,.042),(.34,.041,.041),(.64,.034,.034),(.90,.028,.031)],
               n=8,name="bracer lining")
        def armwarp(p,t,i,n):
            p[0]+=s*(.017*np.cos(t+.5)-.007*np.cos(2*t))*(1.-i/(n-1))
            p[1]+=.003*np.cos(t*4) ;return p
        g.tube(P,fore,b,c,[(.10,.053,.055),(.16,.059,.056),(.39,.055,.053),
                 (.71,.041,.043),(.9,.034,.037)],n=11,t0=-2.69,t1=2.13,warp=armwarp,
                 thick=.002,shade=.95,name="offset vambrace")
        # The visible faceted front ridge runs with the knife arm (no hidden blade).
        panel(P,fore,[(.474,1.455,-.016),(.493,1.481,-.019),(.527,1.481,-.020),
               (.636,1.462,-.026),(.658,1.446,-.028),(.58,1.446,-.018),
               (.494,1.438,-.019)],(0,.12,1),bulge=.006,thick=.003,shade=1.04,name="bracer spine")
        for i,t in enumerate((.25,.74)):
            g.tube(L,fore,b,c,[(t,.053-i*.015,.055-i*.014),(t+.038,.052-i*.014,.055-i*.014)],
                   n=8,t0=1.80,t1=3.93,thick=0.,shade=.84,name="rear tie")
        # Compact leather palm backed with an original articulated metacarpal plate.
        g.tube(L,hand,c,pos(.792,1.451,-.073),[(.04,.026,.033),(.45,.030,.052),(.96,.021,.047)],n=8,name="fingerless gauntlet palm")
        panel(P,hand,[(.692,1.473,-.097),(.706,1.486,-.113),(.765,1.478,-.126),
                 (.787,1.467,-.113),(.789,1.474,-.049),(.767,1.478,-.016),
                 (.723,1.483,-.019),(.700,1.479,-.032)],(0,1,.02),bulge=.007,
                 thick=.004,name="metacarpal guard")
        for finger,rad in (("thumb",.015),("index",.0123),("middle",.0125),("ring",.0118),("pinky",.0102)):
            for k in (1,2,3):
                bn=f"{finger}_0{k}_{side}"
                a1=g.B[bn]; a2=g.B[f"{finger}_0{k+1}"+("_leaf" if k==3 else "")+"_"+side]
                radius=rad*(1.-.10*(k-1))
                g.tube(L,bn,a1,a2,[(-.03,radius*.77,radius*.74),(.45,radius,radius),(1.,radius*.66,radius*.69)],ref=(0,1,0),n=5,
                      name="jointed glove finger")
                if k<3:
                    g.tube(P,bn,a1,a2,[(.05,radius*1.05,radius*.98),(.84,radius*.97,radius*.93)],ref=(0,1,0),n=5,
                          t0=-1.23,t1=1.31,shade=.98,name="phalange lame")

def greaves_and_cuisses(g,s,side):
    """Tailor soft close-fitting gaiters under a solid folded frontal blade.
    All inlays and straps share one pattern surface with their parent, avoiding
    the cut-through of placing flat boxes against curved animated limbs."""
    thigh,calf,foot=[q+"_"+side for q in ("thigh","calf","foot")]
    h,k,a=[g.B[q] for q in (thigh,calf,foot)]
    def mk(a,b,profiles,wrinkles):
        ts,rx,rz=np.array(profiles).T
        def pattern(t,ang,off=0.):
            w=np.interp(t,ts,rx);d=np.interp(t,ts,rz)
            noise=wrinkles*(np.cos(t*42-ang*2)+.4*np.sin(ang*5+t*9))*.00095
            center=a+(b-a)*t
            return center+v3((s*(w+off+noise)*np.sin(ang),0.,(d+off+noise)*np.cos(ang)))
        return pattern
    shin=mk(k,a,[(-.05,.044,.044),(.04,.048,.051),(.16,.050,.057),(.30,.057,.061),
        (.47,.053,.056),(.64,.041,.045),(.80,.032,.041),(.94,.028,.036),(1.04,.029,.036)],1.)
    leg=mk(h,k,[(.02,.064,.079),(.16,.073,.084),(.30,.075,.084),(.51,.069,.079),
        (.70,.058,.072),(.85,.051,.061),(.96,.046,.053),(1.03,.045,.050)],.88)
    def sheet(pattern,m,bone,fsteps,t0,t1,y0,y1,n,off=0.,shade=1.,name="",warp=None):
        rows=[]
        for f in fsteps:
            row=[]
            for u in np.linspace(0,1,n):
                t=t0+(t1-t0)*u
                y=y0(t,u) if callable(y0) else y0; end=y1(t,u) if callable(y1) else y1
                p=y+f*(end-y)
                depth=off(f,u) if callable(off) else off
                if warp:p,t,depth=warp(p,t,depth,f,u)
                row.append(pattern(p,t,depth))
            rows.append(row)
        middle=(k+a)*.5 if bone==calf else (h+k)*.5
        g.grid(m,rows,bone,inside=middle,shade=shade,name=name)
        return np.array(rows)
    sheet(shin,C,calf,[-.01,.19,.39,.61,.82,1.],-PI,PI,-.035,1.026,11,
          off=-.001,shade=.72,name="soft cuissard gaiter")
    sheet(leg,C,thigh,[0,.17,.39,.65,1],-PI,PI,.02,1.025,11,
          off=-.001,shade=.84,name="quilted lining")
    # Short asymmetric front cuisse: points away from the knee at the inner thigh,
    # sweeps long on the outside. Three planes, two relieved ribs, a folded leading lip.
    c0=lambda t,u:(.59 if side=="l" else .20)+.06*np.sin(t-.6)
    c1=lambda t,u:.80+.08*np.sin(t+.25)-.10*(abs(u-.44)*2)**1.4
    def cu_depth(f,u):
        return .003+.009*math.sin(PI*u)**1.4+.010*max(0,1-abs(u-.62)*6)*math.sin(PI*f)
    rr=sheet(leg,P,thigh,[0,.055,.31,.61,.89,1],-1.09,1.87,c0,c1,12,cu_depth,.92,"fluted riding cuisse")
    g.grid(P,[rr[-1],.18*rr[-2]+.82*rr[-1]],thigh,inside=(h+k)/2,shade=1.15,name="bright cuisse bevel")
    # Partial bank of two visibly quilted fine ridges on exposed inner linen.
    for ph in (.12,.33,.55,.78):
        def spiral(t,u,ph=ph):return ph+.09*u
        sheet(leg,L,thigh,[0,1],-2.61,-1.0,spiral,lambda t,u:spiral(t,u)+.012,8,
             .0016,.81,"lining seam")
    # Poleyn shell forms one articulated shield across the joint instead of a
    # floating ball in a socket. Back of the knee remains a dark hinge.
    y0=lambda t,u:-.048+.033*abs(2*u-1)**1.4
    y1=lambda t,u:.103+.072*max(0,1.-abs(u-.46)*2.2)**1.4
    def cop(f,u):return .004+(.020*math.sin(PI*u)**1.8+.004)*math.sin(PI*f)
    rr=sheet(shin,P,calf,[0,.12,.44,.73,1.],-1.92,2.06,y0,y1,13,cop,
             1.12,"fan poleyn")
    # A narrow blade-shaped elbow-like wing on the outside only.
    sheet(shin,P,calf,[0,.28,1.],1.31,2.59,
          lambda t,u:.003-.043*math.sin(PI*u),
          lambda t,u:.087+.024*math.sin(PI*u),8,
          lambda f,u:.007+.009*np.sin(PI*u)*np.sin(PI*f),.94,"lateral poleyn wing")
    # Sculpted crest starts BELOW the poleyn and tapers to a point over the ankle.
    # At 2/3 shin the sheet becomes a narrower blade, with dark straps behind it.
    def end(t,u):return (.57 if side=="r" else .64)+(.15 if side=="r" else .29)*max(0.,1.-abs(u-.43)*2.43)**1.16
    def cut(p,t,d,f,u):return p,t*(1.-.29*f**1.6)+.078*np.sin(f*2.3),d
    def keel(f,u):return .003+.019*max(0.,1.-abs(u-.43)*4)**1.3*(.45+.55*np.sin(PI*f))
    rr=sheet(shin,P,calf,[0,.085,.30,.56,.80,1.],-1.48,1.65,
             lambda t,u:.133+.07*abs(u-.5)*2,end,13,keel,.96,"folded greave keel",cut)
    # The ridge proper is a different reflective facet, not a bright wire under the knee.
    for d0,d1,br in [(.397,.432,.75),(.432,.46,1.23)]:
        rr=[]
        for f in (.07,.27,.54,.78,.96):
            row=[]
            for u in (d0,d1):
                t=-1.48+u*3.13;lo=.133+.07*abs(u-.5)*2;p=lo+(end(t,u)-lo)*f
                p,t,dep=cut(p,t,keel(f,u)+.0025,f,u);row.append(shin(p,t,dep))
            rr.append(row)
        g.grid(P,rr,calf,inside=(k+a)/2,shade=br,name="hammered ridge")
    # Brush-silver rolled edge on one side takes light from the dungeon torches.
    for r,rear in [(.27,False),(.59,True),(.86,False)]:
        def y(t,u,rr=r):return rr+.035*np.sin(t+(.6 if rear else -.2))
        sheet(shin,L,calf,[0,1.],1.45,TAU-1.31,y,lambda t,u:y(t,u)+.031,11,
              .004,1.04,"greave fastening")
        # Closed cuff wraps ONLY under the skirt of the steel frontrise.
        if r==.86:
            sheet(shin,L,calf,[0,1.],-1.38,1.53,y,lambda t,u:y(t,u)+.031,7,.004,.90,"ankle tie")
    # Small pewter hinge rivets outside the knee and the bronze collar of the ankle.
    for pat,bn,f,t in [(shin,calf,.014,1.46),(leg,thigh,.34,1.53)]:
        center=pat(f,t,.010);normal=unit(v3((s*np.sin(t),.03,np.cos(t))))
        tangent=unit(np.cross((0,1,0),normal))
        base=[center+.005*(np.cos(ti)*tangent+np.sin(ti)*v3((0,1,0))) for ti in np.linspace(0,TAU,7,endpoint=False)]
        g.panel(R,bn,base,normal,bulge=.003,thick=.002,name="hinge rivet")
    sabaton(g,s,side,foot,"ball_"+side)


def sabaton(g,s,side,foot,ball):
    x=g.B[foot][0]
    def toe_weights(p): 
        t=np.clip((p[2]-.016)/.064,0,1)
        return {foot:1.-t,ball:t}
    # A foot last with forefoot sloping strictly down to the pointed toe; both the
    # heel and arch have distinct silhouettes. Scale independent of foot pose.
    cross=[(-.73,.05),(-1,.16),(-.97,.44),(-.72,.72),(-.34,.94),
           (0,1),(.34,.94),(.72,.72),(.97,.44),(1,.16),(.73,.05)]
    last=[(-.148,.030,.062),(-.134,.045,.097),(-.099,.047,.119),
          (-.061,.043,.116),(-.027,.039,.097),(.019,.047,.069),
          (.063,.045,.054),(.103,.029,.039),(.139,.006,.022)]
    def body(z,w,h):return np.array([(x+dx*w,.01+y*(h-.01),z) for dx,y in cross])
    rows=[body(*line) for line in last]
    g.grid(L,rows,toe_weights,inside=(x,.03,0),name="anatomical leather last")
    # Join the soles to the ACTUAL two boundary rails of the upper. All rail
    # positions and their weights are shared, including at the toe in a lunge.
    skin=np.array([r[-1] for r in rows]+[r[0] for r in reversed(rows)])
    outline=np.array([(x+.97*w,.012+.075*(h-.010),z) for z,w,h in last]+
                     [(x-.97*w,.012+.075*(h-.010),z) for z,w,h in reversed(last)])
    low=outline.copy();low[:,1]=-.0060
    low[:,1]+=.004*np.clip((low[:,2]-.09)/.055,0,1)+.003*np.clip((-.123-low[:,2])/.031,0,1)
    low[:,0]=x+.94*(low[:,0]-x)
    # Explicit material side rail. Its vertices meet both neighbouring surfaces
    # instead of a dark strip floating 3-8 mm below the leather lower edge.
    g.grid(L,[low,outline],toe_weights,inside=(x,.0,-.012),wrap=True,shade=.78,name="bevelled sole welt")
    g.grid(L,[outline,skin],toe_weights,inside=(x,.045,-.012),wrap=True,shade=.81,name="stitched footbed")
    q=np.array(low);cen=q.mean(0)
    order=sum((np.cross(aa-cen,bb-cen) for aa,bb in zip(q,np.roll(q,-1,axis=0))),np.zeros(3))
    if order[1]>0:q=q[::-1]
    g.mesh(L,np.vstack((q,cen)),[(i,(i+1)%len(q),len(q)) for i in range(len(q))],toe_weights,.73,"contact sole")
    for q,sign in ((np.array(rows[0]),-1),(np.array(rows[-1]),1)):
        cc=q.mean(0);n=sum((np.cross(aa-cc,bb-cc) for aa,bb in zip(q,np.roll(q,-1,axis=0))),np.zeros(3))
        if n[2]*sign<0:q=q[::-1]
        g.mesh(L,np.vstack((q,cc)),[(i,(i+1)%len(q),len(q)) for i in range(len(q))],toe_weights,.78,"closed last ends")
    calf="calf_"+side
    def ankle_join(p):
        t=np.clip((p[1]-.084)/.051,0.,1.)
        return {foot:1.-t,calf:t}
    g.hoop(L,ankle_join,[(.063,.031,.044,-.079),(.102,.032,.039,-.083),
            (.141,.025,.031,-.081)],n=8,cx=x,shade=.71,name="hollow boot tongue")
    # Counter (reinforced heel): short and cut away at the ankle.
    heel=[]
    for y,w in [(.015,.042),(.043,.049),(.094,.031)]:
        heel.append([(x+w*np.sin(t),y,-.09+.056*np.cos(t)) for t in np.linspace(1.36,4.93,12)])
    g.grid(P,heel,foot,inside=(x,.055,-.09),name="heel counter")
    boundaries=[-.104,-.063,-.022,.015,.050,.086,.138]
    zj=np.array([r[0] for r in last]); widths=np.array([r[1] for r in last]);heights=np.array([r[2] for r in last])
    for idx,(z0,z1) in enumerate(zip(boundaries,boundaries[1:])):
        sec=[];angle=np.linspace(-1.49,1.49,7)
        for f in (0.,.38,1.):
            r=[]
            for ang in angle:
                # Per-side x and real y of the existing leather last at this position;
                # coincident vertices at the seam would shimmer in Godot.
                q=np.sin(ang);z=z0+.0011+(z1-z0-.0022)*f+.0022*np.cos(ang)**2
                w=np.interp(z,zj,widths);h=np.interp(z,zj,heights)
                fac=np.interp(abs(q),[0,.34,.72,.97,1],[1.,.94,.72,.44,.16])
                y=.01+fac*(h-.01)+.0038+.0028*(1.-f)+.002*np.sin(PI*f)
                r.append((x+(w+.0018)*q,y,z))
            sec.append(r)
        g.grid(P,sec,toe_weights,inside=(x,.018,(z0+z1)/2),shade=.90+.023*idx,name="articulated sabaton scales")
        edge=np.array(sec[-1]);below=edge.copy();below[:,1]-=.0017;below[:,2]+=.0004
        g.grid(P,[edge,below],toe_weights,inside=(x,.018,(z0+z1)/2),shade=.98,name="turned sabaton nose")
    # Ankle flap bridges the shin and cuff in raised as well as planted poses.
    for sg in (-1,1):
        poly=[(x+sg*.032,.119,-.108),(x+sg*.027,.134,-.084),(x+sg*.034,.117,-.049),
              (x+sg*.042,.078,-.038),(x+sg*.047,.074,-.103)]
        g.panel(P,foot,poly,(sg,0,.05),bulge=.005,thick=.002,shade=.88,name="ankle petal")

def finish(g):
    # Joining the high neck to the hood: even when the head pitches and the two
    # clavicles roll apart, the nape and front scarf follow adjacent bones.
    def neckweight(p):
        y=p[1];t=np.clip((y-1.502)/.061,0,1);h=np.clip((y-1.547)/.069,0,1)
        return {"spine_03":1.-t,"neck_01":t*(1.-h),"Head":t*h}
    def collar(p,t,i,n):
        ang=np.cos(t);p[1]+=.011*np.sin(2*t)+.007*np.cos(3*t+.5*i)
        p[2]+=.0048*np.sin(5*t+.7*i);return p
    g.hoop(C,neckweight,[(1.477,.113,.091,-.023),(1.527,.108,.097,-.016),
           (1.568,.096,.092,-.015),(1.593,.089,.09,-.017),
           (1.628,.085,.086,-.020),(1.65,.066,.067,-.015)],n=9,
           warp=collar,shade=.86,name="hollow bias-wrapped neck")
    for i,(y,rx,rz) in enumerate([(1.527,.112,.105),(1.553,.105,.101),(1.577,.103,.101),(1.603,.097,.096)]):
        def wrinkle(p,t,j,n):
            p[1]+=.014*np.sin(t+.75*i)+.005*np.cos(t*2.);p[2]+=.0025*np.cos(t*4-.3*i)
            return p
        g.hoop(C,neckweight,[(y,rx*.90,rz*.93,-.019),(y+.009,rx,rz,-.018),
                 (y+.019,rx*.935,rz*.945,-.018)],n=10,warp=wrinkle,
                 shade=1. if i%2 else .88,name="folded high collar")
    # Left and right folds fall out from the helmet to the neck rather than leaving
    # a mannequin head floating above a black circular cutout.
    for s in (-1,1):
        rows=[]
        for f in (0.,.18,.42,.70,1.):
            row=[]
            for v in np.linspace(0,1,8):
                t=s*(.73+v*1.83)
                rx=.105-.016*f;rz=.119-.026*f
                y=1.705-.13*f-.050*v*f+.02*np.sin(PI*v)+.005*np.sin(4*PI*v-.4*f)
                x=np.sin(t)*rx+ .006*s*np.sin(3.5*PI*v-.7*f)
                z=np.cos(t)*rz-.029-.014*v*f
                row.append((x,y,z))
            rows.append(row)
        g.grid(C,rows,neckweight,inside=(0,1.63,-.018),shade=.94,name="dropped hood skirts")
    # The joined shoulder hood drops only to the LEFT of the sternum, following
    # the crescent of the collar. Five unequal pleats are tension lines, not spikes.
    # Fit the actual woven mantle over the metal shell underneath (not to a
    # generic ellipsoid): in 3/4 the upper diagonal steel plate otherwise breaks
    # through the left lapel as an unexplained sliver. Cast a ray in the wearer's
    # horizontal rest-plane, then skin the tailored fabric normally.
    steel=np.concatenate([v[f] for group in (g.geos[P],g.geos[R])
                           for v,_,_,_,_,_,f,part in group if part in
                           ("overlapping diagonal breast lames","turned plate edge")])
    sa,sb,sc=steel.transpose(1,0,2);e1=sb-sa;e2=sc-sa
    def clear_shell(p):
        origin=v3((0.,p[1],-.018))
        delta=p-origin; length=np.linalg.norm(delta)
        if length<=.002:return p
        ray=delta/length;h=np.cross(np.broadcast_to(ray,e2.shape),e2)
        det=(e1*h).sum(1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-9)
        support=length
        for dy in (-.028,0.,.028):
            sr=origin+v3((0.,dy,0.))-sa;u=(sr*h).sum(1)*inv;q=np.cross(sr,e1)
            v=(q*ray).sum(1)*inv;along=(e2*q).sum(1)*inv
            ok=(abs(det)>1e-9)&(u>=-.0005)&(v>=-.0005)&(u+v<=1.0005)&(along>.012)
            if np.any(ok):
                support=max(support,float(np.max(along[ok]))+.0115)
        p=origin+support*ray
        return p

    def small_mantle(p,t,i,n):
        fade=1.-i/(n-1)
        # deep over the off shoulder, high at the knife shoulder.
        p[1]-=(.010+.060*max(0.,np.sin(t))+.025*np.maximum(0.,np.cos(t-.53))**3)*fade
        p[1]+=.012*np.sin(3*t-.5)*fade
        p[0]+=.004*np.sin(9*t+.6*i)
        p[2]+=.005*np.cos(12*t-.55*i)*fade+.021*max(0.,np.cos(t))**1.4*fade
        p[0]+=.005*np.sin(t)*fade
        return clear_shell(p)
    g.hoop(C,torso_weights,[(1.452,.196,.137,-.018),(1.467,.191,.137,-.018),
            (1.501,.159,.120,-.018),(1.542,.107,.098,-.020)],n=30,t0=-1.54,t1=3.01,
            warp=small_mantle,shade=.96,name="tailored asymmetric hood mantle")
    # Diagonal belt, with longitudinal relief; a continuous grounded shape that
    # ties the smaller right hip to the left collar, front AND rear.
    def radius(y):
        ys=[1.02,1.10,1.16,1.26,1.36,1.43,1.51]
        return (np.interp(y,ys,[.152,.147,.157,.173,.190,.202,.154]),
                np.interp(y,ys,[.120,.124,.129,.143,.150,.147,.124]))
    def beltpos(t,y,front=True,bias=0.):
        w,d=radius(y);return v3(((w+bias)*np.sin(t),y,-.018+(d+bias)*np.cos(t)))
    def strappoint(s,u,front):
        theta=(-1.23+.027*np.sin(4*s))+(2.25)*s if front else PI+1.23-2.25*s
        y=1.053+.445*s+.009*np.sin(PI*s)
        theta+=u*(.106+.055*np.sin(PI*s));y-=u*.014*(1 if front else -1)
        extra=(.006+.006*np.cos(u*PI/2)+.009*np.exp(-((s-.77)/.16)**2))*(1+.2*np.sin(PI*s))
        return beltpos(theta,y,front,extra)
    for front in (True,False):
        rows=[[strappoint(q,u,front) for u in (-1,-.79,0,.8,1)] for q in np.linspace(0,.795 if front else .38,12 if front else 5)]
        g.grid(L,rows,torso_weights,inside=(0,1.3,-.02),shade=1.25,name="diagonal harness")
        # Quiet grey rim stitches at the hand-spaced attachment points, not a dotted stripe.
        for t in ((.07,.11,.53,.57,.74,.78) if front else (.07,.11)):
            a=strappoint(t,.69,front);b=strappoint(t+.013,.69,front)
            a[2]+=.0015 if front else -.0015;b[2]+= .0015 if front else -.0015
            g.bead(R,torso_weights,a,b,.0016,n=4,shade=.83,name="saddle stitch")
        if front:
            corners=[strappoint(q,u,front) for q,u in ((.21,-1.12),(.265,-1.12),(.265,1.12),(.21,1.12))]
            for a,b in zip(corners,corners[1:]+corners[:1]):g.bead(R,torso_weights,a,b,.0037,n=5,name="chased buckle")
    # Purposeful reveal behind the arm: a lattice of folded leather, not a naked rod.
    for s,side in [(1,"l"),(-1,"r")]:
        upper,lower,hand=[q+"_"+side for q in ("upperarm","lowerarm","hand")];a,b,c=[g.B[k] for k in (upper,lower,hand)]
        for i,ang in enumerate((.29,2.5,-2.03)):
            def wrap(p,t,k,n):
                p[1]+=.003*np.cos(t*4+k*.45);return p
            g.tube(C,upper,a,b,[(.18,.055,.061),(.39,.052,.054),(.66,.043,.045),
                   (.88,.039,.045),(.98,.038,.044)],n=4,t0=ang-.60,t1=ang+.58,
                   warp=wrap,shade=.84 if i==1 else 1.05,name="slashed arming sleeve")
        def p3(x,y,z):return (s*x,y,z)
        wing=[p3(.257,1.486,-.097),p3(.29,1.487,-.113),p3(.371,1.476,-.105),
              p3(.406,1.449,-.085),p3(.387,1.433,-.081),p3(.299,1.438,-.096)]
        g.panel(P,upper,wing,(s*.03,.23,-.93),bulge=.008,shade=.82,name="slender rear rerebrace")
        def wristweight(p):
            vv=np.clip((abs(p[0])-(abs(c[0])-.032))/.060,0.,1.);return {lower:1-vv,hand:vv}
        g.tube(L,wristweight,c,c+v3((s*.078,0,0)),[(-.54,.034,.037),(-.19,.036,.041),
               (.12,.034,.037),(.44,.030,.037)],n=8,t0=(2.12 if side=="l" else -PI),t1=(4.13 if side=="l" else PI),name="wrist backing")
        if side=="l":
            # Closing the underside of the half-gauntlet: this slim leather
            # tongue is secured under the actual wrist and hand, with a rear
            # offset on the empty hand to keep the diagonal dagger line clear.
            start=c.copy();start[2]-=.026
            end=start+v3((s*.086,0.,-.004))
            g.tube(L,wristweight,start,end,[(-.52,.021,.011),(-.13,.023,.012),
                   (.14,.021,.012),(.51,.021,.013)],n=6,shade=.80,name="left wrist gusset")
        thigh,calf=[q+"_"+side for q in ("thigh","calf")]
        h,k,a=[g.B[q] for q in (thigh,calf,"foot_"+side)]
        def skirtw(p):
            t=np.clip((1.012-p[1])/.168,0.,1.)
            return {"pelvis":1.-t,thigh:t}
        # A bifurcated overskirt, with a longer, broad diagonal fall on the left,
        # mounted against each thigh. The two halves open on crouch and lunge.
        rows=[]
        for f in (0,.08,.29,.52,.74,1.):
            row=[]
            for u in np.linspace(0,1,14):
                if side=="l":
                    th=-.45+u*3.08
                    low=.630+.115*u+.092*(abs(u-.35)*1.6)**1.5
                else:
                    th=1.55+u*1.45
                    low=.896+.021*u+.035*(abs(u-.48)*2)**1.5
                y=1.03+(low-1.03)*f+.009*np.sin(11*u+f)*f
                width=(.095+.014*f) if side=="l" else (.083-.004*f);depth=(.136-.010*f if side=="l" else .111-.011*f)
                # At the waist the panel contracts onto the belt; below the hip,
                # it drapes freely around the thigh shell rather than cutting it.
                x=.077+.024*f+width*np.sin(th)
                z=-.034+depth*np.cos(th)
                ridge=(.006+.005*f)*np.cos(6.8*PI*u+.41*f)
                x+=np.sin(th)*ridge;z+=np.cos(th)*ridge
                row.append((s*x,y,z))
            rows.append(row)
        g.grid(C,rows,skirtw,inside=(s*.085,.821,-.031),shade=1.07,name="bias cut hip skirt")
        # A turned contrasting hem and a fine central fold, visible from the back too.
        bottom=np.array(rows[-1]);edge=np.array(rows[-2])*.15+bottom*.85
        g.grid(L,[bottom,edge],skirtw,inside=(s*.086,.80,-.03),shade=1.23,name="bound skirt hem")
        if side=="l":
            # Three separate small lames on the *left thigh's* arming apron. The
            # woodcut-like metal/fabric rhythm should survive a phone thumbnail.
            for it,(ytop,ybottom) in enumerate([(.969,.929),(.911,.866),(.847,.798)]):
                middle=.78;rr=[]
                # Straight faces stay rigid while the entire left thigh follows
                # crouch. Sections deepen toward the torso in three clean steps.
                for f in (0.,.15,.48,.86,1.):
                    row=[]
                    for u in np.linspace(0,1,8):
                        ang=.0+(1.62-.065*it)*u
                        tip=(.026*max(0,1-abs(u-.45)*2.6)+.025*u)
                        y=ytop*(1.-f)+(ybottom-tip)*f+.023*u
                        w=.124-.003*it;d=.164-.003*it
                        relief=.005*np.sin(PI*u)*np.sin(PI*f)+.004*(1-f)
                        x=.090+(w+relief)*np.sin(ang)
                        z=-.035+(d+relief)*np.cos(ang)
                        row.append((s*x,y,z))
                    rr.append(row)
                q=np.array(rr);g.grid(P,q,thigh,inside=(s*.09,.85,-.03),
                        shade=1.02-.09*it,name="three offset tasset leaves")
                # A physically turned light-catching rim, no overlapping mid-plate.
                low=q[-1].copy();out=low.copy()
                norm=(low-[s*.09,.0,-.03]);norm[:,1]=0
                norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8)
                out+=norm*.002;out[:,1]-=.0030
                g.grid(R,[low,out],thigh,inside=(s*.09,.85,-.03),shade=.91,name="tasset turned edge")
                for idx in (1,6):
                    base=q[1,idx];vec=v3((base[0]-s*.09,0,base[2]+.035));vec=unit(vec);base=base+vec*.001
                    tang=np.cross((0,1,0),vec)
                    pts=[base+.0046*(np.cos(t)*tang+np.sin(t)*v3((0,1,0))) for t in np.linspace(0,TAU,6,endpoint=False)]
                    g.panel(R,thigh,pts,vec,bulge=.002,thick=.001,name="tasset rivet")
def atelier_details(g):
    """Dress all joints from the same tailoring pattern; each metal plaque has a
    dominant plane and secondary highlight. Never turn a fastening into a spike."""
    def backweight(p):
        y=p[1];t=np.clip((y-.90)/.56,0,1)
        # Cape is held by the collar and the left belt loop, not glued to the arm.
        return {"spine_03":t*t,"spine_02":2*t*(1.-t),"pelvis":(1.-t)**2}
    # A short, distinctly biased cut: folded high behind the knife arm, with the
    # lower corner spilling behind the opposite hip. It never drags or obscures
    # either hand. The silhouette is not the mage's symmetrical open long robe.
    cape=[]
    for f in (0,.10,.28,.47,.69,.90,1.):
        row=[]
        for u in np.linspace(0,1,15):
            top=np.array([-.108+.233*u,1.512+.026*np.sin(PI*u),-.164+.045*abs(2*u-1)**1.8])
            tip=np.array([-.110+.342*u+.076*max(0,(u-.50)/.50)**1.13,1.024-.173*u-.120*max(0,1-abs(u-.81)*5.5)-.010*np.sin(4*PI*u),-.154-.109*u+.028*abs(2*u-1)**1.6])
            p=top*(1.-f)+tip*f
            p[0]+=.019*np.sin(PI*f)*(2*u-1)+.008*u*np.sin(3.8*PI*u+f)*f
            p[1]+=.014*np.sin(3*PI*u-.62)*f**1.5
            # Folds fan from the top neck; hems break unevenly but not torn into sawteeth.
            p[2]-=.012*(1.-f)*np.exp(-((f-.21)/.2)**2)+.033*np.sin(PI*f)**.9+(.004+.017*f)*np.sin(4.8*PI*u-.71*f)
            row.append(p)
        cape.append(row)
    # Sew the shoulder yoke into the collar instead of leaving the upper edge
    # floating when Crouch_Fwd flexes the torso. The outer rail already belongs
    # to the cape; both ends of this real fabric bridge follow the same spine
    # joint. A subtle rollover follows the convex nape without a stiff spike.
    neckrail=[]
    for u in np.linspace(0,1,15):
        neckrail.append((-.091+.189*u,1.535+.008*np.sin(PI*u),
                         -.081+.034*abs(2*u-1)**1.7))
    inner=np.asarray(neckrail);outer=np.array(cape[0]);mid=.41*inner+.59*outer
    mid[:,1]+=.0055
    cape=[inner,mid]+cape
    g.grid(C,cape,backweight,inside=(0,1.17,-.02),thick=.0025,shade=.89,name="cropped bias cloak")
    q=np.array(cape); norm=v3((0,0,-.0015))
    g.grid(C,[q[-1]+norm,.80*q[-1]+.2*q[-2]+norm],backweight,inside=(0,1.1,0),
           shade=1.34,name="broader hem reveal")
    # Single patterned facing along left hem. It runs into the same fold as the
    # lining, not an overlay across the belt or long boarding strip.
    for i in (0,q.shape[1]-2):
        band=np.stack((q[:,i]+norm,q[:,i]*.65+q[:,i+1]*.35+norm),axis=1)
        g.grid(L,band,backweight,inside=(0,1.12,0),shade=1.20,name="cape facing")
    # Clasp rests at the meeting of the short mantle and the transverse leather strap.
    # Actual cast clasp, with a smooth pin and dark triangular inlaid silhouette.
    center=np.array((.101,1.412,.127));no=unit(v3((.24,.13,1.)))
    horizontal=unit(np.cross((0,1,0),no));up=unit(np.cross(no,horizontal))
    shape=np.array([[-.036,.003],[-.018,.024],[.009,.031],[.036,.012],[.025,-.011],[.002,-.031],[-.028,-.019]])
    def cast(poly,offset,mat,high,shade):
        pts=[center+i*horizontal+j*up+no*offset for i,j in poly]
        g.panel(mat,torso_weights,pts,no,bulge=high,thick=.003,shade=shade,name="cast crescent clasp")
    cast(shape,0,R,.004,1.);cast(shape*.74,.005,P,.003,.72)
    cast(np.array([[-.012,-.007],[-.005,.012],[.003,.017],[.010,.012],[.006,-.003],[-.001,-.014]]),.009,R,.002,1.)
    # Reinforced non-dagger shoulder: one lying-down wing, folded down in three
    # staggered strip-steel shingles. The other shoulder is kept close and low.
    for s,side in ((1,"l"),(-1,"r")):
        upper="upperarm_"+side; a,b=g.B[upper],g.B["lowerarm_"+side]
        # A working closable gauntlet and flexible cuff, not separate geometric hands.
        for frac in (.19,.74):
            x=.443+frac*.24
            pa=v3((s*x,1.480-.013*frac,-.022-.017*frac))
            pb=pa+v3((s*.014,.002,-.003))
            g.bead(R,"lowerarm_"+side,pa,pb,.0031,n=6,shade=.89,name="bracer pin")

def crafted(g):
    # A scissored half-cuira​​ss extension on the knife side, forged as three leaves.
    # Angled relief has a legible value at 64px and does not rely on a colour swap.
    def cuir(t,y,off):
        w=np.interp(y,[1.11,1.2,1.3,1.44],[.148,.162,.179,.189])
        d=np.interp(y,[1.11,1.2,1.3,1.44],[.122,.133,.140,.136])
        return v3(((w+off)*np.sin(t),y,-.018+(d+off)*np.cos(t)))
    for k in range(3):
        rr=[]
        for f in (0,.12,.68,1.):
            row=[]
            for u in np.linspace(0,1,11):
                t=-1.58+u*1.64; high=1.245+k*.068+.079*u
                low=high-.083+.022*abs(u-.67)*2.
                y=low*(1.-f)+high*f
                off=.004+.011*np.sin(PI*u)*np.sin(PI*f)+.003*np.cos(3*PI*u)*np.sin(PI*f)
                row.append(cuir(t,y,off))
            rr.append(row)
        q=np.array(rr)
        g.grid(P,q,["spine_02","spine_02","spine_03"][k],inside=(0,1.29,-.02),shade=.80+.08*k,name="offset rib blades")
        # A dark border + exposed glint, only on this blade, not a gold ring.
        dt=np.array([-.0009,0,.0010])
        g.grid(R,[q[0]+dt,q[0]*.68+q[1]*.32+dt],["spine_02","spine_02","spine_03"][k],
               inside=(0,1.24,0),shade=.81,name="turned rib lip")
    # A single swept fan on the off arm and three routed thumb-side heads define
    # the role without issuing an additional weapon or enlarging the guard hit box.
    for s,side in [(1,"l"),(-1,"r")]:
        bone="lowerarm_"+side;a,b=g.B[bone],g.B["hand_"+side]
        # A raised plate facade is designed against the actual bracer radius.
        rows=[]
        for f in (0,.10,.32,.70,.93,1.):
            row=[]
            for u in np.linspace(0,1,8):
                t=-.41+u*2.43;tt=(.14+.16*abs(2*u-1))*(1-f)+(.86-.18*abs(2*u-1))*f
                c=a+(b-a)*tt;radius=np.interp(tt,[.1,.38,.70,.92],[.060,.058,.046,.037])
                offs=.001+.007*np.sin(PI*u)*np.sin(PI*f)+.004*max(0.,1-abs(u-.45)*4)
                row.append(c+v3((0,(radius+offs)*np.sin(t),(radius+offs)*np.cos(t))))
            rows.append(row)
        g.grid(P,rows,bone,inside=(a+b)/2,shade=1.10,name="bracer guard leaf")
def handwork(g):
    # Shoulder turned as a true coupled sheet. Smallest/windward on the striking
    # side; off-hand has a shallow elongated folded flange, not spikes or blades.
    for side,s in (("l",1),("r",-1)):
        bone="upperarm_"+side
        def bind(p):
            t=np.clip((abs(p[0])-.143)/.092,0,1)
            k=(.82 if side=="r" else .66)+(.18 if side=="r" else .34)*t
            return {bone:k,"clavicle_"+side:1-k}
        def cup(f,u):
            angle=-1.70+u*3.47
            high=.159+.020*abs(2*u-1)**1.2
            lo=(.280 if side=="l" else .256)+(.043 if side=="l" else .030)*np.cos(angle-.37)**2
            x=high+f*(lo-high)
            rad=.072+(.011 if side=="l" else .004)*np.sin(PI*f)
            rad-=(.014*(1.-f)**2+.020*f**2)
            # A turned front quarter and carved depressions between the broad leaves.
            relief=.009*max(0,1-abs(u-.42)*6)*np.sin(PI*f)+.004*np.cos(3*angle)*np.sin(PI*f)
            y=1.455+(rad+relief)*np.cos(angle);z=-.064+(rad+.012+relief)*np.sin(angle)
            return v3((s*x,y,z))
        q=np.array([[cup(f,u) for u in np.linspace(0,1,15)] for f in (0,.11,.32,.59,.84,1.)])
        g.grid(P,q,bind,inside=(s*.224,1.45,-.06),thick=.003,shade=1.06,name="folded swept pauldron")
        # Collar-side raised cap linking to the cloth. Controlled center bulge rather than flaking planes.
        near=q[0];cap=[]
        for f in (0,.42,.78,1.):
            row=near.copy()
            row[:,0]-=s*f*.030;row[:,1]=(row[:,1]-1.455)*(1-.50*f)+1.455+.004*f
            row[:,2]=(row[:,2]+.064)*(1.-.26*f)-.064
            cap.append(row)
        g.grid(P,cap,bind,inside=(s*.192,1.45,-.06),shade=.94,name="pauldron turned collar")
        # Thin irregular wear rather than an illuminated outline.
        for u0,u1 in ((.27,.305),(.66,.695)):
            rows=[]
            for f in (.10,.33,.59,.89):
                row=[]
                for u in (u0,u1):
                    pt=cup(f,u+.09*(f-.22));vec=unit(v3((0,pt[1]-1.455,pt[2]+.064)))
                    row.append(pt+vec*.0022)
                rows.append(row)
            g.grid(R,rows,bind,inside=(s*.2,1.45,-.06),shade=.78,name="pauldron chasing")
    # Old silver chevron hem on the swept dark mid-back. Three triangular strokes
    # serve as the sign of the watch, not the iconography of any reference armour.
    def cloak(f,u):
        top=np.array([-.108+.233*u,1.512+.026*np.sin(PI*u),-.164+.045*abs(2*u-1)**1.8])
        tip=np.array([-.110+.342*u+.076*max(0,(u-.50)/.50)**1.13,1.024-.173*u-.120*max(0,1-abs(u-.81)*5.5)-.010*np.sin(4*PI*u),
                      -.154-.109*u+.028*abs(2*u-1)**1.6])
        p=top*(1.-f)+tip*f;p[0]+=.019*np.sin(PI*f)*(2*u-1)+.008*u*np.sin(3.8*PI*u+f)*f
        p[1]+=.014*np.sin(3*PI*u-.62)*f**1.5
        p[2]-=.012*(1.-f)*np.exp(-((f-.21)/.2)**2)+.033*np.sin(PI*f)**.9+(.004+.017*f)*np.sin(4.8*PI*u-.71*f)
        return p
    def bw(p):
        a=np.clip((p[1]-.90)/.56,0,1);return {"spine_03":a*a,"spine_02":2*a*(1-a),"pelvis":(1-a)**2}
    for k in range(3):
        p0=.56+.073*k;p1=.84+.037*k
        rr=[]
        for f in np.linspace(0,1,6):
            row=[]
            for a in (0,1):
                u=p0+(p1-p0)*f+.019*a*(1.-f)
                v=.40+.19*f+.090*k+.030*(1-a)*(1-f)
                p=cloak(v,u);p[2]-=.0032;row.append(p)
            rr.append(row)
        g.grid(C,rr,bw,inside=(0,1.16,0),shade=1.75,name="embroidered night feather")

def build_geometry(src):
    g=Atelier(src)
    head(g); forged_mask(g); trunk(g); arms(g)
    for sign,side in ((1,"l"),(-1,"r")):
        greaves_and_cuisses(g,sign,side)
    finish(g); atelier_details(g); crafted(g); handwork(g)
    return g

def build(src,out):
    build_geometry(src).export(out)

if __name__=="__main__":
    build(Path(sys.argv[1]) if len(sys.argv)>1 else BASE,Path(sys.argv[2]) if len(sys.argv)>2 else DEST)
