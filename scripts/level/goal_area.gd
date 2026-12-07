# =============================================================================
# GoalArea — финишная зона: вошь добралась до линии роста волос = победа.
#
# ДЛЯ НОВИЧКОВ:
# - Просто зона-триггер. При касании зовёт finish_run(true), а уровень
#   переводит игру на экран Victory.
# =============================================================================

extends Area2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Louse:
		GameState.finish_run(true)
