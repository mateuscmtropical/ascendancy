"""Build the hollow garrison arbalester, not a recolour of the knight.

Read the warrior only for its bind rig and glove fingers (the grip is animated);
all other geometry is drawn here in rest space, glTF +Y up and +Z forward.
No Blender/hero source packs needed: python3 + numpy, and the shipped base GLB.
"""
from pathlib import Path
import argparse
import copy
import json
import math
import struct

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BODY = 'art/creatures/living_armor'
ORIGINAL = ROOT / BODY / 'living_armor_body.glb'
OUTPUT = ROOT / BODY / 'living_armor_archer.glb'
PI = math.pi
STEEL, BRASS, HIDE, VOID, EYES, WOOL = range(6)
DTYPES = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}
SIZES = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / max(np.linalg.norm(v), 1e-10)


def read_glb(path):
    raw = path.read_bytes()
    size = struct.unpack_from('<I', raw, 12)[0]
    return json.loads(raw[20:20 + size]), raw[28 + size:]


def accessor(doc, blob, i):
    a = doc['accessors'][i]
    view = doc['bufferViews'][a['bufferView']]
    off = view.get('byteOffset', 0) + a.get('byteOffset', 0)
    n = SIZES[a['type']]
    types = np.dtype(DTYPES[a['componentType']])
    return np.ndarray((a['count'], n), dtype=types, buffer=blob, offset=off,
                      strides=(view.get('byteStride', n * types.itemsize), types.itemsize))


def trunk(y):
    axis = [(.95, 'pelvis'), (1.09, 'spine_01'), (1.21, 'spine_02'), (1.365, 'spine_03')]
    if y <= axis[0][0]:
        return {axis[0][1]: 1}
    for (lo, bl), (hi, bh) in zip(axis, axis[1:]):
        if y < hi:
            t = (y - lo) / (hi - lo)
            return {bl: 1 - t, bh: t}
    return {axis[-1][1]: 1}


def wt(bone, pos):
    return {bone: 1} if isinstance(bone, str) else bone(pos[1]) if callable(bone) else bone


class Shell:
    """Material groups share buffers and draw surfaces; hard edges split by construction."""
    def __init__(self, d, blob):
        self.doc = d
        self.src = blob
        self.buffer = bytearray()
        self.joints = {d['nodes'][i]['name']: j for j, i in enumerate(d['skins'][0]['joints'])}
        self.group = [dict(p=[], n=[], uv=[], c=[], j=[], w=[], f=[]) for _ in range(6)]
        self.metrics = {}

    def patch(self, label, material, rows, bone, tint=(1., 1., 1.), closed=False, reverse=False):
        """Rows from bottom to top, outward winding in +Z front. May pass per-vertex function."""
        pts = np.array(rows, dtype=float)
        nr, nc, _ = pts.shape
        g = self.group[material]
        used = len(g['p'])
        p = pts.reshape(-1, 3)
        ids = np.arange(nr * nc).reshape(nr, nc)
        a = ids[:-1, :] if closed else ids[:-1, :-1]
        b = np.roll(ids[:-1, :], -1, axis=1) if closed else ids[:-1, 1:]
        c, e = b + nc, a + nc
        f = np.stack((np.stack((a,b,c),axis=-1), np.stack((a,c,e),axis=-1)),axis=-2).reshape(-1,3)
        if reverse:
            f = f[:, ::-1]
        fn = np.cross(p[f[:,1]]-p[f[:,0]], p[f[:,2]]-p[f[:,0]])
        keep = np.linalg.norm(fn, axis=1) > 1e-11
        f, fn = f[keep], fn[keep]
        normals = np.zeros_like(p)
        for i in range(3):
            np.add.at(normals, f[:,i], fn)
        normals /= np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-11)
        # Seam-free cylindrical mapping at physical scale. Project each vertex on
        # its local dominant plane, a stable chart for the existing tiled dent map.
        for j,(pt,no) in enumerate(zip(p,normals)):
            weights = sorted(wt(bone, pt).items(),key=lambda item: -item[1])[:4]
            s = sum(w for _,w in weights)
            g['j'].append(([self.joints[k] for k,_ in weights]+[0]*4)[:4])
            g['w'].append(([w/s for _,w in weights]+[0]*4)[:4])
            plane = int(np.argmax(np.abs(no)))
            uv = (pt[2],pt[1]) if plane==0 else (pt[0],pt[2]) if plane==1 else (pt[0],pt[1])
            g['uv'].append(np.asarray(uv)/.45)
            col = tint(pt,j//nc,j%nc) if callable(tint) else tint
            g['c'].append((*np.clip(col,0,1),1.))
        g['p'].extend(p); g['n'].extend(normals); g['f'].extend(f+used)
        self.metrics[label] = self.metrics.get(label,0)+len(f)

    def ring(self,label,m,rows,bone,tint=(1.,1.,1.),n=20,profile=None,cap=False):
        """Variable elliptical fitting form. Rows are (Y, Rx, Rz, centerX, centerZ)."""
        ar = list(np.arange(n)*2*PI/n)
        rings = []
        for j,(y,rx,rz,cx,cz) in enumerate(rows):
            ring = []
            for a in ar:
                x,z = math.sin(a), math.cos(a)
                xyz = (cx+rx*x,y,cz+rz*z)
                ring.append(profile(j,a,xyz) if profile else xyz)
            rings.append(ring)
        if cap:
            # Tiny cap rings give non-degenerate corners without special fan normals.
            first,last=np.array(rings[0]),np.array(rings[-1])
            for edge,at_start in [(last,False),(first,True)]:
                center = edge.mean(0)
                tiny = center+(edge-center)*.015
                if at_start: rings.insert(0,tiny)
                else: rings.append(tiny)
        self.patch(label,m,rings,bone,tint,True)

    def limb(self,label,m,start,end,sections,bone,tint=(1.,1.,1.),n=12,profile=None,cap=False):
        """Oval bands around arbitrary fixed/rest bone. Sections (t, transverse width, front depth)."""
        a,b = np.asarray(start),np.asarray(end)
        d=unit(b-a); v=unit(np.array([0.,0.,1.])-d*d[2]); u=unit(np.cross(d,v))
        if np.linalg.norm(v)<.1:
            v=unit(np.cross([1.,0.,0.],d));u=unit(np.cross(d,v))
        rings=[]
        for j,(t,rx,rz) in enumerate(sections):
            rr=[]
            for i in range(n):
                th=i*2*PI/n
                loc=a+(b-a)*t+u*rx*math.sin(th)+v*rz*math.cos(th)
                rr.append(profile(j,th,loc) if profile else loc)
            rings.append(rr)
        if cap:
            for side in [0,-1]:
                edge = np.asarray(rings[side]); c = edge.mean(0); tiny = c + .01*(edge-c)
                if side==0: rings.insert(0,tiny)
                else: rings.append(tiny)
        self.patch(label,m,rings,bone,tint,True)

    def rivet(self,label,center,out,size,bone,m=BRASS,tint=(.76,.70,.61),n=7):
        """Low domed hammered rivet, broad enough to read but not a sparkling texture."""
        p=np.asarray(center); d=unit(out)
        u=unit(np.cross([0,1,0],d)) if abs(d[1])<.96 else np.array([1.,0.,0.])
        v=np.cross(u,d)
        rows=[]
        for h,s in [(-.0008,1.),(.0018,.92),(.0041,0.)]:
            rows.append([p+d*h+size*s*(u*math.sin(2*PI*i/n)+v*math.cos(2*PI*i/n)) for i in range(n)])
        # u x d = v, equivalent to the limb basis.
        self.patch(label,m,rows,bone,tint,True)

    def ribbon(self,label,m,centres,width,bone,tint,front=1,axis=(1.,0.,0.),raised=.002):
        # Wrapped bindings/harness with a lightly bevelled lip.
        rows=[]
        for i,p in enumerate(np.asarray(centres)):
            u=unit(axis(i,p) if callable(axis) else axis)
            half=width(i) if callable(width) else width
            rows.append([p+u*(d*half)+np.array([0,0,front*lift]) for d,lift in
                         [(-1,0),(-.86,raised),(.83,raised),(1,0)]])
        if rows[0][0][1]>rows[-1][0][1]:
            rows=rows[::-1]
        self.patch(label,m,rows,bone,tint,reverse=(front<0))

    def original_gloves(self):
        """Only skin past the wrist is kept; exact finger weights protect contact with the bow."""
        for prim in self.doc['meshes'][0]['primitives']:
            m=prim['material']
            if m not in (STEEL,BRASS,HIDE):
                continue
            fields={k:accessor(self.doc,self.src,a) for k,a in prim['attributes'].items()}
            p=fields['POSITION']; f=accessor(self.doc,self.src,prim['indices']).reshape(-1,3)
            keep=np.all(np.abs(p[f,0])>=.687,axis=1)
            if not keep.any(): continue
            f=f[keep]; u,ind=np.unique(f,return_inverse=True); g=self.group[HIDE if m==STEEL else m]
            ix=len(g['p']); g['p'].extend(p[u]); g['n'].extend(fields['NORMAL'][u]); g['uv'].extend(fields['TEXCOORD_0'][u])
            g['j'].extend(fields['JOINTS_0'][u]);g['w'].extend(fields['WEIGHTS_0'][u])
            g['c'].extend([[.62,.60,.56,1]]*len(u));g['f'].extend(ind.reshape(-1,3)+ix)
            self.metrics['original grip glove']=self.metrics.get('original grip glove',0)+len(f)

    def attr(self,arr,ct,kind,extrema=False):
        a=np.ascontiguousarray(arr,dtype=DTYPES[ct]).reshape(-1,SIZES[kind])
        while len(self.buffer)%4:self.buffer.append(0)
        self.views.append({'buffer':0,'byteOffset':len(self.buffer),'byteLength':a.nbytes})
        self.buffer.extend(a.tobytes())
        d={'bufferView':len(self.views)-1,'componentType':ct,'count':len(a),'type':kind}
        if extrema:
            d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        self.acc.append(d);return len(self.acc)-1

    def save(self,out):
        doc=copy.deepcopy(self.doc); self.views=[]; self.acc=[];prims=[]
        for m,g in enumerate(self.group):
            a={}
            for key,short,ct,kind in [('POSITION','p',5126,'VEC3'),('NORMAL','n',5126,'VEC3'),('TEXCOORD_0','uv',5126,'VEC2'),('COLOR_0','c',5126,'VEC4'),('JOINTS_0','j',5121,'VEC4'),('WEIGHTS_0','w',5126,'VEC4')]:
                a[key]=self.attr(g[short],ct,kind,key=='POSITION')
            prims.append(dict(attributes=a,indices=self.attr(g['f'],5123,'SCALAR'),material=m))
        src_bind=accessor(self.doc,self.src,self.doc['skins'][0]['inverseBindMatrices'])
        doc['skins'][0]['inverseBindMatrices']=self.attr(src_bind,5126,'MAT4')
        doc['meshes'][0]['primitives']=prims
        # Names of six roles stay compatible with living_armor_model's wake/weather code.
        for m,(col,met,rough) in {STEEL:((.22,.26,.26),.71,.41),BRASS:((.30,.19,.086),.61,.54),
             HIDE:((.15,.062,.032),.02,.73),WOOL:((.084,.143,.107),0.,.93)}.items():
            mat=doc['materials'][m]; mat['pbrMetallicRoughness']=dict(baseColorFactor=[*col,1.],metallicFactor=met,roughnessFactor=rough)
        doc['accessors']=self.acc;doc['bufferViews']=self.views
        while len(self.buffer)%4:self.buffer.append(0)
        doc['buffers']=[{'byteLength':len(self.buffer)}]
        js=json.dumps(doc,ensure_ascii=True,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
        out.parent.mkdir(parents=True,exist_ok=True)
        out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(self.buffer))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(self.buffer),b'BIN\0')+self.buffer)

# Small construction palette (vertex tints are linear, never extra surfaces).
P = (.81,.83,.81); EDGE = (.91,.90,.81); FORGED = (.59,.66,.68)
MOSS = (.91,.89,.70); SHADE = (.53,.64,.57); CUFF = (.67,.65,.51)
CORD = (.88,.76,.63); DARK = (.51,.54,.50); CLASP = (.81,.74,.60)
TAU = 2*PI


def signed(x,e): return math.copysign(abs(x)**e,x)


# The arming jacket has slightly flat fronts over the hidden plates, with a
# deep armhole (especially at the stock shoulder) and flared free skirts.
CUIR = np.array([
 [1.036,.175,.121,-.012], [1.053,.178,.124,-.012], [1.098,.171,.112,-.014],
 [1.133,.165,.112,-.012], [1.193,.175,.125,-.007], [1.263,.190,.140,-.001],
 [1.339,.208,.142,.002], [1.404,.210,.136,-.001], [1.469,.195,.115,-.011],
 [1.515,.153,.094,-.017]],dtype=float)


def vestpoint(y,angle,pad=0):
    rx,rz,cz = [np.interp(y,CUIR[:,0],CUIR[:,i]) for i in (1,2,3)]
    s,c=math.sin(angle),math.cos(angle)
    # No artificial A-pose shoulder bars. The opening descends into the side.
    cut=max(0,(y-1.345)/.170)**2 * (.123 if s<0 else .109) * abs(s)**3.8
    cut += max(0,(y-1.40)/.115)**2 * .027 * max(c,0)**5
    x=(rx+pad)*signed(s,.84)
    z=cz+(rz+pad)*signed(c,.83)
    return np.array([x,y-cut,z])


def torso(h):
    n=28; ang=np.arange(n)*TAU/n
    def fabric(p,j,k):
        a=ang[k]; v=.97-.086*(.5+.5*math.cos(7*a+.2*j))**4-.028*math.cos(2*a)
        return np.array(MOSS)*v
    grid=[[vestpoint(y,a) for a in ang] for y in CUIR[:,0]]
    h.patch('fitted riveted brigandine',WOOL,grid,trunk,fabric,True)
    # Dark narrow inside facing on open neck; rolled top and hem, not a solid body.
    lip=[[vestpoint(1.511,a,.002) for a in ang],[vestpoint(1.515,a,.004) for a in ang],
         [vestpoint(1.515,a,-.005) for a in ang]]
    h.patch('brushed neck facing',HIDE,lip,trunk,CUFF,True)
    h.patch('tucked waist hem',HIDE,[[vestpoint(y,a,.002) for a in ang] for y in (1.038,1.049)],trunk,DARK,True)
    # Front overlaps off center, like a jacket, not a glowing stripe. Taper
    # panels into the breast rather than creating a flat slab across the front.
    for side in [-1,1]:
        aa=np.array([.10,.14,.31,.50,.70,.90,1.05])*side
        panel=[]
        for y in [1.12,1.15,1.22,1.30,1.38,1.42]:
            row=[]
            for a in aa:
                fac=abs(a)/1.05; yl=y-max(0.,(y-1.33)/.09)*.04*fac
                row.append(vestpoint(yl,a,.003))
            panel.append(row)
        h.patch('cloth faced internal plate panel',WOOL,panel,trunk,(.82,.81,.59),reverse=side<0)
    for a in [-1.21,1.21,2.34,-2.34]:
        h.patch('piped tailored seam',HIDE,[[vestpoint(y,a+d,.002) for d in [-.015,.015]]
                for y in [1.045,1.135,1.27,1.36,1.46,1.50]],trunk,(.55,.55,.42))
    # Rivets follow each documented internal plate course, three pairs tapering
    # into the ribs, leaving quiet cloth at the eye-facing center of the chest.
    for side in [-1,1]:
        for row,y in enumerate([1.16,1.243,1.322,1.391]):
            for col,a in enumerate([.25,.76,1.22]):
                for pair in ([-.041,.041] if col<2 and row in (1,2) else [0]):
                    aa=side*(a+pair); yy=y-.013*col+.006*side
                    p=vestpoint(yy,aa,.0035); normal=[math.sin(aa),.04,math.cos(aa)]
                    h.rivet('latten rivets over concealed scales',p,normal,.006 if col<2 else .0053,trunk,n=5)
    # The cinch follows the actual pinched waist. Red-brown and visually
    # interrupted by the wider cross sling, rather than decorative sci-fi bands.
    h.patch('broad waist belt',HIDE,[[vestpoint(y,a,.007) for a in ang]
            for y in [1.078,1.083,1.122,1.128]],trunk,(.68,.60,.49),True)
    front=[];rear=[]
    for t in np.linspace(0,1,17):
        y=1.087+.418*t
        a=1.26*(1-t)-.76*t
        # Over the actual jacket surface throughout the three spine segments.
        p=vestpoint(y,a,.014); q=vestpoint(y,PI-a,.013)
        front.append(p); rear.append(q)
    def tangent(i,p):
        a=1.26*(1-i/16)-.76*i/16
        return (math.cos(a),.56,-math.sin(a))
    def backtan(i,p):
        a=1.26*(1-i/16)-.76*i/16
        return (math.cos(a),.56,math.sin(a))
    h.ribbon('quiver suspension front',HIDE,front,.024,trunk,CORD,axis=tangent)
    h.ribbon('quiver suspension back',HIDE,rear,.024,trunk,CORD,front=-1,axis=backtan)
    # A short curved bridge ties the two faces OVER the shoulder; its right
    # shoulder is bare of bulky steel so cheek and crossbow stock can meet.
    p,q=front[-1],rear[-1];bridge=[]
    for t in np.linspace(0,1,9):
        a=(1-t)*p+t*q+np.array([-.028*math.sin(PI*t),.025*math.sin(PI*t),0])
        bridge.append([a+np.array([w,0,0]) for w in (-.023,.023)])
    h.patch('sling running over shoulder',HIDE,bridge,trunk,CORD)
    # Adjustable open rectangular frame on sling; NOT a solid sticker.
    idx=8;c=front[idx].copy();c[2]+=.007;u=unit(tangent(idx,c));v=unit([-u[1],u[0],.05])
    for a,b in [[-.028,-.024],[.024,.028]]:
        line=[c+u*x+v*y for y in (-.026,.026) for x in (a,b)]
        h.patch('buckle perimeter',BRASS,[line[:2],line[2:]],trunk,CLASP)
    for y in [-.024,.024,0.]:
        edge=[c+u*x+v*(y+d) for d in (-.0019,.0019) for x in (-.027,.027)]
        h.patch('buckle bar',BRASS,[edge[:2],edge[2:]],trunk,CLASP)
    # Surface-built triangular guard and two stout anchor studs at the belt.
    a=.46;yy=1.102
    c=vestpoint(yy,a,.011)
    for dx in (-.013,.013):
        h.rivet('belt hook fixing',c+[dx,0,.004],[.30,0,1],.006,trunk,n=6)


def skirt(h):
    # A vented fencing cut: four overlapped flared trapezoids, open in front
    # over mobile legs. Unlike the warrior's single long, center tabard.
    panels=[(-1.14,.92,-.016),(1.14,.92,.015),(-2.5,.72,.01),(2.5,.72,-.005)]
    for i,(theta,span,dy) in enumerate(panels):
        def row(t,trim=False):
            a=np.linspace(theta-span,theta+span,9)
            out=[]
            for k,aa in enumerate(a):
                u=-1+2*k/(len(a)-1)
                y=1.085-.238*t+dy*t+(.034*abs(u)**2-.020*(1-u*u))*t
                flare=.027*t; fold=.008*math.sin(3.2*PI*k/8+.55*i)*t+.004*math.sin(6.5*PI*k/8)*t
                x=(.17+flare+fold)*math.sin(aa)
                z=-.018+(.111+flare*1.3+fold)*math.cos(aa)
                out.append((x,y,z))
            return out
        rows=[row(t) for t in [1,.93,.62,.30,0.]]
        h.patch('vented riding skirt',WOOL,rows,'pelvis',(.58+.03*(i%2),.63,.44))
        h.patch('folded skirt selvedge',HIDE,[row(1.004),row(.98)],'pelvis',(.48,.50,.40))
        # A slim segment of hem lining turns back under the fabric.
        hem=np.array(row(1.));inside=hem.copy();inside[:,[0,2]]*=.967;inside[:,1]+=.009
        h.patch('recessed wool facing',WOOL,[inside,hem],'pelvis',SHADE)

def helmet(h):
    # A banded iron sallet on a hollow articulated bevor: the bell narrows
    # as it rises; its drawn-out nape is one continuous shell, never a cone
    # glued to a sphere. The visor and tail read against sky without color.
    n=32; aa=np.arange(n)*TAU/n
    def crown(i,a):
        s,c=math.sin(a),math.cos(a); back=max(-c,0); front=max(c,0)
        dims=[(.145,.157,.220,1.734),(.145,.149,.195,1.751),
              (.132,.137,.164,1.782),(.105,.114,.145,1.815),
              (.060,.083,.109,1.836),(.016,.026,.044,1.843)]
        rx,rf,rr,y=dims[i]; k=(1-i/5)
        # The tail dips along a diagonal ridge, widens behind the ears and
        # curls very slightly outward rather than resembling a flat brim.
        x=rx*s*(1+.14*back*k)
        z=-.012+rf*front-rr*back- .027*(i/5)
        yy=y-(.043+.062*back)*k*(1-front**2)+.004*(abs(s)**2)*k
        yy-=.0055*front**12*k
        return np.array([x,yy,z])
    rings=[[crown(i,a) for a in aa] for i in range(6)]
    h.patch('sallet raised bell and drawn nape',STEEL,rings,'Head',P,True)
    top=np.array(rings[-1]);apex=np.tile([0.,1.847,-.043],(n,1))
    h.patch('forged sallet crown',STEEL,[top,apex],'Head',P,True)
    # Rolled edge sits on both faces. Narrow raised brow band is steel,
    # not a bright flat hat; use small dark brass original maker's nails.
    rim=np.array(rings[0]);lo=rim.copy();lo[:,1]-=.003
    inner=lo.copy();inner[:,0]*=.964;inner[:,2]*=.972
    h.patch('sallet rolled hem edge',STEEL,[inner,lo,rim,rim*.17+np.array(rings[1])*.83],
            'Head',lambda p,j,k:np.array(EDGE)*([.61,.82,1.,.83][j]),True)
    inner2=inner.copy();inner2[:,1]+=.012
    h.patch('sallet inner leather lining',HIDE,[lo,inner,inner2],'Head',DARK,True)
    # Narrow raised medial comb swept through the shell, built as a
    # shallow crease, not a fin or a separate fantasy spike.
    route=[[0,1.738,.144],[0,1.773,.121],[0,1.813,.072],
           [0,1.841,.018],[0,1.847,-.045],[0,1.828,-.118],
           [0,1.781,-.164],[0,1.711,-.193],[0,1.650,-.218]]
    widths=[.004,.005,.006,.007,.009,.008,.006,.004,.002]
    comb=[]
    for i,(x,y,z) in enumerate(route):
        lift=[.001,.003,.0035,.004,.005,.004,.003,.001,.001][i]
        comb.append([(x-widths[i],y-.001,z),(x,y+lift,z+lift*(1 if i<4 else -1)),(x+widths[i],y-.001,z)])
    h.patch('sallet shallow comb',STEEL,comb,'Head',EDGE)
    # Ocular backed by dark iron, set behind the complete open slit (0.026 m).
    # Chased lower visor rises into the temples but leaves the blue eyes visible.
    a=np.linspace(-1.76,1.76,23)
    lower=[]
    for j,(rx,rz,y) in enumerate([(.081,.112,1.587),(.107,.143,1.619),
                                    (.127,.158,1.666),(.134,.157,1.699)]):
        rr=[]
        for t in a:
            s,c=math.sin(t),math.cos(t)
            yy=y+.028*abs(s)**2 if j>=2 else y+.015*abs(s)**2
            rr.append([rx*s,yy,-.011+rz*c+.008*max(c,0)**8*(1-j/6)])
        lower.append(rr)
    h.patch('hollow articulated bevor',STEEL,lower,'Head',FORGED)
    edge=np.array(lower[-1]);er=edge.copy();er[:,1]+=.005;er[:,2]+=.001
    et=er.copy();et[:,2]-=.004
    h.patch('rolled bevor lip',STEEL,[edge,er,et],'Head',EDGE)
    h.ring('shadow inside open sallet',VOID,[(1.612,.09,.109,0,-.007),(1.681,.112,.129,0,-.004),
           (1.739,.110,.124,0,-.006),(1.773,.102,.110,0,-.008)],'Head',n=24)
    for side in (-1,1):
        # Small blue source visible from 3/4; same named wake material as warrior.
        c=np.array([side*.041,1.711,.125]);u=unit([1,.10*side,-.25*side])
        h.patch('wake ember',EYES,[[c+u*x+np.array([0,y,0]) for x in [-.0123,-.003,.0094]]
                    for y in [-.0039,.0039]],'Head')
        h.rivet('sallet visor hinge',(.137*side,1.709,-.004),[side,.14,.05],.011,'Head',n=8)
        # Four little recessed breath slots on one cheek, not on BOTH and
        # not silver slits competing with the eyes.
        if side==1:
            for i in range(4):
                aa0=.33+i*.12
                arr=[]
                for yy in [1.645,1.659+.002*i]:
                    arr.append([[.120*math.sin(aa0+d),yy,-.008+.157*math.cos(aa0+d)]
                               for d in [-.014,.015]])
                h.patch('embossed breathing piercings',VOID,arr,'Head',(.43,.43,.43))
    # Gorget: outward facing, BACK high and FRONT low to leave the deliberate
    # collar opening black. Shoulders do not cover the silhouette of the sallet.
    h.ring('under collar leather',HIDE,[(1.50,.086,.072,0,-.024),(1.548,.074,.067,0,-.022),
                (1.566,.079,.072,0,-.023)],'neck_01',DARK,18)
    h.ring('hinged collar front',STEEL,[(1.499,.128,.109,0,-.019),(1.515,.119,.101,0,-.019),
                (1.542,.092,.08,0,-.023)],'neck_01',FORGED,22,
           profile=lambda j,a,p:(p[0],p[1]-.019*max(0.,math.cos(a))**3*(1-j/3),p[2]))


def shoulders_arms(h):
    for s,side in [(1,'l'),(-1,'r')]:
        upper='upperarm_'+side;fore='lowerarm_'+side
        start=[s*.192,1.456,-.065];end=[s*.443,1.456,-.073]
        sleeve=[(.03,.068,.076),(.12,.088,.088),(.22,.090,.088),(.38,.085,.080),
                (.60,.072,.071),(.75,.055,.058),(.82,.056,.057)]
        def pleats(j,a,pt):
            # Gathered quilted cloth at the armscye under metal, with 10
            # non-radial soft folds running in the cloth rather than pipe ridges.
            p=pt.copy();f=1-.07*(1+math.cos(7*a+.41*j))*.5*(1 if j in [1,2,3,4] else .38)
            p[1]=1.456+(p[1]-1.456)*f;p[2]=-.068+(p[2]+.068)*f
            return p
        h.limb('gathered shoulder doublet '+side,WOOL,start,end,sleeve,upper,
               (.67,.71,.53) if s==1 else (.78,.82,.62),16,pleats)
        h.limb('sleeve turned wool piping',WOOL,start,end,[(.765,.057,.059),(.804,.058,.060),
               (.827,.055,.058)],upper,CUFF,n=14)
        # A separate small left half-cannon. The stock-side (right) is
        # leather only, relieved on the inside so the weapon can seat properly.
        forestart=[s*.443,1.456,-.073];foreend=[s*.683,1.456,-.065]
        h.limb('fitted vambrace leather '+side,HIDE,forestart,foreend,
               [(.12,.043,.049),(.19,.052,.053),(.38,.051,.057),
                (.67,.040,.047),(.87,.035,.039),(.98,.038,.041)],fore,DARK,16)
        rr=[]
        for j,(t,rr1,rr2) in enumerate([(.20,.053,.055),(.29,.055,.058),(.53,.049,.056),
                                          (.78,.042,.048),(.91,.037,.042)]):
            ring=[]
            for a in np.linspace(-1.42,1.24,9):
                eff=t+(.042*math.cos(a))*(1 if j==4 else -1 if j==0 else 0)
                ring.append([s*(.443+.24*eff),1.456+rr1*math.cos(a),
                            -.073+.008*eff+rr2*math.sin(a)])
            rr.append(ring)
        h.patch('split outer arm splint '+side,STEEL if s==1 else HIDE,rr,fore,FORGED if s==1 else CORD,reverse=s<0)
        # Joining the wrist to unchanged articulated fingers: subdued edge,
        # not identical buckles at every joint and not a long goalie glove.
        h.limb('leather gauntlet cuff '+side,HIDE,forestart,foreend,
               [(.91,.035,.041),(.95,.039,.043),(1.02,.040,.041)],fore,CUFF,14)
        # Turned elbow cop bound to the forearm; visible air before the sleeve
        # in A-pose. Only a low ridge on the crossbow stock side.
        cx=s*.449
        h.ring('small couter '+side,STEEL if s==1 else HIDE,[(1.421,.038,.049,cx,-.070),
                (1.451,.050,.061,cx,-.071),(1.480,.044,.057,cx,-.071),
                (1.498,.025,.034,cx,-.075)],fore,FORGED if s==1 else DARK,14,cap=True)
    # Left shoulder fan, tailored as a single three-lame shingle. Rather than
    # three concentric rings, the inner rim peels AWAY from the neck and the
    # back lames draw down behind the arm to cover the gaps on a forward shot.
    bone={'upperarm_l':.73,'clavicle_l':.27}; a=np.linspace(-PI,PI,25)[:-1]
    for j,(offset,rx,rz,cy,height) in enumerate([(.056,.100,.104,1.413,.041),
                                                  (.048,.115,.116,1.434,.048),
                                                  (.030,.140,.130,1.462,.081)]):
        cx=.201+offset;cz=-.063
        rings=[]
        for k,(frac,lift) in enumerate([(1.,0),(.98,.10),(.89,.48),(.65,.78),(.16,1.)]):
            rr=[]
            for an in a:
                si,co=math.sin(an),math.cos(an)
                xx=cx+rx*si*frac
                yy=cy+lift*height+.014*max(-si,0)+.012*si*frac-.020*max(-co,0)*frac
                zz=cz+rz*signed(co,.76)*frac-.010*max(si,0)*frac
                rr.append([xx,yy,zz])
            rings.append(rr)
        h.patch('left scalloped shoulder lame',STEEL,rings,bone,
              lambda p,k,i:np.array(P)*([.70,.99,.95,.92,.88][k]),True)
        # Interior riser closes the rim of the lowest shell, not the exposed joint.
        edge=np.array(rings[0]);inner=edge.copy();inner[:,0]=cx+.94*(edge[:,0]-cx);inner[:,2]=cz+.94*(edge[:,2]-cz)
        inner[:,1]+=.005
        h.patch('underside of left lames',HIDE,[inner,edge],bone,DARK,True)
        for s in (-1,1):
            pos=[cx+.027,cy+.012,cz+s*(rz*.96)]
            h.rivet('spaulder slide rivet',pos,[.10,.15,s],.0057,bone,n=6)
    # Smaller right shoulder: a shaped wrapped cordovan reinforcement, not a
    # second pauldron disguised with different coloring.
    h.ring('stock shoulder leather cap',HIDE,[(1.425,.073,.083,-.231,-.067),
            (1.438,.085,.091,-.235,-.069),(1.479,.081,.087,-.226,-.066),
            (1.518,.044,.053,-.217,-.066)],{'upperarm_r':.81,'clavicle_r':.19},
            (.72,.70,.60),16,cap=True)
    h.original_gloves()

def legs(h):
    for s,side in [(1,'l'),(-1,'r')]:
        th='thigh_'+side; shin='calf_'+side; foot='foot_'+side;cx=s*.091
        # Riding hose of two fabrics. Shape to thigh muscle and narrower knee,
        # NOT the knight's original slab cuisses with a different color.
        hose=[(.558,.053,.060,cx,-.035),(.585,.063,.073,cx,-.032),
              (.643,.077,.083,cx+s*.004,-.031),(.718,.083,.093,cx+s*.008,-.035),
              (.794,.091,.103,cx+s*.008,-.042),(.864,.087,.101,cx+s*.006,-.043),
              (.929,.080,.087,cx+s*.002,-.036),(.966,.073,.078,cx,-.035)]
        def fold(j,a,p):
            x,y,z=p;f=1-.019*math.sin(3*a-.59*j)-.012*math.cos(6*a-.72*j)
            return (cx+(x-cx)*f,y,z*f)
        h.ring('cut and tailored hose '+side,WOOL,hose,th,(.50,.53,.42),18,fold)
        # Partial side thigh splint hangs from the BELT, articulation above the
        # kneecap is preserved. Longer on the bracing side, tapered and rounded.
        rows=[]
        for j,(y,r,depth,span,cent) in enumerate([(.658,.085,.088,.33,1.04),(.688,.086,.095,.56,.97),
                (.741,.095,.103,.61,.92),(.813,.095,.109,.67,.90),(.858,.092,.106,.55,.97)]):
            ring=[]
            if s<0:y+=.036
            for a in np.linspace(cent-span,cent+span,9):
                an=a*s
                ring.append([cx+(r*math.sin(an))+s*.002,y-.012*math.cos(a*2+j*.22),
                             -.033+depth*math.cos(an)])
            rows.append(ring if s==1 else ring[::-1])
        h.patch('sculpted outer thigh jack '+side,HIDE,rows,th,CORD)
        # The knee keeps the traditional rounded lobe on one side; use rear
        # leather and leave the hollow joint open, no legs under the plates.
        h.ring('pointed knee harrow '+side,STEEL if s==1 else HIDE,
               [(.492,.047,.062,cx,-.024),(.519,.060,.075,cx,-.015),
                (.552,.066,.078,cx,-.013),(.584,.054,.062,cx,-.02),(.606,.035,.042,cx,-.023)],
               shin,FORGED if s==1 else DARK,16,
               profile=lambda j,a,p:(p[0]+s*.009*max(0,math.sin(a)*s)**3,
                       p[1]-(.018 if j==0 else .008 if j==1 else 0)*max(0,math.cos(a))**5,p[2]),cap=True)
        # High-quartered, slightly wrinkled boots with undercut ankles: the
        # silhouette alternates solid calf, narrow ankle, broad forward vamp.
        gaiter=[(.106,.039,.054,cx,-.071),(.147,.047,.056,cx,-.070),
                (.178,.049,.058,cx,-.066),(.205,.043,.052,cx,-.060),
                (.233,.047,.056,cx,-.060),(.301,.053,.062,cx,-.058),
                (.383,.064,.073,cx+s*.002,-.053),(.439,.062,.070,cx+s*.002,-.043),
                (.470,.053,.066,cx,-.037),(.488,.058,.066,cx,-.035)]
        def upper(j,a,p):
            x,y,z=p
            cut=max(0,(y-.40)/.088)*(.025*math.cos(a+1.12*s))
            return (x,y+cut,z+.005*math.sin(3*a+j*.67)*(1 if j<4 else .25))
        h.ring('tall leather field gaiter '+side,HIDE,gaiter,shin, (.62,.55,.48),18,upper)
        # A hand-formed tapered splint on one side; the stock side has a
        # lighter leather guard with the same notched construction vocabulary.
        panel=[]
        for j,(y,ww,hh,span) in enumerate([(.212,.047,.060,.44),(.238,.050,.064,.74),
                (.316,.060,.071,.86),(.388,.068,.081,.91),(.443,.066,.079,.89),(.466,.061,.073,.67)]):
            pts=[]
            for a in np.linspace(-span,span,9):
                ang=a+s*.32
                pts.append([cx+ww*math.sin(ang),y+(.017*math.cos(a*1.8) if j==5 else -.014*math.cos(a*2) if j==0 else 0),
                            -.052+hh*math.cos(ang)+.0025*max(0,math.cos(4*a))])
            panel.append(pts)
        h.patch('offset greave tongue '+side,STEEL if s==1 else HIDE,panel,shin,
                (.48,.55,.54) if s==1 else CORD)
        # Strap or lacing on rear/outside of boot rather than blocking its
        # neutral silhouette with identical full-circumference sci-fi rings.
        for y in (.280,.410):
            rr=[]; rx=.058 if y<.35 else .067;rz=rx+.01
            for yy in [y-.009,y-.005,y+.006,y+.010]:
                rr.append([[cx+rx*math.sin(a),yy+.009*math.sin(a)*s,
                            -.055+rz*math.cos(a)] for a in np.linspace(.86,5.42,15)])
            h.patch('boot keeper '+side,HIDE,rr,shin,DARK)
        # Foot built from five distinct asymmetric sole outlines. The beveled
        # toe extends into +Z exactly as the rig's forefoot (never rescale the rig).
        outline=np.array([[-.035,-.153],[.027,-.157],[.047,-.128],[.044,-.064],
                 [.050,-.005],[.057,.044],[.054,.093],[.042,.142],
                 [.018,.164],[-.014,.163],[-.040,.149],[-.050,.119],
                 [-.048,.074],[-.039,.038],[-.034,-.028],[-.039,-.099]])
        # reverse path: front surface winding for ring ascended in Y
        def outline_row(fac,yfunc):
            pts=[]
            for x,z in outline:
                # Slight outward toe without moving foot/ball sockets.
                xx=x*fac+s*.017*max(z,0)/.164
                pts.append([cx+xx,yfunc(z,x),-.005+z*fac])
            return pts if s==1 else pts
        rr=[outline_row(.953,lambda z,x:.002+.003*max(z,0)/.164),
            outline_row(1.,lambda z,x:.014+.007*max(z,0)/.164),
            outline_row(1.003,lambda z,x:.031+.015*max(z,0)/.164),
            outline_row(.968,lambda z,x:.046+.030*(1-abs(z)/.164))]
        # The outline lists viewed from above CCW, unlike sine/cosine helper.
        h.patch('welt and sole '+side,HIDE,[r[::-1] for r in rr],foot,(.37,.39,.34),True)
        vamp=[rr[-1][::-1]]
        for t in [.32,.68,1.]:
            row=[]
            for p in rr[-1][::-1]:
                x,y,z=p
                row.append([cx+(x-cx)*(1-.28*t), y*(1-t)+(.108+.032*max(0,1-abs(z+.061)/.135))*t,
                            z*(1-.78*t)-.061*t])
            vamp.append(row)
        h.patch('formed boot vamp '+side,HIDE,vamp,foot,(.72,.60,.48),True)
        top=np.array(vamp[-1]);tin=top.copy();tin[:,0]=cx+.90*(top[:,0]-cx);tin[:,1]-=.007
        h.patch('boot mouth facing '+side,HIDE,[top,tin],foot,DARK,True)
        # Long vamp cap seam on one foot, metal only a modest protective toe:
        # leave the boot heel and toe readable at normal gameplay scale.
        rows=[]
        for z,w,y in [(.032,.039,.085),(.075,.050,.076),(.108,.047,.070),(.137,.030,.060)]:
            rows.append([[cx+s*.008+u*w,y+.010*(1-u*u),z] for u in np.linspace(-1,1,7)])
        h.patch('worn toe cap '+side,HIDE if s<0 else STEEL,rows,foot,DARK if s<0 else FORGED,reverse=True)


def case(h):
    # A leather-covered wooden *quarrel case*, not a round fantasy bow quiver:
    # boxy section broader at its shoe for fletchings (Met 34069). Four short
    # bolts travel head-up. The hang is rotated onto the back for an animated
    # archer with a clear right-hand stock and hand path.
    low=np.array([.105,.992,-.179]); high=np.array([-.222,1.567,-.193])
    d=unit(high-low);v=unit(np.array([0,0,1])-d*d[2]);u=unit(np.cross(d,v)); b='spine_03'
    sec=np.array([[-.68,1],[.68,1],[1,.70],[1,-.70],[.65,-1],
                  [-.65,-1],[-1,-.68],[-1,.70]])
    def wall(t,w,k):
        c=low+(high-low)*t
        # nudge toward the back in middle to clear the curve of the back.
        c[2]-=.018*math.sin(PI*t)
        return [c+u*w*x+v*k*y for x,y in sec]
    rr=[wall(t,w,k) for t,w,k in [(0,.057,.038),(.02,.067,.043),(.15,.069,.044),
            (.72,.052,.037),(.94,.051,.035),(1,.055,.039)]]
    h.patch('tapered leather quarrel case',HIDE,rr,b,CORD,True)
    for t,w,k in [(0,.068,.046),(.14,.070,.046),(.73,.055,.039),(.94,.055,.040)]:
        tint=EDGE if t in (0,.94) else (.53,.53,.42)
        mat=BRASS if t in (0,.94) else HIDE
        h.patch('protective case shoe and ties',mat,[wall(t,w,k),wall(t+.009,w+.001,k+.001),
                wall(t+.023,w,k)],b,tint,True)
    # Give the mouth a dark 3 cm interior. Bolts emerge from the lining
    # rather than resting on top of a flat lid.
    mouth=wall(1.,.055,.039);hole=wall(.995,.044,.029)
    h.patch('case lip',HIDE,[mouth,hole],b,DARK,True)
    h.patch('black leather case lining',VOID,[wall(.944,.041,.028),hole],b,DARK,True)
    ends=[(-.025,-.010,.165),(.008,.013,.122),(.031,-.013,.145),(-.011,.007,.082)]
    for j,(ox,oz,height) in enumerate(ends):
        a=high+u*ox+v*oz-d*.027
        direction=unit(d+u*(j-1.7)*.095+v*(j%2-.4)*.14)
        tip=a+direction*height
        h.limb('quarrel ash shaft',HIDE,a,tip,[(0,.0044,.0044),(1,.0044,.0044)],b,(.96,.89,.66),n=7)
        # Four-sided ochre-iron boltheads, blunt silhouette rather than
        # ornate feather clusters or spikes. Sparse grouping shows distinct shafts.
        h.limb('quarrel square head',STEEL,tip,tip+direction*.040,
               [(0,.0055,.0055),(.24,.010,.010),(.37,.010,.010),(1,.0011,.0011)],b,FORGED,4,cap=True)
    # Suspension tabs really connect the case to the back: broad ears with
    # an inset line of metal nails, not a floating canister.
    for i,(t,ax,ay) in enumerate([(.18,.14,1.098),(.77,-.124,1.428)]):
        p=low+(high-low)*t; p[2]-=.010
        q=np.array([ax,ay,-.118])
        delta=q-p;wide=unit(np.cross(delta,[0,0,1]))*.017
        h.patch('case attachment cheeks',HIDE,[[p-wide,p+wide],
            [p+.45*delta-wide,p+.45*delta+wide],[q-wide,q+wide]],b,DARK)


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source',type=Path,default=ORIGINAL)
    ap.add_argument('--out',type=Path,default=OUTPUT)
    opt=ap.parse_args();d,blob=read_glb(opt.source)
    assert len(d['skins'][0]['joints'])==65
    h=Shell(d,blob);torso(h);skirt(h);helmet(h);shoulders_arms(h);legs(h);case(h)
    h.save(opt.out)
    print(opt.out, opt.out.stat().st_size,'bytes;',sum(h.metrics.values()),'triangles;',
          sum(len(g['p']) for g in h.group),'vertices; original grip glove:',h.metrics.get('original grip glove',0),'triangles')

if __name__=='__main__':
    main()
