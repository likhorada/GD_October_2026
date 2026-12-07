# =============================================================================
# Checkpoint — зона-чекпоинт: при касании вша запоминает место возрождения.
#
# ДЛЯ НОВИЧКОВ:
# - Area2D на слое Trigger (5) смотрит на Player (маска 1).
# - После смерти вошь возрождается здесь с полными жизнями (см. Louse).
# =============================================================================

extends Area2D

@export var checkpoint_id: String = "cp"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Louse:
		GameState.set_checkpoint(checkpoint_id, global_position)
