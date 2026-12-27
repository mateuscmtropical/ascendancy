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
import zlib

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
    if isinstance(bone,str):return {bone:1.}
    # A rest-space fitted joint piece follows two adjacent bones through flexion.
    if isinstance(bone,tuple):return bone[0](pos)
    return bone(pos[1]) if callable(bone) else bone


class Shell:
    """Material groups share buffers and draw surfaces; hard edges split by construction."""
    def __init__(self, d, blob):
        self.doc = d
        self.src = blob
        self.buffer = bytearray()
        self.joints = {d['nodes'][i]['name']: j for j, i in enumerate(d['skins'][0]['joints'])}
        self.group = [dict(p=[], n=[], uv=[], c=[], j=[], w=[], f=[]) for _ in range(6)]
        self.metrics = {}

    def patch(self, label, material, rows, bone, tint=(1., 1., 1.), closed=False, reverse=False, holes=()):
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
        quads=np.stack((np.stack((a,b,c),axis=-1), np.stack((a,c,e),axis=-1)),axis=-2)
        if holes:
            mask=np.ones(quads.shape[:2],dtype=bool)
            for jj,kk in holes: mask[jj,kk]=False
            quads=quads[mask]
        f=quads.reshape(-1,3)
        if reverse:
            f = f[:, ::-1]
        fn = np.cross(p[f[:,1]]-p[f[:,0]], p[f[:,2]]-p[f[:,0]])
        keep = np.linalg.norm(fn, axis=1) > 1e-11
        f, fn = f[keep], fn[keep]
        normals = np.zeros_like(p)
        for i in range(3):
            np.add.at(normals, f[:,i], fn)
        normals /= np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-11)
        # Per-part metric UVs follow the surface provided by the tailor/smith
        # instead of switching projection planes within triangles. Closing
        # rings round the number of repeats to avoid a visible seam.
        re=.16 if material==WOOL else .21 if material==HIDE else .19
        vv=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=2).mean(axis=1))]/re
        if closed:
            arc=np.c_[np.zeros(nr),np.cumsum(np.linalg.norm(np.diff(pts,axis=1),axis=2),axis=1)]
            full=arc[:,-1]+np.linalg.norm(pts[:,0]-pts[:,-1],axis=1)
            # Consistent longitudinal scale along a band; avoid swirling fabric
            # when the collar or helmet shrinks to a pole.
            uu=arc / np.maximum(full[:,None],1e-9) * max(1,round(float(np.median(full))/re))
        else:
            uu=np.c_[np.zeros(nr),np.cumsum(np.linalg.norm(np.diff(pts,axis=1),axis=2),axis=1)]/re
        # Seam-free cylindrical mapping at physical scale. Project each vertex on
        # its local dominant plane, a stable chart for the existing tiled dent map.
        for j,(pt,no) in enumerate(zip(p,normals)):
            weights = sorted(wt(bone, pt).items(),key=lambda item: -item[1])[:4]
            s = sum(w for _,w in weights)
            g['j'].append(([self.joints[k] for k,_ in weights]+[0]*4)[:4])
            g['w'].append(([w/s for _,w in weights]+[0]*4)[:4])
            r,k=divmod(j,nc)
            g['uv'].append([uu[r,k],vv[r]])
            col = tint(pt,j//nc,j%nc) if callable(tint) else tint
            tone=np.array(col,dtype=float)
            # Coherent low-frequency hand rub and forge coloration. Fixed rest
            # space means the wear travels with the plates during animation.
            x,y,z=pt; cloud=.5+.24*math.sin(x*23+y*19-z*11)+.16*math.sin(y*44+z*31)+.10*math.cos(z*59+x*27)
            if material==STEEL: tone*=np.array([.85+.15*cloud,.90+.10*cloud,.90+.10*cloud])
            if material==HIDE: tone*=np.array([.85+.15*cloud,.78+.20*cloud,.77+.19*cloud])
            if material==WOOL: tone*=np.array([.83+.17*cloud,.86+.14*cloud,.82+.16*cloud])
            g['c'].append((*np.clip(tone,0,1),1.))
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
        for h,s in ([(-.0008,1.),(.0034,0.)] if size<.008 else [(-.0008,1.),(.0019,.93),(.0043,0.)]):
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

    def grain_texture(self,doc,material,size=64):
        # A tiny, seamless grayscale detail tile per material. No external
        # artist texture/scan, no runtime procedural shader and no new surface.
        # 3 x RGBA8 64² with mips <= 64 KiB in the uncompressed worst case.
        rng=np.random.default_rng(91+material)
        y,x=np.indices((size,size))
        def smooth(field,n):
            z=field.copy()
            for _ in range(n):
                z=(z*4+np.roll(z,1,0)+np.roll(z,-1,0)+np.roll(z,1,1)+np.roll(z,-1,1))/8
            return (z-z.mean())/max(z.std(),1.e-6)
        noise=rng.normal(0,1,(size,size))
        cloud=smooth(noise,13)
        if material==WOOL:
            # Two-over-two twill. A soft greyer fibre course crosses darker
            # warp threads without forming a checkerboard in lower mips.
            warp=(np.cos(TAU*x/4)*.45+.5)
            weft=(np.cos(TAU*y/4)*.45+.5)
            twill=np.floor_divide(x,2)+np.floor_divide(y,2)
            field=239+3.8*cloud-9*np.where(twill%4<2,warp,weft)+rng.normal(0,2.5,(size,size))
        elif material==HIDE:
            f=smooth(noise,2);valley=np.maximum(0,1-np.abs(f+.25)*2)
            field=236+4.4*cloud-14*valley**2+rng.normal(0,2,(size,size))
        else:
            # Shallow oxidation and irregular brushed grain, restrained on
            # iron so the emitted eye slits remain the main face contrast.
            field=239+4.1*cloud+2.9*smooth(noise,1)+2.*np.sin(TAU*(2*x+13*y)/size)
        pixel=np.uint8(np.clip(np.round(field),205,255))
        def chunk(tag,data):
            return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
        png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,0,0,0,0))
        png+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+r.tobytes() for r in pixel),9))+chunk(b'IEND',b'')
        while len(self.buffer)%4:self.buffer.append(0)
        v=len(self.views);self.views.append({'buffer':0,'byteOffset':len(self.buffer),'byteLength':len(png)})
        self.buffer.extend(png)
        idx=len(doc.setdefault('images',[]))
        doc['images'].append({'bufferView':v,'mimeType':'image/png','name':'Arbalester_'+
                              {WOOL:'Twill',HIDE:'Hide',STEEL:'Forge'}[material]})
        doc.setdefault('textures',[]).append({'source':idx})
        doc['materials'][material]['pbrMetallicRoughness']['baseColorTexture']={'index':idx}

    def save(self,out):
        doc=copy.deepcopy(self.doc); self.views=[]; self.acc=[];prims=[]
        for m,g in enumerate(self.group):
            a={}
            for key,short,ct,kind in [('POSITION','p',5126,'VEC3'),('NORMAL','n',5126,'VEC3'),('TEXCOORD_0','uv',5126,'VEC2'),('COLOR_0','c',5121,'VEC4'),('JOINTS_0','j',5121,'VEC4'),('WEIGHTS_0','w',5126,'VEC4')]:
                arr=np.rint(np.asarray(g[short])*255) if key=='COLOR_0' else g[short]
                a[key]=self.attr(arr,ct,kind,key=='POSITION')
                if key=='COLOR_0':self.acc[a[key]]['normalized']=True
            prims.append(dict(attributes=a,indices=self.attr(g['f'],5123,'SCALAR'),material=m))
        src_bind=accessor(self.doc,self.src,self.doc['skins'][0]['inverseBindMatrices'])
        doc['skins'][0]['inverseBindMatrices']=self.attr(src_bind,5126,'MAT4')
        doc['meshes'][0]['primitives']=prims
        # Names of six roles stay compatible with living_armor_model's wake/weather code.
        for m,(col,met,rough) in {STEEL:((.21,.245,.255),.73,.57),BRASS:((.30,.19,.086),.61,.54),
             HIDE:((.145,.060,.030),.02,.68),WOOL:((.085,.155,.124),0.,.90)}.items():
            mat=doc['materials'][m]; mat['pbrMetallicRoughness']=dict(baseColorFactor=[*col,1.],metallicFactor=met,roughnessFactor=rough)
        for mid in (STEEL,HIDE,WOOL):self.grain_texture(doc,mid)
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
    x+=.0085*max(0,-s)**4*math.exp(-((y-1.30)/.068)**2)
    z=cz+(rz+pad)*signed(c,.83)
    stock=math.exp(-((y-1.333)/.080)**2)*max(-s,0)**1.5*max(c,0)**.70
    x+=.044*stock
    z-=.035*stock
    return np.array([x,y-cut,z])


def torso(h):
    n=20; ang=np.arange(n)*TAU/n
    def fabric(p,j,k):
        a=ang[k]; v=.97-.086*(.5+.5*math.cos(7*a+.2*j))**4-.028*math.cos(2*a)
        return np.array(MOSS)*v
    grid=[[vestpoint(y,a) for a in ang] for y in CUIR[[0,1,3,5,7,9],0]]
    h.patch('fitted riveted brigandine',WOOL,grid,trunk,fabric,True)
    # Dark narrow inside facing on open neck; rolled top and hem, not a solid body.
    lip=[[vestpoint(1.511,a,.002) for a in ang],[vestpoint(1.515,a,.004) for a in ang],
         [vestpoint(1.515,a,-.005) for a in ang]]
    h.patch('brushed neck facing',HIDE,lip,trunk,CUFF,True)
    # The lower folded rim is inside the split coat below the belt. It is
    # not drawn on the outer cloth where an unweighted sash would cross. 
    for a in [-1.21,1.21,2.34,-2.34]:
        h.patch('piped tailored seam',HIDE,[[vestpoint(y,a+d,.002) for d in [-.015,.015]]
                for y in [1.045,1.135,1.27,1.36,1.46,1.50]],trunk,(.55,.55,.42))
    # The cinch follows the actual pinched waist. Red-brown and visually
    # interrupted by the wider cross sling, rather than decorative sci-fi bands.
    h.patch('broad waist belt',HIDE,[[vestpoint(y,a,.007) for a in ang]
            for y in [1.078,1.085,1.128]],trunk,(.68,.60,.49),True)
    front=[];rear=[]
    for t in np.linspace(0,1,17):
        y=1.087+.418*t
        a=1.26*(1-t)-.76*t
        # Over the actual jacket surface throughout the three spine segments.
        p=vestpoint(y,a,.030); q=vestpoint(y,PI-a,.022)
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
    # Forged buckle sits on the fitted belt (not on the lower cloth),
    # paired with a doubled leather keeper. Shallow relief casts a real shadow.
    ca=-.17;yy=1.104
    for side in (-1,1):
        an=ca+side*.115
        q=[[vestpoint(y,an+d,.012) for d in (-.014,.014)] for y in (yy-.023,yy+.023)]
        h.patch('open waist buckle side',BRASS,q,trunk,CLASP)
    for off in (-.021,.021):
        q=[[vestpoint(yy+off+d,a,.012) for a in np.linspace(ca-.12,ca+.12,5)] for d in (-.002,.002)]
        h.patch('open waist buckle crosspiece',BRASS,q,trunk,CLASP)
    h.patch('waist buckle tongue',BRASS,[[vestpoint(y,a,.013) for a in (ca-.11,ca+.045)]
                 for y in (yy-.0015,yy+.0017)],trunk,EDGE)
    for off in (.18,.305):
        h.patch('belt keeper',HIDE,[[vestpoint(y,off+a,.011) for a in (-.027,.029)]
                                  for y in [yy-.022,yy-.018,yy+.017,yy+.023]],trunk,CORD)
    # Surface-built triangular guard and two stout anchor studs at the belt.
    a=.46;yy=1.102
    c=vestpoint(yy,a,.011)
    for dx in (-.013,.013):
        h.rivet('belt hook fixing',c+[dx,0,.004],[.30,0,1],.006,trunk,n=6)


def overjack(h):
    # Course construction reflects the steel inside the cloth. Four short
    # offset front sections, not a single shiny cuirass or padded sweater.
    # Broad step at the upper edge, bevel into the cloth and deep opening at
    # center; repeated muted nails form pairs, visible at normal play distance.
    for side in (-1,1):
        for row,(lo,hi) in enumerate([(1.127,1.206),(1.196,1.278),(1.264,1.351),(1.338,1.425)]):
            angles=np.linspace(.052,1.46,9)*side
            whole=[]
            for t,rad in [(0,.012),(.09,.015),(.48,.010),(1.,.003)]:
                rr=[]
                for a in angles:
                    sweep=.023*abs(math.sin(a))-.018*math.cos(a)**4
                    y=lo+(hi-lo)*t+sweep+.004*(side>0)
                    # Pronounced folded ridge running through each end.
                    bump=.005*math.sin((abs(a)-.04)/1.42*PI)
                    rr.append(vestpoint(y,a,rad+bump))
                whole.append(rr if side>0 else rr[::-1])
            val=[(.73,.72,.53),(.67,.76,.61),(.79,.81,.63),(.81,.89,.72)][row]
            h.patch('overlapping cloth-wrapped brigandine courses',WOOL,whole[1:],trunk,
                    lambda p,j,k:np.asarray(val)*([1.,.95,.83][j]))
            # A visible thin rolled edge, dark rather than a bright sci-fi strip.
            h.patch('bound edge of jack course',HIDE,whole[:2],trunk, (.38,.41,.32))
            for a in (.23,.79,1.255):
                for add in (-.043,.040) if a<1 else (0.,):
                    an=(a+add)*side
                    y=lo+.020+.023*abs(math.sin(an))-.018*math.cos(an)**4+.004*(side>0)
                    at=vestpoint(y,an,.018)
                    h.rivet('paired rivet in jack course',at,[math.sin(an),.15,math.cos(an)],.0069,trunk,n=6)
    # Upper chest: tapered leather yoke, folded lips following the deep neckline
    # and shoulder straps. Seen over the vest in profile, not painted on it.
    for side in (-1,1):
        rows=[]
        for t in (0.,.08,.26,.70,1.):
            aa=np.linspace(.07,1.41,9)*side;rr=[]
            for a in aa:
                mid=.5+.5*math.cos(abs(a)*2.6-.9)
                hem=1.417+.013*abs(math.sin(a))-.019*mid
                y=hem*(1-t)+1.503*t
                rr.append(vestpoint(y,a,.008+.007*(1-t)))
            rows.append(rr if side>0 else rr[::-1])
        h.patch('leather shoulder yoke',HIDE,rows,trunk,
                lambda p,j,k: np.array((.65,.62,.48))*([.57,.97,.86,.83,.80][j]))
    # Same design visible from behind: tailored center vent and leather wine
    # bindings separate the two back panels, replacing a slab of featureless cloth.
    for side in (-1,1):
        rows=[]
        for t in (0,.07,.30,.70,1):
            rr=[]
            for a in np.linspace(.07,1.42,8):
                y=1.168+.215*t+.034*math.cos(a*1.7)
                rr.append(vestpoint(y,PI+side*a,.006+.006*(1-t)))
            rows.append(rr if side>0 else rr[::-1])
        h.patch('scapular jack panels',WOOL,rows,trunk,
                lambda p,j,k: np.array(SHADE)*([.56,1,.91,.92,.78][j]))
        for a in (.25,.82,1.23):
            aa=PI+side*a; yy=1.213+.028*math.cos(a*1.7)
            h.rivet('rear brigandine stud',vestpoint(yy,aa,.012),
                    [math.sin(aa),.03,math.cos(aa)],.007,trunk,n=5)


def skirt(h):
    # Four slit quarters with integral gussets. Their top rests on the belt;
    # the lower half follows each thigh progressively, avoiding a rigid cone
    # through the knees during a kneel or a wide idle stance.
    for side in [-1,1]:
        for back in [False,True]:
            theta=side*(2.48 if back else .88); span=.72 if back else .82
            def sweep(t):
                rr=[]
                for j,u in enumerate(np.linspace(-1,1,11)):
                    a=theta+u*span
                    # Broad rounded outside corner and asymmetric front opening.
                    # One longer coat quarter protects the anchoring thigh.
                    lower=.831 if side<0 and not back else .863 if not back else .802
                    y=1.10*(1-t)+(lower+.035*u*u+.025*math.cos(a*2.3))*t
                    f=math.sin(a);c=math.cos(a)
                    flare=.060*(t**1.4)
                    # Articulated godets alternate outward and inward folds,
                    # declaring overlap even when the cloth is rendered gray.
                    fold=(.014*math.cos(PI*(2.15*u+.17*side))
                          +.008*math.cos(PI*(4.05*u+.09)))*t**1.4
                    x=(.163+flare+fold+.014*t)*f
                    z=-.018+(.105+.019*t+flare*.73+fold)*c
                    rr.append([x,y,z])
                return rr
            def hang(y):
                t=min(1,max(0,(1.01-y)/.19))*.80
                weights={k:w*(1-t) for k,w in trunk(y).items()}
                weights['thigh_l' if side>0 else 'thigh_r']=t
                return weights
            rows=[sweep(t) for t in [1.,.93,.72,.40,.13,0.]]
            h.patch('darted split shooting coat',WOOL,rows,hang,
                    lambda p,j,k:np.array((.60,.72,.51))*([.76,.86,.95,.91,.87,.80][j])*
                    (.92+.08*math.cos(k*.72*PI)) )
            hem=np.array(rows[0]);up=np.array(rows[1]);in0=hem.copy()
            in0[:,0]*=.975;in0[:,2]*=.97;in0[:,1]+=.004
            h.patch('tasset turned edge',HIDE,[in0,hem,hem*.64+up*.36],hang,
                    (.56,.52,.39))
            # A layer of thick seam tape at both vertical ends emphasizes the
            # opening without printing a flat stripe across the entire tabard.
            if not back:
                for ind in (0,-1):
                    sv=[]
                    for j,rr in enumerate(rows):
                        pt=np.array(rr[ind]);other=np.array(rr[1 if ind==0 else -2])
                        normal=unit([pt[0],0,pt[2]+.018])
                        sv.append([pt+normal*.0015,pt+(other-pt)*.19+normal*.0015])
                    h.patch('coat vent binding',HIDE,sv,hang,(.54,.46,.37))
                # Clipped lower corner reinforced with a triangular strip of
                # russet leather: a hand-folded patch, not four identical bands.
                k=1 if side>0 else 8
                hem0=np.array(rows[0][k-1:k+2]);mid=np.array(rows[2][k-1:k+2]);center=mid[1]
                h.patch('coat skirt reinforced corner',HIDE,
                        [hem0*1.002,center+(mid-center)*.20],hang,(.77,.61,.42))


def helmet(h):
    # A banded iron sallet on a hollow articulated bevor: the bell narrows
    # as it rises; its drawn-out nape is one continuous shell, never a cone
    # glued to a sphere. The visor and tail read against sky without color.
    n=24; aa=np.arange(n)*TAU/n
    def crown(i,a):
        si,co=math.sin(a),math.cos(a);f=max(co,0);r=max(-co,0)
        dims=[(.128,.153,.130,1.733),(.129,.154,.133,1.744),
              (.127,.143,.139,1.779),(.112,.121,.136,1.805),
              (.083,.092,.118,1.828),(.036,.041,.065,1.841),(.004,.006,.016,1.847)]
        rx,rf,rd,y=dims[i];k=1-i/6
        z=-.008+rf*f-rd*r-.016*i/6+.034*min(1.,max(-si,0)*3.1)*r
        y-=.018*k*abs(si)**2+.012*k*r
        # Rolled up by the shooter's right temple; the actual stock has
        # passage. Broad brow with slight centre nick; no conical cap.
        y+=.017*k*max(0,-si)*f+.003*f*(1-f**9)
        return np.array([rx*si, y, z])
    grid=[[crown(i,a) for a in aa] for i in range(7)]
    h.patch('sallet low ellipsoidal crown',STEEL,grid,'Head',
            lambda p,j,k: np.array(P)*[.62,.96,1.,.95,.96,1.,.97][j],True)
    h.patch('closed forged crown',STEEL,[grid[-1],np.tile([0.,1.848,-.031],(n,1))],'Head',P,True)
    brim=[]
    for j in range(7):
        left,cen,right=(crown(j,a) for a in (-.061,0.,.061))
        tc=j/6
        cen[1]+=.0015+.0025*math.sin(PI*tc);cen[2]+=.0018*(1-tc)
        brim.append([left+[0,.0007,.0009],cen,right+[0,.0007,.0009]])
    h.patch('raised median sallet crease',STEEL,brim,'Head',EDGE)
    # Form the nape and sidewalls through the same historic sweep as a sallet:
    # spherical crown, vertical temple, flared low spatulate tail. Unlike a
    # kettle hat, there is no exterior brim running round the head.
    ar=np.linspace(.96,TAU-.96,19)
    rear=[]
    for t in (1.,.94,.66,.30,0.):
        ring=[]
        for a in ar:
            si,co=math.sin(a),math.cos(a);r=max(0,-co)
            top=crown(0,a)
            # Long side of the tail is biased to the bracing side. The return
            # on the shooting side remains short where the stock crosses behind
            # it during fan_shot, rather than clipping the original weapon.
            spat=max(0,math.cos(a-(PI-.42)))**13
            y=1.608-.007*r+.024*si*.45+.025*max(co,0)
            end=np.array([(.113+.016*r)*si,y,-.008+.125*max(co,0)-.120*r-.114*spat])
            w=t*t*(2-t)
            pos=top*(1-w)+end*w
            # Pressed inward behind both ears before opening into the tail.
            pos[0]*=1-.13*math.sin(PI*t)
            ring.append(pos)
        rear.append(ring)
    h.patch('one piece sidewalls and spatulate nape',STEEL,rear,'Head',
            lambda p,j,k:np.array(P)*[.77,.96,.93,.90,.97][j])
    lo=np.array(rear[0]);edge=lo.copy();edge[:,1]-=.004;ins=edge.copy();ins[:,0]*=.955;ins[:,2]*=.969;ins[:,1]+=.0015
    h.patch('turned nape hem',STEEL,[ins,edge,lo],'Head',EDGE)
    # Movable slit visor is a different piece, its cheeks stepping under the
    # bell and terminating at round hinge pivots. It is NOT an empty black
    # neck under a wide tin hat. Flatten the RIGHT front quarter for the stock.
    # Four real pierced vents are confined to the left cheek, away from
    # the stock. A tapered radial ridge and clipped centre can catch daylight.
    vents=[(.35,.401),(.511,.563),(.675,.728)]
    aa1=sorted(set(np.linspace(-1.63,1.63,17)) | {t for pair in vents for t in pair})
    lower=[]
    sec=[(.095,.092,1.596),(.105,.099,1.610),(.117,.112,1.653),
         (.120,.118,1.674),(.127,.130,1.691),(.128,.133,1.706)]
    def visor(j,a):
        rx,rz,y=sec[j];si,co=math.sin(a),math.cos(a)
        yy=y+.030*abs(si)**2*(.48+min(j,4)*.13)
        down=.012*max(co,0)**4 if j<2 else .002*max(co,0)**4
        cut=min(1,max(0,(.25-a)/.60))*max(co,0)
        z=-.009+rz*co-cut*(.010 if j<2 else .023 if j<5 else .018)
        z+=.0048*math.exp(-(a/.13)**2)
        return np.array([rx*si,yy-down,z])
    for j in range(len(sec)):
        lower.append([visor(j,a) for a in aa1])
    holes=[(2,i) for i in range(len(aa1)-1)
           if any(lo<=aa1[i]+1e-8 and aa1[i+1]-1e-8<=hi for lo,hi in vents)]
    h.patch('hollow ridged visor and cheeks',STEEL,lower,'Head',
            lambda p,j,k:np.array(FORGED)*[.75,.82,.88,.91,.95,1.][j],holes=holes)
    for lo,hi in vents:
        out=np.array([visor(2,lo),visor(2,hi),visor(3,hi),visor(3,lo)])
        inside=out.copy();inside[:,2]-=.0048;inside[:,0]*=.984
        h.patch('punched cheek vent return',STEEL,[inside,out],'Head',(.43,.52,.52),True)
        b=inside.copy();b[:,2]-=.003
        h.patch('recessed cheek vent dark',VOID,[[b[0],b[1]],[b[3],b[2]]],'Head')
    edge=np.array(lower[-1]);er=edge.copy();er[:,1]+=.0035;er[:,2]+=.003
    et=er.copy();et[:,2]-=.005
    h.patch('turned visor lower lip',STEEL,[edge,er,et],'Head',EDGE)
    # No false solid cylindrical head: a concave, recessed escutcheon behind
    # the sight is confined to the ocular band. The skull and neck remain air.
    a=np.linspace(-1.2,1.2,16)
    h.patch('deep ocular recess only',VOID,[[[.104*math.sin(t),y,-.011+.109*math.cos(t)]
            for t in a] for y in [1.696,1.752]],'Head')
    ar=np.linspace(-1.29,1.29,23);brow=[]
    for lift,rad in [(0,.002),(.004,.005),(.013,.003),(.017,0)]:
        brow.append([crown(0,t)+[rad*math.sin(t),lift,.006*math.cos(t)] for t in ar])
    h.patch('visor brow lip',STEEL,brow,'Head',lambda p,j,k:np.array(EDGE)*[.64,1.,.92,.81][j])
    # A pair of hinged side ears links the visor plate to the helmet. These
    # explicit riveted strips are readable construction, not surface dots.
    for side in (-1,1):
        leaf=[]
        for j,(yy,zc,half) in enumerate([(1.670,.060,.012),(1.677,.065,.024),
                 (1.690,.055,.030),(1.716,.032,.026),(1.746,.011,.019),(1.765,-.001,.013)]):
            rr=[]
            for k in (-1.,-.75,0.,.75,1.):
                zz=zc+half*k
                xx=.132*math.sqrt(max(.12,1-((zz+.008)/.137)**2))+.0016+(.0018*(1-k*k))
                rr.append([side*xx,yy+.002*(1-k*k),zz])
            leaf.append(rr if side<0 else rr[::-1])
        h.patch('visor cheek hinge plate',STEEL,leaf,'Head',
                lambda p,j,k:np.array(FORGED)*([.58,.91,1.,.91,.59][k]))
    for side in (-1,1):
        # Small blue source visible from 3/4; same named wake material as warrior.
        c=np.array([side*.040,1.717,.104]);u=unit([side,.09,-.17])
        # Taper both ends of the actual eye plates so they read as cold motes
        # behind the visor instead of square LEDs placed on the outside.
        lower=[c+u*x-np.array([0,y,0]) for x,y in [(-.013,.0007),(-.006,.005),(.006,.0048),(.015,.001)]]
        upper=[c+u*x+np.array([0,y,0]) for x,y in [(-.013,.0007),(-.006,.0047),(.006,.0057),(.015,.001)]]
        h.patch('tapered wake ember',EYES,[lower,upper],'Head',reverse=side<0)
        h.rivet('sallet visor hinge',(.136*side,1.753,.002),[side,.14,.05],.011,'Head',n=8)
    # Gorget: outward facing, BACK high and FRONT low to leave the deliberate
    # collar opening black. Shoulders do not cover the silhouette of the sallet.
    h.ring('under collar leather',HIDE,[(1.50,.086,.072,0,-.024),(1.548,.074,.067,0,-.022),(1.591,.068,.068,0,-.021)],
            'neck_01',(.28,.33,.33),16)
    h.ring('hinged collar front',STEEL,[(1.499,.112,.102,0,-.019),(1.515,.106,.095,0,-.019),
                (1.553,.088,.078,0,-.023)],'neck_01',FORGED,18,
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
        if s>0:
            sleeve=[(t*.89,ww*.75,dd*.81) for t,ww,dd in sleeve]
        if s<0:
            sleeve=[(t*.69,ww*(.96-.18*t),dd*(.96-.15*t)) for t,ww,dd in sleeve]
        h.limb('gathered shoulder doublet '+side,WOOL,start,end,sleeve,upper,
               (.67,.71,.53) if s==1 else (.78,.82,.62),12,pleats)
        h.limb('sleeve turned wool piping',WOOL,start,end,[(.65,.044,.047),(.685,.046,.047),(.714,.044,.046)] if s==1 else
               [(.527,.047,.050),(.550,.049,.050),(.570,.046,.048)],upper,CUFF,n=14)
        # A separate small left half-cannon. The stock-side (right) is
        # leather only, relieved on the inside so the weapon can seat properly.
        forestart=[s*.443,1.456,-.073];foreend=[s*.683,1.456,-.065]
        h.limb('fitted vambrace leather '+side,HIDE,forestart,foreend,
               [(.12,.043,.049),(.19,.052,.053),(.38,.051,.057),
                (.67,.040,.047),(.82,.033,.036),(.91 if s==1 else .98,.031,.036)],fore,DARK,12)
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
               [(.82,.032,.036),(.855,.036,.039),(.907,.032,.037)] if s==1 else
               [(.91,.035,.041),(.95,.039,.043),(1.02,.040,.041)],fore,CUFF,14)
        def wrist_w(p):
            q=min(1,max(0,(abs(float(p[0]))-.646)/.049))
            return {fore:1-q,'hand_'+side:q}
        cuff=[]
        for j,(xx,r) in enumerate([(.644,.030),(.657,.032),(.670,.029),(.685,.032),(.708,.031)]):
            arr=[]
            for an in np.linspace(0,TAU,11)[:-1]:
                sy,cz=math.sin(an),math.cos(an)
                # Positive Y/Z quadrant is a leather fold-away notch, not a
                # circular bellows going through the stock in Pistol_Idle.
                cut=max(sy,0)*max(cz,0)*2 if s==1 else max(sy,0)*max(-cz,0)*1.2
                rr=r*(1-.58*cut)
                arr.append([s*xx,1.452+rr*sy,-.070+.94*rr*cz])
            cuff.append(arr)
        h.patch('flexible two-bone wrist gasket '+side,HIDE,cuff,(wrist_w,),
                lambda p,j,k:np.array((.41,.45,.42))*[.70,.94,.75,.94,.69][j],
                True,reverse=s>0)
        if s==1:
            # Juncture at the upper bracer lip: one long angular ridge on
            # the OUTER portion and two slidably fixed, non-mirrored straps.
            splint=[]
            for t,wd in [(.15,.89),(.20,1.0),(.35,1.),(.59,.91),(.85,.65)]:
                rr=[]
                for an in np.linspace(-1.79,-.16,7):
                    ry=.050*(1-.32*t);rz=.068*(1-.30*t)
                    rr.append([.443+.24*t,1.454+ry*math.cos(an)+.005,
                               -.072+rz*math.sin(an)*wd-.004])
                splint.append(rr)
            h.patch('support bracer outer ridge',STEEL,splint,fore,
                    lambda p,j,k: np.array(FORGED)*[.69,.95,1,.94,.92,.82,.62][k])
            for val in (.34,.73):
                spans=[]
                for t in [val-.017,val-.008,val+.010,val+.016]:
                    spans.append([[.443+.24*t,1.457+.045*(1-.25*t)*math.cos(an),
                                -.073+.067*(1-.28*t)*math.sin(an)] for an in np.linspace(-2.76,-.64,9)])
                h.patch('bracer back strap',HIDE,spans,fore,CORD)
        # Turned elbow cop bound to the forearm; visible air before the sleeve
        # in A-pose. Only a low ridge on the crossbow stock side.
        cx=s*.449
        h.ring('small couter '+side,STEEL if s==1 else HIDE,[(1.421,.038,.049,cx,-.070),
                (1.451,.050,.061,cx,-.071),(1.480,.044,.057,cx,-.071),
                (1.498,.025,.034,cx,-.075)],fore,FORGED if s==1 else DARK,14,cap=True)
    # Left shoulder fan, tailored as a single three-lame shingle. Rather than
    # three concentric rings, the inner rim peels AWAY from the neck and the
    # back lames draw down behind the arm to cover the gaps on a forward shot.
    # Outer facets wrap the hanging upper arm rather than stacking three
    # soup bowls. A convex six-section supporting plate, asymmetric transverse
    # comb and low articulated lames span the bracing shoulder. Steel remains
    # open along its underside and rolls out into a rearward overlapping tip.
    for i,(x0,x1,high,bone) in enumerate([
        (.263,.342,.070,{'upperarm_l':.96,'clavicle_l':.04}),
        (.230,.307,.092,{'upperarm_l':.88,'clavicle_l':.12}),
        (.148,.281,.119,{'upperarm_l':.70,'clavicle_l':.30})]):
        ar=np.linspace(-1.90,1.72,13);rows=[]
        for j,t in enumerate([0,.07,.32,.68,.94,1.]):
            r=[]
            for a in ar:
                f,b=max(math.sin(a),0),max(-math.sin(a),0)
                roll=math.cos(a)
                x=x0+(x1-x0)*t + t*t*(.011*b-.005*f+ .005*max(roll,0))+.009*(1-t)*f
                y=1.453+high*roll-.018*t +(.009*math.sin(PI*t)*max(roll,0))
                z=-.064+(.101+.018*(2-i)/2+.007*math.sin(PI*t))*math.sin(a)-.013*b*t
                r.append([x,y,z])
            rows.append(r)
        h.patch('articulated sloped support shoulder',STEEL,rows,bone,
                lambda p,j,k: np.array(P)*([.65,.89,.96,1.,.90,.62][j]))
        # lip plus an internal facing; open underside deliberately over sleeve.
        edge=np.array(rows[-1]);out=edge.copy();out[:,0]+=.002
        under=out.copy();under[:,1]=1.45+(under[:,1]-1.45)*.956;under[:,2]=-.064+(under[:,2]+.064)*.965
        h.patch('peened shoulder hem',STEEL,[edge,out,under],bone,EDGE)
        if i==2:
            # Two short chases opening like the vanes of a quarrel. The dyed
            # steel around them remains broad, not a pauldron of tiny bits.
            # Interpolate exact same support-shell coordinates, not a sticker
            # floating above a bent shoulder.
            def point(t,angle):
                co,si=math.cos(angle),math.sin(angle);f=max(si,0);back=max(-si,0)
                xx=x0+(x1-x0)*t+t*t*(.011*back-.005*f+.005*max(co,0))+.009*(1-t)*f
                yy=1.453+high*co-.018*t+.009*math.sin(PI*t)*max(co,0)
                zz=-.064+(.101+.007*math.sin(PI*t))*si-.013*back*t
                return np.array([xx,yy+.0013*co,zz+.0013*si])
            for angle_offset in (.00,.35):
                strip=[]
                for t,_a in [(.26,.33),(.40,.57),(.56,.66),(.72,.73)]:
                    an=_a+angle_offset
                    strip.append([point(t,an-.014),point(t,an+.016)])
                h.patch('split vane chase in pauldron',BRASS,strip,bone,(.65,.58,.45))
        # Rivets lock slide bands on front and back lips.
        for k in [1,11]:
            q=np.array(rows[3][k])
            n=[.18,.22,1 if k>7 else -1]
            h.rivet('dark slider pivots',q,n,.0085 if i==2 else .0064,bone,n=6)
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
        h.ring('cut and tailored hose '+side,WOOL,hose,th,(.49,.32,.32),12,fold)
        # Two free faceted thigh lames sit on top of the ACTUAL cloth-radius
        # profile, not inside it. They travel with the femur, with a cutaway
        # behind to avoid the crossbow as it is lowered for the hip shot.
        for k,(lo,hi) in enumerate([(.637,.726),(.706,.811)]):
            panel=[]
            for t,pad in [(0.,.007),(.10,.010),(.55,.008),(1.,.005)]:
                r=[]
                for a in np.linspace(.18,1.86,11):
                    aa=a*s
                    y=lo+(hi-lo)*t+.022*math.sin(a-.1)-.011*math.cos(a*1.9)
                    if s<0:y+=.030
                    vv=np.array(hose);rx=np.interp(y,vv[:,0],vv[:,1]);rz=np.interp(y,vv[:,0],vv[:,2])
                    x0=np.interp(y,vv[:,0],vv[:,3]);z0=np.interp(y,vv[:,0],vv[:,4])
                    ycut=.013*math.cos((a-.85)*2.5)*(1-t)
                    r.append([x0+(rx+pad)*math.sin(aa),y-ycut,z0+(rz+pad)*math.cos(aa)])
                panel.append(r if s==1 else r[::-1])
            h.patch('smoked hide thigh lames '+side,HIDE,panel,th,
                    lambda p,j,k:np.array(CORD)*[.47,.87,.99,.75][j])
        # The knee is an angular pointed fan around the patella, with a hinge
        # behind each edge. NO full smooth spheres or rubber-clothed kneecaps.
        kneebone={shin:.80,th:.20}
        h.ring('slim knee leather backing',HIDE,[(.51,.043,.050,cx,-.037),
              (.543,.050,.059,cx,-.036),(.565,.044,.054,cx,-.034)],
              kneebone,DARK,12)
        fan=[]
        for j,(y,w,r0) in enumerate([(.508,.049,.074),(.530,.067,.080),(.553,.074,.090),
                                       (.573,.060,.079),(.594,.043,.061)]):
            rr=[]
            for ang in np.linspace(-1.65,1.65,11):
                si,co=math.sin(ang),math.cos(ang);outer=max(0.,s*si)
                yy=y+.006*outer+(-.031*max(0.,co)**2.5 if j==0 else .015*max(0.,co) if j==4 else 0)
                rr.append([cx+w*si+s*.017*outer**4,
                           yy,-.036+r0*co+.003*max(0,1-abs(si)*4)])
            fan.append(rr)
        h.patch('articulated pointed poleyn '+side,STEEL if s==1 else HIDE,fan,kneebone,
                lambda p,j,k:np.array(FORGED if s==1 else CORD)*[.64,.91,1.,.77,.72][j])
        edge=np.array(fan[0]);inside=edge.copy();inside[:,2]-=.003;inside[:,1]+=.004
        h.patch('poleyn return hem',STEEL if s==1 else HIDE,[inside,edge],kneebone,EDGE if s==1 else DARK)
        h.rivet('lateral knee pivot',(cx+s*.079,.555,-.023),[s,.04,.21],.0085,kneebone,n=6)
        sleeve=[]
        for yy,ww,zz in [(.468,.043,.050),(.503,.047,.056),(.541,.048,.053),(.572,.045,.052)]:
            sleeve.append([[cx+ww*math.sin(an),yy,-.038+zz*math.cos(an)]
                            for an in np.linspace(-1.72,1.69,8)])
        h.patch('opening of articulating knee lining',HIDE,sleeve,kneebone,(.42,.44,.37))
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
        h.ring('tall leather field gaiter '+side,HIDE,gaiter,shin, (.62,.55,.48),14,upper)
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
        # Turned over gaiter cuff has one high lateral lip and pronounced
        # asymmetry; the anchored left stays tall and flared, the right short.
        cap=[]
        for j,(y,wx,wz) in enumerate([(.397,.065,.070),(.401,.072,.078),
                                       (.436,.076,.082),(.455,.073,.080)]):
            rr=[]
            for ang in np.linspace(0,TAU,17)[:-1]:
                si,co=math.sin(ang),math.cos(ang);out=max(0,si*s)
                skew=.047*out-.016*max(0,-si*s)-.012*max(0,co)
                yy=y+skew*(.60+j*.12)-(.025 if s<0 else 0)
                rr.append([cx+wx*si+s*.007*out,yy,-.044+wz*co])
            cap.append(rr)
        h.patch('turned back gaiter collar '+side,HIDE,cap,shin,
                lambda p,j,k:np.array((.82,.73,.58))*[.57,1.,.90,.65][j],True)
        # Fore boot folds settle down into a broad instep, not an unmodulated
        # ankle tube. Two rolls on front only, cut down low at their open sides.
        for t,(y,rx,rz) in enumerate([(.154,.051,.062),(.186,.049,.061)]):
            folds=[]
            for zt,fac in [(0,.96),(.006,1.04),(.014,.97)]:
                folds.append([[cx+rx*fac*math.sin(a),y+zt-.012*max(0.,math.cos(a)),
                              -.065+rz*fac*math.cos(a)] for a in np.linspace(-1.52,1.45,10)])
            h.patch('soft instep gaiter fold '+side,HIDE,folds,shin,(.59,.53,.46))
        # Strap or lacing on rear/outside of boot rather than blocking its
        # neutral silhouette with identical full-circumference sci-fi rings.
        for y in (.286,):
            rr=[]; rx=.058 if y<.35 else .067;rz=rx+.01
            for yy in [y-.009,y-.003,y+.009]:
                rr.append([[cx+rx*math.sin(a),yy+.009*math.sin(a)*s,
                            -.055+rz*math.cos(a)] for a in np.linspace(.86,5.42,10)])
            h.patch('boot keeper '+side,HIDE,rr,shin,DARK)
        # Leather upper and sealed protective cap are adjacent sections of ONE
        # lasting surface. They meet at the same seam, instead of a plate laid
        # in mid-air above a generic shoe. Toe spring, ball, waist and narrow
        # heel are cut separately. Flat underside, rolled welt, low field heel.
        cuts=np.array([[-.153,.020,.076,.026],[-.143,.036,.096,.022],
                [-.113,.043,.124,.021],[-.071,.045,.151,.021],
                [-.027,.042,.143,.020],[.013,.049,.113,.020],
                [.055,.058,.093,.022],[.092,.055,.078,.024],
                [.128,.046,.063,.026],[.151,.032,.054,.030],
                [.167,.012,.047,.036],[.169,.003,.043,.039]])
        def section(z,a,lift=0.):
            w,yt,yw=[np.interp(z,cuts[:,0],cuts[:,j]) for j in (1,2,3)]
            turn=s*.016*max(z,0.)/.169
            return np.array([cx+turn+w*math.sin(a),yw+(yt-yw)*(max(0.,math.cos(a))**.72)+lift,z-.004])
        aa=np.linspace(-PI/2,PI/2,9)
        def bootpart(name,mat,zlist,tint):
            grid=[[section(z,a) for a in aa] for z in zlist]
            h.patch(name,mat,grid,foot,tint,reverse=True)
        bootpart('seamed field boot quarters',HIDE,cuts[:8,0],(.75,.62,.46))
        bootpart('joined protective toe cap',STEEL if s==1 else HIDE,cuts[7:,0],
                 FORGED if s==1 else (.64,.57,.46))
        # The low toe edge is closed and flush to sole even in hard side light.
        rim=[section(z,-PI/2) for z in cuts[:,0]]+[section(z,PI/2) for z in cuts[::-1,0]]
        rim=np.array(rim);base=rim.copy()
        base[:,1]=np.maximum(.001,.004+np.maximum(0.,base[:,2]-.117)*.22)
        bevel=base.copy();bevel[:,1]+=.004
        bevel[:,0]=cx+(bevel[:,0]-cx)*1.02
        h.patch('stitched sole and welt',HIDE,[base,bevel,rim],foot,
                lambda p,j,k:np.array((.52,.44,.35))*[.52,.89,.80][j],True)
        # Genuine sole occludes the field boot if seen from beneath in a leap.
        inside=np.tile(base.mean(0),(len(base),1));inside[:,1]=base[:,1].min()
        h.patch('closed boot sole',HIDE,[inside,base],foot,DARK,True)
        for z,rev in [(cuts[0,0],False),(cuts[-1,0],True)]:
            edge=np.array([section(z,a) for a in aa]);low=edge.copy();low[:,1]=np.interp(z,cuts[:,0],cuts[:,3])
            h.patch('lasted heel and toe seal',HIDE,[low,edge],foot,DARK,reverse=rev)
        # One low reinforced counter and a broad instep band, right boot softer
        # at the toe, left boot iron-capped only where the steel is actually joined.
        grid=[]
        for z,lift in [(.082,0.),(.086,.0019),(.093,.0009)]:
            grid.append([section(z,a,lift) for a in aa])
        h.patch('toe seam bound to boot',HIDE,grid,foot,(.69,.56,.42),reverse=True)
        for si in (-1,1):
            grid=[]
            for ht in (.14,.78):
                arr=[]
                for z in np.linspace(-.147,-.042,5):
                    a0=si*(PI/2-(.29+.45*ht)*math.sin(PI*(z+.154)/.23))
                    pt=section(z,a0,.001)
                    pt[0]+=.0018*si; arr.append(pt)
                grid.append(arr)
            h.patch('heel-counter seam',HIDE,grid,foot,(.65,.52,.42),reverse=si<0)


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
    rr=[wall(t,w,k) for t,w,k in [(0,.090,.031),(.015,.096,.034),(.075,.089,.034),(.28,.061,.031),
            (.70,.045,.029),(.94,.047,.029),(1,.051,.032)]]
    h.patch('tapered leather quarrel case',HIDE,rr,b,CORD,True)
    for t,w,k in [(0,.096,.035),(.74,.047,.031),(.94,.051,.033)]:
        tint=EDGE if t in (0,.94) else (.53,.53,.42)
        mat=BRASS if t in (0,.94) else HIDE
        h.patch('protective case shoe and ties',mat,[wall(t,w,k),wall(t+.009,w+.001,k+.001),
                wall(t+.023,w,k)],b,tint,True)
    # Give the mouth a dark 3 cm interior. Bolts emerge from the lining
    # rather than resting on top of a flat lid.
    mouth=wall(1.,.051,.032);hole=wall(.995,.044,.026)
    h.patch('case lip',HIDE,[mouth,hole],b,DARK,True)
    h.patch('black leather case lining',VOID,[wall(.944,.041,.028),hole],b,DARK,True)
    # Indented side flap with tapered lower lobes; the lid is unfastened
    # to allow the four heads to show. Thick raised leather outer grain and
    # darker turned-down lining distinguish this from a circular pipe.
    flap=[]
    xx=np.linspace(-.050,.050,9)
    for j,(t,zoff) in enumerate([(.837,-.025),(.854,-.030),(.928,-.033),
                                  (.982,-.034),(1.016,-.020)]):
        rr=[]
        for off in xx:
            yy=t+(.072*(abs(off)/.05)**1.45+.024*off/.05)*(1-j/4)
            c=low+(high-low)*yy;c[2]-=.018*math.sin(PI*yy)
            rr.append(c+u*off+v*zoff)
        flap.append(rr)
    h.patch('case rolled lid and covering flap',HIDE,flap,b,
            lambda p,j,k:np.array((.56,.47,.38))*[.69,.96,.87,.83,.63][j],reverse=True)
    for off in (-.028,.025):
        c=low+(high-low)*(.91+.018*off/.028) + u*off-v*.036
        h.rivet('case cap studs',c,[0,0,-1],.006,b,n=5)
    ends=[(-.025,-.010,.165),(.008,.013,.122),(.031,-.013,.145),(-.011,.007,.082)]
    for j,(ox,oz,height) in enumerate(ends):
        a=high+u*ox+v*oz-d*.027
        direction=unit(d+u*(j-1.7)*.095+v*(j%2-.4)*.14)
        tip=a+direction*height
        h.limb('quarrel ash shaft',HIDE,a,tip,[(0,.0044,.0044),(1,.0044,.0044)],b,(.96,.89,.66),n=7)
        # Four-sided ochre-iron boltheads, blunt silhouette rather than
        # ornate feather clusters or spikes. Sparse grouping shows distinct shafts.
        h.limb('quarrel square head',STEEL,tip,tip+direction*.040,
               [(0,.0055,.0055),(.26,.0115,.0105),(.34,.0105,.0105),(1,.0001,.0001)],b,FORGED,4,cap=True)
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
    h=Shell(d,blob);torso(h);overjack(h);skirt(h);helmet(h);shoulders_arms(h);legs(h);case(h)
    h.save(opt.out)
    print(opt.out, opt.out.stat().st_size,'bytes;',sum(h.metrics.values()),'triangles;',
          sum(len(g['p']) for g in h.group),'vertices; original grip glove:',h.metrics.get('original grip glove',0),'triangles')

if __name__=='__main__':
    main()
