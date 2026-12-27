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
F=np.array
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
    def emit(self,m,p,faces,bones,col,uv=None,norm=None):
        p=np.asarray(p,float);faces=np.asarray(faces,int);part=self.parts[m]
        if len(p)==0:return
        if norm is None:
            norm=np.zeros_like(p);nn=np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
            for k in range(3):np.add.at(norm,faces[:,k],nn)
            norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-12)
        if uv is None: uv=np.column_stack(((p[:,0]+p[:,2]*.47)*2,p[:,1]*2))
        j=[];w=[]
        for bone in bones:
            if isinstance(bone,str):bone={bone:1}
            bw=[(self.names.index(b),v) for b,v in bone.items() if v>1e-6]
            ji=[i for i,_ in bw]+[0]*(4-len(bw));wi=[v for _,v in bw]+[0.]*(4-len(bw))
            j.append(ji); w.append(np.array(wi)/sum(wi))
        col=np.asarray(col,float)
        if col.ndim==1:col=np.tile(col,(len(p),1))
        if col.shape[1]==3:col=np.column_stack((col,np.ones(len(p))))
        off=sum(len(a) for a in part['POSITION'])
        for key,val in [('POSITION',p),('NORMAL',norm),('TEXCOORD_0',uv),('COLOR_0',col),('JOINTS_0',j),('WEIGHTS_0',w),('indices',faces+off)]:part[key].append(np.asarray(val))
    def patch(self,m,rows,bone,col,*,outward=None,flip=False):
        """Regular grid, counterclockwise; optional outward hint fixes mirrored windings."""
        p=np.array(rows); ny,nx=p.shape[:2]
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
        for k,p in enumerate(ps):
            t=unit(ps[min(k+1,len(ps)-1)]-ps[max(0,k-1)])
            ref=(0,0,1) if abs(t[2])<.9 else (1,0,0)
            a=unit(np.cross(t,ref));b=unit(np.cross(t,a));rr=r[k] if isinstance(r,list) else r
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
    lathe(B,H,[(1.443,.099,.09,-.032),(1.467,.088,.082,-.032),(1.505,.075,.070,-.034),(1.534,.068,.066,-.031)],'neck_01',METAL,22)
    lathe(B,R,[(1.473,.090,.084,-.032),(1.48,.091,.085,-.032),(1.488,.085,.08,-.032)],'neck_01',GILT,24)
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
                for v in (0,.43,.88,1.):
                    row=[]
                    for u in (0,.25,.55,.82,1):
                        a=.085+1.29*u
                        lo=upper-.107+.059*SIN(PI*u*.88)
                        hi=upper+.034+.048*SIN(PI*u*.90)
                        y=hi+(lo-hi)*v
                        # Shift back crest so front/back are not mirrored. Shell tapers abruptly into the waist.
                        if back:y+=.023+.018*u
                        rx=sample([(1.07,.127),(1.15,.151),(1.26,.182),(1.39,.19),(1.47,.17)],y)
                        rz=sample([(1.07,.106),(1.15,.131),(1.26,.156),(1.36,.153),(1.47,.110)],y)
                        lift=.005+.010*SIN(PI*v)+.007*(v>.8)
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
            for y,z in ((1.303,-.190),(1.231,-.181),(1.162,-.159),(1.107,-.139)):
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
    rows=lathe(B,S,levels,H0,lambda p:tilt(METAL,.45+.18*clamp((p[1]-1.72)/.13)),32,extra=crown)
    B.tube(R,rows[1],.0038,H0,GILT,6)
    # One strong rolled central meridian, two quieter side flutes. Negative space remains at the neck.
    for i in (len(rows[0])//4,len(rows[0])//2,3*len(rows[0])//4):
        pts=[r[i] for r in rows[2:]]
        B.tube(R if i==len(rows[0])//2 else S,pts,.003 if i==len(rows[0])//2 else .0035,H0,GILT if i==len(rows[0])//2 else METAL,5)
    # Side channels are broad forged flutes, not floating trim. Their curving outline echoes a split bell.
    for ss in (-1,1):
        for ac in (.92,1.68,2.47):
            rows=[]
            for k in (1,2,3,4,5):
                row=[]
                for off,ext in ((-.145,0.),(-.070,.0035),(0,.0055),(.080,.0035),(.148,0.)):
                    aa=ss*(ac+off*(1-.11*k))
                    h,rx,rz,zc=levels[k]
                    pp=crown(elliptical_y(aa,rx,rz,h,zc),aa,k)
                    pp[0]+=ext*SIN(aa);pp[2]+=ext*COS(aa)
                    row.append(pp)
                rows.append(row)
            B.patch(S,rows,H0,lambda p:tilt(METAL,.65+.27*clamp((p[1]-1.735)/.11)),outward=(SIN(ss*ac),.2,COS(ac)))
    for s in (-1,1):
        # Two filled rivets protect the cheek hinge.
        p=xz(s*.092,1.685,.066);gem(B,R,p,.007,.008,.004,H0,GILT)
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
        y+=.029*rear_tuck
        x*=1-.055*rear_tuck
        y+=(.053 if s<0 else .041)*side_cut
        a_detail=.006*t*t*SIN(7*abs(a)+.4)
        return xz(x+a_detail*SIN(a),y,z+a_detail*COS(a))
    def bon(p):
        s=1 if p[0]>0 else -1;q=clamp((abs(p[0])-.125)/.12)*.78
        return {'spine_03':1-q,'clavicle'+side(s):q}
    for s in (-1,1):
        rows=[[pt(s,i/15,t) for i in range(16)] for t in (0,.085,.31,.58,.88,1)]
        B.patch(C,rows,bon,lambda p:tilt(TEAL,.89+.12*SIN(15*p[0]-9*p[2])),outward=(s,-.1,-.1))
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
        ctr=c+xz(s*.024,0,-.001)
        path=[ctr+xz(.023*COS(t),.030*SIN(t),.002*COS(t)) for t in np.linspace(0,2*PI,17)]
        B.tube(R,path,.0036,'spine_03',GILT,6)
        # bevel of a small collar insert front only
        gem(B,S,ctr,.018,.025,.007,'spine_03',PALE)
    gem(B,R,c+xz(0,0,.007),.010,.014,.006,'spine_03',GILT)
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
        for l,h,tint in ((0,.035,BLUE),(.035,.079,LINEN),(.079,.119,TEAL),(.119,.151,LINEN),(.151,.725,TEAL),(.725,.81,BLUE),(.81,1,DEEP)):
            band(l,h,C,tint)
        for u,col,mat in ((0,GILT,R),(.035,LINEN,C),(.15,LINEN,C),(.725,BLUE,C),(1,GILT,R)):
            B.tube(mat,[pt(u,t) for t in ts],.0026,bon,col)
        B.tube(C,[pt(u,1.) for u in us],.0037,bon,LINEN)
        # Separate underside flap visible when the knee lifts. Shared weights; its edges stay seated at the seam.
        for inner in (0,1):
            rows=[]
            for t in ts:
                p0=pt(float(inner),t)
                w=.018+.049*t
                rows.append([p0,p0+xz(-s*w*.52,.004*t,(-.008 if inner==0 else .008)),
                             p0+xz(-s*w,.020*t,(-.032 if inner==0 else .032))])
            B.patch(C,rows,bon,DEEP,outward=(0,0,1 if inner==0 else -1))
        # Weighted, segmented brocade border follows the external hem, no subpixel field of runes.
        for u in (.065,.111,.825):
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
        # Calf-high hand buckle, not symbols or a texture copied from ceremonial vestments.
        for u,t in ((.082,.80),(.09,.86)):
            q=point(u,t);q[0]+=s*.002;q[2]+=.002
            B.tube(R,[q+xz(0,.013,0),q+xz(s*.005,0,.007),q+xz(0,-.013,0),q+xz(-s*.005,0,-.007),q+xz(0,.013,0)],.0022,bon,GILT,4)
        # Integral hip saddle keeps the weight-bearing top of the cloth from appearing glued to a belt.
        rr=[[point(u,t)+xz(s*.003,.004,-.002) for u in (.03,.20,.42,.61,.82,.96)] for t in (.01,.055,.125)]
        B.patch(C,rr,bon,BLUE,outward=(s*.84,.2,-.43))

def limbs(B):
    for s in (-1,1):
        suffix=side(s); upper='upperarm'+suffix;fore='lowerarm'+suffix;hand='hand'+suffix
        shoulder=xz(s*.192,1.456,-.065);d=xz(s,0,-.025);elbow=xz(s*.443,1.456,-.073)
        # Assembled, not solid arms: a slim upper sleeve of three separated lamellae reveals air below.
        limb(B,H,shoulder,d,[(.056,.046,.05),(.07,.052,.051),(.117,.045,.048),(.14,.040,.048)],upper,DEEP)
        # Clerical sleeves flare toward the elbow; overlapping lames have a front bevel and notch rather than warrior's cups.
        for k,(t,r) in enumerate(((.065,.073),(.107,.065),(.145,.056))):
            limb(B,S,shoulder,d,[(t,r*.86,r),(t+.006,r,r*1.03),(t+.038,r*1.02,r*.94),(t+.044,r*.90,r*.87)],upper,tilt(METAL,.79+.07*k),16)
            if k==0:limb(B,R,shoulder,d,[(t+.033,r*1.04,r*.98),(t+.039,r*1.04,r*.979)],upper,GILT,16)
        # Exposed elbow gap and small original hinge pin; guard is kept narrow at wrist for the staff.
        limb(B,H,elbow,d,[(-.033,.046,.046),(-.018,.054,.05),(.014,.051,.048),(.032,.044,.043)],fore,DEEP)
        limb(B,S,elbow,d,[(.023,.068,.067),(.030,.072,.070),(.053,.072,.069),(.101,.062,.060),(.169,.051,.052),(.192,.043,.045)],fore,METAL,18)
        for start,length,rad in ((.026,.008,.072),(.181,.010,.047)):
            limb(B,R,elbow,d,[(start,rad,rad),(start+.003,rad+.001,rad+.001),(start+length,rad,rad)],fore,GILT,16)
        # A pair of convex raised rails taper into a wrist point, widely spaced at the elbow.
        rr=[]
        for distance,half,z in ((.030,.040,.057),(.049,.045,.061),(.093,.035,.065),(.147,.019,.052),(.179,.003,.049)):
            rr.append([elbow+xz(s*distance,half*u-.005,z-.013*u*u+.008*(1-abs(u))) for u in (-1.,-.33,0.,.33,1.)])
        B.patch(S,rr,fore,tilt(METAL,.48),outward=(0,0,1))
        B.tube(R,[r[0] for r in rr],.0027,fore,GILT,4)
        # A clasp seated flush on the metal leaf, with the taper echoed by the forward greave.
        q=elbow+xz(s*.088,-.005,.074);gem(B,R,q,.014,.009,.003,fore,GILT)
        wrist=xz(s*.675,1.453,-.064)
        limb(B,C,wrist,d,[(-.042,.042,.047),(-.023,.045,.051),(.017,.044,.049),(.043,.043,.046)],hand,BLUE,14)
        limb(B,R,wrist,d,[(-.008,.049,.051),(0,.048,.051),(.005,.046,.05)],hand,GILT,14)
        # Articulated legs: polished fluted shin split by a narrow brass keel, toe in three stepped sabatons.
        thigh='thigh'+suffix;shin='calf'+suffix;foot='foot'+suffix
        knee=xz(s*.091,.542,-.036);ankle=xz(s*.091,.086,-.088)
        down=xz(.015*s,-1,-.088);thtop=xz(s*.097,.959,-.034)
        limb(B,C,thtop,down,[(.036,.055,.057),(.1,.064,.061),(.295,.052,.047),(.365,.050,.045)],thigh,DEEP,14)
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
        for ds,r in [(.052,.073),(.351,.049)]:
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
            if k==2:B.tube(R,rr[0],.003,foot,GILT,4)
        lathe(B,H,[(.003,.049,.033,-.130),(.012,.053,.036,-.130),(.041,.047,.034,-.126)],
              foot,PALE,14,extra=lambda p,a,k:p+xz(s*.091,0,0))
        # Backstay leather and ankle latch, not a horn at the heel.
        B.tube(R,[xz(s*.099,.033,-.158),xz(s*.099,.069,-.141),xz(s*.099,.11,-.114)],.0043,foot,GILT,4)


def make(base,out):
    b=Body(base);body(b);corselet(b);hood(b);mantle(b);skirts(b);train(b);limbs(b);b.finish(out)

if __name__=='__main__':
    make(*sys.argv[1:] if len(sys.argv)==3 else (BASE,OUT))
