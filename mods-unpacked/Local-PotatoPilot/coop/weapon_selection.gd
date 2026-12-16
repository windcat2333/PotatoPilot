extends "res://ui/menus/run/weapon_selection.gd"

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")
var _pilot_banner


func _ready() -> void:
	._ready()
	PilotSelection.enable_grid(self)
	_pilot_banner = PilotSelection.banner(self)


func _process(delta: float) -> void:
	._process(delta)
	var mixed = PilotSelection.active(self)
	_pilot_banner.visible = mixed
	if mixed:
		_pilot_banner.text = "PotatoPilot  |  P2 AI  |  Tab: choose for P%d" % (CoopService.pilot_selection_slot + 1)
		if not _has_player_selected[0] or not _has_player_selected[1]:
			CoopService.listening_for_inputs = true


func _set_base_ui_player_count(count: int, is_coop_run: bool, initialize: bool = false) -> void:
	._set_base_ui_player_count(count, is_coop_run, initialize)
	PilotSelection.enable_grid(self)


func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	PilotSelection.route(self, element, inventory_player_index)
	._on_element_pressed(element, inventory_player_index)


func _on_element_focused(element: InventoryElement, inventory_player_index: int, displayPanelData: bool = true) -> void:
	if PilotSelection.active(self):
		var pi = FocusEmulatorSignal.get_player_index(element)
		if pi < 0:
			pi = inventory_player_index
		if pi >= 0 and pi < _player_weapons.size() and _player_weapons[pi] != null:
			return
		PilotSelection.route(self, element, pi)
	._on_element_focused(element, inventory_player_index, displayPanelData)
