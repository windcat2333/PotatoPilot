extends Node

# Interface fixture for the native CoopResume scenes and join sequence.
var _players_to_join = []
var prompted_player = -1
var entered_shop = false


func _ready() -> void:
	_players_to_join = [0, 1]
	_setup_next_player()


func _setup_next_player() -> void:
	if _players_to_join.empty():
		entered_shop = true
		return
	prompted_player = _players_to_join.pop_front()
