extends SceneTree

const Slots = preload("res://mods-unpacked/Local-PotatoPilot/coop/slots.gd")

class CoopServiceFixture extends Node:
	var mixed = false
	func pilot_mixed_roster() -> bool:
		return mixed

var failures = 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _init():
	check(Slots.controlled_index(true, false, false, 1, false) == 0,
		"enabled solo play still controls player one")
	check(Slots.controlled_index(true, false, true, 1, false) == -1,
		"starting a coop lobby must never entrust the human to solo automation")
	check(Slots.controlled_index(true, false, true, 2, true) == 1,
		"only the explicitly registered second slot may be automated")
	check(Slots.controlled_index(true, false, true, 2, false) == -1,
		"two real players must retain their original controls")
	check(Slots.controlled_index(true, false, true, 3, true) == -1,
		"extra human joining disables the two-player bot mode")
	check(Slots.controlled_index(false, false, true, 2, true) == -1,
		"manual off prevents shopping and movement for the bot")
	check(Slots.controlled_index(true, true, true, 2, true) == -1,
		"pause prevents shopping and movement for the bot")
	var player = {"current_character":"character_well_rounded", "current_level":6, "current_xp":8, "gold":42,
		"weapons":[{"my_id":"weapon_smg"}], "items":[], "active_sets": {"1": 2}}
	var first = {"current_zone":0, "current_wave":7, "current_difficulty":3, "is_endless_run":false,
		"players_data":[player, player.duplicate(true)]}
	var same = JSON.parse(JSON.print(first)).result
	# Native PlayerRunData.deserialize() adds integer keys alongside JSON string keys.
	same.players_data[0].active_sets[1] = 2
	same.players_data[0].weapons[0]["tracked_item_effects"] = {"field": Reference.new()}
	var other = first.duplicate(true)
	other.players_data[1].gold = 0
	var mark = Slots.save_fingerprint(first)
	check(Slots.resume_matches(mark, same, true, 2), "native save/load changes to derived keys or object identities retain the original bot")
	check(not Slots.resume_matches(mark, other, true, 2), "same wave and player count do not identify the same run")
	other = first.duplicate(true)
	other.players_data[1].weapons[0].my_id = "weapon_rock"
	check(not Slots.resume_matches(mark, other, true, 2), "a different weapon roster cannot inherit a bot at the same wave and gold")
	other.players_data[1].weapons[0].erase("my_id")
	check(Slots.save_fingerprint(other).empty(), "a damaged inventory cannot create a usable roster marker")
	check(not Slots.resume_matches(mark, same, false, 2), "a fingerprint can only restore an actual coop run")
	check(not Slots.resume_matches("", same, true, 2), "missing marker must never attach a bot")
	call_deferred("check_resume_scene")


func check_resume_scene() -> void:
	var file = File.new()
	if file.open("res://mods-unpacked/Local-PotatoPilot/coop/coop_resume.gd", File.READ) != OK:
		check(false, "the native resume extension is available")
		finish()
		return
	var script = GDScript.new()
	script.source_code = file.get_as_text().replace("res://ui/menus/shop/coop_resume.gd", "res://tests/fixtures/coop_resume.gd")
	file.close()
	if script.reload() != OK:
		check(false, "the resume extension can load against the native scene interface")
		finish()
		return
	var service = CoopServiceFixture.new()
	service.name = "CoopService"
	root.add_child(service)
	var ordinary = script.new()
	root.add_child(ordinary)
	yield(self, "idle_frame")
	check(not ordinary.entered_shop and ordinary.prompted_player == 0,
		"ordinary coop resume still asks the first human to connect")
	ordinary._setup_next_player()
	check(not ordinary.entered_shop and ordinary.prompted_player == 1,
		"ordinary coop resume still waits for the second human too")
	ordinary.queue_free()
	service.mixed = true
	var mixed = script.new()
	root.add_child(mixed)
	check(not mixed.entered_shop, "a restored mixed roster lets native ready finish before it enters the shop")
	yield(self, "idle_frame")
	check(mixed.entered_shop, "a restored mixed roster enters the shop without waiting for a duplicate device signal")
	finish()


func finish() -> void:
	print("PILOT failures: ", failures)
	quit(failures)
