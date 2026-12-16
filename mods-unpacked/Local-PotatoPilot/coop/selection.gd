extends Reference
# Mouse selection and focus routing adapted from boardengineer/botato 0bc7bdc.

static func active(node: Node) -> bool:
	var root = node.get_tree().root
	return root.has_meta("potato_pilot") and root.get_meta("potato_pilot").can_use_controls() \
		and CoopService.has_method("pilot_mixed_roster") and CoopService.call("pilot_mixed_roster")


static func enable_grid(scene) -> void:
	if not active(scene):
		return
	for inventory in scene._get_inventories():
		if inventory == null:
			continue
		inventory.mouse_focus_enabled = true
		for child in inventory.get_children():
			if child is Control:
				child.mouse_filter = Control.MOUSE_FILTER_PASS


static func route(scene: Node, element, pi: int) -> void:
	if active(scene) and pi >= 0 and pi <= 1 and FocusEmulatorSignal.get_player_index(element) < 0:
		FocusEmulatorSignal.set_expected_control(element, pi)


static func banner(scene: Control) -> Label:
	var label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.rect_position = Vector2(16, 8)
	label.add_color_override("font_color", Color(1, 1, 1))
	scene.add_child(label)
	return label
