extends "res://ui/menus/shop/base_shop.gd"
# P1 mouse routing adapted from boardengineer/botato 0bc7bdc.

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")


func _input(event: InputEvent) -> void:
	if not PilotSelection.active(self) or not has_method("_get_coop_player_container") \
		or CoopService.is_player_using_gamepad(0):
		._input(event)
		return
	if _pilot_human_mouse(event):
		get_tree().set_input_as_handled()
		return
	._input(event)


func _pilot_human_mouse(event: InputEvent) -> bool:
	if _player_pressed_go_button.empty() or _player_pressed_go_button[0]:
		return false
	var popup = _get_item_popup(0)
	if popup != null and popup._cancel_button != null and popup._cancel_button.is_visible_in_tree():
		return false
	var shelf = _get_shop_items_container(0)
	if shelf == null:
		return false
	var mouse = get_global_mouse_position()
	for item in shelf._shop_items:
		if item == null or not item.active or not item.is_visible_in_tree() or not item.get_global_rect().has_point(mouse):
			continue
		if event is InputEventMouseMotion:
			if _focused_shop_item.empty() or _focused_shop_item[0] != item:
				item.focus_buy_button()
			return false
		if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("ui_select"):
			if item.item_data != null and item.item_data.is_lockable \
				and not RunData.get_player_effect_bool(Keys.disable_item_locking_hash, 0):
				item.change_lock_status(not item.locked)
				return true
		if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
			if _pilot_button_at(item._lock_button, mouse):
				item.change_lock_status(not item.locked)
				return true
			if _pilot_button_at(item._button, mouse):
				shelf.on_shop_item_buy_button_pressed(item)
				return true
		return false
	if not (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT):
		return false
	if _pilot_button_at(_get_reroll_button(0), mouse):
		_on_RerollButton_pressed(0)
		return true
	if _pilot_button_at(_get_go_button(0), mouse):
		_on_GoButton_pressed(0)
		return true
	return false


func _pilot_button_at(button, mouse: Vector2) -> bool:
	return button != null and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(mouse)
