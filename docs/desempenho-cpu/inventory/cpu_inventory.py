#!/usr/bin/env python3
"""Index tracked files from safe cached checkout. Never opens an audio/video file.
python3 cpu_inventory.py CHECKOUT OUTDIR [AGAINST_CHECKOUT]"""
import collections as C,csv,hashlib,pathlib as P,re,subprocess,sys,json
src=P.Path(sys.argv[1]); out=P.Path(sys.argv[2]); out.mkdir(parents=True,exist_ok=True)
def run(*args):return subprocess.check_output(['git','-C',str(src),*args],text=True).rstrip('\n')
tree={k.split('\t',1)[1]:k.split('\t',1)[0].split()[2] for k in run('ls-tree','-r','HEAD').splitlines()}
def write(name,cols,rows):
 with (out/name).open('w') as f:
  w=csv.writer(f,delimiter='\t',lineterminator='\n');w.writerow(cols);w.writerows(rows)
def system(p):
 a=p.split('/')
 return ('/'.join(a[:2]) if a[0] in ['features','addons'] or (a[0]=='world' and len(a)>2) else a[0])
def owner(p):
 if p.startswith(('world/','features/wilds/','features/road/','features/town/','features/floor/','features/sky/','features/water/','features/barrow/','features/westfold/','features/hub/','features/life/','features/destruction/','features/roc/')):return 'A'
 if p.startswith(('features/','core/')):return 'B'
 return 'compartilhado'
def xclass(p):
 if p.startswith(('docs/','fontes/','revisao/','.claude/')):return 'documentação/ferramenta fora do jogo'
 if p.startswith('art/audio/src/'):return 'fonte ignorada (.gdignore)'
 if p.startswith('tools_src/'):return 'ferramenta offline (.gdignore)'
 if p.startswith(('tests/','addons/gut/')):return 'teste/harness; não confundir com runtime'
 if p.startswith(('addons/vrm/','addons/Godot-MToon-Shader/')):return 'plugin de importação e/ou runtime (ver caminho)'
 if P.Path(p).suffix in ['.tscn','.tres','.res','.scn','.json','.gltf','.glb','.bin','.png','.jpg','.webp','.wav','.ogg','.svg','.ttf','.fnt']:return 'recurso/dados: carga, instanciação ou decodificação'
 if P.Path(p).suffix in ['.gdshader','.gdshaderinc']:return 'shader GPU; gestão/compilação tem custo CPU'
 if P.Path(p).suffix in ['.import','.uid']:return 'metadado/resolução na importação'
 if p.endswith('.gd'):return 'script do jogo (inclui importadores marcados @tool)'
 return 'configuração/suporte'
def reserve(p):return bool(re.search(r'black_(?:fire|flame|blade|sword)|dark_(?:fire|blade|sword)|sable_|nightblade|spell_wheel|magic_wheel|arcane_wheel|armor|armour|knight|dagger|weapon|blade_|sword|outfit|cloak|cape|trappings|conjured|spirit_bow',p,re.I))
patterns={
 'fisica':r'Physics\w*|intersect_(?:ray|shape)|move_and_slide|move_and_collide|body_set_\w+|apply_(?:central_)?impulse|Shape3D',
 'navegacao':r'Navigation\w+|AStar\w*|get_next_path_position|map_get_path',
 'hierarquia':r'get_nodes_in_group|find_children|find_child|get_children|get_first_node_in_group|get_node_or_null|find_parent',
 'alloc_arrays':r'\.new\(|\.duplicate\(|\.map\(|\.filter\(|\.reduce\(|\.slice\(|\.keys\(|\.values\(',
 'ciclo_de_vida':r'\.instantiate\(|\.add_child\(|\.queue_free\(|\.free\(|\.remove_child\(',
 'render_envio':r'RenderingServer|\.set_shader_parameter\(|\.set_instance_shader_parameter\(|\.set_instance_transform\(|\.set_instance_color\(|add_surface_from_arrays|\.set_data\(|\.update\(',
 'animacao':r'Animation(?:Player|Tree|Mixer|Node)|Skeleton\w*|get_bone_\w+|set_bone_\w+|blend_shape',
 'audio':r'Audio(?:Stream|Server|Effect|Bus)\w*',
 'entrada':r'Input(?:Event|Map)\w*|Input\.',
 'io':r'FileAccess|DirAccess|ResourceLoader|ConfigFile|\bload\(|save_png|load_png|JSON\.',
 'thread':r'WorkerThreadPool|Thread\.|Mutex|Semaphore|\.lock\(|\.unlock\(|wait_for_task_completion',
 'ui_desenho':r'queue_redraw|draw_(?:string|circle|arc|polygon|line|rect|texture|polyline)|add_theme_\w+',
 'imagens':r'\.get_pixel\(|\.set_pixel\(|Image(?:Texture)?\.|\.generate_mipmaps\(',
 'ordem':r'\.sort(?:_custom)?\(|\.erase\(|\.pop_front\(|\.append_array\(',
 'tempos':r'create_timer|create_tween|Timer\.new|Time\.get_ticks',
 'geometria':r'Geometry[23]D|Curve[23]D|SurfaceTool|ArrayMesh|MultiMesh|FastNoiseLite',
 'sinais':r'\.emit\(|\.connect\(|call_group\(|call_deferred\(',
 'rede':r'ENet|HTTPClient|HTTPRequest|Multiplayer|WebSocket|StreamPeer',
}
patterns={k:re.compile(v) for k,v in patterns.items()}
callbacks={'_physics_process':'tick de física','_process':'quadro ativo','_draw':'quando desenho está sujo','_ready':'instanciação/entrada pronta','_enter_tree':'entrada','_exit_tree':'saída','_init':'construção','_unhandled_input':'evento de entrada','_input':'evento de entrada','_gui_input':'evento de interface','_integrate_forces':'passo de física','_process_modification':'modificador esqueleto','_process_modification_with_delta':'modificador esqueleto','_physics_process_internal':'tick de física','_notification':'notificação do motor'}
files=[]; functions=[]; types=[]; refs=[]; groups=C.defaultdict(C.Counter); totals=C.Counter(); unpacked=0
for p,oid in tree.items():
 s=system(p); k=xclass(p); q=src/p; aff=owner(p)
 e=q.suffix; tracked=True; class_name=''; ext=''; nlines=0; cbs=[]; methods=[]; flags=[]; doc=''; stage=''
 if e in ['.gd','.tscn','.tres','.godot','.gdshader','.gdshaderinc'] and q.is_file():
  data=q.read_bytes(); expected=hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest(); assert expected==oid or data.replace(b'\r\n',b'\n')!=data,(p,expected,oid)
  t=data.decode('utf-8-sig'); lines=t.splitlines(); nlines=len(lines)
  if e=='.gd':
   class_name=next(iter(re.findall(r'^class_name\s+(\w+)',t,re.M)),'')
   ext=next(iter(re.findall(r'^extends\s+([^\n]+)',t,re.M)),'')
   doc=' '.join(x[2:].strip() for x in lines[:9] if x.startswith('##'))[:240]
   if re.search(r'^@tool\b',t,re.M):stage='@tool'
   rr=[]
   for i,l in enumerate(lines):
    m=re.match(r'^(\s*)(?:static\s+)?func\s+([a-zA-Z_][a-zA-Z_0-9]*)\s*\(',l)
    if m:rr.append((i,m[2],len(m[1])))
   for j,(i,name,ind) in enumerate(rr):
    end=rr[j+1][0] if j+1<len(rr) else len(lines)
    body='\n'.join(l.split('#',1)[0] for l in lines[i:end])
    tags=[tag for tag,pat in patterns.items() if pat.search(body)]
    delta=callbacks.get(name,'evento sinal (inferência)' if name.startswith('_on_') else 'chamador; não presumir frequência')
    if name in callbacks:cbs.append(name)
    loops=len(re.findall(r'^\s*(?:for|while)\b',body,re.M)); methods.append(name)
    functions.append((s,p,i+1,name,ind,delta,loops,','.join(tags)))
    flags.extend(tags)
   for line,l in enumerate(lines):
    if l.lstrip().startswith('#'):continue
    for ref in re.findall(r'res://([^"\'\s]+)',l):refs.append((p,line+1,ref))
  if e in ['.tscn','.tres']:
   for i,l in enumerate(lines):
    m=re.search(r'^\[(node|sub_resource|ext_resource|gd_resource) [^\]]*?type="([^"]+)"',l)
    if m: types.append((s,p,i+1,m[1],m[2])); groups[s]['native declarations']+=1
    for ref in re.findall(r'path="res://([^"]+)"',l):refs.append((p,i+1,ref))
 elif e=='.gd':stage='metadados apenas: fora de checkout runtime'
 files.append((p,oid,s,k,aff,'revisar reserva' if reserve(p) else '',nlines,len(methods),','.join(cbs),class_name,ext,','.join(sorted(set(flags))),stage,doc))
 g=groups[s];g['paths']+=1;g['gd_file']+=int(e=='.gd');g['gd_scanned']+=int(e=='.gd' and bool(nlines));g['func']+=len(methods);g['process']+=cbs.count('_process');g['physics']+=cbs.count('_physics_process');g['ready']+=cbs.count('_ready');g['draw']+=cbs.count('_draw');g['tscn']+=int(e=='.tscn')
write('files.tsv','path sha subsystem class owner reservation lines functions callbacks script_class extends cpu_api_indicators annotation summary'.split(),files)
write('functions.tsv','subsystem file line function nested_indent activation loops_static cpu_api_indicators'.split(),functions)
write('scene-native.tsv','subsystem file line declaration native_type'.split(),types)
write('paths-ref.tsv','from line res_path'.split(),refs)
cols=['paths','gd_file','gd_scanned','func','process','physics','ready','draw','tscn','native declarations']
write('subsystems.tsv',['subsystem',*cols],[(s,*[c[k] for k in cols]) for s,c in sorted(groups.items())])
print(json.dumps({'tree':run('rev-parse','HEAD'),'tracked':len(files),'functions':len(functions),'direct_scene_types':len(types),'explicit_references':len(refs),'script_gd':sum(c['gd_file'] for c in groups.values()),'parsed_gd':sum(c['gd_scanned'] for c in groups.values())},indent=2))
