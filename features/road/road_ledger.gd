class_name RoadLedger
extends RefCounted
## O que o jogador decidiu nas estradas, em disco, no mesmo arquivo dos chefes (BossLedger.path):
## os encontros decididos que ainda importam e a hora das estradas em que o jogo fechou. O relógio
## do mundo recomeça a cada sessão; o das estradas continua de onde parou, em dias inteiros
## (RoadCalendar.days_before), e o carroceiro salvo ontem ainda está na parada hoje.

const SECTION: String = "roads"
const OUTCOMES: String = "outcomes"
const CLOCK: String = "clock"
const TOLLS: String = "tolls"


## clock: a hora do mundo agora.
static func save(calendar: RoadCalendar, clock: float) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, OUTCOMES, calendar.fresh_outcomes(clock))
	file.set_value(SECTION, CLOCK, calendar.clock_of(clock))
	file.set_value(SECTION, TOLLS, calendar.tolls_beaten)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the roads to %s" % BossLedger.path)


## Põe no calendário o que ficou guardado e adianta os dias dele até depois da última sessão.
static func load_into(calendar: RoadCalendar, clock: float, day_seconds: float) -> void:
	var file: ConfigFile = ConfigFile.new()
	var last: float

	if file.load(BossLedger.path) != OK or not file.has_section_key(SECTION, CLOCK):
		return

	last = file.get_value(SECTION, CLOCK)
	calendar.tolls_beaten = file.get_value(SECTION, TOLLS, 0)
	calendar.outcomes.assign(file.get_value(SECTION, OUTCOMES, {}))
	calendar.days_before = maxf(ceilf((last - clock) / day_seconds), 0.0) * day_seconds
