# Povoa a planta e grava world/dungeons/armor_keep.json. Rode este e depois veste.py.
from planta import *
from pathlib import Path
TILE,LEVEL=4.0,3.2
w,a,b_,m_="warrior","assassin","archer","mage"
def P(c,x,y,rn,used=set()):
    u=q(c,x,y); dr=by[rn]["draw"]; cs=[p for p in cells(by[rn]) if (p,rn) not in used]
    p=min(cs,key=lambda p:(p[0]+.5+dr[0]-u[0])**2+(p[1]+.5+dr[1]-u[1])**2); used.add((p,rn)); return p
# posto: sala, [(recorte,x,y,classe,olha)]
G=[
("Long yard",[("a",125,372,w,"N")]),("Long yard",[("a",182,728,w,"N"),("a",258,728,w,"N")]),
("Bent ramp",[("a",226,828,w,"N")]),("Bent ramp",[("a",390,945,w,"W")]),
("Lower house",[("a",565,938,a,"W")]),("Upper house",[("b",195,532,b_,"W")]),
("Barrack",[("b",176,222,a,"E")]),("Barrack",[("b",275,127,m_,"S")]),
("Muster square",[("b",348,125,w,"W"),("b",348,197,w,"S"),("b",430,162,b_,"W")]),
("Muster square",[("b",510,122,w,"W"),("b",526,160,m_,"W")]),
("Muster square",[("b",580,88,b_,"W"),("b",750,240,w,"W")]),
("Muster square",[("b",558,337,w,"W")]),
("Store shed",[("b",838,262,a,"N")]),("Muster square",[("b",879,305,a,"W")]),
("Armourer house",[("b",407,525,w,"N"),("b",407,585,w,"N")]),
("West lane",[("b",240,690,a,"N")]),("Tarred roofs",[("b",345,740,b_,"N"),("b",410,760,a,"N")]),("West dead end",[("b",167,900,w,"N")]),
("Cliff street",[("b",430,797,a,"W")]),("Cliff path",[("c",461,435,w,"N"),("c",543,615,b_,"N")]),
("Smith loft",[("c",620,460,b_,"W")]),("Middle flight",[("c",598,540,w,"N"),("c",598,640,m_,"N")]),
("Cistern",[("d",655,325,w,"W"),("d",688,350,m_,"W")]),
("Hill lane",[("d",745,600,w,"N"),("d",740,660,b_,"N")]),("Guard hut",[("d",838,560,a,"W")]),
("Long road",[("d",670,1147,w,"N")]),("Long road",[("h",645,108,w,"N")]),
("Long road",[("h",645,352,w,"N"),("h",690,440,m_,"N"),("h",653,450,b_,"N")]),
("Mourning yard",[("h",790,340,a,"N")]),("Last house",[("h",685,503,w,"N")]),
("Drain",[("e",900,95,w,"N"),("e",905,485,a,"N")]),("Bone loop",[("e",957,300,w,"S"),("e",993,380,w,"S")]),
("Lift hall",[("e",517,472,w,"E"),("e",555,472,w,"E"),("e",553,567,b_,"E")]),("Scrap pit",[("e",550,670,a,"N")]),
("Kennel lane",[("e",762,725,w,"N"),("e",786,806,m_,"N")]),
("Champion hall",[("f",531,148,"warrior+","S")]),("Hollow yard",[("f",336,898,"warrior+","N")]),
("West cabin",[("g",157,345,a,"E")]),("Wall walk",[("e",515,1290,w,"S")]),("Long cabin",[("g",372,313,w,"W")]),("Feast hall",[("g",507,425,w,"W")]),("Feast loft",[("g",543,355,m_,"W")]),
]
C=[("Gate wall","a",349,239,"alma no pátio alto"),("Long yard","a",127,91,""),("Lower house","a",452,997,""),("Upper house","a",789,682,""),("Barrack","b",166,145,""),
("Muster square","b",360,59,""),("Store shed","b",870,267,""),("Armourer house","b",453,587,""),("West dead end","b",168,948,""),("Fletcher hut","b",822,830,""),
("Stair foot","c",678,835,""),("Cistern","d",393,222,""),("Guard hut","d",843,595,""),("Drain cells","e",790,100,""),("Ore vault","e",694,322,""),
("Champion hall","f",530,85,""),("Quiet cell","e",374,826,""),("Hollow yard","f",437,951,""),("Side balcony","g",590,623,""),("Hidden tower","e",673,1003,"")]
F=[("Gate wall","a",100,240),("Bent ramp","a",226,945),("Inner court","c",672,640),("Broken bridge","d",580,890),("Arena","h",238,930)]
used=set(); posts=[]
for rn,l in G: posts.append((rn,[(P(c,x,y,rn,used),k,f) for c,x,y,k,f in l]))
chests=[(rn,P(c,x,y,rn,used)) for rn,c,x,y,_ in C]; fires=[(rn,P(c,x,y,rn,used)) for rn,c,x,y in F]
flat=[g for _,l in posts for g in l]; cnt={k:sum(g[1].split("+")[0]==k for g in flat) for k in (w,a,b_,m_)}
assert all(len(l)<=4 for _,l in posts) and all(sum(g[1]==m_ for g in l)<=1 for _,l in posts)
rep={}; 
for m in ROOMS:
    if m["pt"]: rep[m["name"]]=len(rep)+1
print("comodos nomeados",len(rep),"trechos de escada",sum(m["kind"]=="stairs" for m in ROOMS),"pecas sem nome",sum(m["kind"]!="stairs" and not m["pt"] for m in ROOMS))
print("armaduras",len(flat),cnt,"grupos",len(posts),"baus",len(chests)); xs=[c for m in ROOMS for c in cells(m)]
print("caixa",min(x for x,_ in xs)*4,max(x for x,_ in xs)*4+4,min(y for _,y in xs)*4,max(y for _,y in xs)*4+4)
# ---- caminhos: menor rota por celulas, respeitando ligacoes, quedas e elevador
def route(a,b,avoid=()):
    door={}
    for A,B,t in DOORS:
        for lv,p,n in t: door.setdefault((A,p),[]).append((B,n)); door.setdefault((B,n),[]).append((A,p))
    s=(a,min(cells(by[a]))); prev={s:None}; Q=deque([s])
    while Q:
        n=Q.popleft()
        if n[0]==b: break
        rn,(x,y)=n; cs=cells(by[rn]); nx=[(rn,(x+i,y+j)) for i,j in (N,S,E,W) if (x+i,y+j) in cs]+door.get((rn,(x,y)),[])
        for v in nx:
            if v not in prev and v[0] not in avoid: prev[v]=n; Q.append(v)
    else: return []
    out=[]
    while n: out.append(n); n=prev[n]
    return out[::-1]
r1=route("Gate wall","Arena",("Store shed",)); r2=route("Muster square","Meeting of ways",("Square stair","Broken bridge"))
print("rota pelo centro",len(r1)*4,"m; rota da praca pela estrada ate o encontro",len(r2)*4,"m")
DIR=dict(N=(0,-1),S=(0,1),E=(1,0),W=(-1,0))
# ---- dados do repositorio
import json
J=lambda v:json.dumps(v,ensure_ascii=False)
def table(key,rows): return f'"{key}": [\n'+",\n".join("  "+J(x) for x in rows)+"\n]"
rows=[]
for m in ROOMS:
    e=dict(name=m["name"],region=m["reg"],level=m["level"],kind=m["kind"],at=m["rects"])
    if m["name"] in CUT: e["cut"]=True
    if m["name"]=="Arena": e.update(walls="hall",inlay=INLAY)
    if m["kind"]=="stairs": e.update(low=m["low"],down=m["down"])
    rows.append(e)
# O poco do elevador: um comodo so, dos pes ao topo, aberto para cada parada (o parapeito ganhou um quadrado ate ele).
# A escada de fora: do campo a torre em que a planta comeca (o mapa nao mostra como se entra).
rows.append(dict(name="Siege stair",region="A",level=7,kind="stairs",at=[[-5,6,3,2]],low=4,down=W,outside=True))
rows.append(dict(name="Lift shaft",region="F",level=6,low=1,kind="lift",at=[[19,50,2,2]]))
note="The living armours' keep (boss_2), traced room by room from the map the owner sent (P36, 2026-12-21). Squares of 4 m: x east, z south; levels of 3.2 m. at: [x, z, width, depth] of each part. Stairs: level is the top, low the foot, down the side they go down to. cut: the outer corners are chamfered; inlay: the round-cornered pit drawn on the floor. paths: walked both ways; drops: [from, to, square one lands on], one way; gates: [room, room, room of the lever]; posts: up to four armours that wake together, who: [square, class, side it faces]; chests, rest: [room, square]. ground: the hill the north half stands on ([x, z, width, height, level]), the rest is at 0. climbs: ways up not drawn as stairs yet. outside: the stair whose foot opens to the field. kind lift: the shaft its platform fills, open to every room of lift.stops."
out="{\n"+",\n".join([f'"note": {J(note)}',f'"start": {J(fires[0][1])}','"throne": [39, 82]',table("rooms",rows),table("paths",[l.split(">") for l in LINKS.split("\n")]+[[s,"Lift shaft"] for s in LIFT["stops"]]+[["Siege stair","Gate wall"]]),table("drops",DROPS),table("gates",[["Grate passage","Drain","Drain"],["Cell door","Drain cells","Cell door"],["Lift hall","Chained lane","Chained lane"]]),
 table("climbs",UP),"\"ground\": [[-12, -6, 70, 38, 4]]",f'"lift": {J(dict(square=[19,50],stops=LIFT["stops"]))}',table("posts",[dict(room=rn,elite=any(k.endswith("+") for _,k,_ in l),who=[[c,k.split("+")[0],DIR[fa]] for c,k,fa in l]) for rn,l in posts]),table("chests",chests),table("rest",fires)])+"\n}\n"
json.loads(out); (Path(__file__).resolve().parents[2] / "world/dungeons/armor_keep.json").write_text(out,encoding="utf-8",newline="\n")
import collections; print({k:sum(len(cells(m)) for m in ROOMS if m["reg"]==k) for k in "ABCDEFGH"}, collections.Counter(by[rn]["reg"] for rn,l in posts for _ in l))
