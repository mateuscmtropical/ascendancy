"""The Meridian Keeper: an open iron bell, overlapping cope and split orphrey hem.

Own mesh, no external model or texture. All dimensions in metres, +Y up, +Z front.
Run with Python 3 + numpy: python tools_src/build_living_armor_mage.py [base.glb output.glb]
The original hands and the two sleeping sparks retain their exact fit to the staff socket.
"""
import copy
import json
import math as M
import struct
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np

ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'art/creatures/living_armor/living_armor_body.glb'
OUT=BASE.with_name('living_armor_mage.glb')
S,R,H,V,E,C=range(6)
SIN,COS,PI=M.sin,M.cos,M.pi
METAL=(.74,.86,.94); PALE=(.91,.88,.76); GILT=(.93,.73,.47)
DEEP=(.027,.047,.063); TEAL=(.036,.094,.11); BLUE=(.047,.067,.098)
BROWN=(.30,.25,.16); LINEN=(.51,.440,.285); GLASS=(.10,.40,.41)
def lerp(a,b,t): return np.asarray(a)*(1-t)+np.asarray(b)*t
def clamp(x): return max(0,min(1,x))
def sample(v,t):
    pts=list(zip(*v))
    return float(np.interp(t,pts[0],pts[1]))
def unit(v):
    v=np.array(v,float); return v/max(np.linalg.norm(v),1e-12)
def tilt(c,f): return tuple(np.array(c)*f)
def xz(x,y,z): return np.array((x,y,z),float)

class GLB:
    def __init__(self,path):
        p=Path(path).read_bytes(); n=struct.unpack_from('<I',p,12)[0]
        self.d=json.loads(p[20:20+n]); self.b=p[28+n:]
    def array(self,i):
        a=self.d['accessors'][i];v=self.d['bufferViews'][a['bufferView']]
        k={'MAT4':16,'VEC4':4,'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        tp={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
        return np.frombuffer(self.b,tp,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape((-1,k))
    def extend(self,arr,kind,tp,normalized=False,pos=False):
        while len(self.b)%4:self.b+=bytes(1)
        offset=len(self.b); b=arr.tobytes(); self.b+=b
        self.d['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(b)})
        a={'bufferView':len(self.d['bufferViews'])-1,'componentType':tp,'count':len(arr),'type':kind}
        if normalized:a['normalized']=True
        if pos:a.update({'min':arr.min(0).tolist(),'max':arr.max(0).tolist()})
        self.d['accessors'].append(a)
        return len(self.d['accessors'])-1
    def write(self,path):
        self.d['buffers']=[{'byteLength':len(self.b)}]
        b=self.b; j=json.dumps(self.d,separators=(',',':')).encode()
        j+=b' '*(-len(j)%4); b+=bytes(-len(b)%4)
        Path(path).write_bytes(struct.pack('<4sII',b'glTF',2,28+len(j)+len(b))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(b),b'BIN\0')+b)

class Body:
    def __init__(self,base):
        self.src=GLB(base);self.out=copy.deepcopy(self.src)
        o=self.out; self.bind=o.array(o.d['skins'][0]['inverseBindMatrices']).copy()
        self.names=[o.d['nodes'][i]['name'] for i in o.d['skins'][0]['joints']]
        self.parts=[defaultdict(list) for _ in range(6)]
        self.shoe_reference={}
        for sf in ('_l','_r'):
            tags=[self.names.index(b+sf) for b in ('foot','ball','ball_leaf')]
            vv=[];ww=[]
            for prim in self.src.d['meshes'][0]['primitives']:
                at=prim['attributes'];pos=self.src.array(at['POSITION']);join=self.src.array(at['JOINTS_0']);wt=self.src.array(at['WEIGHTS_0'])
                mask=(pos[:,1]<.128)&(pos[:,0]*(1 if sf=='_l' else -1)>0)
                if not mask.any():continue
                weights=np.column_stack([np.sum(np.where(join==j,wt,0),axis=1) for j in tags])
                mask &= weights.sum(axis=1)>.92
                if mask.any():vv.extend(pos[mask]);ww.extend(weights[mask])
            _,ii=np.unique(np.round(np.array(vv),6),axis=0,return_index=True)
            self.shoe_reference[sf]=(np.asarray(vv)[ii],np.asarray(ww)[ii],tags)
    def fit_boot(self,coords,bone):
        # The old hero distributes toe roll over ball and its terminal bind. Copy the local field,
        # not the original mesh: a rigid foot-only greave creeps through the floor during toe-off.
        sf=bone[-2:];sign=1 if sf=='_l' else -1
        coords=np.array(coords,copy=True);z=coords[:,2].copy();y=coords[:,1].copy()
        # Taper the raised rear and extend the toe caps inside the original sole envelope.
        new_z=np.interp(z,[-.170,-.125,-.050,.022,.073,.116,.13],[-.149,-.118,-.052,.025,.103,.175,.185])
        influence=np.clip((.142-y)/.059,0.,1.)
        coords[:,2]+=influence*(new_z-z)
        fore=np.clip((new_z-.015)/.09,0.,1.)
        coords[:,0]=sign*((sign*coords[:,0]-.091)*(1+.11*fore*influence)+.091+.004*fore*influence)
        heelbias=np.exp(-((new_z-.084)/.055)**2)
        coords[:,1]+=np.clip((.094-y)/.094,0.,1.)*(-.0033-.0045*heelbias+.010*np.clip((new_z-.12)/.058,0.,1.))
        sources,values,tags=self.shoe_reference[sf]
        # Interpolate smooth original bone weights over the new forged plates; keep the original
        # three named binds and normalize. No per-frame solve, no new rig or dynamic cloth.
        delta=(coords[:,None,:]-sources[None,:,:])*np.array((.72,.78,1.))
        d2=np.sum(delta*delta,axis=2)
        idx=np.argsort(d2,axis=1)[:,:5];score=1./np.maximum(np.take_along_axis(d2,idx,axis=1),.000025)**1.15
        blend=np.sum(score[:,:,None]*values[idx],axis=1)
        blend/=np.maximum(blend.sum(axis=1)[:,None],1e-9)
        weights=[{self.names[j]:float(w) for j,w in zip(tags,row) if w>.000001} for row in blend]
        return coords,weights
    def emit(self,m,p,faces,bones,col,uv=None,norm=None):
        p=np.asarray(p,float);faces=np.asarray(faces,int);part=self.parts[m]
        if len(p)==0:return
        if isinstance(bones[0],str) and bones[0] in ('foot_l','foot_r') and all(b==bones[0] for b in bones):
            p,bones=self.fit_boot(p,bones[0])
        if norm is None:
            norm=np.zeros_like(p);nn=np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
            for k in range(3):np.add.at(norm,faces[:,k],nn)
            norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-12)
        if uv is None and m in (S,R):
            # Use the warrior's real 0.6 m box projection for the already loaded plaster normal.
            # A single XY projection squashes detail on crowns, sleeves and shoe tops. Split only
            # UV chart boundaries, keep authored normals and original skin weights on both sides.
            tri=p[faces]
            axis=np.argmax(np.abs(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])),axis=1)
            keys=3*faces+axis[:,None]
            uniq,newfaces=np.unique(keys,return_inverse=True)
            vi=uniq//3;ax=uniq%3
            if np.asarray(col).ndim>1:col=np.asarray(col)[vi]
            p=p[vi];norm=norm[vi];bones=[bones[i] for i in vi];faces=newfaces.reshape(-1,3)
            across=np.where(ax==0,p[:,2],p[:,0])
            up=np.where(ax==1,-p[:,2],p[:,1])
            uv=np.column_stack((across,up))/.6
        elif uv is None:
            uv=np.column_stack(((p[:,0]+p[:,2]*.47)*2,p[:,1]*2))
        j=[];w=[]
        for bone in bones:
            if isinstance(bone,str):bone={bone:1}
            bw=[(self.names.index(b),v) for b,v in bone.items() if v>1e-6]
            ji=[i for i,_ in bw]+[0]*(4-len(bw));wi=[v for _,v in bw]+[0.]*(4-len(bw))
            j.append(ji); w.append(np.array(wi)/sum(wi))
        col=np.asarray(col,float)
        if col.ndim==1:col=np.tile(col,(len(p),1))
        if col.shape[1]==3:col=np.column_stack((col,np.ones(len(p))))
        if m in (S,R) and len(p)>2:
            # Worn ridges and mild, broad patina are vertex colour only. No noise/sampler at runtime.
            # Do not disturb the existing hand finish; a full circular bracelet stays a single material surface.
            pat=.946+.033*np.sin(35*p[:,0]+11*p[:,1]+17*p[:,2])+.026*np.sin(17*p[:,0]-20*p[:,1]+8*p[:,2])
            local=np.asarray(norm)[:,1]
            tone=np.clip(pat+.040*np.maximum(local,0)-.028*np.maximum(-local,0),.84,1.04)
            col[:,:3]*=tone[:,None]
            if m==R:
                # Break up the brass where moisture collects; polished high spots stay gently warm.
                settle=np.clip((.51+.26*np.sin(44*p[:,0]+12*p[:,1])+.23*np.cos(19*p[:,2]-25*p[:,1])-.43)*2.1,0.,1.)
                col[:,:3]*=1.-settle[:,None]*np.array((.28,.18,.09))
        off=sum(len(a) for a in part['POSITION'])
        for key,val in [('POSITION',p),('NORMAL',norm),('TEXCOORD_0',uv),('COLOR_0',col),('JOINTS_0',j),('WEIGHTS_0',w),('indices',faces+off)]:part[key].append(np.asarray(val))
    def patch(self,m,rows,bone,col,*,outward=None,flip=False):
        """Regular grid, counterclockwise; optional outward hint fixes mirrored windings."""
        p=np.array(rows)
        # Drop only near-collinear construction rows/columns (not mesh decimation).
        # 0.65 mm positional and 4 degree tangent tolerance, preserve nonrigid knee/shoulder sampling.
        # The many slope-preserving belt and shell rows otherwise spend triangles on straight lines.
        def simplify(g):
            kept=list(range(g.shape[0]))
            ix=1
            while ix+1<len(kept):
                i,j,k=kept[ix-1:ix+2];A=g[i];B=g[j];C=g[k]
                ab=B-A;bc=C-B;ac=C-A
                lengths=np.linalg.norm(ac,axis=1)
                u=np.sum(ab*ac,axis=1)/np.maximum(lengths**2,1e-15)
                dist=np.linalg.norm(ab-u[:,None]*ac,axis=1)
                cos=np.sum(ab*bc,axis=1)/np.maximum(np.linalg.norm(ab,axis=1)*np.linalg.norm(bc,axis=1),1e-15)
                if (np.min(cos)>.9975 and np.max(dist)<.00065 and np.min(u)>.03 and np.max(u)<.97
                        and (not callable(bone) or np.max(lengths)<.074)):
                    kept.pop(ix)
                else:ix+=1
            return g[kept]
        p=simplify(p)
        p=simplify(p.transpose(1,0,2)).transpose(1,0,2)
        ny,nx=p.shape[:2]
        f=np.array([(a,b,c) for j in range(ny-1) for i in range(nx-1) for a,b,c in ((j*nx+i,(j+1)*nx+i,j*nx+i+1),(j*nx+i+1,(j+1)*nx+i,(j+1)*nx+i+1))])
        if outward is not None:
            a,b,c=p.reshape((-1,3))[f[2*((ny-2)//2*(nx-1)+(nx-2)//2)]];flip^=np.dot(np.cross(b-a,c-a),outward)<0
        if flip:f=f[:,[0,2,1]]
        pts=p.reshape((-1,3));bones=[bone(x) if callable(bone) else bone for x in pts]
        cols=[col(x) if callable(col) else col for x in pts]
        self.emit(m,pts,f,bones,cols)
    def tube(self,m,points,r,bone,col,sides=6):
        ps=list(map(np.array,points))
        # A four-sided cord whose hidden half sits in the parent surface. RDP retains corners,
        # not arbitrary every-other samples; avoids spending most of the budget on hems.
        def reduce(q,epsilon):
            if len(q)<3:return q
            ax=q[-1]-q[0]; dl=np.linalg.norm(ax)
            ds=[np.linalg.norm(np.cross(v-q[0],ax))/dl if dl>1e-6 else np.linalg.norm(v-q[0]) for v in q]
            k=int(np.argmax(ds))
            if ds[k]<=epsilon or k==0 or k==len(q)-1:return [q[0],q[-1]]
            return reduce(q[:k+1],epsilon)[:-1]+reduce(q[k:],epsilon)
        if not isinstance(r,list) and len(ps)>4:ps=reduce(ps,.0015 if r>.0038 else .0023)
        sides=3 if not isinstance(r,list) and r<=.0042 else min(sides,4); rows=[]
        tangents=[unit(ps[min(k+1,len(ps)-1)]-ps[max(0,k-1)]) for k in range(len(ps))]
        # Parallel transport avoids the old abrupt reference-axis switch on curved hems.
        frames=[]; last=None
        for k,t in enumerate(tangents):
            if last is None:
                ref=np.eye(3)[int(np.argmin(np.abs(t)))]
                a=unit(np.cross(t,ref))
            else:
                old=tangents[k-1];axis=np.cross(old,t);c=float(np.dot(old,t))
                a=last+np.cross(axis,last)+np.cross(axis,np.cross(axis,last))/max(1+c,1e-7)
                a=unit(a-np.dot(a,t)*t)
            frames.append(a);last=a
        for k,(p,t,a) in enumerate(zip(ps,tangents,frames)):
            b=unit(np.cross(t,a));rr=r[k] if isinstance(r,list) else r
            rows.append([p+rr*(a*COS(2*PI*i/sides)+b*SIN(2*PI*i/sides)) for i in range(sides+1)])
        self.patch(m,rows,bone,col,flip=True)
    def own_hands_eyes(self):
        g=self.src
        for s,pr in enumerate(g.d['meshes'][0]['primitives']):
            att={k:g.array(v) for k,v in pr['attributes'].items()}
            f=g.array(pr['indices']).reshape(-1,3); keep=np.min(np.abs(att['POSITION'][f,0]),axis=1)>.687
            if s==E:keep[:]=True
            f=f[keep]
            if not len(f):continue
            ids,remap=np.unique(f,return_inverse=True);bones=[]
            for ji,wi in zip(att['JOINTS_0'][ids],att['WEIGHTS_0'][ids]):bones.append({self.names[j]:w for j,w in zip(ji,wi) if w>0})
            col=att['COLOR_0'][ids]/65535
            if s!=E:col[:,:3]=np.maximum(col[:,:3],.68)*[.70,.8,.85]
            self.emit(s,att['POSITION'][ids],remap.reshape(-1,3),bones,col,att['TEXCOORD_0'][ids],att['NORMAL'][ids])
    def finish(self,path):
        g=self.out;g.b=b'';g.d['accessors']=[];g.d['bufferViews']=[]
        g.d['skins'][0]['inverseBindMatrices']=g.extend(self.bind.astype('<f4'),'MAT4',5126)
        prs=[]
        # Authored low-gloss, iron/bronze have different metalness; cloth uses physically matte response.
        props=[((.232,.275,.30),.78,.52),((.49,.33,.15),.72,.49),((.12,.12,.13),.20,.82),None,None,((.85,.87,.88),0.,.92)]
        for m,part in enumerate(self.parts):
            cols=props[m]
            if cols:
                rgb,met,rough=cols
                g.d['materials'][m]['pbrMetallicRoughness'].update({'baseColorFactor':[*rgb,1.0],'metallicFactor':met,'roughnessFactor':rough})
            attrs={}
            for k,kind,fmt,tp in [('POSITION','VEC3','<f4',5126),('NORMAL','VEC3','<f4',5126),('TEXCOORD_0','VEC2','<f4',5126),('COLOR_0','VEC4','u1',5121),('JOINTS_0','VEC4','u1',5121),('WEIGHTS_0','VEC4','<f4',5126)]:
                val=np.concatenate(part[k])
                if k=='COLOR_0':val=np.rint(255*np.clip(val,0,1))
                attrs[k]=g.extend(val.astype(fmt),kind,tp,k=='COLOR_0',k=='POSITION')
            ind=np.concatenate(part['indices']).flatten().astype('<u2')
            prs.append({'attributes':attrs,'indices':g.extend(ind,'SCALAR',5123),'material':m})
        g.d['meshes']=[{'name':'MeridianKeeper','primitives':prs}];g.write(path)
        print(path, sum(np.concatenate(p['indices']).shape[0] for p in self.parts),'triangles',Path(path).stat().st_size,'bytes')

def side(s):return '_l' if s>0 else '_r'
def trunkbone(p):
    # A deliberately soft spine waist; same 65 animation channels as warrior.
    return weights3(p[1],0.99,1.17,1.34,'pelvis','spine_02','spine_03')
def weights3(v,l,m,h,a,b,c):
    if v<m:
        t=clamp((v-l)/(m-l));return {a:1-t,b:t}
    t=clamp((v-m)/(h-m));return {b:1-t,c:t}

def lathe(B,m,profiles,bone,col,n=24,lo=-PI,hi=PI,extra=None):
    n=max(8,round(n*.71));rows=[]
    for k,(y,rx,rz,zc) in enumerate(profiles):
        row=[]
        for i in range(n+1):
            a=lo+(hi-lo)*i/n; p=xz(rx*SIN(a),y,zc+rz*COS(a))
            row.append(extra(p,a,k) if extra else p)
        rows.append(row)
    # Around +Y, from low y to high y. Outward winding at front determined by increasing y.
    orient=(SIN((lo+hi)/2),0,COS((lo+hi)/2))
    B.patch(m,rows,bone,col,outward=orient)
    return rows

def limb(B,m,center,direction,rings,bone,col,n=14):
    """Ring profiles on a slightly tapering vambrace or greave, never a scaled box."""
    n=max(8,round(n*.54)); center=np.array(center);d=unit(direction)
    a=unit(np.cross((0,0,1),d));b=unit(np.cross(d,a))
    rows=[]
    for distance,ra,rb in rings:
        rows.append([center+d*distance+ra*a*COS(2*PI*i/n)+rb*b*SIN(2*PI*i/n) for i in range(n+1)])
    B.patch(m,rows,bone,col,flip=True)
    return rows

def gem(B,m,center,dx,dy,height,bone,col):
    p=np.array(center);x=xz(dx,0,0);y=xz(0,dy,0);z=xz(0,0,height)
    B.emit(m,[p+x,p+y,p-x,p-y,p+z],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],[bone]*5,col)

def elliptical_y(a,rx,rz,y,z=-.026):return xz(rx*SIN(a),y,z+rz*COS(a))

def body(B):
    # The inner cuirass is open at the neck and underarms. Its stepped fauld floats on the pelvis.
    profiles=[(.976,.148,.117,-.029),(.994,.151,.119,-.026),(1.039,.130,.097,-.026),(1.089,.119,.098,-.022),(1.15,.139,.120,-.024),(1.27,.171,.143,-.024),(1.36,.183,.139,-.024),(1.425,.172,.120,-.038),(1.459,.104,.095,-.033)]
    lathe(B,S,profiles,trunkbone,lambda p:tilt(METAL,.72+.16*clamp((p[1]-1)/.45)))
    for y,rx,rz in [(1.048,.132,.101)]:
        lathe(B,R,[(y,rx,rz,-.024),(y+.005,rx+.002,rz+.002,-.024),(y+.010,rx,rz,-.024)],'spine_01',GILT)
    # Gorget gives the empty vessel a throat, with no mannequin under the helm.
    lathe(B,H,[(1.443,.091,.073,-.029),(1.467,.084,.075,-.030),(1.505,.075,.070,-.034),(1.534,.068,.066,-.031)],'neck_01',METAL,22)
    # The inner rim is hidden by the mantle; do not spend vertices on a concealed second necklace.
    B.own_hands_eyes()


def corselet(B):
    """Over a load-bearing dark core, leaf-shaped hinged ribs converge at a low sternum keel.
    Side lacing and the opposite spine carry the smaller, four-piece back shell."""
    for back in (False,True):
        sign=-1 if back else 1
        for s in (-1,1):
            for k in range(3):
                # Each lamina meets its neighbour at a different angle. Real ridgeline and bevel;
                # quiet eye-level shoulder, strongest interval central chest.
                upper=[1.181,1.256,1.322][k]
                rows=[]
                for course in (0,1,2,3,4,5):
                    row=[]
                    for u in (0,.25,.55,.82,1):
                        # A chased, oblique standing flute. The ridge is formed into the plate;
                        # it has no second floating outline and vanishes into the lateral hinge.
                        crest=.28+.21*u
                        v=(0.,crest-.14,crest,crest+.16,.90,1.)[course]
                        a=.085+1.29*u
                        lo=upper-.107+.059*SIN(PI*u*.88)
                        hi=upper+.034+.048*SIN(PI*u*.90)
                        y=hi+(lo-hi)*v
                        # Shift back crest so front/back are not mirrored. Shell tapers abruptly into the waist.
                        if back:y+=.023+.018*u
                        rx=sample([(1.07,.127),(1.15,.151),(1.26,.182),(1.39,.19),(1.47,.17)],y)
                        rz=sample([(1.07,.106),(1.15,.131),(1.26,.156),(1.36,.153),(1.47,.110)],y)
                        lift=.002+.004*SIN(PI*v)+.006*(v>.8)+(.012 if course==2 else -.001)*(.3+.70*SIN(PI*(u*.76+.11)))
                        if back:rz+=.008
                        row.append(xz(s*(rx+lift)*SIN(a),y,-.027+sign*(rz+lift)*COS(a)))
                    rows.append(row)
                col=tilt(METAL,.42+.16*k) if not back else tilt(METAL,.41+.115*k)
                B.patch(S,rows,trunkbone,col,outward=(s*.58,0,sign*.8))
                if k==0 or k==2:B.tube(S,rows[-1],.0035,trunkbone,PALE)
                # Broad straps from lateral edges lock the independent ribs to the waist.
        if not back:
            # Floating construction replaced by an actual hourglass-aperture front bridge.
            for s in (-1,1):
                pts=[xz(s*x,y,z) for x,y,z in ((.036,1.384,.127),(.040,1.344,.140),(.025,1.286,.153),(.016,1.202,.132),(.018,1.14,.111),(.012,1.092,.087))]
                rr=[[p+xz(s*d,0,hh) for d,hh in ((-.006,-.001),(0,.006),(.007,-.001))] for p in pts]
                B.patch(R,rr,trunkbone,lambda p:tilt(GILT,.76+.16*(p[1]-1.08)/.32),outward=(0,0,1))
        else:
            # Strong segmented spine keys, distinguish rear from front without a new texture.
            for y,z in ((1.168,-.159),(1.107,-.139)):
                pp=xz(0,y,z)
                pts=[pp+xz(0,.035,-.005),pp+xz(.033,.004,0),pp+xz(0,-.023,-.007),pp+xz(-.033,.004,0),pp+xz(0,.035,-.005)]
                B.tube(S,pts,.005,trunkbone,PALE)
    # Real belt/fitted textile, not a hairline floating at pelvis.
    lathe(B,H,[(.999,.146,.120,-.026),(1.013,.146,.117,-.026),(1.033,.140,.106,-.026),(1.050,.138,.106,-.026)],trunkbone,PALE,22)
    gem(B,R,(0,1.017,.097),.036,.024,.009,'pelvis',GILT)
    for s in (-1,1):gem(B,S,(s*.050,1.02,.086),.012,.017,.006,'pelvis',PALE)

def hood(B):
    """A hollow bell hood forged from two cheek leaves plus one folded cap. An actual eye aperture."""
    # Keep the black interior recessed behind the two original eye sparks, not a black face surface in front.
    H0='Head'
    lathe(B,V,[(1.572,.058,.074,-.002),(1.633,.086,.098,-.002),(1.70,.082,.109,.000),(1.767,.070,.086,-.006)],H0,(1,1,1),24)
    # Side fronts leave an ogee opening between them. Back grows toward the base like a short hood.
    def rad(t):
        return (sample([(0,.110),(.12,.117),(.45,.104),(.72,.092),(1,.063)],t),
                sample([(0,.109),(.12,.121),(.45,.128),(.72,.101),(1,.078)],t))
    for s in (-1,1):
        def pt(u,t):
            rx,rz=rad(t)
            first=sample([(0,.42),(.13,.60),(.42,.64),(.65,.47),(1,.22)],t)
            a=s*(first+(PI-first)*u)
            sy=1.594+.214*t-.021*(1-t)*(COS(a*.87)+.6)
            # Turn the outer cheek leaves forward, the nape backward.
            return elliptical_y(a,rx,rz,sy,-.003-.015*t)
        rows=[[pt(i/13,t) for i in range(14)] for t in (0,.12,.27,.45,.63,.80,1)]
        B.patch(S,rows,H0,lambda p:tilt(METAL,.72+.17*clamp((p[1]-1.55)/.25)),outward=(s,0,-.25))
        B.tube(R,[pt(0,t) for t in (0,.12,.27,.45,.63,.8,1)],.0038,H0,GILT,6)
        B.tube(S,rows[0],.006,H0,PALE,6)
        # Thin rib sweeping from the low nape forward, cut in relief rather than drawn on the material.
        B.tube(S,[pt(.72-.40*t,t) for t in (0,.12,.27,.45,.63,.8,1)],.0032,H0,PALE,5)
    # Bell folds converge up to a small blunt finial, not a cone/witch hat.
    levels=[(1.737,.120,.141,.025),(1.743,.122,.143,.025),(1.753,.119,.137,.026),(1.785,.107,.123,.020),(1.825,.088,.106,.014),(1.863,.057,.078,-.004),(1.895,.024,.039,-.017),(1.902,.005,.015,-.023)]
    def crown(p,a,k):
        # A brim with a front arch, sides descending to the cheek.
        opening=.025*COS(2*a)*max(0,1-k/5)+.008*COS(a)
        reeding=1+.028*COS(8*a)*SIN(PI*k/(len(levels)-1))
        p[0]*=reeding*.97; p[2]=(p[2]-.02)*.83+.012; p[1]=1.717+(p[1]-1.717)*.70+opening
        return p
    def cap(a,t):
        k=max(0,min(len(levels)-2,int(t))); f=t-k
        h,rx,rz,zc=lerp(levels[k],levels[k+1],f)
        return crown(elliptical_y(a,rx,rz,h,zc),a,t)
    # Sector pairs on the side and rear carry through-cut pear-shaped apertures. A rolled wall
    # makes their dark interiors legible without black marks, extra textures or an emissive trick.
    dr=PI/8
    bands=(0,1,2,3,5,6,7)
    for j in range(16):
        a0=-PI+dr*j; a1=a0+dr; mid=(a0+a1)*.5
        hue=tilt(METAL,.52+.12*COS(mid*6+.4))
        for t0,t1 in zip(bands[:-1],bands[1:]):
            window=t0==3 and j in (1,3,5,10,12,14)
            if not window:
                B.patch(S,[[cap(a,t) for a in (a0,mid,a1)] for t in (t0,t1)],H0,hue,outward=(SIN(mid),.22,COS(mid)))
                continue
            # Seven sided rim fan and matching seven-sided window, centre remains unfilled.
            edge=[(0.,0.),(.5,0.),(1.,0.),(1.,.56),(1.,1.),(.5,1.),(0.,1.),(0.,.56)]
            inn=[(.25,.20),(.5,.13),(.75,.20),(.76,.43),(.63,.66),(.5,.84),(.37,.66),(.24,.43)]
            def physical(xy):
                u,v=xy;return cap(a0+dr*u,t0+(t1-t0)*v)
            rim=[physical(uv) for uv in inn]; outside=[physical(uv) for uv in edge]
            # Finite thickness of a repousse bronze lip, with a darker oxidised inside wall.
            inner=[]
            for q in rim:
                inward=unit([q[0],.05,q[2]])*.0038
                inner.append(q-inward)
            p0=rim+[rim[0]];p1=outside+[outside[0]];pr=inner+[inner[0]]
            B.patch(S,[p0,p1],H0,hue,outward=(SIN(mid),.32,COS(mid)))
            # Surface normal is into the open hole. Double wall not needed.
            for i in range(len(rim)):
                n=(i+1)%len(rim)
                direction=(np.mean(rim,axis=0)-(rim[i]+rim[n])*.5)
                B.patch(R,[[rim[i],rim[n]],[inner[i],inner[n]]],H0,tilt(GILT,.68),outward=direction)
    around=[cap(a,1) for a in np.linspace(-PI,PI,33)]
    B.tube(R,around,.0038,H0,GILT,5)
    # Cast meridians flank the perforated chambers. One polished front ridge, two blue steel spines.
    for a in (0.,-.5*PI,.5*PI):
        B.tube(R if a==0 else S,[cap(a,t) for t in (2.,3.,4.,5.,6.,7.)],.0036,H0,GILT if a==0 else PALE,5)
    for s in (-1,1):
        # The projecting jaw lip is a shield-shaped curled plate below the void, not a painted face.
        rr=[[xz(s*x,yy,zz) for x,yy,zz in pts] for pts in (
            ((.002,1.621,.093),(.032,1.625,.092),(.061,1.642,.087),(.077,1.661,.075)),
            ((.002,1.603,.091),(.031,1.606,.093),(.057,1.618,.092),(.077,1.642,.077)),
            ((.002,1.588,.068),(.030,1.592,.075),(.056,1.606,.076),(.076,1.63,.069)))]
        B.patch(S,rr,H0,tilt(METAL,.76),outward=(s*.3,0,1))

def mantle(B):
    # A short load-bearing cope over iron: leaves run to the sides of a functional, hinged chest clasp.
    # Larger rear surface, clear unlocked arm arcs; no pauldron pretending to be a human shoulder.
    def pt(s,u,t,layer=0):
        # Front wings scallop inwards, back hangs past the scapula. Weight shoulder extremities, not chest, to clavicles.
        st=sample([(0,.07),(.45,.235),(1,.39)],t); a=s*(st+(PI-st)*u)
        front=max(0,COS(a));back=max(0,-COS(a));sidew=abs(SIN(a))
        rx=.091+t*(.142+.057*sidew)
        if layer==1:rx*=1.016
        rz=.089+t*(.076+.040*back-.013*sidew)
        y=1.545-t*(.127+.095*back+.061*front)+.012*COS(3*a+.45)*t*t
        z=-.036+rz*COS(a);x=rx*SIN(a)
        # weave follows long radial folds; do not texture paint physical seams.
        # The staff shoulder folds back. A cutaway at the forequarter opens the wood's
        # real idle/release sweep without changing the grip or horn/animation.
        side_cut=clamp((sidew-.40)/.56)*t*t
        x*=1-(.23 if s<0 else .14)*side_cut
        z-=.029*front*side_cut
        # Front cape must cover the upper course of steel; keep genuine overlap instead of z-fighting.
        z+=.044*front**2*min(1,t*2.5)
        # The open spin casts the back of the staff across the noncasting scapula at +.18,1.37,-.17.
        rear_tuck=max(0,-COS(a))*clamp((sidew-.38)/.45)*t*t
        z+=.052*rear_tuck
        y+=.049*rear_tuck
        x*=1-.16*rear_tuck
        y+=(.053 if s<0 else .041)*side_cut
        a_detail=.006*t*t*SIN(7*abs(a)+.4)
        return xz(x+a_detail*SIN(a),y,z+a_detail*COS(a))
    def bon(p):
        s=1 if p[0]>0 else -1;q=clamp((abs(p[0])-.125)/.12)*.78
        return {'spine_03':1-q,'clavicle'+side(s):q}
    for s in (-1,1):
        rows=[[pt(s,i/15,t) for i in range(16)] for t in (0,.085,.31,.58,.88,1)]
        B.patch(C,rows,bon,lambda p:tilt(TEAL,.83+.13*SIN(15*p[0]-9*p[2])),outward=(s,-.1,-.1))
        # Rolled ochre hem and a dented silver seam, distinctly thinner than cloth.
        B.tube(R,rows[-1],.0038,bon,GILT,6)
        B.tube(C,[pt(s,i/15,.92) for i in range(16)],.0031,bon,LINEN,5)
        B.tube(R,[pt(s,0,t) for t in (0,.085,.31,.58,.88,1)],.0041,bon,GILT,6)
        # Small overlapping articulated shoulder lames; three planes, no satin fully rounded domes.
        for idx,(t0,t1) in enumerate(((.07,.36),(.34,.66),(.61,.80))):
            us=np.linspace(.18,.80,10)
            rs=[]
            for k,t in enumerate((t0,(t0+t1)*.5,t1)):
                row=[]
                for u in us:
                    edge=(u-.18)/.62; scall=.044*SIN(PI*edge)
                    p=pt(s,u,t+scall*(k/2),1); p[1]+=.010+.008*COS(PI*edge)
                    p[0]*=1.012;p[2]+=(p[2]+.036)*.03
                    row.append(p)
                rs.append(row)
            B.patch(S,rs,bon,lambda p:tilt(METAL,.81+.14*(p[1]-1.35)/.16),outward=(s,.5,-.1))
            B.tube(R if idx==0 else S,rs[-1],.0028,bon,GILT if idx==0 else PALE,5)
        # Original open hinge clasp: asymmetrical two disks interlock at sternum, bronze pins.
    c=xz(0,1.398,.169)
    for s in (-1,1):
        ctr=c+xz(s*.023,0,-.002)
        # Plates flare on the fabric, narrow toward the hinge. Back bevel is a true second contour.
        outline=[(.004,-.017),(.027,-.024),(.047,-.009),(.048,.011),(.028,.026),(.005,.014)]
        front=[c+xz(s*x,y,.002-.10*x) for x,y in outline]
        back=[p+xz(-s*.002,0,-.0065) for p in front];face=front+[ctr+xz(0,0,.009)]
        tris=[(i,(i+1)%6,6) if s>0 else (i,6,(i+1)%6) for i in range(6)]
        B.emit(R,face,tris,['spine_03']*7,tilt(GILT,.83))
        for i in range(6):
            j=(i+1)%6;B.patch(S,[[front[i],front[j]],[back[i],back[j]]],'spine_03',tilt(METAL,.49),outward=(s*.55,.05,1))
        # An enamel recess inset on the left plate and a burnished tracker on the right.
        gem(B,S,ctr+xz(0,0,.010),.012,.014,.003,'spine_03',GLASS if s>0 else PALE)
    B.tube(R,[c+xz(0,-.020,.003),c+xz(0,.020,.003)],.005,'spine_03',GILT,5)
    # Small short linkage sits on top of front opening. It should read as an engineered fastening, not a cross.
    for s in (-1,1):
        B.tube(R,[c+xz(s*.038,0,0),c+xz(s*.062,.012,-.008),c+xz(s*.077,.024,-.017)],.0042,'spine_03',GILT,6)
    # Dorsal leaf/point like a flattened cope hood. Front and rear silhouettes are intentionally not mirror copies.
    rows=[]
    for rx,y,z in ((.109,1.47,-.171),(.098,1.397,-.199),(.067,1.320,-.214),(.029,1.25,-.200),(.0018,1.227,-.182)):
        rows.append([xz(rx*u,y+.013*abs(u),z+.024*u*u) for u in np.linspace(-1,1,9)])
    B.patch(C,rows,'spine_03',LINEN,outward=(0,0,-1))
    for i in (0,8):B.tube(R,[r[i] for r in rows],.0030,'spine_03',GILT,5)


def skirts(B):
    """A divided cassock, hollow beneath. Each side is one piece with woven bands laid ON it,
    not separate rigid ribbons. The lower hem hangs near the leg from a longitudinal pleat."""
    for s in (-1,1):
        suf=side(s)
        def bon(p):
            # Same weights used by the greave at knee level, to limit poke-through under full flexion.
            return weights3(-p[1],-.989,-.695,-.410,'pelvis','thigh'+suf,'calf'+suf)
        def pt(u,t):
            # A half-wrap around the waist becomes a leg-local full lantern cut at the inside knee.
            a0=.075; a1=PI-.045
            wa=a0+(a1-a0)*u
            # Outer surfaces are seamless through the anterior/lateral/posterior sides; flare comes from side/back.
            a=(u*1.02*PI-.025)
            # small projected vertical stem from the lower skirt, rather than a tentacle in sagittal profile
            btn=.39+.16*abs(COS(a))**2+.038*COS(2*a+.6)+.02*COS(6*a+.35)
            y=1.034+(btn-1.034)*t
            center=clamp(t/.49)*.089
            rx=sample([(0,.145),(.13,.172),(.32,.159),(.53,.122),(.76,.142),(1,.157)],t)
            rz=sample([(0,.121),(.12,.144),(.28,.153),(.55,.132),(.78,.122),(1,.118)],t)
            # Gradual movement of the roll toward the outside of each leg; cloth never lies >12cm in front of the shin.
            x=s*(center+rx*SIN(a))
            z=-.026+rz*COS(a)-.031*t
            fold=.004+.009*t
            x+=s*fold*SIN(a)*COS(a*7+1.2*t);z+=fold*.64*COS(a)*COS(a*7+1.2*t)
            # At belt, connect along actual waist ellipse rather than folding two closed trouser tubes.
            c=clamp(t/.38)
            x=(1-c)*s*(.146*SIN(wa))+c*x
            return xz(x,y,z)
        us=np.array([0,.035,.079,.119,.151,.235,.313,.39,.48,.57,.644,.725,.81,.91,.966,1.])
        ts=(0,.085,.24,.42,.61,.80,.91,.966,1.)
        def band(u1,u2,mat,col):
            sub=[float(u) for u in us if u1<=u<=u2]
            if sub[0]!=u1:sub=[u1]+sub
            if sub[-1]!=u2:sub.append(u2)
            rows=[[pt(u,t) for u in sub] for t in ts]
            mid=(sub[0]+sub[-1])/2
            B.patch(mat,rows,bon,lambda p:tilt(col,.90+.08*SIN(16*p[1]+9*p[0]-7*p[2])),outward=(s*SIN(mid*PI),0,COS(mid*PI)))
        # The quiet majority of the cloth is midnight blue; a facing is inlaid, not another layer of free-hanging cloth.
        # The outer half-bell already covers this portion. Leave an honest vent behind the staff leg;
        # carrying a second hidden panel here clipped the wood late in a backhand.
        stop=.39 if s<0 else .725
        for l,h,tint in ((0,.035,BLUE),(.035,.079,LINEN),(.079,.119,TEAL),(.119,.151,LINEN),(.151,.725,TEAL)):
            if l<stop:band(l,min(h,stop),C,tint)
        for u,col,mat in ((0,GILT,R),(.035,LINEN,C),(.15,LINEN,C),(stop,BLUE,C)):
            B.tube(mat,[pt(u,t) for t in ts],.0026,bon,col)
        B.tube(C,[pt(u,1.) for u in us if u<=stop],.0037,bon,LINEN)
        # Fold the opening back, preserving inside material when a forward knee lifts.
        for inner in (0,):
            rows=[]
            for t in ts:
                p0=pt(float(inner),t)
                w=.018+.049*t
                rows.append([p0,p0+xz(-s*w*.52,.004*t,(-.008 if inner==0 else .008)),
                             p0+xz(-s*w,.020*t,(-.032 if inner==0 else .032))])
            B.patch(C,rows,bon,DEEP,outward=(0,0,1 if inner==0 else -1))
        # Weighted, segmented brocade border follows the external hem, no subpixel field of runes.
        for u in (.065,.111):
            p=pt(u,.846);p[2]+=.002*(1 if u<.5 else -1)
            gem(B,R,p,.004,.009,.003,bon(p),GILT)


def train(B):
    """Structured, half-bell surcoat: a short right forequarter and a deep left/back hem.
    The diagonal termination never crosses the staff arm's neutral vertical silhouette.
    The front remains open: movement shows the limb, not a painted robe over a rigid skirt."""
    for s in (-1,1):
        sf=side(s)
        def bon(p):
            # Pelvis carries most of the long shoulder-free bell. Leg coupling increases below the
            # slanted hem, but never enough to split the skirt into two trouser legs.
            t=clamp((1.00-p[1])/.64);th=.19*t+.21*t*t;calf=.058*t*t
            return {'pelvis':1-th-calf,'thigh'+sf:th,'calf'+sf:calf}
        def point(u,t):
            a0=.75 if s>0 else 1.13
            a1=PI-.018
            a=a0+(a1-a0)*u
            # Distinct interval: high over free knee, then drop a broad leaf behind lower calves.
            side_zone=SIN(a)
            low=(.333 if s>0 else .37)+(.28 if s>0 else .22)*(1-u)**2+.025*COS(2.8*PI*u)
            low-=.053*SIN(PI*u)**2
            y=1.015*(1-t)+low*t
            # Waist–hip apron is cut in a quarter-circle; vertical light break along each real fold.
            rx=sample([(0,.149),(.13,.203),(.31,.243),(.56,.280),(.78,.316),(1,.357 if s>0 else .313)],t)
            rz=sample([(0,.119),(.15,.161),(.36,.170),(.60,.189),(.81,.218),(1,.234)],t)
            fold=(.004+.016*t)*COS(3*PI*u+.35*t)*SIN(PI*u)**.55
            p=elliptical_y(s*a,rx+fold,rz+.8*fold,y,-.026-.030*t)
            return p
        us=(0,.065,.125,.23,.38,.54,.69,.82,.935,1.);ts=(0,.15,.34,.55,.77,.90,1.)
        for u0,u1,col in ((0,.065,BLUE),(.065,.125,LINEN),(.125,.82,TEAL),(.82,.935,DEEP),(.935,1.,BLUE)):
            sub=[u for u in us if u0<=u<=u1]; rows=[[point(u,t) for u in sub] for t in ts];m=(u0+u1)/2;a0=.75 if s>0 else 1.13;a=a0+(PI-.018-a0)*m
            B.patch(C,rows,bon,lambda p:tilt(col,.84+.10*SIN(17*p[0]-11*p[2]+5*p[1])),outward=(s*SIN(a),0,COS(a)))
        # Combined narrow woven hem and actual raised hem cord; no texture, no per-frame physics.
        B.tube(C,[point(u,1.) for u in us],.004,bon,LINEN)
        B.tube(R,[point(0,t) for t in ts],.0038,bon,GILT)
        edge=[point(u,.91+.021*COS(u*2*PI)) for u in us]
        B.tube(C,edge,.004,bon,LINEN)
        # On the free-hand flank only: a single woven meridian, two open turning arcs about one
        # fastener. Original construction motif; no alphabet, sigil, texture, or borrowed icon.
        if s>0:
            def thread(u,t):
                p=point(u,t)
                # project onto the *actual triangular cloth cell*, not an unseen mathematical
                # curve which could poke through the cloth between folds in a crouch.
                ui=np.searchsorted(us,u,side='right')-1; ti=np.searchsorted(ts,t,side='right')-1
                ul,uh=us[ui:ui+2];tl,th=ts[ti:ti+2];iu=(u-ul)/(uh-ul);it=(t-tl)/(th-tl)
                if iu+it<=1:
                    p=(1-iu-it)*point(ul,tl)+it*point(ul,th)+iu*point(uh,tl)
                else:
                    p=(iu+it-1)*point(uh,th)+(1-iu)*point(ul,th)+(1-it)*point(uh,tl)
                outward=unit(xz(p[0],0,p[2]+.043))
                return p+outward*.0028
            def arc(cu,ct,du,dt,start,end,width,col):
                a=np.linspace(start,end,15);pp=[]
                for f in (-1,1):
                    pp.append([thread(cu+(du+f*width)*COS(v),ct+(dt+f*width)*SIN(v)) for v in a])
                p_mid=pp[0][len(a)//2]
                B.patch(C,pp,bon,col,outward=(p_mid[0],0,p_mid[2]+.043))
            arc(.305,.682,.065,.105,-1.05*PI,.62*PI,.0050,LINEN)
            arc(.305,.682,.041,.073,.02*PI,1.65*PI,.0037,BLUE)
            # A cross-axis extends *past both sides* of the oval and ends in two terminals:
            # legibly a measuring instrument, not a letter G in the cloth.
            track=[thread(.211,.742),thread(.305,.683),thread(.393,.626)]
            B.tube(C,track,.0028,bon,LINEN,4)
            for u,t in ((.211,.742),(.393,.626)):
                B.tube(C,[thread(u-.008,t-.006),thread(u+.008,t+.006)],.0033,bon,LINEN,4)
        # Calf-high hand buckle, not symbols or a texture copied from ceremonial vestments.
        for u,t in ((.082,.80),(.09,.86)):
            q=point(u,t);q[0]+=s*.002;q[2]+=.002
            B.tube(R,[q+xz(0,.013,0),q+xz(s*.005,0,.007),q+xz(0,-.013,0),q+xz(-s*.005,0,-.007),q+xz(0,.013,0)],.0022,bon,GILT,4)
        # Integral hip saddle keeps the weight-bearing top of the cloth from appearing glued to a belt.
        # Rolled leather yoke, deep inner shadow; the end tapers away obliquely into the cloth.
        # Integral welt and fastening only, never a rectangular plate sitting on the outerwear.
        rr=[]
        for v in (0,.52,1.):
            row=[]
            for u in (.045,.17,.36,.59,.86,.94):
                width=.012+.078*SIN(PI*(u-.045)/.895)**.80
                q=point(u,.036+width*v+.012*u);q+=xz(s*.004,.002,-.002)
                row.append(q)
            rr.append(row)
        B.patch(H,rr,bon,tilt(PALE,.62),outward=(s*.84,.2,-.43))
        B.tube(C,rr[0],.0032,bon,LINEN)
        # Functional rivets sit on the physical yoke. The facet normals face outward from the hip.
        for u in (.18,.77):
            q=point(u,.060);a=(.75 if s>0 else 1.13)+(PI-.018-(.75 if s>0 else 1.13))*u
            out=xz(s*SIN(a),0,COS(a));tang=xz(s*COS(a),0,-SIN(a));q+=out*.006
            P=[q+tang*.004,q+xz(0,.005,0),q-tang*.004,q-xz(0,.005,0),q+out*.0035]
            fs=[(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
            if np.dot(np.cross(P[1]-P[0],P[4]-P[0]),out)<0:fs=[(u,w,v) for u,v,w in fs]
            B.emit(R,P,fs,[bon(q)]*5,GILT)

def limbs(B):
    for s in (-1,1):
        suffix=side(s); upper='upperarm'+suffix;fore='lowerarm'+suffix;hand='hand'+suffix
        shoulder=xz(s*.192,1.456,-.065);d=xz(s,0,-.025);elbow=xz(s*.443,1.456,-.073)
        # Assembled, not solid arms: a slim upper sleeve of three separated lamellae reveals air below.
        limb(B,H,shoulder,d,[(.056,.046,.05),(.07,.052,.051),(.117,.045,.048),(.14,.040,.048)],upper,DEEP)
        # Clerical sleeves flare toward the elbow; overlapping lames have a front bevel and notch rather than warrior's cups.
        for k,(t,r) in enumerate(((.054,.072),(.100,.064),(.143,.057))):
            angles=np.linspace(-PI,PI,11);rr=[]
            for v in (0,.13,1.):
                row=[]
                for a in angles:
                    # Longer on the outside of the biceps, scooped back on the inside.
                    shell=.052+(.021*COS(a)+.009*COS(2*a))*v
                    dist=t+shell*v
                    radial=r*(.91+.10*SIN(.12+v*PI*.8))
                    row.append(shoulder+xz(s*dist,radial*COS(a),radial*SIN(a)-.017*dist))
                rr.append(row)
            B.patch(S,rr,upper,tilt(METAL,.65+.105*k),outward=(0,1,0))
            if k==0:B.tube(R,rr[-1],.0030,upper,GILT,4)
        # Two webbing stirrups bridge the mantle and upper-arm leaves. The arm remains hollow.
        for fb in (-1,1):
            path=[xz(s*.164,1.489,-.062+fb*.047),xz(s*.213,1.471,-.064+fb*.057),
                  xz(s*.248,1.469,-.064+fb*(.053 if fb<0 else .063)),xz(s*.265,1.463,-.064+fb*(.051 if fb<0 else .065))]
            rr=[[q+xz(0,dy,0) for dy in (-.010,.010)] for q in path]
            def suspend(q):
                w=clamp((abs(q[0])-.175)/.079)
                return {'clavicle'+suffix:1-w,upper:w}
            B.patch(H,rr,suspend,tilt(PALE,.60),outward=(0,0,fb))
        # Cast functional side studs, not new sockets; below the casting forequarter.
        gem(B,R,shoulder+xz(s*.069,.003,.060),.006,.006,.002,upper,GILT)
        # Exposed elbow gap and small original hinge pin; guard is kept narrow at wrist for the staff.
        limb(B,H,elbow,d,[(-.033,.046,.046),(-.018,.054,.05),(.014,.051,.048),(.032,.044,.043)],fore,DEEP)
        rr=[];angles=np.linspace(-PI,PI,15)
        for t,r in ((.017,.058),(.032,.069),(.055,.071),(.117,.059),(.175,.047),(.214,.043)):
            row=[]
            for a in angles:
                out=COS(a);fr=SIN(a)
                # Profile has a shallow curved elbow scallop, broad front ridge and flared wrist bell.
                ham=clamp((.090-t)/.072)
                x=t+ham*(.019-.038*out)
                y=r*COS(a);z=r*SIN(a)+.003*max(0,fr)**2
                row.append(elbow+xz(s*x,y,z-.014*x))
            rr.append(row)
        B.patch(S,rr,fore,tilt(METAL,.83),outward=(0,1,0))
        B.tube(R,rr[0],.0035,fore,GILT,4)
        B.tube(R,rr[-1],.0035,fore,GILT,4)
        # A distinct sloping, hinged couter wraps the OUTSIDE of the elbow, not a cuff balanced on skin.
        q=elbow+xz(s*.012,.026,.051);po=[]
        uv=((-1,-.22),(-.62,-.8),(.32,-.94),(.92,-.42),(1,.35),(.49,.92),(-.48,.76))
        for scale,h in ((1.,0),(.90,.004),(.48,.008)):
            po.append([q+xz(s*.047*x*scale,.041*y*scale,.009*y*scale+h-.010*x*x) for x,y in uv])
        for u,v in ((0,1),(1,2)):B.patch(R if u==0 else S,[po[u]+[po[u][0]],po[v]+[po[v][0]]],fore,GILT if u==0 else tilt(METAL,.64),outward=(0,0,1))
        B.emit(S,[*po[-1],q+xz(0,0,.014)],[(i,(i+1)%len(uv),len(uv)) if s>0 else (i,len(uv),(i+1)%len(uv)) for i in range(len(uv))],[fore]*(len(uv)+1),tilt(METAL,.70))
        gem(B,R,q+xz(s*.002,.003,.016),.006,.006,.003,fore,GILT)
        # A pair of convex raised rails taper into a wrist point, widely spaced at the elbow.
        rr=[]
        for distance,half,z in ((.032,.031,.066),(.054,.039,.076),(.100,.031,.069),(.155,.019,.055),(.197,.002,.044)):
            rr.append([elbow+xz(s*distance,half*u-.005,z-.013*u*u+.008*(1-abs(u))) for u in (-1.,-.33,0.,.33,1.)])
        B.patch(S,rr,fore,tilt(METAL,.48),outward=(0,0,1))
        B.tube(R,[r[0] for r in rr],.0027,fore,GILT,4)
        # A clasp seated flush on the metal leaf, with the taper echoed by the forward greave.
        q=elbow+xz(s*.088,-.005,.074);gem(B,R,q,.014,.009,.003,fore,GILT)
        wrist=xz(s*.675,1.453,-.064)
        limb(B,C,wrist,d,[(-.034,.040,.046),(-.018,.044,.048),(.017,.044,.049),(.045,.042,.046)],hand,TEAL,14)
        limb(B,R,wrist,d,[(-.008,.049,.051),(0,.048,.051),(.005,.046,.05)],hand,GILT,14)
        # Articulated legs: polished fluted shin split by a narrow brass keel, toe in three stepped sabatons.
        thigh='thigh'+suffix;shin='calf'+suffix;foot='foot'+suffix
        knee=xz(s*.091,.542,-.036);ankle=xz(s*.091,.086,-.088)
        down=xz(.015*s,-1,-.088);thtop=xz(s*.097,.959,-.034)
        # Only the inside/front of the greave has a textile foundation. The outside of the upper thigh
        # is already covered by the coat; omitting it prevents a dark crescent punching through cloth on bent poses.
        rr=[]
        for y,rx,rz in ((.915,.049,.048),(.848,.058,.052),(.740,.053,.047),(.657,.048,.045),(.596,.047,.044)):
            rr.append([xz(s*(.091+rx*SIN(a)),y,-.037+rz*COS(a)) for a in np.linspace(-2.97,.03,11)])
        B.patch(C,rr,thigh,DEEP,outward=(-s,0,.08))
        # The anterior knee poleyn emerges deliberately UNDER the divided skirt.
        # Full thigh plates under a cloth shell added hidden cost and poked into the cloth on bends.
        for outer in (False,True):
            a0=.45 if outer else -.65
            a1=1.35 if outer else .28
            rr=[]
            for h,rx,rz in ((.644,.059,.065),(.616,.066,.068),(.584,.060,.064),(.571,.051,.059)):
                rr.append([xz(s*(.09+rx*SIN(a)),h+.012*COS(3*a),-.046+rz*COS(a)) for a in np.linspace(a0,a1,6)])
            B.patch(S,rr,thigh,tilt(METAL,.84),outward=(s*SIN((a0+a1)/2),0,COS((a0+a1)/2)))
        limb(B,H,knee,down,[(-.043,.057,.055),(-.021,.061,.062),(.029,.057,.059),(.046,.058,.058)],shin,METAL,16)
        for ds,m,r in [(.006,R,.064),(.02,S,.066)]:
            limb(B,m,knee,down,[(ds,r,r),(ds+.005,r+.002,r+.002),(ds+.012,r*.98,r*.98)],shin,PALE if m==S else GILT,16)
        # Architectural leg profile narrows emphatically toward ankle.
        limb(B,S,knee,down,[(.046,.064,.064),(.053,.071,.071),(.109,.076,.074),(.177,.070,.073),(.265,.059,.061),(.357,.045,.046),(.398,.040,.043)],shin,METAL,18)
        for ds,r in [(.052,.073)]:
            limb(B,R,knee,down,[(ds,r,r),(ds+.005,r+.001,r+.001),(ds+.009,r*.98,r*.98)],shin,GILT,18)
        for q in (1,):
            B.tube(S,[knee+xz(q*.029,-.064,.065),knee+xz(q*.032,-.14,.062),knee+xz(q*.017,-.27,.035),knee+xz(q*.010,-.357,.018)],.0035,shin,PALE,6)
        limb(B,C,ankle,(0,1,0),[(.010,.042,.046),(.03,.05,.052),(.063,.043,.046)],foot,BLUE,16)
        # Full shoe with heel and sole (within warrior bounds); toe quillons would snag, do not add.
        for m,rows_profile,col in [(H,[(.001,.059,.125,-.026),(.008,.062,.135,-.02),(.019,.06,.137,-.022)],PALE),
                                   (S,[(.017,.060,.137,-.022),(.028,.062,.135,-.021),(.045,.057,.118,-.033),(.069,.051,.083,-.055),(.088,.045,.056,-.073)],METAL),
                                   (R,[(.020,.061,.138,-.022),(.024,.062,.138,-.022),(.028,.061,.137,-.022)],GILT)]:
            def xp(p,a,k):
                p[0]+=(s*.091 +s*.012*max(0,COS(a)));return p
            lathe(B,m,rows_profile,foot,col,20,extra=xp)
        # Forged three-piece toe box: each shell overlaps the next. A bent medial ridge throws a long highlight.

        for k,(z,y,rx) in enumerate(((.087,.039,.042),(.053,.054,.049),(.014,.066,.051))):
            rr=[]
            for v in (0.,.13,.54,1.):
                row=[]
                for u in np.linspace(-1,1,9):
                    rise=(1-abs(u)**1.47)*.016
                    row.append(xz(s*(.092+.009*max(0,z/.1))+rx*u,y-.019*(u*u)+rise+.006*v,
                                  z-.029*v+.007*(1-u*u)))
                rr.append(row)
            B.patch(S,rr,foot,lambda p:tilt(METAL,.72+.14*(k%2)),outward=(0,1,.3))
            if k==2:B.tube(R,[rr[0][i] for i in (0,2,4,6,8)],.003,foot,GILT,4)
        lathe(B,H,[(.003,.049,.033,-.130),(.012,.053,.036,-.130),(.041,.047,.034,-.126)],
              foot,PALE,14,extra=lambda p,a,k:p+xz(s*.091,0,0))
        # Backstay leather and ankle latch, not a horn at the heel.
        B.tube(R,[xz(s*.099,.033,-.158),xz(s*.099,.069,-.141),xz(s*.099,.11,-.114)],.0043,foot,GILT,4)


def make(base,out):
    b=Body(base);body(b);corselet(b);hood(b);mantle(b);skirts(b);train(b);limbs(b);b.finish(out)

if __name__=='__main__':
    make(*sys.argv[1:] if len(sys.argv)==3 else (BASE,OUT))
