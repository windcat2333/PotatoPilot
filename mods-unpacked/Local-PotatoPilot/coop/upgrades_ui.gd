extends "res://ui/menus/ingame/upgrades_ui.gd"
# P1 mouse routing adapted from boardengineer/botato 0bc7bdc.

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not PilotSelection.active(self) or CoopService.is_player_using_gamepad(0):
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT):
		return
	if _player_is_choosing.empty() or not _player_is_choosing[0]:
		return
	var container = _get_player_container(0)
	if container == null or not container._button_delay_timer.is_stopped():
		return
	var mouse = get_global_mouse_position()
	if container._upgrades_container.visible:
		if "_reroll_button" in container and _pilot_button_at(container._reroll_button, mouse):
			container._on_RerollButton_pressed()
			get_tree().set_input_as_handled()
			return
		for choice in [container._upgrade_ui_1, container._upgrade_ui_2, container._upgrade_ui_3, container._upgrade_ui_4]:
			if choice != null and choice.upgrade_data != null and _pilot_button_at(choice.button, mouse):
				container._on_choose_button_pressed(choice.upgrade_data)
				get_tree().set_input_as_handled()
				return
	elif container._items_container.visible:
		if _pilot_button_at(container._take_button, mouse):
			container._on_TakeButton_pressed()
			get_tree().set_input_as_handled()
		elif _pilot_button_at(container._discard_button, mouse):
			container._on_DiscardButton_pressed()
			get_tree().set_input_as_handled()


func _pilot_button_at(button, mouse: Vector2) -> bool:
	return button != null and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(mouse)
