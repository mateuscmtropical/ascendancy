"""folha.py <pasta com PNGs> <saida.jpg> <vista> <clipe...>: uma linha por clipe, quadros espalhados."""
import sys,pathlib,re
from PIL import Image,ImageDraw
d,out,view,*clips=sys.argv[1:]; W=190; N=10; rows=[]
for c in clips:
    f=sorted(pathlib.Path(d).rglob(f"{c}_{view}_*.png"),key=lambda p:int(re.findall(r"\d+",p.stem)[-1]))
    if not f: print("sem",c); continue
    pick=[f[round(i*(len(f)-1)/(N-1))] for i in range(N)]
    ims=[Image.open(p).convert("RGB") for p in pick]; h=round(W*ims[0].height/ims[0].width)
    r=Image.new("RGB",(W*N,h+18),"white"); dr=ImageDraw.Draw(r); dr.text((4,3),c,fill="black")
    for i,(p,im) in enumerate(zip(pick,ims)): r.paste(im.resize((W,h)),(i*W,18)); dr.text((i*W+4,20),re.findall(r"\d+",p.stem)[-1],fill="red")
    rows.append(r)
s=Image.new("RGB",(W*N,sum(r.height for r in rows))); y=0
for r in rows: s.paste(r,(0,y)); y+=r.height
s.save(out,quality=88); print(out,s.size)
