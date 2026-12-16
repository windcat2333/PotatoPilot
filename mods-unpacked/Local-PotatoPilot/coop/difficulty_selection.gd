extends "res://ui/menus/run/difficulty_selection/difficulty_selection.gd"

const PilotSelection = preload("res://mods-unpacked/Local-PotatoPilot/coop/selection.gd")


func _ready() -> void:
	._ready()
	PilotSelection.enable_grid(self)
	if PilotSelection.active(self):
		CoopService.pilot_selection_slot = 0


func _process(delta: float) -> void:
	._process(delta)
	if PilotSelection.active(self):
		CoopService.listening_for_inputs = true


func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	PilotSelection.route(self, element, 0)
	._on_element_pressed(element, inventory_player_index)


func _on_element_focused(element: InventoryElement, inventory_player_index: int, displayPanelData: bool = true) -> void:
	PilotSelection.route(self, element, 0)
	._on_element_focused(element, inventory_player_index, displayPanelData)
