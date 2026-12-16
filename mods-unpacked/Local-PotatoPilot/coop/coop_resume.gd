extends "res://ui/menus/shop/coop_resume.gd"


func _ready() -> void:
	._ready()
	call_deferred("_pilot_continue_if_roster_restored")


func _pilot_continue_if_roster_restored() -> void:
	var coop = get_node_or_null("/root/CoopService")
	if coop == null or not coop.has_method("pilot_mixed_roster") or not coop.pilot_mixed_roster():
		return
	# MainMenu restores the validated roster before this scene subscribes to join signals.
	_players_to_join.clear()
	_setup_next_player()
