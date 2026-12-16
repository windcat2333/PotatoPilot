extends Node

const Brain = preload("res://mods-unpacked/Local-PotatoPilot/brain.gd")
const Shopping = preload("res://mods-unpacked/Local-PotatoPilot/shopping.gd")
const Advisor = preload("res://mods-unpacked/Local-PotatoPilot/advisor.gd")
const Observer = preload("res://mods-unpacked/Local-PotatoPilot/observer.gd")
const Slots = preload("res://mods-unpacked/Local-PotatoPilot/coop/slots.gd")
const PLAN = "res://mods-unpacked/Local-PotatoPilot/strategy.json"
const LOG_PATH = "user://potato-pilot.jsonl"
const VERSION = "2.0.1"
const CONFLICTING_MOD = "Pasha-AutoBattler"
const COOP_EXTENSIONS = [
	"coop_service", "run_data", "progress_data", "cursor_manager", "focus_emulator",
	"character_selection", "weapon_selection", "difficulty_selection", "upgrades_ui", "coop_resume"
]
var brain = Brain.new()
var shopping = Shopping.new()
var advisor = Advisor.new()
var observer = Observer.new()
var enabled = false
var observing = false
var conflicting_mod = false
var deadline = 0
var last_scene = 0
var battle_summary = {}
var last_scene_was_battle = false
var strategy_hash = ""
var log_file = File.new()

func _init():
	# During ModLoader initialization is_mod_loaded() does not check is_active.
	var botato = ModLoaderStore.mod_data.get(CONFLICTING_MOD)
	conflicting_mod = botato != null and botato.is_loadable and botato.is_active
	if conflicting_mod:
		return
	var path = ModLoaderMod.get_unpacked_dir() + "Local-PotatoPilot/"
	ModLoaderMod.install_script_extension(path + "movement.gd")
	for script in COOP_EXTENSIONS:
		ModLoaderMod.install_script_extension(path + "coop/%s.gd" % script)
	# The game initializes RunData before loading the base shop script.
	call_deferred("_install_shop_extension", path)

func _install_shop_extension(path):
	if not conflicting_mod and not get_tree().root.has_node("AutobattlerOptions"):
		ModLoaderMod.install_script_extension(path + "coop/base_shop.gd")

func _ready():
	get_tree().root.set_meta("potato_pilot", self)
	add_child(advisor)
	if conflicting_mod or get_tree().root.has_node("AutobattlerOptions"):
		print("[PotatoPilot] Disabled because Botato is active.")
		return
	print("[PotatoPilot] ready (F8 autopilot / F9 observe)")
	if "--potato-pilot" in OS.get_cmdline_args():
		toggle()
	elif "--potato-observe" in OS.get_cmdline_args():
		toggle_observe()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_F8:
			toggle()
		elif event.scancode == KEY_F9:
			toggle_observe()

func toggle_observe():
	if observing:
		stop_observe("manual")
		return
	if conflicting_mod or get_tree().root.has_node("AutobattlerOptions"):
		print("[PotatoPilot] Turn off Botato before observing.")
		return
	if enabled:
		stop("observe")
	observing = true
	observer.start(self, VERSION)
	print("[PotatoPilot] OBSERVE ON")

func stop_observe(reason):
	if not observing:
		return
	observer.stop(reason)
	observing = false
	print("[PotatoPilot] OBSERVE OFF ", reason)

func toggle():
	if enabled:
		stop("manual")
		return
	if conflicting_mod or get_tree().root.has_node("AutobattlerOptions"):
		print("[PotatoPilot] Turn off Botato before enabling PotatoPilot.")
		return
	if not load_plan():
		return
	if observing:
		stop_observe("autopilot")
	# Movement shares this dictionary and reinitializes it when the wave key is absent.
	battle_summary.clear()
	shopping.reset()
	advisor.reset()
	enabled = true
	last_scene = 0
	last_scene_was_battle = false
	deadline = OS.get_ticks_msec() + 450
	print("[PotatoPilot] ON")
	record("enabled", {"version":VERSION, "strategy_sha256":strategy_hash})

func stop(reason):
	record("stop", {"reason":reason})
	enabled = false
	shopping.reset()
	advisor.reset()
	print("[PotatoPilot] OFF ", reason)

func can_use_controls():
	return enabled and not conflicting_mod and not get_tree().paused and not get_tree().root.has_node("AutobattlerOptions")

func controlled_index():
	var mixed = RunData.is_coop_run and CoopService.has_method("pilot_mixed_roster") \
		and CoopService.call("pilot_mixed_roster")
	return Slots.controlled_index(can_use_controls(), get_tree().paused, RunData.is_coop_run, RunData.get_player_count(), mixed)

func controls(player_index):
	return player_index >= 0 and player_index == controlled_index()

func shop_advice(request, cutoff_ms):
	return advisor.advise(request, cutoff_ms)

func load_plan():
	var file = File.new()
	var path = OS.get_executable_path().get_base_dir().plus_file("mods/pilot.json")
	if not file.file_exists(path):
		path = PLAN
	if file.open(path, File.READ) != OK:
		push_error("[PotatoPilot] cannot read " + path)
		return false
	var result = JSON.parse(file.get_as_text())
	file.close()
	if result.error != OK or not brain.configure(result.result):
		push_error("[PotatoPilot] invalid strategy " + path)
		return false
	strategy_hash = JSON.print(result.result, "", true).sha256_text()
	return true

func record(kind, fields):
	var mode = File.READ_WRITE if log_file.file_exists(LOG_PATH) else File.WRITE
	if log_file.open(LOG_PATH, mode) != OK:
		push_error("[PotatoPilot] cannot write event log")
		return
	log_file.seek_end()
	if log_file.get_position() >= 2097152:
		log_file.close()
		if log_file.open(LOG_PATH, File.WRITE) != OK:
			push_error("[PotatoPilot] cannot rotate event log")
			return
	fields["event"] = kind
	fields["ms"] = OS.get_ticks_msec()
	if not fields.has("wave"):
		fields["wave"] = RunData.current_wave
	var pi = fields.get("player_index", controlled_index())
	if pi >= 0 and pi < RunData.get_player_count():
		fields["player_index"] = pi
		if not fields.has("gold"):
			fields["gold"] = RunData.get_player_gold(pi)
	log_file.store_line(JSON.print(fields))
	log_file.close()

func _process(_delta):
	if observing:
		observer.poll(self)
	if not can_use_controls() or OS.get_ticks_msec() < deadline:
		return
	var scene = get_tree().current_scene
	var pi = controlled_index()
	if scene == null or pi < 0:
		return
	deadline = OS.get_ticks_msec() + 60
	if scene.get_instance_id() != last_scene:
		advisor.reset()
		last_scene = scene.get_instance_id()
		if last_scene_was_battle and not battle_summary.empty():
			record("battle_summary", battle_summary.duplicate(true))
		last_scene_was_battle = "_entity_spawner" in scene
		if not load_plan():
			stop("invalid plan")
			return
		record("scene", {"name":scene.name, "strategy_sha256":strategy_hash})
	if scene.has_method("_get_shop_items_container") and scene.has_method("_on_GoButton_pressed"):
		shopping.shop(self, scene, pi)
	elif "_upgrades_ui" in scene and is_instance_valid(scene._upgrades_ui):
		shopping.rewards(self, scene, pi)
