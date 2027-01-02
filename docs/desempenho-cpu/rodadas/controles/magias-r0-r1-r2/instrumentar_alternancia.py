from pathlib import Path
import re
r=Path.cwd(); versions=[r/n for n in ['asc-r0','asc-rondas','asc-rondas2']];dest=r/'asc-qa-causal';field='features/destruction/fire_front_plan.gd'
parts=[(p/field).read_text() for p in versions]
idx=parts[2].index('func _list()')
head=parts[2][:idx]
out=head+'''static var _qa_variant: int = 0
func _list() -> void:
	match _qa_variant:
		0: _qa0_list()
		1: _qa1_list()
		_: _qa2_list()

'''
for i,s in enumerate(parts):
 s=s[s.index('func _list()'):]
 methods=re.findall(r'^func (\w+)\(',s,re.M)
 for met in sorted(methods,key=len,reverse=True):
  s=re.sub(r'(?<!\w)'+re.escape(met)+r'(?=\()',f'_qa{i}'+met,s)
 out+=s+'\n'
(dest/field).write_text(out)
field='world/wilds_rivers.gd'
parts=[(p/field).read_text() for p in versions]
def find(s):
 a=s.index('func _lock_segments_near(')
 b=s.index('\nfunc ',a+2)
 return a,b,s[a:b].rstrip()
a,b,s=find(parts[2]);s=parts[2][:a]+'''static var _qa_variant: int = 0
func _lock_segments_near(point: Vector2) -> PackedInt32Array:
	if _qa_variant == 0: return _qa0_lock(point)
	return _qa1_lock(point)

'''+find(parts[0])[2].replace('func _lock_segments_near','func _qa0_lock')+'\n\n'+find(parts[2])[2].replace('func _lock_segments_near','func _qa1_lock')+'\n\n'+parts[2][b:]
(dest/field).write_text(s)
d=dest/'tests/qa_cpu_series';p=d/'controle_a.gd';s=p.read_text()
a=s.index('\tfor repetition in 6:');b=s.index('\tget_tree().quit()',a)
s=s[:a]+'''	var exp:=OS.get_environment("ASC_CAUSA")=="1"
	var order:Array[int]=[0,1,2,3,4,4,3,2,1,0,2,3,4,0,1,1,0,4,3,2]
	# R0/R0, R1/R1, R2/R1, R2/R0, R0/R1 de fogo/rios. A/A mantém sempre o código R0.
	for rep in order.size():
		var v:int=order[rep] if exp else 0
		FireFrontPlan._qa_variant=[0,1,2,2,0][v]
		WildsRivers._qa_variant=[0,1,1,0,1][v]
		print("TRATAMENTO ",order[rep]," ",exp," ",rep)
		_run_once(rep)
'''+s[b:]
p.write_text(s)
