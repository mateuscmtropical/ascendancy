class_name SteadyThread
extends RefCounted
## Uma thread só para uma conta curta de todo quadro (o passo do FireGrid). Fica à espera entre uma
## conta e outra: abrir uma thread por quadro (OwnThreads) custaria mais que a conta, e na fila do
## WorkerThreadPool ela poderia cair na frente de quem desenha.
## Só a thread principal chama daqui.

var _thread: Thread = Thread.new()
var _asked: Semaphore = Semaphore.new()
var _finished: Semaphore = Semaphore.new()
var _job: Callable
var _is_done: bool = true
## Pedida e ainda não esperada (wait).
var _is_asked: bool = false


## Faz job na thread. A conta de antes já tem de ter sido esperada (wait).
func start(job: Callable) -> void:
	if not _thread.is_started():
		_thread.start(_work)

	_job = job
	_is_done = false
	_is_asked = true
	_asked.post()


## A conta pedida ainda está no meio?
func is_busy() -> bool:
	return _is_asked and not _is_done


func wait() -> void:
	if _is_asked:
		_finished.wait()

	_is_asked = false


## Acaba a conta e a thread; um start depois abre outra.
func stop() -> void:
	wait()

	if not _thread.is_started():
		return

	_job = Callable()
	_asked.post()
	_thread.wait_to_finish()


func _work() -> void:
	_asked.wait()

	while _job.is_valid():
		_job.call()
		_is_done = true
		_finished.post()
		_asked.wait()
