"""Apply diagnostics to a *throwaway checkout only*; refuses modified game scripts."""
import argparse,pathlib,subprocess,shutil
ap=argparse.ArgumentParser();ap.add_argument('throwaway_checkout',type=pathlib.Path);args=ap.parse_args()
proj=args.throwaway_checkout.resolve();here=pathlib.Path(__file__).resolve().parent
def sh(*a):return subprocess.run(['git','-C',str(proj),*a],capture_output=True,check=True,text=True).stdout
paths=['features/mobs/creature_ease.gd','features/mobs/creature_shape.gd']
if sh('status','--porcelain=v1','--',*paths).strip():raise SystemExit('Refusing to change a modified game script')
if not (proj/'tests/shots/headless_bench.gd').exists():raise SystemExit('Not an Ascendancy benchmark checkout')
replacements=[('_creature.get_instance_id() % _stride','int(_creature.get_meta(&"qa_cpu_actor_key", _creature.get_instance_id())) % _stride'),('creature.get_instance_id() % 2','int(creature.get_meta(&"qa_cpu_actor_key",creature.get_instance_id())) % 2'),('creature.get_instance_id() % 628','int(creature.get_meta(&"qa_cpu_actor_key", creature.get_instance_id())) % 628')]
new={}
for i,p in enumerate(paths):
 txt=(proj/p).read_text()
 for old,rep in [replacements[0]] if i==0 else replacements[1:]:
  if txt.count(old)!=1:raise SystemExit(f'{p}: expected exactly one occurrence of {old}')
  txt=txt.replace(old,rep)
 new[p]=txt
for p,txt in new.items():(proj/p).write_text(txt)
for name in ['forest_control.gd','forest_control.tscn','fixed_population.tscn']:shutil.copy2(here.parent/(name+".txt"),proj/'tests/shots'/name)
shutil.copy2(here/'fixed_population.gd.txt',proj/'tests/shots/fixed_population.gd')
print('Temporary QA hooks installed; do not commit changes to gameplay files.')
