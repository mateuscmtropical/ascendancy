class_name TrenchBlade
extends RefCounted
## Um trecho do corte pronto para cavar muitas amostras do chão (WildsScarGround.cut_trench): o que
## é igual para o trecho inteiro (o eixo de lado da lâmina, o plano dela, a grossura da vala, se o
## corte leva a encosta, a largura da parede) sai uma vez aqui, e não a cada amostra. Só guarda; as
## contas são do CutTrench (dug_by), as mesmas de CutTrench.dug_height.

## O trecho e o golpe inteiro de que ele faz parte.
var impact: Impact
var whole: Impact
var side_axis: Vector3
var plane: Plane
## Meia grossura da vala, medida para fora do plano da lâmina.
var slit_band: float
var carves_slope: bool
## Até onde a parede do talho vai para dentro da faixa do golpe inteiro.
var wall_limit: float


func _init(trench_impact: Impact, whole_impact: Impact) -> void:
	impact = trench_impact
	whole = whole_impact
	side_axis = impact.side_axis()
	plane = impact.blade_plane()
	slit_band = CutTrench.slit_band(impact, plane)
	carves_slope = CutTrench.carves_slope(impact)
	wall_limit = CutTrench.wall_limit(whole)
