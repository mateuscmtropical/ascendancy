from pathlib import Path
from shutil import copyfile
import re
for src,dest in [('eclipse_spell.gd','features/magic/eclipse_spell.gd'),('test_eclipse_spell.gd','tests/unit/test_eclipse_spell.gd'),('reel.gd','tests/shots/eclipse_reel.gd')]:
 copyfile(Path(__file__).parent / (src+'.txt'),dest)
p=Path('features/player/player.tscn')
s=p.read_text()
s=s.replace('[ext_resource', '''[ext_resource type="Script" path="res://features/magic/eclipse_spell.gd" id="blade_spell"]
[ext_resource type="Resource" path="res://features/magic/eclipse.tres" id="blade_stats"]
[ext_resource type="Texture2D" path="res://art/ui/spells/eclipse.svg" id="blade_icon"]
[ext_resource''',1)
s=s.replace('[node name="SpellWheel"', '''[node name="EclipseSpell" type="Node3D" parent="." node_paths=PackedStringArray("aim_from", "model")]
script = ExtResource("blade_spell")
numbers = ExtResource("blade_stats")
aim_from = NodePath("../CharacterModel")
model = NodePath("../CharacterModel")

[node name="SpellWheel"''')
s=re.sub(r'^(spells = .*?)\]$',r'\1, NodePath("../EclipseSpell")]',s,flags=re.M)
s=re.sub(r'^(spell_names = .*?)\)$',r'\1, "")',s,flags=re.M)
s=re.sub(r'^(spell_colors = .*?)\)$',r'\1, 1, 1, 1, 1)',s,flags=re.M)
s=re.sub(r'^(spell_icons = .*?)\]\)$',r'\1, ExtResource("blade_icon")])',s,flags=re.M)
p.write_text(s)
p=Path('features/player/spell_crosshair.gd')
s=p.read_text().replace('var count: int = leveled.call(&"level_count")','var first: int = 2 if leveled is EclipseSpell else 1\n\tvar count: int = leveled.call(&"level_count") - first + 1').replace('var level: int = index + 1','var level: int = index + first')
p.write_text(s)
p=Path('features/player/spell_wheel.gd')
s=p.read_text().replace('if spell is FireballSpell:\n\t\tlevels = FireballLevels.table()', 'if spell is EclipseSpell:\n\t\treturn "Legendary"\n\n\tif spell is FireballSpell:\n\t\tlevels = FireballLevels.table()')
s=re.sub(r'## Sete fatias.*?\n## .*?\n', '',s)
p.write_text(s)
p=Path('tests/unit/test_spell_wheel.gd')
p.write_text(p.read_text().replace('const SLICES: int = 9','const SLICES: int = 10').replace('as quatro grandes e as quatro iniciais.', 'quatro grandes, quatro iniciais e duas armas.'))
p=Path('tests/unit/test_spell_wheel_input.gd')
p.write_text(p.read_text().replace('segunda fatia de nove','segunda fatia de dez').replace('Vector2(0.707, -0.707)','Vector2(0.588, -0.809)'))
