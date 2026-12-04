class_name FrameJobs
extends RefCounted
## Fila de tarefas curtas feitas aos poucos: a cada quadro run() faz as da frente até passar do
## orçamento (sempre pelo menos uma), para um trabalho pesado não engasgar um quadro só. Tarefa
## pode pôr outras no fim da fila.

## O quadro para o qual os orçamentos são escritos (60 por segundo).
const REFERENCE_SECONDS: float = 1.0 / 60.0
## O quadro da meta (80 por segundo). Daí para cima a fila não gasta mais: com a parte crescendo
## junto, um quadro lento deixava o seguinte mais lento ainda.
const LONGEST_SECONDS: float = 1.0 / 80.0

## Tirar da frente empurra o vetor inteiro: numa explosão são dezenas de milhares de tarefas. A
## fila anda por _next e só se limpa quando acaba.
var _jobs: Array[Callable] = []
var _next: int = 0
## Tarefas de thread que a fila espera sem segurar o quadro.
var _held_for: Array[int] = []


func push(job: Callable) -> void:
	_jobs.append(job)


func is_empty() -> bool:
	return _next >= _jobs.size()


## A fila só anda depois que a tarefa task (OwnThreads) acabar.
func hold_for(task: int) -> void:
	_held_for.append(task)


## Quanto de budget (o de um quadro de REFERENCE_SECONDS) cabe a um quadro de delta segundos: o
## mais curto faz a parte dele, e o trabalho leva o mesmo tempo de relógio com qualquer fps.
static func share_of(budget: int, delta: float) -> int:
	return ceili(budget * minf(delta / REFERENCE_SECONDS, 1.0))


## Quantos microssegundos de budget_usec (o de um quadro de REFERENCE_SECONDS) uma fila gasta num
## quadro de delta segundos.
static func budget_of(budget_usec: int, delta: float) -> int:
	return share_of(budget_usec, minf(delta, LONGEST_SECONDS))


## Faz tarefas da frente até gastar budget_usec microssegundos (pelo menos uma; 0 faz só uma).
func run(budget_usec: int) -> void:
	var started: int = Time.get_ticks_usec()

	if is_held():
		return

	_release()

	while not is_empty():
		_run_next()

		if Time.get_ticks_usec() - started >= budget_usec:
			return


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
