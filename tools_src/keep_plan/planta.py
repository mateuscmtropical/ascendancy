# Planta nova: medida na grade do mapa de referencia (px -> quadrados de 4 m). Gera dados, confere ligacoes, desenha.
import math,sys
from collections import deque
OFF=dict(a=(60,60),b=(560,300),c=(660,740),d=(1300,480),e=(760,1380),f=(180,1380),g=(180,2060),h=(1300,1980))
U=35.35
def q(c,x,y): ox,oy=OFF[c]; return ((x+ox-159)/U,(y+oy-88)/U)
R=lambda v: math.floor(v+0.5)
def r(c,x0,y0,x1,y1):
    a,b=q(c,x0,y0); e,f=q(c,x1,y1); X,Y=R(a),R(b); return (X,Y,max(1,R(e)-X),max(1,R(f)-Y))
ROOMS=[]  # nome, pt, regiao, nivel, tipo, rects, deslocamento do desenho
def room(n,pt,reg,lv,kind,*rects,draw=(0,0)): ROOMS.append(dict(name=n,pt=pt,reg=reg,level=lv,kind=kind,rects=list(rects),draw=draw))
def stair(n,reg,high,low,down,rect,draw=(0,0)): ROOMS.append(dict(name=n,pt="",reg=reg,level=high,low=low,down=down,kind="stairs",rects=[rect],draw=draw))
S,N,E,W=(0,1),(0,-1),(1,0),(-1,0)
# ---------------- A
room("Gate wall","Muralha do portão (início)","A",7,"stone",r("a",28,205,163,346),r("a",163,240,283,311),r("a",283,205,418,346))
stair("Wall stair","A",7,6,S,(-1,9,1,2)); room("Wall landing","","A",6,"stone",(-1,11,1,1)); stair("Wall stair low","A",6,5,S,(-1,12,1,2))
room("Rampart walk","Adarve do pátio","A",5,"stone",(-1,14,1,7),(0,14,1,2)); stair("Yard stair","A",5,4,S,(0,16,1,2))
room("Long yard","Pátio comprido","A",4,"stone",(0,0,7,14),(1,14,6,4),(0,18,7,3))
stair("Gate steps","A",5,4,N,(3,21,2,1))
room("Bent ramp","Rampa em curva","A",5,"stone",(3,22,2,2),(3,24,1,2),(3,26,3,1),(5,23,1,1),(6,24,1,3),(7,25,2,2)); stair("House steps","A",6,5,W,(9,25,1,1))
room("Lower house","Casa de baixo","A",6,"wood",(10,24,1,4),(11,27,2,1),(13,25,2,3)); stair("House stair","A",7,6,W,(11,24,2,1))
room("House passage","Passagem da casa","A",7,"wood",(13,22,1,3))
room("Upper house","Casa de cima","A",7,"wood",(16,17,3,2),(18,19,1,2),(13,21,6,1),(16,19,1,1),(19,18,1,1))
room("House climb","Subida coberta","A",7,"wood",(18,13,1,4)); stair("Barrack stair","A",8,7,S,(18,11,1,2))
# ---------------- B
room("Barrack","Casa dos recrutas","B",8,"wood",(16,9,5,2),(16,11,2,2),(19,11,2,2))
room("Muster square","Praça das armas","B",8,"stone",(21,7,4,7),(25,8,8,6),(33,8,1,6),(24,14,16,2),(16,13,5,1),(34,8,4,1))
room("Store shed","Galpão","B",8,"wood",(34,9,4,5))
stair("Shed stair","B",8,6,S,(37,11,1,3))
stair("Square stair","B",8,7,S,(23,14,1,2))
# ---------------- C
room("Footbridge","Passarela","C",7,"stone",(23,16,1,4),(22,19,1,1),(24,19,1,1)); room("Armourer house","Casa do armeiro","C",7,"wood",r("b",397,494,468,635)); stair("Armourer stair","C",7,6,S,(23,24,1,2))
room("Tarred roofs","Telhados","C",7,"roof",(20,26,3,2),(24,26,1,2),(21,25,1,1)); room("Roof passage","","C",6,"stone",(23,26,1,2))
room("West lane","Vielas em curva","C",7,"stone",(21,19,1,5),(19,24,3,1),(20,21,1,1),(20,22,1,1),(17,24,2,1)); stair("Lane stair east","C",7,6,S,(19,25,1,2)); stair("Lane stair west","C",7,6,S,(17,25,1,2))
room("Cliff street","Rua do penhasco","C",6,"stone",(20,28,4,2),(18,27,2,1),(19,28,1,1),(24,29,5,1),(28,28,4,2)); room("West dead end","Beco do oeste","C",6,"stone",(15,28,1,5),(16,28,1,1),(17,27,1,2))
room("Tarred hut","Casinha azul","C",7,"roof",(18,29,2,1)); stair("Hut stair","C",7,6,N,(18,28,1,1))
room("Fletcher hut","Oficina de flechas","C",6,"wood",(32,29,2,1))
room("Middle flight","Escadaria do meio","C",6,"stone",(30,30,2,8)); stair("Great stair","C",6,5,S,(30,38,2,3))
room("Cliff path","Trilha do penhasco","C",6,"stone",(27,30,1,3),(28,32,1,2),(29,33,1,4))
room("Smith loft","Sótão do ferreiro","C",7,"wood",(28,31,2,1),(29,32,1,1),(30,31,3,1),(33,31,2,1),(34,32,1,2)); stair("Loft stair","C",7,6,N,(28,30,1,1))
room("Inner court","Pátio interno","C",6,"stone",(32,35,3,3)); room("Court roofs","Telhados do pátio","C",7,"roof",(32,34,3,1),(35,34,1,6),(32,38,3,2))
room("Court annex","Anexo do pátio","C",7,"stone",(36,37,1,3))
room("Stair foot","Pé da escadaria","C",5,"stone",(30,41,4,2)); stair("Viaduct stair","C",5,4,S,(30,43,1,3))
room("Viaduct","Viaduto (passa por cima)","C",4,"stone",(30,46,11,1),(40,47,1,9))
# ---------------- D
room("Shed cellar","Porão do galpão","D",6,"stone",(34,9,3,7),(37,9,1,2),(37,14,2,2),(38,16,1,2),(39,17,4,1))
room("Cistern","Cisterna","D",6,"stone",(43,17,2,2),(45,16,2,6),(47,20,5,2))
stair("Cistern steps","D",6,5,E,(52,20,1,1)); room("Outer landing","Patamar de fora","D",5,"stone",(53,20,1,3),(51,22,2,1),(50,22,1,5),(52,23,2,1)); room("Sealed hut","Cabana lacrada","D",5,"wood",(51,23,1,1),(51,24,2,1) )
stair("Hill stair","D",5,4,S,(52,25,2,2)) if False else stair("Hill stair","D",5,4,S,(53,24,1,3))
room("Hill lane","Ladeira","D",4,"stone",(52,27,2,2),(51,29,3,2),(50,29,1,2)); room("Guard hut","Guarita da ladeira","D",4,"wood",(54,27,2,2))
room("Tollhouse loft","Casa do pedágio","D",4,"wood",(52,31,3,1)); stair("Tollhouse stair","D",4,3,S,(54,32,1,1)) ; room("Tollhouse yard","","D",3,"stone",(52,33,3,1)); 
room("Tarred ledge","Beiral","D",4,"roof",(50,31,2,3))
room("Garrison house","Casa da guarnição","D",3,"wood",(51,34,4,2),(52,36,3,2)); stair("Garrison stair","D",3,2,S,(51,36,1,2)); room("Garrison door","","D",2,"stone",(51,38,1,1)); stair("Long stair","D",2,1,S,(51,39,1,4))
room("Narrow ledge","Beiral estreito","D",1,"stone",(50,36,1,7))
room("Broken bridge","Ponte quebrada","D",1,"stone",(47,34,2,10),(49,43,1,1))
room("Long road","Estrada reta","D",1,"stone",(50,43,2,24)); room("Bone pit","Poço redondo","D",1,"stone",(48,63,2,2)); room("Mourning yard","Pátio dos fundos","D",1,"stone",(52,61,3,1),(53,62,2,4),(52,66,3,1))
room("Last house","Casa do fundo","D",1,"wood",(50,67,1,2),(52,67,1,2),(51,67,1,1)); stair("Last stair","D",1,0,S,(51,68,1,1)) 
room("Low corridor","Corredor do fundo","H",0,"stone",(40,68,10,1),(50,69,2,1),(49,69,1,1))
# ---------------- E
room("Grate passage","Passagem da grade","E",1,"stone",(44,38,3,1)) ; room("Drain","Canal de esgoto","E",1,"water",(41,37,2,15),(43,37,1,2))
room("Drain cells","Celas do canal","E",1,"stone",(38,38,1,7),(39,43,1,1),(39,44,2,1)); room("Cell door","","E",1,"stone",(39,41,2,1))
room("Bone loop","Volta dos caídos","E",1,"stone",(43,43,3,2),(45,45,1,8),(44,50,1,3),(41,52,3,1)) ; stair("Loop steps","E",2,1,E,(40,52,1,1))
room("Junction","Cruzamento da grade","E",2,"stone",(39,49,1,7)); stair("Drain steps","E",2,1,E,(40,50,1,1))
room("Gate corridor","Corredor da grade","E",2,"stone",(33,50,6,1)); room("Ore vault","Depósito de minério","E",2,"stone",(34,45,4,5))
room("Shield nook","Nicho dos escudos","E",2,"stone",(34,52,5,1),(37,51,2,1),(37,53,2,1)); stair("Rat ladder","E",2,1,S,(34,53,1,1)); room("Scrap pit","Fosso da sucata","E",1,"stone",(31,54,4,4)); stair("Pit steps","E",2,1,E,(29,57,2,1))
# ---------------- F
room("Lift hall","Salão do elevador (meio)","F",2,"stone",(18,49,15,4)); room("Chained lane","Viela da corrente","F",2,"stone",(27,53,1,6),(28,57,1,1)); room("Quiet cell","Cela quieta","F",2,"stone",(27,59,2,2))
room("Lift foot","Pé do elevador","F",1,"stone",(18,49,4,4),draw=(0,-5)); stair("Lift foot stair","F",1,0,W,(16,50,2,1),draw=(0,-5)); room("Lower hall","Salão de baixo","F",0,"stone",(14,48,4,2),(14,50,2,1),(14,51,4,2),draw=(0,-5)); room("Champion hall","Salão do campeão","F",0,"stone",(15,47,1,1),(14,42,4,5),draw=(0,-5)); room("Postern","Saída dos fundos","F",0,"stone",(15,40,1,2),draw=(0,-5))
room("Lift ring","Anel do elevador","F",5,"stone",(18,49,4,1),(18,52,4,1),(18,50,1,2),(21,50,1,2),draw=(0,5)); room("Tower top","Topo da torre","F",6,"stone",(18,49,4,4),draw=(0,10))
# ---------------- G
room("Lift ledge","Parapeito do elevador","G",4,"stone",(9,51,9,1)); room("Ledge house","Casa do parapeito","G",4,"wood",(7,51,2,2),(6,53,3,1)) ; room("Ledge roof","Telhado do parapeito","G",4,"roof",(5,54,3,3),(5,53,1,1)); stair("Ledge stair","G",4,3,S,(8,54,1,2))
room("Hollow yard","Pátio do vazio","G",3,"stone",(8,56,9,1),(8,57,2,3),(14,57,3,3),(8,60,9,4),(5,61,3,3),(2,63,3,4))
room("West cabin","Cabana do oeste","G",3,"wood",(5,64,3,3)); room("Covered way","Passagem coberta","G",3,"wood",(8,65,3,1)); room("Long cabin","Casa comprida","G",3,"wood",(11,64,2,3),(13,64,4,3))
room("Feast loft","Sobrado (em cima)","G",4,"wood",(13,65,4,2)); stair("Feast stair","G",4,3,N,(13,67,1,2)) if False else stair("Feast stair","G",4,3,S,(13,67,1,2)); room("Feast hall","Sobrado (embaixo)","G",3,"wood",(14,67,3,2),(13,69,2,1)); stair("Roof stair","G",4,3,W,(15,69,1,1)); room("Roof landing","","G",4,"wood",(16,69,1,2),(13,70,3,1))
room("Great roof","Telhado grande","G",4,"roof",(13,71,4,6)); room("Side balcony","Sacada","G",4,"wood",(17,72,1,1)); room("Roof ledge","Beiral do telhado","G",4,"wood",(14,77,4,1))
room("Drop tower","Torrezinha da queda","G",3,"stone",(16,78,4,1),(16,81,4,1),(16,79,1,2),(19,79,1,2)); room("Drop tower foot","Pé da torrezinha","G",2,"stone",(17,79,2,2),draw=(5,0))
room("Wall walk","Adarve da arena","G",2,"stone",(19,79,14,1),(32,64,1,15))
# ---------------- H
stair("Viaduct foot","H",4,2,S,(40,56,1,3)); room("Kennel lane","Descida dos cães de ferro","H",2,"stone",(38,56,2,5),(40,59,1,1)); stair("Descent high","H",2,1,S,(38,61,2,2)); room("Descent landing","","H",1,"stone",(38,63,2,1),(37,63,1,1)); stair("Descent low","H",1,0,S,(38,64,2,2))
room("Hidden tower","Torre do saque","H",1,"stone",(33,62,4,4)) ; room("Neck","","H",0,"stone",(38,66,1,1)); room("Meeting of ways","Encontro dos caminhos","H",0,"stone",(38,67,2,3),(37,68,1,1)); room("Short hall","Corredor curto","H",0,"stone",(38,70,1,1))
room("Arena","Arena do Aldric","H",0,"stone",(35,71,8,14))
# ligacoes: anda nos dois sentidos; DROPS so desce; LIFT o elevador
LINKS="""Gate wall>Wall stair>Wall landing>Wall stair low>Rampart walk>Yard stair>Long yard>Gate steps>Bent ramp>House steps>Lower house>House stair>House passage>Upper house>House climb>Barrack stair>Barrack>Muster square>Square stair>Footbridge>Armourer house>Armourer stair>Roof passage>Cliff street>Middle flight>Great stair>Stair foot>Viaduct stair>Viaduct>Viaduct foot>Kennel lane>Descent high>Descent landing>Descent low>Neck>Meeting of ways>Short hall>Arena
Muster square>Store shed>Shed stair>Shed cellar>Cistern>Cistern steps>Outer landing>Hill stair>Hill lane>Tollhouse loft>Tollhouse stair>Tollhouse yard>Garrison house>Garrison stair>Garrison door>Long stair>Long road>Last house>Last stair>Low corridor>Meeting of ways
Footbridge>West lane>Lane stair east>Cliff street
West lane>Tarred roofs
West lane>Lane stair west>West dead end
Cliff street>Fletcher hut
Cliff street>Hut stair>Tarred hut
Cliff street>Cliff path>Middle flight
Cliff street>Loft stair>Smith loft>Court roofs>Court annex
Middle flight>Inner court
Outer landing>Sealed hut
Hill lane>Guard hut
Hill lane>Tarred ledge
Long road>Narrow ledge
Long road>Broken bridge>Grate passage>Drain>Drain steps>Junction>Kennel lane
Long road>Bone pit
Long road>Mourning yard
Drain>Cell door>Drain cells
Drain>Bone loop>Loop steps>Junction>Gate corridor>Lift hall
Gate corridor>Ore vault
Junction>Shield nook>Rat ladder>Scrap pit>Pit steps>Chained lane>Lift hall
Chained lane>Quiet cell
Lift foot>Lift foot stair>Lower hall>Champion hall>Postern
Lift ledge>Ledge house>Ledge roof
Ledge house>Ledge stair>Hollow yard>West cabin>Covered way>Long cabin>Feast hall>Feast stair>Feast loft
Hollow yard>Long cabin
Feast hall>Roof stair>Roof landing>Great roof>Roof ledge
Great roof>Side balcony
Descent landing>Hidden tower
Drop tower foot>Wall walk"""
DROPS=[("Store shed","Shed cellar",(35,12)),("Muster square","Shed cellar",(38,15)),("Tarred roofs","Cliff street",(21,28)),("Smith loft","Tarred roofs",None),("Roof ledge","Drop tower",(17,78)),("Drop tower","Drop tower foot",(17,79)),("Wall walk","Hidden tower",(33,64))]
DROPS=[d for d in DROPS if d[2]]
CUT=["Gate wall","Lift ring","Tower top","Drop tower","Hidden tower"]
INLAY=(36,73,6,10)
LIFT=dict(cell=(19.6,51.0),stops=["Lift foot","Lift hall","Lift ledge","Lift ring"])
UP=[("Lift ring","Tower top")]
LOCKED=[("Grate passage","Drain","abre por dentro do canal"),("Cell door","Drain cells","abre pelo canal"),("Lift hall","Chained lane","abre pela viela")]
by={x["name"]:x for x in ROOMS}; assert len(by)==len(ROOMS)
def cells(m): return {(x+i,y+j) for x,y,w,h in m["rects"] for i in range(w) for j in range(h)}
def ends(m):   # nivel -> celulas por onde se entra
    if m["kind"]!="stairs": return {m["level"]:cells(m)}
    dx,dz=m["down"]; c=cells(m); lo={p for p in c if (p[0]+dx,p[1]+dz) not in c}; hi={p for p in c if (p[0]-dx,p[1]-dz) not in c}
    return {"hi":hi,"lo":lo}
def touch(a,b):
    A,B=by[a],by[b]; res=[]
    for m,o,s in ((A,B,1),(B,A,-1)):
        pass
    def sides(m):
        if m["kind"]!="stairs": return [(m["level"],[(p,(p[0]+d[0],p[1]+d[1])) for p in cells(m) for d in (N,S,E,W)])]
        dx,dz=m["down"]; e=ends(m)
        return [(m["low"],[(p,(p[0]+dx,p[1]+dz)) for p in e["lo"]]),(m["level"],[(p,(p[0]-dx,p[1]-dz)) for p in e["hi"]])]
    B_c={lv:{x[0]:0 for x in l} for lv,l in sides(B)}
    A_e={(lv,p,n) for lv,l in sides(A) for p,n in l}; B_e={(lv,p,n) for lv,l in sides(B) for p,n in l}
    return [(lv,p,n) for lv,p,n in A_e if (lv,n,p) in B_e]
graph={n:set() for n in by}; bad=[]; DOORS=[]
for line in LINKS.split("\n"):
    ns=line.split(">")
    for a,b in zip(ns,ns[1:]):
        assert a in by and b in by,(a,b)
        t=touch(a,b)
        if not t: bad.append((a,b)); 
        else: DOORS.append((a,b,sorted(t)))
        graph[a].add(b); graph[b].add(a)
for a,b,c in DROPS:
    graph[a].add(b)
    if c not in cells(by[b]) or by[a]["level"]<=by[b]["level"]: bad.append(("queda",a,b))
for s in LIFT["stops"]: graph[s]|=set(LIFT["stops"])-{s}
for a,b in UP: graph[a].add(b); graph[b].add(a)
seen={"Gate wall"}; Q=deque(seen)
while Q:
    n=Q.popleft()
    for m in graph[n]-seen: seen.add(m); Q.append(m)
over=[]; occ={}
for m in ROOMS:
    lv=[m["level"]] if m["kind"]!="stairs" else range(m["low"],m["level"])
    for c in cells(m):
        for l in lv:
            if (c,l) in occ: over.append((m["name"],occ[(c,l)],c,l))
            occ[(c,l)]=m["name"]
if __name__=="__main__":
    print("ligacoes ruins:",bad); print("sem chegada:",[n for n in by if n not in seen]); print("sobrepostos:",over[:40])
    st=[(c,l) for c,l in occ]; col={}
    for c,l in st: col.setdefault(c,set()).add(l)
    low=[(c,sorted(v)) for c,v in col.items() if any(b-a==1 for a,b in zip(sorted(v),sorted(v)[1:]))]
    print("celulas",len(occ),"com andar em cima de outro",sum(len(v)>1 for v in col.values()),"com so 3,2 m de pe-direito",len(low),{(occ[(c,v[0])],occ[(c,v[1])]) for c,v in low})
