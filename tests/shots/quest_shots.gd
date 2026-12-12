extends Control
## Print da conversa de missão e do rastreador sobre um fundo de chão (tools_src/shot.sh): a
## herbalista oferecendo a dela, com a do fazendeiro (2/5) e a do caçador em andamento no canto.


func _ready() -> void:
	var quest_log: QuestLog = QuestLog.new()
	var dialog: QuestDialog = QuestDialog.new()

	add_child(quest_log)
	dialog.quest_log = quest_log
	add_child(dialog)
	add_child(QuestTracker.new(quest_log))
	quest_log.accept(QuestCatalog.Quest.BOARS)
	quest_log.count_kill(Creature.Species.BOAR)
	quest_log.count_kill(Creature.Species.BOAR)
	quest_log.accept(QuestCatalog.Quest.WOLVES)
	dialog.open_for(QuestCatalog.Quest.SLIMES)
	# O print precisa da árvore andando; a conversa pausaria o jogo.
	get_tree().paused = false
