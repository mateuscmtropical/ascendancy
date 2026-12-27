class_name OwnThreads
extends RefCounted
## Contas longas do mundo, em threads só delas. Não vão no WorkerThreadPool: com o desenho em thread
## separada, quem desenha é uma thread de lá, e à espera de serviço ela pega outra tarefa da fila.
## Uma conta de 150 ms ali segura a tela 150 ms.
## Só a thread principal chama daqui. Toda tarefa tem de ser esperada (wait_for) uma vez.

static var _tasks: Dictionary[int, Task] = {}
static var _last_task: int = 0
static var _threads: Array[Thread] = []
## Guarda _waiting, _working e Task.is_done, que as threads também mexem. Quem lê is_done pelo mutex
## enxerga tudo o que a tarefa escreveu antes de marcá-lo (o mutex é a barreira de memória).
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
	var is_finished: bool

	if not _tasks.has(task):
		return true

	_mutex.lock()
	is_finished = _tasks[task].is_done
	_mutex.unlock()

	return is_finished


static func wait_for(task: int) -> void:
	if not _tasks.has(task):
		return

	_tasks[task].finished.wait()
	_tasks.erase(task)

	if _all_tasks_done():
		_threads.map(func(thread: Thread) -> void: thread.wait_to_finish())
		_threads.clear()


static func _all_tasks_done() -> bool:
	var all_done: bool = true

	_mutex.lock()

	for pending: Task in _tasks.values():
		if not pending.is_done:
			all_done = false
			break

	_mutex.unlock()

	return all_done


## Fecha as threads que já acabaram: uma tarefa que ninguém espera (a previsão de uma carga
## desistida) deixava _tasks sem esvaziar, e cada thread nova se somava às velhas sem fim.
static func _join_finished() -> void:
	for index in range(_threads.size() - 1, -1, -1):
		if not _threads[index].is_alive():
			_threads[index].wait_to_finish()
			_threads.remove_at(index)


## Metade do processador, até 4: evita abrir dezenas de threads em CPUs grandes junto ao pool do motor.
@warning_ignore("integer_division")
static func _most_threads() -> int:
	return clampi(OS.get_processor_count() / 2, 2, 4)


## Cada thread faz o que espera na fila e acaba com ela.
static func _work() -> void:
	var task: Task = _next_task()

	while task != null:
		task.job.call()
		_mark_done(task)
		task.finished.post()
		task = _next_task()


static func _mark_done(task: Task) -> void:
	_mutex.lock()
	task.is_done = true
	_mutex.unlock()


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
