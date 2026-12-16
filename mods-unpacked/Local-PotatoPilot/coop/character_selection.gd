extends "res://ui/menus/run/character_selection.gd"

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")
var _pilot_banner


func _ready() -> void:
	._ready()
	_pilot_banner = PilotSelection.banner(self)


func _process(delta: float) -> void:
	._process(delta)
	if _pilot_banner == null:
		return
	var root = get_tree().root
	var pilot = root.get_meta("potato_pilot") if root.has_meta("potato_pilot") else null
	_pilot_banner.visible = RunData.is_coop_run and pilot != null and pilot.can_use_controls()
	if _pilot_banner.visible:
		if CoopService.pilot_mixed_roster():
			_pilot_banner.text = "PotatoPilot  |  P2 AI  |  Tab: choose for P%d" % (CoopService.pilot_selection_slot + 1)
		elif CoopService.connected_players.size() == 1:
			_pilot_banner.text = "PotatoPilot  |  F1: add P2 AI"
		else:
			_pilot_banner.text = ""


func _set_base_ui_player_count(count: int, is_coop_run: bool, initialize: bool = false) -> void:
	._set_base_ui_player_count(count, is_coop_run, initialize)
	PilotSelection.enable_grid(self)


func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	PilotSelection.route(self, element, CoopService.pilot_selection_slot)
	._on_element_pressed(element, inventory_player_index)


func _on_element_focused(element: InventoryElement, inventory_player_index: int, displayPanelData: bool = true) -> void:
	if PilotSelection.active(self):
		var pi = FocusEmulatorSignal.get_player_index(element)
		if pi < 0:
			pi = CoopService.pilot_selection_slot
		if pi < _player_characters.size() and _player_characters[pi] != null:
			return
		PilotSelection.route(self, element, pi)
	._on_element_focused(element, inventory_player_index, displayPanelData)
