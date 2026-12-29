"""Machado do carvoeiro. A cunha abre para +X. Pegadas em metros no eixo Y."""
from math import sin, cos, tau
from pathlib import Path

import numpy as np

from forge_mesh import Forge, FINISHES


def haft(f):
    def ring(finish, heights):
        f.loft(finish, None, [(y, r, r*.93) for y, r in heights], 10)

    ring("wood", [(-.157, .018), (-.13, .021), (.067, .019), (.22, .017), (.34, .022),
                  (.44, .024), (.54, .022)])
    ring("forge", [(-.173, 0), (-.158, .028), (-.143, .026), (-.135, .02)])
    ring("wrap", [(-.14, .022), (.065, .021)])
    ring("forge", [(.276, .021), (.327, .028), (.373, .031), (.399, .046),
                   (.498, .049), (.518, .041), (.551, .03), (.563, 0)])
    for y, r in [(-.134,.025), (.065,.023), (.267,.024), (.342,.034), (.386,.043), (.511,.046)]:
        ring("gold", [(y-.009,r-.005), (y-.005,r+.002), (y+.004,r+.002), (y+.008,r-.005)])
    line = [(.022*cos(t*8*tau), -.122+.181*t, .021*sin(t*8*tau)) for t in np.linspace(0,1,81)]
    f.wire("felt", None, line, .0023, 4)
    for q in (0, tau/2):
        f.wire("gold", None, [(.019*sin(q+t*tau), .077+.185*t, .017*cos(q+t*tau))
                              for t in np.linspace(0,1,22)], .0015, 4)


def cheek(f):
    # As placas nascem no olhal e terminam numa barba em meia-lua.
    # Duas normais na linha de têmpera para o fio devolver a luz à distância.
    shape = [(.294,.137,.138,.139,.002), (.326,.127,.151,.17,.018),
             (.357,.121,.164,.19,.022), (.402,.065,.18,.212,.027),
             (.414,.0,.183,.218,.03), (.472,.0,.19,.221,.035),
             (.497,.0,.188,.219,.035), (.517,.084,.183,.216,.034),
             (.55,.13,.176,.205,.026), (.576,.171,.182,.188,.013),
             (.589,.18,.181,.182,.002)]
    for side in [-1,1]:
        flat = []
        edge = []
        rim = []
        for y, left, bevel, right, d in shape:
            p = (left,y,side*d*.82)
            seam = (bevel,y,side*d*.48)
            flat.append([p,((left+bevel)*.5,y,side*d),seam])
            edge.append([seam,(right,y,0)])
            rim.append(p)
        f.surface("forge",None,flat,side<0)
        f.surface("edge",None,edge,side<0)
        f.wire("gold",None,rim,.004,5)
        f.wire("coals",None,[row[0] for row in edge],.003,5)
        # Risco do forno no olhal e três talhos que aparecem também na roupa.
        f.jewel("gold",None,(0.,.448,side*.042),(.043,.056,.013),8)
        f.jewel("coals",None,(0.,.448,side*.052),(.018,.035,.008),4)
        for i in range(3):
            x = .084+i*.024
            f.wire("gold",None,[(x-.012,.421,side*.032),(x+.02,.486,side*.033)],
                   [.006,.001],4)
    f.surface("iron",None,[[(x,y,-.82*d),(x,y,.82*d)] for y,x,b,r,d in shape])
    # Talão de bater nas cunhas.
    f.loft("iron",None,[(.405,.057,.031,0,-.063),(.432,.083,.035,0,-.062),
                        (.484,.086,.036,0,-.061),(.508,.055,.027,0,-.049)],8)
    f.jewel("gold",None,(-.119,.459,0),(.044,.056,.037),6)


def build(path=Path("art/weapons/machado.glb")):
    FINISHES.update({"forge": ((.115,.077,.091),.66,.32),
                     "wood": ((.28,.093,.026),.08,.61),
                     "coals": ((.76,.127,.013),.38,.28)})
    f=Forge()
    f.g["meshes"][0]["name"]="Kilnfall"
    haft(f)
    cheek(f)
    for name, x, y in [("blade_base",0,.34),("blade_tip",0,.55),("grip_main",0,0),
                       ("grip_off",0,-.0875),("coal_tip",.2,.545),("coal_heel",.145,.305)]:
        f.g["nodes"].append(dict(name=name,translation=[x,y,0.]))
    f.g["nodes"].append(dict(name="machado",mesh=0))
    f.g["scenes"][0]["nodes"]=list(range(len(f.g["nodes"])))
    f.save(path)
    g=f.g
    total=sum(g["accessors"][p["indices"]]["count"]//3 for p in g["meshes"][0]["primitives"])
    assert total <= 3000


if __name__ == "__main__":
    build()
