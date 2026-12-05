class_name OwnThreads
extends RefCounted
## Contas longas do mundo, em threads só delas. Não vão no WorkerThreadPool: com o desenho em thread
## separada, quem desenha é uma thread de lá, e à espera de serviço ela pega outra tarefa da fila.
## Uma conta de 150 ms ali segura a tela 150 ms.
## Só a thread principal chama daqui. Toda tarefa tem de ser esperada (wait_for) uma vez.

static var _tasks: Dictionary[int, Task] = {}
static var _last_task: int = 0
static var _threads: Array[Thread] = []
## Guarda _waiting e _working, que as threads também mexem.
static var _mutex: Mutex = Mutex.new()
static var _waiting: Array[Task] = []
static var _working: int = 0


static func start(job: Callable) -> int:
	var task: Task = Task.new()
	var needs_thread: bool = false

	_last_task += 1
	_tasks[_last_task] = task
	task.job = job
	_mutex.lock()
	_waiting.append(task)
	needs_thread = _working < _most_threads()
	_working += int(needs_thread)
	_mutex.unlock()

	if needs_thread:
		_join_finished()
		_threads.append(Thread.new())
		_threads[-1].start(_work)

	return _last_task


static func is_done(task: int) -> bool:
	return not _tasks.has(task) or _tasks[task].is_done


static func wait_for(task: int) -> void:
	if not _tasks.has(task):
		return

	_tasks[task].finished.wait()
	_tasks.erase(task)

	if _tasks.is_empty():
		_threads.map(func(thread: Thread) -> void: thread.wait_to_finish())
		_threads.clear()


## Fecha as threads que já acabaram: uma tarefa que ninguém espera (a previsão de uma carga
## desistida) deixava _tasks sem esvaziar, e cada thread nova se somava às velhas sem fim.
static func _join_finished() -> void:
	for index in range(_threads.size() - 1, -1, -1):
		if not _threads[index].is_alive():
			_threads[index].wait_to_finish()
			_threads.remove_at(index)


## Metade do processador: o resto é do jogo, do desenho e da física.
@warning_ignore("integer_division")
static func _most_threads() -> int:
	return maxi(OS.get_processor_count() / 2, 2)


## Cada thread faz o que espera na fila e acaba com ela.
static func _work() -> void:
	var task: Task = _next_task()

	while task != null:
		task.job.call()
		task.is_done = true
		task.finished.post()
		task = _next_task()


static func _next_task() -> Task:
	var task: Task

	_mutex.lock()
	task = _waiting.pop_front()
	_working -= int(task == null)
	_mutex.unlock()

	return task


class Task:
	extends RefCounted
	var job: Callable
	var is_done: bool = false
	var finished: Semaphore = Semaphore.new()
