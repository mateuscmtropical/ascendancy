class_name BossBody
extends CreatureBody
## O corpo do chefe (Boss). Com cena própria no BossCatalog (o cavaleiro), veste a cena; sem ela, o
## corpo da espécie ampliado. A vida fica na barra grande embaixo da tela (BossBar), então a
## barrinha e o nome em cima da cabeça nunca aparecem, e o golpe que ele leva não corta o golpe
## dele.

## Cena do corpo próprio, dada antes de build; vazia, o da espécie.
var scene_path: String = ""
## O que veste por cima do corpo da espécie (BossTrappings); vazia, nada.
var trappings_path: String = ""
## O goblin larga o escudo com a cimitarra.
var sheds_shield: bool = false
## Gente de corpo de bandido (BossOutfit): arma, pele, roupa e os clipes do herói por golpe.
var outfit: Dictionary = {}

var _trappings: Array[MeshInstance3D] = []


func build(species: Creature.Species, is_archer: bool) -> void:
	_bar.layers = 0
	_name_tag.layers = 0

	if scene_path.is_empty():
		super(species, is_archer)
		_put_on_trappings()

		return

	_species = species
	_top_off(_build_model(load(scene_path) as PackedScene, species), BANDIT_KILLS)
	_capsule.visible = false
	add_child(_capsule)


## Apanhou: o branco e a marca do golpe, sem o clipe do tranco (ele não larga o golpe que está
## dando).
func show_hit(is_blocked: bool = false, mark: BlowMark = null) -> void:
	_windup_seconds = maxf(_windup_seconds, FLASH_SECONDS)
	super(is_blocked, mark)


## Chefe não é empurrado: só o corpo acusa o golpe.
func slid(push: Vector3) -> Vector3:
	_flinch((get_parent() as Node3D).global_basis.inverse() * push)

	return Vector3.ZERO


## Toca o clipe do golpe; quem não o tem estica o ataque da espécie até windup segundos.
func perform(clip: StringName, windup: float) -> void:
	if BossOutfit.strike(self, _animation_player, clip, 0, windup):
		return

	if _animation_player != null and _animation_player.has_animation(clip):
		_play_once(clip)

		return

	_play_once(ATTACK_CLIP, CreatureStats.WINDUP_BY_SPECIES[_species] / windup)


## O próximo acerto de um golpe sem clipe próprio, daqui a windup segundos: o ataque da espécie de
## novo (sem isso o segundo acerto chegava sem gesto nenhum, revisão de 20/12).
func warn_again(clip: StringName, windup: float, strike: int) -> void:
	if BossOutfit.strike(self, _animation_player, clip, strike, windup):
		return

	if _animation_player != null and not _animation_player.has_animation(clip):
		_play_once(ATTACK_CLIP, CreatureStats.WINDUP_BY_SPECIES[_species] / maxf(windup, 0.1))


## Fica numa pose até o próximo golpe (o cavaleiro ajoelhado à espera); quem não a tem fica parado.
func rest(clip: StringName) -> void:
	_play_once(clip)


## Larga o clipe de uma vez que estiver tocando: volta ao passo.
func settle() -> void:
	_is_busy = false


## Altura do salto agora, em metros do mundo.
func hop(height: float) -> void:
	_lift.position.y = height / scale.y


## A lâmina risca o ar (só o modelo que sabe).
func cut(is_cutting: bool) -> void:
	if _model != null and _model.has_method(&"cut"):
		_model.call(&"cut", is_cutting)


## Segunda fase: o modelo acende.
func kindle() -> void:
	if _model != null and _model.has_method(&"kindle"):
		_model.call(&"kindle")

	BossTrappings.kindle(_trappings)


## As peças entram nas malhas do corpo: piscam no golpe e somem com ele.
func _put_on_trappings() -> void:
	if trappings_path.is_empty():
		return

	if _species == Creature.Species.GOBLIN:
		BossTrappings.disarm(_model, sheds_shield)

	_trappings = BossTrappings.dress(_model, load(trappings_path) as PackedScene)
	_meshes.append_array(_trappings)

	if not outfit.is_empty():
		_meshes.append_array(BossOutfit.fit(_model, outfit, _trappings))
