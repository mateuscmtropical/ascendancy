extends GutTest
## A fila de tarefas por quadro (FrameJobs): ordem, tarefas que criam tarefas e donos que sumiram.

const BUSY_JOBS: int = 20
const BUSY_USEC: int = 500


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


## Numa explosão as filas das plantas, da cratera e do queimado gastavam cada uma o seu orçamento
## no mesmo quadro (5 ms somados).
func test_all_the_queues_of_a_frame_share_one_budget() -> void:
	var first: FrameJobs = _busy_queue()
	var second: FrameJobs = _busy_queue()

	await get_tree().process_frame
	first.run(FrameJobs.SHARED_BUDGET_USEC)
	assert_eq(FrameJobs.shared_left(), 0, "a primeira gastou o quadro")

	second.run(FrameJobs.SHARED_BUDGET_USEC)
	assert_eq(second.left(), BUSY_JOBS - 1, "a outra ainda anda, uma tarefa por quadro")

	await get_tree().process_frame
	assert_eq(FrameJobs.shared_left(), FrameJobs.SHARED_BUDGET_USEC, "quadro novo, orçamento novo")


func _busy_queue() -> FrameJobs:
	var jobs: FrameJobs = FrameJobs.new()

	for _job in BUSY_JOBS:
		jobs.push(OS.delay_usec.bind(BUSY_USEC))

	return jobs
