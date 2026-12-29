"""Couro da carvoaria de Old Barrow. Rodar da raiz com NumPy após build_apparel.

A casca, o capuz e os vínculos com os dois esqueletos vêm das peças da loja.
Cada escama é curvada e presa a uma única zona da anca ou das costelas.
"""
from math import sin, cos, pi
from pathlib import Path

import numpy as np

from flood_armor import blend
from forge_mesh import Forge, FINISHES, load_glb, material

FINISHES.update({
    "bark": ((.105, .036, .021), .07, .67),
    "chestnut": ((.255, .063, .027), .06, .55),
    "pine": ((.026, .085, .066), .04, .92),
    "moss": ((.061, .165, .107), .04, .82),
    "thread": ((.57, .34, .126), .03, .73),
    "bronze": ((.42, .19, .056), .55, .36),
    "char": ((.042, .029, .03), .04, .76),
})


def brand(f, bone, center, size):
    """O feixe de lenha do forno. Três talhos e a argola que os une."""
    x, y, z = center
    f.jewel("bronze", bone, center, (size, size*1.17, size*.36), 8)
    f.jewel("char", bone, (x, y, z+size*.22), (size*.78, size*.92, size*.27), 8)
    for k in (-1, 0, 1):
        p = x+k*size*.28
        f.wire("thread", bone, [(p, y-size*.46, z+size*.43),
                                 (p, y+size*(.63-.26*abs(k)), z+size*.43)],
               [size*.081, size*.032], 5)
    f.wire("gold", bone, [(x-size*.46, y-size*.13, z+size*.49),
                           (x+size*.46, y-size*.13, z+size*.49)], size*.073, 5)


def hood(f, female):
    # Trança nas duas beiras da abertura. A nuca aproveita a textura do Ranger.
    dy = -.055 if female else 0.
    sx = 1.09 if female else 1.
    dz = -.01 if female else 0.
    for s in (-1, 1):
        seam = [(s*x*sx, y+dy, z+dz) for x, y, z in [
            (.092, 1.54, .054), (.105, 1.57, .046), (.109, 1.60, .038),
            (.109, 1.64, .04), (.109, 1.685, .048), (.101, 1.725, .065),
            (.094, 1.757, .081), (.07, 1.79, .106), (.04, 1.806, .126),
            (0., 1.812, .14)]]
        f.wire("bark", "Head", seam, .012, 8)
        f.wire("thread", "Head", [(x,y,z+.0118) for x,y,z in seam], .0024, 5)
        for k in range(1,8):
            x,y,z = seam[k]
            f.wire("bronze", "Head", [(x-.01,y-.004,z+.007),(x+.01,y+.004,z+.007)], .002, 5)
    # Pala curta que acompanha a ponta do tecido. O rosto fica aberto.
    brand(f, "Head", (0.,1.816+dy,.139+dz), .026)
    for j in (0,1):
        def fold(x,y,z,t,i):
            return x, y+dy+.02*sin(t)-.063*max(cos(t),0)**4, z
        y = 1.534+j*.032
        collar = f.loft("pine" if j==0 else "moss", "neck_01", [
            (y,.167,.177,-.028), (y+.03,.169,.179,-.027),
            (y+.06,.146,.17,-.023)], 24, fold)
        f.wire("bark", "neck_01", collar[0], .005)


def coat(f, female):
    lift = -.028 if female else 0.
    sx = .935 if female else 1.
    chest = blend("spine_03", "spine_02", 1.14+lift, 1.36+lift)
    waist = blend("spine_01", "pelvis", .975+lift, 1.09+lift)
    # Raios e profundidade do gibão, independentes no peito e nas costas.
    def torso(t,y,raise_by=0.):
        h = [1.,1.102,1.185,1.31,1.417,1.505,1.56]
        w = np.interp(y,h,[.221,.18,.174,.201,.232,.221,.137])
        front = np.interp(y,h,[.158,.143,.145,.175,.174,.13,.107])
        back = np.interp(y,h,[.24,.165,.15,.177,.194,.181,.167])
        if female:
            front += np.interp(y,[1.,1.19,1.338,1.45,1.56],[0.,.008,.036,.012,0.])
        return np.array([(w*sx+raise_by)*sin(t),
                         y+lift-.029*max(0.,cos(t))**5,
                         ((front if cos(t)>0 else back)+raise_by)*cos(t)])

    def circuit(mat,bone,h0,h1,bump):
        angles=np.linspace(-pi,pi,33)
        course=[[torso(t,y,bump+r) for t in angles] for y,r in
                [(h0,0.), (h0+.008,.004), (h1-.008,.004), (h1,0.)]]
        f.surface(mat,bone,course)
        for edge in (course[0],course[-1]):
            f.wire("bronze",bone,edge,.0035,5)

    # O couro cai em ponta no esterno. Costas fechadas, cavas livres.
    for r in range(4):
        y0=1.124+.077*r
        bone = chest if r else blend("spine_02","spine_01",1.1+lift,1.183+lift)
        for face in (0.,pi):
            for j in range(-4,5):
                if r==3 and abs(j)==4:
                    continue
                t0=face+j*.309
                points=[]
                for height,rad,w in [(0.,.012,.13),(.014,.014,.155),(.068,.006,.155),
                                     (.106,.002,.143)]:
                    row=[torso(t0+q*w,y0+height+.008*abs(q),rad) for q in (-1.,0.,1.)]
                    points.append(row)
                f.surface("chestnut" if (r+j)%3 else "bark",bone,points)
                f.wire("bark",bone,points[0],.0032,4)
                if not j%2:
                    f.jewel("bronze",bone,points[1][1],(.006,.006,.006),6)
        # Laçada entre placas, ligada por dentro para não soltar no giro.
        for s in (-1,1):
            for k in (1,3):
                f.wire("thread",bone,[torso(s*(k*.31+t),y0+dy,.017) for t,dy in
                    [(-.08,.026),(.055,.051),(-.015,.069)]],.0032,4)
    circuit("bark",waist,.987,1.079,.014)
    circuit("char",waist,1.058,1.135,.012)
    brand(f,waist,(0.,1.069+lift,.17),.047)
    # Talabarte diagonal que some sob o mantelete.
    for back in (False,True):
        line=[]
        for y in np.linspace(1.102,1.518,16):
            a=(y-1.304)*5.1
            a=pi-a if back else a
            line.append([torso(a+x,y,.025) for x in (-.179,0.,.179)])
        f.surface("bark",chest,line,back)
        for j in (0,-1):
            f.wire("thread",chest,[row[j] for row in line],.0027,5)
        if not back:
            brand(f,chest,line[9][1],.039)

    for side,s in (("l",1),("r",-1)):
        thigh=blend("pelvis","thigh_"+side,.835+lift,.984+lift)
        # Abas independentes com a beirada recortada pelo uso.
        for j in range(4):
            t0=.365+j*.411
            rows=[]
            for h in [0.,.065,.18,.32,.415]:
                w=.287-h*.148
                d=.235-h*.14
                row=[]
                for v in (-1.,-.5,0.,.5,1.):
                    t=t0+.2*v
                    y=.611+h+lift+.033*abs(v)+.041*sin(3*t)
                    row.append((s*w*sin(t),y,d*cos(t)))
                rows.append(row)
            f.surface("pine" if j==0 else "bark",thigh,rows,s<0)
            f.wire("bronze",thigh,rows[0],.005,5)
            f.wire("chestnut",thigh,[row[0] for row in rows],.004,5)
            f.jewel("bronze",thigh,rows[1][2],(.009,.009,.009),6)
        # O ombro do lado do forno tem uma camada a mais e uma fivela fundida.
        x0=(.162 if female else .198)*s
        shoulder=1.418 if female else 1.455
        for j in range(3 if s==1 else 2):
            def capelet(x,y,z,t,i):
                return (x0+x+s*.048*j,shoulder+y-.034*j+.018*abs(sin(t)),z-.048)
            bone=("clavicle_" if j==0 else "upperarm_")+side
            rim=f.loft("pine" if j==0 else "chestnut",bone,[
                (-.025,.14,.166),(.013,.135,.163),(.074,.099,.127),
                (.114,.051,.055),(.119,0.,0.)],18,capelet)
            f.wire("bronze" if j==0 else "bark",bone,rim[0],.005,5)
            if j==0 and s==1:
                brand(f,bone,(x0,shoulder+.014,.114),.035)
        # Punhos de couro por cima das mangas.
        stop=.64 if female else .678
        def cuff(x,y,z,t,i):
            return s*(stop+y), shoulder-x, z-(.058 if female else .066)
        fore="lowerarm_"+side
        bracer=f.loft("chestnut",fore,[(-.183,.083,.088),(-.155,.087,.088),
                                      (-.041,.07,.069),(-.023,.066,.062)],16,cuff,flip=s<0)
        for edge in (bracer[0],bracer[-1]):
            f.wire("bronze",fore,edge,.004,5)
        for j in (4,7,10):
            f.wire("bark",fore,[row[j] for row in bracer],.004,5)


def gloves(f, female):
    for side,s in (("l",1),("r",-1)):
        stop,y0,z0=(.641,1.418,-.054) if female else (.683,1.456,-.066)
        bone="hand_"+side
        def wrist(x,y,z,t,i):
            return s*(stop+y), y0-x, z0+z
        ring=f.loft("bark",bone,[(-.041,.068,.062),(-.02,.07,.066),(.014,.061,.062)],
                    16,wrist,flip=s<0)
        f.wire("thread",bone,ring[0],.003,5)
        # O molde antigo só veste os dedos. Fechar a palma até os nós dos dedos.
        length=.087 if female else .113
        f.loft("char",bone,[(.003,.052,.056),(length*.53,.052,.065),
                            (length,.037,.064)],16,wrist,flip=s<0)
        for j in range(3):
            x=.005+j*length/3
            guard=f.loft("chestnut",bone,[(x,.06,.072),(x+length/3,.052-.006*j,.068)],
                         10,wrist,(-pi,-.18),s<0)
            f.wire("bronze" if not j else "bark",bone,guard[0],.003,5)


def boots(f, female):
    for side,s in (("l",1),("r",-1)):
        x0=(.111 if female else .091)*s
        bone="calf_"+side
        for j in range(3):
            y,r,d,z=[(.145,.082,.108,-.08),(.292,.093,.11,-.078),(.441,.102,.135,-.047)][j]
            lip=f.loft("chestnut",bone,[(y,r,d,z,x0),(y+.017,r+.002,d+.003,z,x0),
                                         (y+.061,r+.005,d+.006,z,x0)],16)
            f.wire("bark",bone,lip[0],.005,5)
            f.wire("bronze",bone,lip[-1],.003,5)
            f.jewel("bronze",bone,lip[1][8+s*2],(.017,.019,.011))
        # Língua sob as tiras. Os extremos das cruzes entram no couro.
        f.loft("bark",bone,[(.16,.083,.107,-.076,x0),(.31,.092,.12,-.078,x0),
                            (.453,.101,.135,-.047,x0)],12,span=(-.97,.97))
        def path_z(y):
            return np.interp(y,[.16,.31,.453],[.031,.042,.088])
        for j in range(4):
            for s2 in (-1.,1.):
                y=.18+j*.058
                line=[(x0+s2*.034*(1-2*t),y+t*.054,path_z(y+t*.054)-.005+.011*sin(t*pi))
                      for t in (0.,.5,1.)]
                f.wire("thread",bone,line,.0038,5)


PARTS={"capuz":hood,"luvas_couro":gloves,"botas_couro":boots,"sobretudo_couro":coat}


def dress(path, part, sex):
    g,_=load_glb(path)
    f=Forge(path)
    if part=="capuz":
        # Mantém as três texturas embutidas e a cor do tecido tingido.
        m=g["materials"][0]
        m["pbrMetallicRoughness"]["baseColorFactor"]=[.54,.68,.59,1.]
        f.g["materials"][0]=m
    else:
        f.g["materials"][0]=material("bark" if part=="sobretudo_couro" else "char")
    PARTS[part](f,sex.lower()=="female")
    f.save(path)


if __name__=="__main__":
    for key in PARTS:
        for sex in ("male","female"):
            dress(Path(f"art/apparel/{key}_{sex}.glb"),key,sex)
