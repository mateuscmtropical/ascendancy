from pathlib import Path
import hashlib,json
d=Path('asc-run-r3/atribuicao-7'); counters=(d/'counters.gd').read_text(); files={}
targets=['features/destruction/fire_cells.gd','features/combat/fireball.gd','features/combat/fireball_levels.gd','features/combat/fireball_trail.gd','features/combat/fireball_charge_burn.gd']
def insert_header(text):
 lines=text.splitlines(keepends=True)
 i=next(i for i,l in enumerate(lines) if l.startswith('extends '))
 lines.insert(i+1,'\nconst QA_COUNT = preload("res://tests/qa_cpu_series/count_probe.gd")\n')
 return ''.join(lines)
def only(text,a,b,change):
 i=text.index(a);j=text.index(b,i+len(a))
 return text[:i]+change(text[i:j])+text[j:]
def fire(s,rev):
 def burn(t):
  t=t.replace('func _burn_cell(cell_index: int) -> Vector3:\n','func _burn_cell(cell_index: int) -> Vector3:\n\tQA_COUNT.hit("fire_burn_calls")\n',1)
  if rev==2:
   t=t.replace('\tvar passed: float = TINDER_LEAVES', '\tQA_COUNT.hit("fire_burn_neighbor_math")\n\tvar passed: float = TINDER_LEAVES',1)
  else:
   t=t.replace('\t\tvar neighbor: Vector2i','\t\tQA_COUNT.hit("fire_burn_neighbor_math")\n\t\tvar neighbor: Vector2i',1)
  t=t.replace('\tif random.randf() < spread_chance:\n','\tif random.randf() < spread_chance:\n\t\tQA_COUNT.hit("fire_burn_spread")\n',1)
  t=t.replace('\t\tlight_cell(neighbor, passed)\n','\t\tlight_cell(neighbor, passed)\n\telse:\n\t\tQA_COUNT.hit("fire_burn_no_spread")\n',1)
  return t
 def light(t):
  t=t.replace('func light_cell(cell: Vector2i, vigor: float) -> bool:\n','func light_cell(cell: Vector2i, vigor: float) -> bool:\n\tQA_COUNT.hit("fire_light_calls")\n',1)
  if rev==2:
   t=t.replace('\tvar flat: Vector2 =','\tQA_COUNT.hit("fire_light_sample_math")\n\tvar flat: Vector2 =',1)
  else:
   t=t.replace('\tflat = (Vector2(cell)', '\tQA_COUNT.hit("fire_light_sample_math")\n\tflat = (Vector2(cell)',1)
  t=t.replace('or vigor < DEAD_VIGOR:\n\t\treturn false','or vigor < DEAD_VIGOR:\n\t\tQA_COUNT.hit("fire_light_guard_reject")\n\t\treturn false',1)
  t=t.replace('\tif _burn_at(sample) >', '\tQA_COUNT.hit("fire_light_after_guard")\n\tif _burn_at(sample) >',1)
  return t
 return only(only(s,'func _burn_cell','\n\nfunc _kindle_next',burn),'func light_cell','\n\nfunc _burn_out',light)
def ball(s,rev):
 def ch(t):
  t=t.replace('func set_charge(charge_ratio: float) -> void:\n','''func set_charge(charge_ratio: float) -> void:
	QA_COUNT.hit("ball_set_charge")
	if charge_ratio > 0.0:
		QA_COUNT.hit("ball_set_charge_positive")
''',1)
  if rev==2:
   t=t.replace('\t_set_blue_heat(blue_heat_for(charge_ratio))','\tQA_COUNT.hit("ball_blue_evals_in_charge")\n\t_set_blue_heat(blue_heat_for(charge_ratio))')
   for line in ['\t_rings.follow(radius, glow_color_for(charge_ratio))','\t_glow.light_color = glow_color_for(charge_ratio)']:
    t=t.replace(line,'\tQA_COUNT.hit("ball_blue_evals_in_charge")\n\tQA_COUNT.hit("ball_glow_evals_in_charge")\n'+line)
  else:
   t=t.replace('\tvar blue: float = blue_heat_for(charge_ratio)','\tQA_COUNT.hit("ball_blue_evals_in_charge")\n\tvar blue: float = blue_heat_for(charge_ratio)')
   t=t.replace('\tvar glow: Color = FAINT_GLOW_COLOR','\tQA_COUNT.hit("ball_glow_evals_in_charge")\n\tvar glow: Color = FAINT_GLOW_COLOR')
  return t
 return only(s,'func set_charge','\n\n## A carga chegou',ch)
def levels(s):
 s=s.replace('func unlocked_by(points: int) -> int:\n','func unlocked_by(points: int) -> int:\n\tQA_COUNT.hit("levels_unlock_calls")\n\tQA_COUNT.hit("levels_unlock_entries", intelligence.size())\n',1)
 s=s.replace('func reached_after(charged_seconds: float) -> int:\n','func reached_after(charged_seconds: float) -> int:\n\tQA_COUNT.hit("levels_reached_calls")\n\tQA_COUNT.hit("levels_reached_entries", seconds.size())\n',1)
 return s
def constructors(s,key):
 def change(t):
  lines=[]
  for l in t.splitlines(keepends=True):
   if l.startswith('func _init('):
    lines += [l, f'\tQA_COUNT.hit("{key}_ctor")\n'];continue
   if l.startswith('\tfor node in') and 'Destruction.WORLD_IMPACT_GROUP' in l:
    lines += [f'\tQA_COUNT.hit("{key}_impact_passes")\n',l, f'\t\tQA_COUNT.hit("{key}_impact_members")\n'];continue
   if l.startswith('\tfor node in') and 'WildsGrass.GROUP' in l:
    lines += [f'\tQA_COUNT.hit("{key}_grass_passes")\n',l, f'\t\tQA_COUNT.hit("{key}_grass_members")\n'];continue
   if '_marks.expect_fire(' in l:
    indent=l[:l.index('_marks.expect_fire(')]
    lines += [indent+'QA_COUNT.hit("charge_burn_expect_fire")\n',l];continue
   lines.append(l)
  return ''.join(lines)
 return only(s,'func _init','\n\n##',change)
for rev in [2,3]:
 q=Path(f'asc-qa-cratera-r{rev}')
 qa=q/'tests/qa_cpu_series'; qa.mkdir(parents=True,exist_ok=True)
 (qa/'count_probe.gd').write_text(counters)
 # Restore exact original versions from authoritative R2 and integrated R3 (only QA copies written).
 base=Path(f'asc-rondas{rev}')
 versions={}
 for i,f in enumerate(targets):
  p=q/f; original=(base/f).read_text()
  if i==0:s=fire(original,rev)
  elif i==1:s=ball(original,rev)
  elif i==2:s=levels(original)
  else:s=constructors(original,'trail' if i==3 else 'charge_burn')
  s=insert_header(s);assert s!=original
  p.write_text(s)
  source=d/f'R{rev}'/f;source.parent.mkdir(parents=True,exist_ok=True);source.write_text(s)
  versions[f]={'original_sha256':hashlib.sha256(original.encode()).hexdigest(),'instrumented_sha256':hashlib.sha256(s.encode()).hexdigest()}
 panel=(base/'tests/qa_cpu_series/painel.gd').read_text()
 panel=insert_header(panel).replace('var launch := Time.get_ticks_msec()','var launch := Time.get_ticks_msec()\nvar previous_counts: Dictionary = {}',1)
 panel=panel.replace('var before := _state()','var before := _state()\n\tvar counts_before := QA_COUNT.snapshot()',1)
 panel=panel.replace('var delta := _cpu_ticks()-t','var delta := _cpu_ticks()-t\n\tvar counts_after := QA_COUNT.snapshot()',1)
 panel=panel.replace('var after := _state()','''var after := _state()
	print("EXEC_CENSUS ", JSON.stringify({"stage": step, "frames": count,
		"preparation": QA_COUNT.delta(previous_counts, counts_before),
		"measured": QA_COUNT.delta(counts_before, counts_after),
		"before": counts_before, "after": counts_after}))
	previous_counts = counts_after''',1)
 (qa/'painel.gd').write_text(panel)
 (d/f'R{rev}'/'painel.gd.txt').write_text(panel)
 files[f'R{rev}']=versions
(d/'hashes.json').write_text(json.dumps(files,indent=2)+'\n')
