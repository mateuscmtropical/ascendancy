# Acrescenta ao armor_keep.json (depois de povoa.py) as casas do patio, a passarela, os enfeites e as poses.
import json
from pathlib import Path
import veste_bg
import veste_juramento
F=Path(__file__).resolve().parents[2] / "world/dungeons/armor_keep.json"; d=json.loads(F.read_text(encoding="utf-8"))
def room(n,l,k,*at,**x): d["rooms"].append({"name":n,"region":"A","level":l,"kind":k,"at":[list(a) for a in at],**x})
room("Guard house",4,"wood",(4,13,3,4)); room("Guard terrace",5,"roof",(4,13,3,4)); room("Yard crossing",5,"stone",(1,14,3,1))
room("Woodshed",4,"wood",(3,16,1,2)); room("Gravedigger hut",4,"wood",(0,0,2,3))
for n,l,r in (("Tannery",4,(1,9,2,3)),("Tannery loft",5,(1,9,2,3)),("Bell cottage",4,(5,18,2,3)),("Bell cottage loft",5,(5,18,2,3)),("Tithe store",4,(4,0,3,2)),("Tithe loft",5,(4,0,3,2))): room(n,l,"wood",r,sealed=True)
d["paths"]+=[["Rampart walk","Yard crossing","Guard terrace"],["Long yard","Guard house"],["Long yard","Woodshed"],["Long yard","Gravedigger hut"]]
P={"Long yard":[[[[3,9],"warrior",[-1,0],"slump"]],[[[4,20],"warrior",[0,-1],"attention"]]]}
d["posts"]=[p for p in d["posts"] if p["room"]!="Long yard"]; d["posts"]=[{**p,"who":p["who"]+[[[14,66],"warrior",[0,1]]]} if p["room"]=="Feast loft" else p for p in d["posts"]] # a maga de lá estava só
d["posts"]=[{"room":r,"elite":False,"who":w} for r,l in P.items() for w in l]+d["posts"]
Y=12.8; O="res://art/outlaw_camp/%s.gltf"; R="res://art/props/%s.gltf"
D=[("A","campfire",[-1.5,22.4,21.8],0,1),("A","brazier",[31.5,22.4,28],0,1),
 *[("A","tomb",[x,Y,z],t,1) for x,z,t in ((12.1,5,8),(11.9,9.5,-8),(16,9.5,190),(14.2,12.6,8))],("A","tomb_open",[12,Y,14],5,1),("A","keep_dead_tree",[23,Y,13.5],40,1.1),("A","gibbet",[8,Y,15.6],120,1),
 *[("A","curtain_stub",[x,Y,z],t,1) for x,z,t in ((10,18,90),(18,22,-90),(10,26,-90),(18,30,90),(10,34,90),(22,42,0),(6,20,0))],("A","curtain_stub",[24.4,Y,24],0,1.3),("A","tomb_open",[14,Y,33],80,1),("A","brazier",[2,Y,30],0,1),("A","brazier",[24,Y,29.5],0,1),("A","rubble_s",[25.6,Y,31.6],50,1),
 ("A","well",[14,Y,42],20,1),("A","rubble_m",[25.4,Y,38.5],0,1),("A","keep_dead_tree",[25.5,Y,47],200,.9),("A","brazier",[16.4,Y,51.4],0,1),("A","bones",[20.8,Y,38.4],60,1),
 ("A","gibbet",[18,Y,78],200,1),("A","keep_dead_tree",[23.5,Y,70.2],100,1),("A","rubble_s",[2,Y,81.5],0,1),("A","brazier",[10.6,Y,82],0,1),("A","weapon_rack",[22,Y,51.2],180,1),("A","tuft_c",[12.6,Y,33.8],0,1),("A","tuft_c",[2.2,Y,39],0,1),("A","tuft_c",[14.6,Y,78],0,1),
 ("A","candles",[18.1,Y+.82,60.6],0,1),("A","torch",[27.7,Y+1.9,60],-90,1),("A","torch",[8.3,Y+2,36],180,1),("H","keep_dais",[156,0,334.5],180,1),("H","rib_arch",[156,0,329],0,1.55),("H","rib_arch",[156,0,338],0,1.55),
 *[("H","column",[x,0,z],t,1) for x,t in ((142.2,90),(169.8,-90)) for z in (292,302,312,322)],
 *[("H","keep_carpet",[156,0,z],0,1.0) for z in range(286,330,4)],
 *[("H","brazier",[x,0,z],0,1.2) for x in (145.5,166.5) for z in (309,)],
 *[("H","banner",[x,9.4,z],t,1.6) for x,t in ((141,90),(171,-90)) for z in (297,307,317,327)],*[("H","banner",[x,10,339.1],180,1.9) for x in (146,166)],
 *[("H","candles",[x,1.44,z],t,1.3) for x,z,t in ((151.6,332.9,0),(160.4,332.9,90),(153,334,40),(159,334,200))]]
d["dressing"]=[list(x) for x in D]
d["props"]=[["A",O%"wagon_wreck",[8.4,Y,50],0,1],["A",O%"cage",[14,Y,22],15,1],["A",O%"loot_cart",[2.2,Y,46],165,1],["A",O%"woodpile",[5.4,Y,66],0,1],["A",O%"stakes",[25.8,Y,34.4],10,1],["A",O%"stakes",[10,Y,72],0,1],["A",O%"cloth_heap",[20,Y,17.6],70,1],["A",O%"meat_rack",[1.6,Y,53.6],90,.8],
 ["A",R%"Barrel",[12.7,Y,44.2],0,1],["A",R%"Barrel",[13.6,Y,44.7],70,1],["A",R%"Crate_Wooden",[13.1,Y,45.6],12,1],["A",R%"Stool",[12.7,Y,39.8],0,1],["A",R%"Barrel",[10,Y,56],0,1],["A",R%"Barrel",[-3.3,16,61],0,1],["A",R%"Crate_Wooden",[14,Y,60.2],20,1],["A",R%"Barrel",[26.8,Y,53.4],0,1],["A",R%"Table_Large",[18.1,Y,60],90,1],["A",R%"Stool",[17,Y,60],0,1],["A",R%"Crate_Wooden",[26.6,Y,66],30,1]]
d["statues"]=[["A","sit",[12.7,Y,39.8],60,1],["A","kneel",[12.4,Y,7.6],150,1],["A","sit",[17,Y,60],90,1],["A","lean",[19.6,22.4,30.9],0,1],
 *[["H","attention",[x,0,z],t,1.9] for x,t in ((142.6,90),(169.4,-90)) for z in (287.5,297,307,317,327)],["H","attention",[148.2,1.44,336.4],180,1.8],["H","attention",[163.8,1.44,336.4],180,1.8]]
d["statues"]=[s for s in d["statues"] if s[1]!="lean"]
d["note"]+=" sealed rooms are never entered. dressing (kit piece), props (scene) and statues (pose): region, what, [x, y, z] in metres, turn, size."
G=22.4; L=16.0; W="res://art/weapons/%s.glb"
d["dressing"]+=[["A","brazier",[8.7,G,31.1],0,1],["A","brazier",[19.3,G,31.1],0,1],["A","keep_standard",[8.8,G,25],25,1],["A","keep_standard",[19.4,G,24.9],-20,1],["A","keep_standard",[3.2,G,33.4],70,1],["A","keep_standard",[25,G,34],-50,1],
 ["A","brazier",[-3.2,L,65.8],0,.9],["A","brazier",[-3.1,L,82.8],0,.9],["A","keep_standard",[-3.3,L,57.2],15,.9],["A","keep_standard",[-3.3,L,71.5],-10,.9],["A","torch",[-.45,L+1.9,68],-90,1],["A","torch",[-.45,L+1.9,78],-90,1],
 ["A","rubble_s",[21.8,G,26.4],30,.8],["A","bones",[26.5,G,31.8],20,1],["A","weapon_rack",[31.2,G,23.4],-45,1]]
d["dressing"]+=[["A","keep_crow",q,t,1.25] for q,t in (([10.5,G+1.36,32],200),([11.1,G+1.36,31.9],150),([17.2,G+1.36,24.1],20),([1.2,G+1.36,36],170),([19.4,G+4.25,24.9],60),([-4,L+1.36,66],90),([-4,L+1.36,74.5],60),([18.1,Y+4.55,41.5],30),([13.2,Y+1.6,49],100),([19.6,Y+4.4,77.6],240))]
d["props"]+=[["A",O%"loot_cart",[14.6,G+1.15,25.6],[0,80,96],1],["A",W%"espada_longa",[24.6,G+.95,27.4],[168,30,8],1.05],["A",W%"espada_longa",[11.9,G+.93,29.2],[190,80,-14],1.05],["A",W%"lanca",[27.2,G+1.2,29],[160,10,20],1],["A",W%"espada_longa",[-3,L+.93,76.6],[172,60,12],1.05],["A",W%"machado",[21,Y+.7,16],[190,0,20],1]]
d["statues"]+=[["A","fallen",[11.6,G,27.6],140,1],["A","fallen",[25.8,G,24.4],250,1],["A","fallen",[-2.6,L,74],180,1],["A","sit",[-3.3,L-.15,62.4],90,1],["A","kneel",[23.6,G,27.6],100,1]]
# O que cada baú guarda: mais fundo e mais fora do caminho, melhor (Dark Souls 3). "tipo~estrelas~sorteio" é roupa (GearRoll). Números do Claude, o dono não escolheu.
d["loot"]={
 "Gate wall":{"health_potion":1,"bread":2},"Long yard":{"stamina_potion":1,"bandage":2},"Lower house":{"stew":1,"coins":30},"Upper house":{"health_potion":2,"coins":40},
 "Barrack":{"grevas_ferro~2~50":1,"stamina_potion":1},"Muster square":{"health_potion":2,"stamina_potion":2},"Store shed":{"roast_meat":3,"bandage":3},
 "Armourer house":{"manoplas_ferro~3~40":1,"coins":60},"West dead end":{"mana_crystal":2,"coins":50},"Fletcher hut":{"stamina_potion":3,"coins":60},"Stair foot":{"health_potion":2,"mana_potion":1},
 "Cistern":{"mana_potion":3},"Guard hut":{"elmo_ferro~3~60":1},"Drain cells":{"health_potion":3,"mana_crystal":2},"Ore vault":{"coins":250,"mana_crystal":2},
 "Champion hall":{"peitoral_ferro~4~60":1,"coins":150},"Quiet cell":{"mana_crystal":4,"health_potion":2},"Hollow yard":{"machado":1,"health_potion":3},
 "Side balcony":{"grevas_ferro~4~70":1,"mana_potion":2},"Hidden tower":{"elmo_ferro~5~50":1,"coins":300,"health_potion":3}}
veste_bg.dress(d)
veste_juramento.swear(d)
def J(x): return json.dumps(x,ensure_ascii=False)
out="{\n"+",\n".join(f'"{k}": '+("[\n"+",\n".join("  "+J(e) for e in v)+"\n]" if isinstance(v,list) and v and isinstance(v[0],(list,dict)) else J(v)) for k,v in d.items())+"\n}\n"
json.loads(out); F.write_text(out,encoding="utf-8",newline="\n"); print(len(d["rooms"]),sum(len(p["who"]) for p in d["posts"]))
