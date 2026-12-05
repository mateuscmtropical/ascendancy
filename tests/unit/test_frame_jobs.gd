extends GutTest
## A fila de tarefas por quadro (FrameJobs): ordem, tarefas que criam tarefas e donos que sumiram.


## Um chão de cratera juntado a outro deixava na fila o acerto das plantas dele: erro por quadro.
func test_the_job_queue_skips_what_left_the_scene() -> void:
	var queue: FrameJobs = FrameJobs.new()
	var gone: Node = Node.new()

	queue.push(gone.get_child_count)
	gone.free()
	queue.flush()

	assert_true(queue.is_empty())
	assert_engine_error_count(0)


func test_the_job_queue_keeps_its_order_and_takes_jobs_from_jobs() -> void:
	var jobs: FrameJobs = FrameJobs.new()
	var done: Array[int] = []

	jobs.push(done.append.bind(1))
	jobs.push(jobs.push.bind(done.append.bind(3)))
	jobs.push(done.append.bind(2))
	jobs.run(0)
	assert_eq(done, [1] as Array[int], "sem orçamento faz só uma")

	jobs.flush()
	assert_eq(done, [1, 2, 3] as Array[int])
	assert_true(jobs.is_empty())


## Orçamento fixo por quadro fazia o dobro do trabalho por segundo a 120 fps, e nenhum quadro do
## estouro ficava mais leve por mais rápido que o jogo rodasse.
func test_a_short_frame_gets_its_share_of_the_budget() -> void:
	assert_eq(FrameJobs.share_of(2000, 1.0 / 60.0), 2000)
	assert_eq(FrameJobs.share_of(2000, 1.0 / 120.0), 1000)
	assert_eq(FrameJobs.share_of(2000, 1.0 / 20.0), 2000, "quadro longo não ganha mais")
	assert_eq(FrameJobs.share_of(24, 0.0001), 1, "sempre anda")


## O corte de duas árvores no mesmo quadro: a segunda tarefa partia a primeira árvore antes de a
## thread acabar de fatiá-la (a fila só olhava a espera antes de começar o quadro).
func test_a_job_that_waits_for_a_thread_stops_the_frame() -> void:
	var jobs: FrameJobs = FrameJobs.new()
	var slow: Callable = func() -> void: OS.delay_msec(80)
	var done: Array[String] = []
	# A lambda guarda cópia das variáveis simples: a tarefa vai numa lista.
	var tasks: Array[int] = []

	jobs.push(
		func() -> void:
			tasks.append(OwnThreads.start(slow))
			jobs.hold_for(tasks[0])
			done.append("cut")
	)
	jobs.push(func() -> void: done.append("part, needs the slice"))
	jobs.run(1000000)

	assert_eq(done, ["cut"] as Array[String], "the next job waits for the thread")

	OwnThreads.wait_for(tasks[0])
	jobs.run(1000000)
	assert_eq(done.size(), 2)
