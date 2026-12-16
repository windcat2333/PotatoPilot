extends "res://singletons/coop_service.gd"
# F1 join and save hooks adapted from boardengineer/botato 0bc7bdc. See LICENSE-Botato.txt.

const PilotSlots = preload("res://mods-unpacked/Local-PotatoPilot/coop/slots.gd")
const PILOT_DEVICE = 31
var pilot_bot_joined = false
var pilot_selection_slot = 0


func pilot_mixed_roster() -> bool:
	return RunData.is_coop_run and pilot_bot_joined and _pilot_has_bot_device()


func _pilot_has_bot_device() -> bool:
	return connected_players.size() == 2 and connected_players[1][0] == PILOT_DEVICE \
		and connected_players[1][1] == PlayerType.KEYBOARD_AND_MOUSE


func clear_coop_players() -> void:
	pilot_bot_joined = false
	pilot_selection_slot = 0
	.clear_coop_players()


func _input(event: InputEvent) -> void:
	var pilot = get_tree().root.get_meta("potato_pilot") if get_tree().root.has_meta("potato_pilot") else null
	var scene = get_tree().current_scene
	if pilot != null and pilot.can_use_controls() and scene != null and event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_F1 and scene.name == "CharacterSelection" \
			and RunData.is_coop_run and connected_players.size() == 1 and connection_progress.empty():
			pilot_bot_joined = true
			_add_player(PILOT_DEVICE, PlayerType.KEYBOARD_AND_MOUSE)
			if not pilot_mixed_roster():
				pilot_bot_joined = false
				push_error("[PotatoPilot] P2 bot slot did not join.")
				return
			pilot.record("coop_join", {"player_index":1})
			get_tree().set_input_as_handled()
			return
		if event.scancode == KEY_TAB and pilot_mixed_roster() and scene.name in ["CharacterSelection", "WeaponSelection"]:
			pilot_selection_slot = 1 - pilot_selection_slot
			var inventories = scene._get_inventories()
			var inventory = inventories[min(pilot_selection_slot, inventories.size() - 1)] if not inventories.empty() else null
			if inventory != null and inventory.get_child_count() > 0:
				Utils.focus_player_control(inventory.get_child(0), pilot_selection_slot)
			get_tree().set_input_as_handled()
			return
	._input(event)


func _pilot_marker_path() -> String:
	return ProgressData.SAVE_DIR.plus_file("potato-pilot-coop-%d.cfg" % ProgressData.current_profile_id)


func pilot_save_roster(state: Dictionary) -> void:
	var cfg = ConfigFile.new()
	var fingerprint = ""
	if pilot_mixed_roster() and state.get("has_run_state", false):
		# PlayerRunData and inventory are runtime objects. Hash their saved representation.
		fingerprint = PilotSlots.save_fingerprint(ProgressDataLoaderV3.new().serialize_run_state(state))
	var path = _pilot_marker_path()
	var file = File.new()
	if fingerprint.empty() and not file.file_exists(path):
		return
	cfg.set_value("run", "fingerprint", fingerprint)
	if not fingerprint.empty():
		cfg.set_value("run", "human_device", connected_players[0])
	var error = cfg.save(path)
	if error != OK:
		push_error("[PotatoPilot] could not write coop roster, error %s" % error)


func pilot_restore_roster(serialized: Dictionary) -> void:
	pilot_bot_joined = false
	pilot_selection_slot = 0
	var cfg = ConfigFile.new()
	if cfg.load(_pilot_marker_path()) != OK or not PilotSlots.resume_matches(
		str(cfg.get_value("run", "fingerprint", "")), serialized, RunData.is_coop_run, RunData.get_player_count()):
		return
	var human = cfg.get_value("run", "human_device", [])
	if connected_players.empty():
		if not human is Array or human.size() != 2 or human[0] == PILOT_DEVICE:
			push_warning("[PotatoPilot] Saved P1 device is invalid. Bot slot was left inactive.")
			return
		var raw_device = 0 if human[0] == GAMEPAD_REMAPPED_DEVICE_ID else human[0]
		if human[1] != PlayerType.KEYBOARD_AND_MOUSE and not raw_device in Input.get_connected_joypads():
			push_warning("[PotatoPilot] P1 device is missing. Bot slot was left inactive.")
			return
		connected_players.push_back(human)
	if connected_players.size() == 1:
		connected_players.push_back([PILOT_DEVICE, PlayerType.KEYBOARD_AND_MOUSE])
	pilot_bot_joined = _pilot_has_bot_device()
	if pilot_bot_joined:
		emit_signal("connected_players_updated", connected_players)
		var root = get_tree().root
		if root.has_meta("potato_pilot"):
			root.get_meta("potato_pilot").record("coop_resume", {"player_index":1})
