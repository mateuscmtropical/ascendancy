class_name HeroLedger
extends RefCounted
## O herói em disco, num arquivo ao lado do progresso (BossLedger.path): progress_hero.cfg. Cada
## seção é um dicionário simples (textos, números, listas); quem lê e põe de volta é o HeroKeeper.
## Itens, lugares do corpo e atributos vão pelo nome: a ordem das listas pode mudar sem trocar o que
## é de quem já joga. Sem o arquivo (o progresso de antes dele), o herói começa como sempre.

## Sobe quando o que está escrito deixa de querer dizer o mesmo.
const VERSION: int = 1
const FILE: String = "file"
const HERO: String = "hero"
const BAG: String = "bag"
const STAIN: String = "stain"
const CHESTS: String = "chests"


static func file_path() -> String:
	return BossLedger.path.get_basename() + "_hero.cfg"


## O texto do arquivo com estas seções (nome -> dicionário).
static func text_of(sections: Dictionary[String, Dictionary]) -> String:
	var file: ConfigFile = ConfigFile.new()

	file.set_value(FILE, "version", VERSION)

	for section in sections:
		for key: String in sections[section]:
			file.set_value(section, key, sections[section][key])

	return file.encode_to_text()


## Primeiro ao lado, depois no lugar: fechar o jogo no meio nunca deixa um herói pela metade.
static func write(text: String, path: String) -> void:
	var fresh: String = path + ".new"
	var file: FileAccess = FileAccess.open(fresh, FileAccess.WRITE)
	var is_whole: bool = file != null and file.store_string(text)

	if file != null:
		file.close()

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if not is_whole or DirAccess.rename_absolute(fresh, path) != OK:
		push_error("Could not save the hero to %s" % path)


## As seções guardadas; vazio sem arquivo. O que não se lê, ou é de um jogo mais novo que este, fica
## de lado (.old) em vez de ser escrito por cima.
static func read() -> Dictionary[String, Dictionary]:
	var path: String = file_path()
	var file: ConfigFile = ConfigFile.new()
	var sections: Dictionary[String, Dictionary] = {}

	if not FileAccess.file_exists(path):
		return sections

	if file.load(path) != OK or not _is_known(file.get_value(FILE, "version", 0)):
		push_warning("The saved hero could not be read; it was set aside in %s.old" % path)
		DirAccess.rename_absolute(path, path + ".old")

		return sections

	for section in file.get_sections():
		sections[section] = {}

		for key in file.get_section_keys(section):
			sections[section][key] = file.get_value(section, key)

	return sections


static func _is_known(version: Variant) -> bool:
	return version is int and version >= 1 and version <= VERSION


## O valor de key, se é do mesmo tipo que other; senão, other.
static func pick(section: Dictionary, key: String, other: Variant) -> Variant:
	var kept: Variant = section.get(key)

	return kept if typeof(kept) == typeof(other) else other
