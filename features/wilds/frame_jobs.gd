class_name FrameJobs
extends RefCounted
## Fila de tarefas curtas feitas aos poucos: a cada quadro run() faz as da frente até passar do
## orçamento (sempre pelo menos uma), para um trabalho pesado não engasgar um quadro só. Tarefa
## pode pôr outras no fim da fila.

## Quanto todas as filas juntas gastam num quadro: numa explosão as das plantas, da cratera, do
## queimado e das copas andam ao mesmo tempo. Com ele gasto, cada fila ainda faz uma tarefa.
const SHARED_BUDGET_USEC: int = 2000

static var _shared_frame: int = -1
static var _shared_spent_usec: int = 0

## Tirar da frente empurra o vetor inteiro: numa explosão são dezenas de milhares de tarefas. A
## fila anda por _next e só se limpa quando acaba.
var _jobs: Array[Callable] = []
var _next: int = 0
## Tarefas de thread que a fila espera sem segurar o quadro.
var _held_for: Array[int] = []


func push(job: Callable) -> void:
	_jobs.append(job)


func is_empty() -> bool:
	return left() == 0


## Quantas tarefas faltam.
func left() -> int:
	return _jobs.size() - _next


## A fila só anda depois que a tarefa task (OwnThreads) acabar.
func hold_for(task: int) -> void:
	_held_for.append(task)


## Faz tarefas da frente até gastar budget_usec microssegundos (pelo menos uma; 0 faz só uma).
func run(budget_usec: int) -> void:
	var started: int = Time.get_ticks_usec()
	var budget: int = mini(budget_usec, shared_left())
	var spent: int = 0

	if is_held():
		return

	_release()

	while not is_empty():
		_run_next()
		spent = Time.get_ticks_usec() - started

		if spent >= budget:
			break

	_shared_spent_usec += spent


## Quanto ainda sobra neste quadro para todas as filas.
static func shared_left() -> int:
	if _shared_frame != Engine.get_process_frames():
		_shared_frame = Engine.get_process_frames()
		_shared_spent_usec = 0

	return maxi(SHARED_BUDGET_USEC - _shared_spent_usec, 0)


## Faz a fila inteira agora (teste, medida e saída da cena).
func flush() -> void:
	while not is_empty():
		_release()
		_run_next()


func is_held() -> bool:
	return not _held_for.all(OwnThreads.is_done)


## Esquece a fila, depois das contas de thread em que ela esperava.
func clear() -> void:
	_release()
	_jobs.clear()
	_next = 0


func _release() -> void:
	for task in _held_for:
		OwnThreads.wait_for(task)

	_held_for.clear()


## Solta a tarefa feita: ela segura o que leva amarrado. A de quem já saiu da cena não é feita.
func _run_next() -> void:
	var job: Callable = _jobs[_next]

	_jobs[_next] = Callable()
	_next += 1

	if is_empty():
		clear()

	if job.is_valid():
		job.call()
