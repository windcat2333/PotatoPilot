extends "res://singletons/cursor_manager.gd"

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")


func _process(delta) -> void:
	._process(delta)
	if PilotSelection.active(self) and not CoopService.is_player_using_gamepad(0) \
		and Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
