"""python3 capturar.py /controle /candidato /pasta_nova --godot /bin/godot (checkouts importados, compilador C, NumPy e Pillow)."""
from pathlib import Path
import sys,argparse,subprocess,os,json,hashlib,tempfile,shutil
from PIL import Image
import numpy as np
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('controle',type=Path);p.add_argument('candidato',type=Path);p.add_argument('saida',type=Path)
 p.add_argument('--cena', choices=('masmorras','glasshaven'), default='masmorras');p.add_argument('--godot',default='godot');p.add_argument('--cc',default='cc');args=p.parse_args()
 base=Path(__file__).resolve().parent;out=args.saida.resolve();out.mkdir(parents=True,exist_ok=False)
 gd=shutil.which(args.godot);cc=shutil.which(args.cc)
 if not gd or not cc:raise RuntimeError('Godot e um compilador C devem estar instalados.')
 version=subprocess.check_output([gd,'--version'],text=True).strip()
 if '4.7.2.stable' not in version:raise RuntimeError(version)
 places=('glasshaven',) if args.cena=='glasshaven' else ('mini_island','boss_2','floor_boss')
 for place in places:
  for name,repo in [('benchmark-base',args.controle),('qa-final',args.candidato)]:
   if not (repo/'.godot/global_script_class_cache.cfg').is_file():raise RuntimeError('Importe o checkout '+str(repo)+' no Godot antes da sonda.')
   with tempfile.TemporaryDirectory() as h:
    home=Path(h);env=dict(os.environ,HOME=h,SCENE_BOSS=place,SCENE_GEOMETRY_OUT=str(out/f'{name}-{place}'))
    for var,d in [('XDG_DATA_HOME','data'),('XDG_CONFIG_HOME','config'),('XDG_CACHE_HOME','cache')]:
     (home/d).mkdir();env[var]=str(home/d)
    run=subprocess.run([gd,'--headless','--render-thread','safe','--audio-driver','Dummy','--path',str(repo.resolve()),'--script',str(base/'extrair.gd')],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=120)
    (out/f'{name}-{place}.log').write_bytes(run.stdout)
    if run.returncode or ('SCENE_GEOMETRY '+place).encode() not in run.stdout or b'SCRIPT ERROR' in run.stdout:raise RuntimeError('Extração falhou; consulte '+str(out/f'{name}-{place}.log'))
 subprocess.run([cc,'-std=c99','-O2','-shared','-fPIC',str(base/'zbuffer.c'),'-lm','-o',str(out/'raster.so')],check=True)
 subprocess.run([sys.executable,str(base/'projetar.py'),str(out),args.cena],check=True,env=dict(os.environ,OPENBLAS_NUM_THREADS='1',OMP_NUM_THREADS='1'))
 report={}
 for a in sorted(out.glob('benchmark-base-*.png')):
  b=out/a.name.replace('benchmark-base','qa-final')
  x=np.asarray(Image.open(a));y=np.asarray(Image.open(b))
  report[a.name.removeprefix('benchmark-base-')]={'pixels_diferentes':int(np.any(x!=y,axis=2).sum()),'sha256_rgb_antes':hashlib.sha256(x.tobytes()).hexdigest(),'sha256_rgb_depois':hashlib.sha256(y.tobytes()).hexdigest()}
 if len(report)!=3*len(places):raise RuntimeError(f'Esperadas {3*len(places)} câmeras por revisão.')
 (out/'comparacao.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
