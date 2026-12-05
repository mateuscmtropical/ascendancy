class_name SimErrorLog
extends Logger
## Recolhe os erros e avisos do motor durante a simulação (OS.add_logger), agrupados por local e
## texto, com quantas vezes e em que segundo de jogo apareceram a primeira vez.

const MAX_GROUPS: int = 300

## Segundo de jogo atual, atualizado por quem roda a simulação.
var now: float = 0.0

var _groups: Dictionary[String, Dictionary] = {}
var _mutex: Mutex = Mutex.new()


# gdlint: ignore=function-arguments-number
func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var text: String = rationale if not rationale.is_empty() else code
	var key: String = "%s:%d %s" % [file, line, text]

	_mutex.lock()

	if _groups.has(key):
		_groups[key]["count"] += 1
	elif _groups.size() < MAX_GROUPS:
		_groups[key] = {
			"where": "%s:%d (%s)" % [file, line, function],
			"text": text.left(240),
			"is_script_error": error_type == Logger.ERROR_TYPE_SCRIPT,
			"first_time": snappedf(now, 0.1),
			"count": 1,
		}

	_mutex.unlock()


func groups() -> Array[Dictionary]:
	var found: Array[Dictionary] = []

	_mutex.lock()
	found.assign(_groups.values())
	_mutex.unlock()

	return found
