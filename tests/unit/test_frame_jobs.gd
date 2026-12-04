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


## Na explosão um quadro lento dava mais tempo às filas do seguinte, que ficava mais lento ainda.
func test_a_slow_frame_never_gives_the_queue_more_time() -> void:
	assert_eq(FrameJobs.budget_of(2000, 1.0 / 80.0), 1500)
	assert_eq(FrameJobs.budget_of(2000, 1.0 / 40.0), 1500)
	assert_eq(FrameJobs.budget_of(2000, 1.0 / 120.0), 1000)
