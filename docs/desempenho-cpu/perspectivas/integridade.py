"""Compare the original Git tree entries (no blob/media downloaded). Run against a clone containing these commits."""
from pathlib import PurePosixPath as P
from collections import Counter
import subprocess,json,sys
repo,ours,before=sys.argv[1:]
def tree(ref):
 records=subprocess.check_output(['git','-C',repo,'ls-tree','-rz',ref]).split(b'\0')
 return {f.decode():mod+ b' '+oid for line in records if line for meta,f in [line.split(b'\t',1)] for mod,typ,oid in [meta.split()] if typ==b'blob'}
def categories(p):
 p=P(p);ext=p.suffix.lower(); parts=p.parts;cat=[]
 if parts[0]=='art':cat+=['art/ (todos, incluindo importações e áudio)']
 if parts[0] in ('art','core','features','world','fontes') or len(parts)==1 and (p.name=='project.godot' or ext=='.tres'):
  if ext in ('.glb','.gltf','.obj','.mesh','.blend','.fbx','.bin'):cat+=['modelos/meshes e buffers de geometria']
  if ext in ('.png','.jpg','.jpeg','.tga','.exr','.hdr','.dds','.ktx','.ktx2','.webp','.svg'):cat+=['arquivos de imagem, texturas e ambiente']
  if ext in ('.gdshader','.gdshaderinc','.glsl'):cat+=['shaders e includes']
  if ext=='.tscn':cat+=['cenas .tscn de runtime']
  if ext=='.tres':cat+=['recursos .tres de runtime']
  if ext=='.import':cat+=['opções de importação Godot']
  if ext=='.json':cat+=['dados JSON de runtime']
  if p.name=='project.godot':cat+=['configuração do projeto, input e renderer']
 return cat
orig,new=tree(before),tree(ours);groups={}
for f in sorted(orig.keys()|new.keys()):
 for k in categories(f):
  row=groups.setdefault(k,dict(identicos=0,alterados=[],adicionados=[],removidos=[]))
  if f not in orig:row['adicionados'].append(f)
  elif f not in new:row['removidos'].append(f)
  elif orig[f]!=new[f]:row['alterados'].append(f)
  else:row['identicos']+=1
print(json.dumps(dict(controle=before,candidato=ours,classes_sobrepostas=True,grupos=groups),indent=2,ensure_ascii=False))
