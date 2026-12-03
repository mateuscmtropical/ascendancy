import re,sys,json
for f in sys.argv[1:]:
    t=open(f,encoding='utf-8',errors='ignore').read()
    print('==',f)
    prof=dict(re.findall(r'BENCH PROF (\d+) ms: ([^\n]*)',t))
    rows=re.findall(r'BENCH PHASE (\{.*?\})',t)
    cast=re.search(r'prof_start (\d+)',t)
    for r in rows[-16:]:
        d=json.loads(r); n=max(d.get('n_process',1),1)
        k=lambda x: d.get(x,0)/n/1000
        print(f"s{int(d['second'])} n={n:3d} fis={k('physics'):.2f} proc={k('process'):.2f} draw={k('draw'):.2f} (setup {k('setup'):.2f} rend {k('render'):.2f}) depois={k('after'):.2f} gpu={k('gpu'):.2f} | "+prof.get(str(int(d['second'])),'')[:170])
