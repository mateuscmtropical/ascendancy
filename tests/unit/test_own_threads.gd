extends GutTest
## As threads das contas longas do mundo (OwnThreads).

const JOBS: int = 60

var _mutex: Mutex = Mutex.new()
var _done: Array[int] = []
var _pool_ids: Array[int] = []


func before_each() -> void:
	_done.clear()
	_pool_ids.clear()


func test_every_job_runs_once_and_no_thread_is_left() -> void:
	var tasks: Array[int] = []

	for job in JOBS:
		tasks.append(OwnThreads.start(_count.bind(job)))

	assert_lte(OwnThreads._threads.size(), OwnThreads._most_threads())
	tasks.map(OwnThreads.wait_for)
	_done.sort()

	assert_eq(_done, Array(range(JOBS), TYPE_INT, &"", null))
	assert_true(tasks.all(OwnThreads.is_done))
	assert_true(OwnThreads._threads.is_empty())
	assert_eq(OwnThreads._working, 0)


## Thread do motor pode ser a que desenha: uma conta longa ali para a tela.
func test_the_engine_threads_are_left_alone() -> void:
	OwnThreads.wait_for(OwnThreads.start(_count.bind(0)))

	assert_eq(_pool_ids, [-1])


func test_waiting_twice_is_harmless() -> void:
	var task: int = OwnThreads.start(_count.bind(0))

	OwnThreads.wait_for(task)
	OwnThreads.wait_for(task)

	assert_eq(_done, [0])


func _count(job: int) -> void:
	OS.delay_msec(2)
	_mutex.lock()
	_done.append(job)
	_pool_ids.append(WorkerThreadPool.get_caller_task_id())
	_mutex.unlock()


## Uma carga desistida deixa a previsão sem ninguém esperar: as threads que acabavam ficavam
## abertas e cada conta nova somava outra, sem fim.
func test_finished_threads_are_closed_even_with_a_task_nobody_waits_for() -> void:
	var forgotten: int = OwnThreads.start(func() -> void: pass)
	var tasks: Array[int] = []

	for round_index in 20:
		var task: int = OwnThreads.start(func() -> void: pass)

		tasks.append(task)
		await wait_process_frames(2)

	assert_lte(OwnThreads._threads.size(), OwnThreads._most_threads() + 1)

	for task in tasks:
		OwnThreads.wait_for(task)

	OwnThreads.wait_for(forgotten)
	assert_eq(OwnThreads._threads.size(), 0)


## is_done diz à thread principal que os dados da tarefa já podem ser lidos: o aviso passa pelo
## mutex, que é a barreira de memória (um bool solto não garante que os dados escritos antes dele
## cheguem a quem o lê).
func test_a_task_is_only_done_once_its_flag_goes_through_the_mutex() -> void:
	var started: Semaphore = Semaphore.new()
	var gate: Semaphore = Semaphore.new()
	var task: int = OwnThreads.start(_hold_until.bind(started, gate))

	started.wait()
	OwnThreads._mutex.lock()
	gate.post()
	OS.delay_msec(50)

	assert_false(OwnThreads.is_done(task), "o aviso espera o mutex")

	OwnThreads._mutex.unlock()
	OwnThreads.wait_for(task)
	assert_true(OwnThreads.is_done(task))


func _hold_until(started: Semaphore, gate: Semaphore) -> void:
	started.post()
	gate.wait()
