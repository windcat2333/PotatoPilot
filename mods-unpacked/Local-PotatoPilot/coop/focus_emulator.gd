extends "res://ui/menus/global/focus_emulator.gd"

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")


func _input(event: InputEvent) -> void:
	var scene = get_tree().current_scene
	var selecting = scene != null and scene.name in ["CharacterSelection", "WeaponSelection"]
	if selecting and event is InputEventKey:
		if (event.scancode == KEY_F1 or event.scancode == KEY_TAB) and RunData.is_coop_run:
			var root = get_tree().root
			if root.has_meta("potato_pilot") and root.get_meta("potato_pilot").can_use_controls():
				return
	if PilotSelection.active(self) and scene != null and event is InputEventMouse:
		if selecting or scene.name == "DifficultySelection" \
			or scene.has_method("_get_shop_items_container") or "_upgrades_ui" in scene:
			# Mouse handlers and the original controls receive the event unconsumed.
			return
	if selecting and player_index == 1 and PilotSelection.active(self):
		# The base emulator filters by device before it calls _handle_input.
		var original = _device
		_device = CoopService.get_remapped_player_device(0)
		._input(event)
		_device = original
		return
	._input(event)


func _handle_input(event: InputEvent) -> bool:
	if not PilotSelection.active(self):
		return ._handle_input(event)
	var scene = get_tree().current_scene
	if scene == null:
		return ._handle_input(event)
	if scene.name in ["CharacterSelection", "WeaponSelection"]:
		return player_index == CoopService.pilot_selection_slot and ._handle_input(event)
	return false if player_index == 1 else ._handle_input(event)
