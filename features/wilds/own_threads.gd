class_name OwnThreads
extends RefCounted
## Contas longas do mundo, cada uma na própria thread. Não vão no WorkerThreadPool: com o desenho
## em thread separada, quem desenha é uma thread de lá, e à espera de serviço ela pega outra tarefa
## da fila. Uma conta de 150 ms ali segura a tela 150 ms.
## Só a thread principal chama daqui. Toda tarefa tem de ser esperada (wait_for) uma vez.

static var _threads: Dictionary[int, Thread] = {}
static var _last_task: int = 0


static func start(job: Callable) -> int:
	var thread: Thread = Thread.new()

	_last_task += 1
	_threads[_last_task] = thread
	thread.start(job)

	return _last_task


static func is_done(task: int) -> bool:
	return not _threads.has(task) or not _threads[task].is_alive()


static func wait_for(task: int) -> void:
	if not _threads.has(task):
		return

	_threads[task].wait_to_finish()
	_threads.erase(task)
