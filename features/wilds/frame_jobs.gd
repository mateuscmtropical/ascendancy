class_name FrameJobs
extends RefCounted
## Fila de tarefas curtas feitas aos poucos: a cada quadro run() faz as da frente até passar do
## orçamento (sempre pelo menos uma), para um trabalho pesado não engasgar um quadro só. Tarefa
## pode pôr outras no fim da fila.

var _jobs: Array[Callable] = []


func push(job: Callable) -> void:
	_jobs.append(job)


func is_empty() -> bool:
	return _jobs.is_empty()


## Faz tarefas da frente até gastar budget_usec microssegundos (pelo menos uma; 0 faz só uma).
func run(budget_usec: int) -> void:
	var started: int = Time.get_ticks_usec()

	while not _jobs.is_empty():
		_jobs.pop_front().call()

		if Time.get_ticks_usec() - started >= budget_usec:
			return


## Faz a fila inteira agora (teste, medida e saída da cena).
func flush() -> void:
	while not _jobs.is_empty():
		_jobs.pop_front().call()


func clear() -> void:
	_jobs.clear()
