extends Reference
# Read-only observer for manual play: logs per-wave combat stats and shop state/actions.
# It never steers, buys or clicks anything; the player keeps full control.

const LOG_PATH = "user://potato-observer.jsonl"
const LOG_LIMIT = 2097152
const SAMPLE_SECONDS = 1.0
const POLL_MS = 100
const Economy = preload("res://mods-unpacked/Local-PotatoPilot/economy.gd")
const UPGRADE_CHOICES = ["_upgrade_ui_1", "_upgrade_ui_2", "_upgrade_ui_3", "_upgrade_ui_4"]

var active = false
var pilot = null
var log_file = File.new()
var run = null
var keys = null
var utils = null
var battles = {}
var shops = {}
var last_scene = 0
var last_poll_ms = 0
var upgrade_offer_sig = {}
var hooked_panels = {}


func start(pilot_node, version):
	pilot = pilot_node
	active = true
	battles.clear()
	shops.clear()
	upgrade_offer_sig.clear()
	hooked_panels.clear()
	last_scene = 0
	last_poll_ms = 0
	_services()
	record("observe_start", {"version":version})


func stop(reason):
	if active:
		for pi in battles.keys():
			_finish_battle(pi)
		for pi in shops.keys():
			_finish_shop(pi)
		record("observe_stop", {"reason":reason})
	active = false
	battles.clear()
	shops.clear()
	upgrade_offer_sig.clear()


func _services():
	if pilot == null or not is_instance_valid(pilot):
		return
	var root = pilot.get_tree().root
	if run == null or not is_instance_valid(run):
		run = root.get_node_or_null("RunData")
	if keys == null or not is_instance_valid(keys):
		keys = root.get_node_or_null("Keys")
	if utils == null or not is_instance_valid(utils):
		utils = root.get_node_or_null("Utils")


func record(kind, fields):
	fields["event"] = kind
	fields["ms"] = OS.get_ticks_msec()
	if not fields.has("wave") and run != null and is_instance_valid(run):
		fields["wave"] = run.current_wave
	var mode = File.READ_WRITE if log_file.file_exists(LOG_PATH) else File.WRITE
	if log_file.open(LOG_PATH, mode) != OK:
		return
	log_file.seek_end()
	if log_file.get_position() >= LOG_LIMIT:
		log_file.close()
		if log_file.open(LOG_PATH, File.WRITE) != OK:
			return
	log_file.store_line(JSON.print(fields))
	log_file.close()


func _stat(key, pi):
	if run == null or keys == null or utils == null:
		return 0.0
	var stat_hash = keys.generate_hash(key)
	return utils.get_stat(stat_hash, pi) if run.get_player_effects(pi).has(stat_hash) else 0.0


func _stats(pi):
	var result = {}
	for key in Economy.STAT_KEYS:
		result[key] = _stat(key, pi)
	return result


func _character_id(pi):
	if run == null:
		return ""
	var character = run.get_player_character(pi)
	return character.my_id if character != null else ""


func _weapon_ids(pi):
	var result = []
	if run == null:
		return result
	for weapon in run.get_player_weapons_ref(pi):
		if is_instance_valid(weapon):
			result.append(weapon.my_id)
	return result


func _weapon_details(pi):
	var result = []
	if run == null:
		return result
	for weapon in run.get_player_weapons_ref(pi):
		if not is_instance_valid(weapon):
			continue
		var sets = []
		if "sets" in weapon and weapon.sets is Array:
			for weapon_set in weapon.sets:
				if is_instance_valid(weapon_set) and "my_id" in weapon_set:
					sets.append(weapon_set.my_id)
		result.append({"id":weapon.my_id, "family":weapon.get("weapon_id"), "sets":sets, "tier":weapon.get("tier")})
	return result


func _item_ids(pi):
	var result = []
	if run == null:
		return result
	for item in run.get_player_items(pi):
		if is_instance_valid(item):
			result.append(item.my_id)
	return result


# Called from movement.gd for every player every physics frame while observing.
func on_player_tick(player, main):
	if not active or player == null or main == null:
		return
	if run == null or not is_instance_valid(run):
		_services()
	if run == null or not is_instance_valid(run):
		return
	var pi = player.player_index
	var now = OS.get_ticks_msec()
	var in_battle = ("_entity_spawner" in main) and main._entity_spawner != null \
		and ("_wave_timer" in main) and main._wave_timer != null and not main._wave_timer.is_stopped()
	if not in_battle:
		if battles.has(pi):
			_finish_battle(pi, player)
		return
	var wave = run.current_wave
	if not battles.has(pi) or battles[pi].wave != wave or battles[pi].scene_id != main.get_instance_id():
		_start_battle(pi, player, main, wave, now)
	var s = battles[pi]
	var hp = float(player.current_stats.health)
	var max_hp = float(player.max_stats.health)
	s.hp = hp
	s.max_hp = max_hp
	s.min_hp = min(s.min_hp, hp)
	var healed = float(player.get("_total_healed_this_wave")) if "_total_healed_this_wave" in player else 0.0
	if healed < s.last_healed:
		s.start_healed = healed
	s.last_healed = healed
	s.healing = max(0.0, healed - s.start_healed)
	var gold = run.get_player_gold(pi)
	if gold > s.last_gold:
		s.collected += gold - s.last_gold
	s.last_gold = gold
	var dt = 0.0
	if s.last_ms > 0:
		dt = clamp((now - s.last_ms) / 1000.0, 0.0, 0.25)
	s.last_ms = now
	s.duration += dt
	if hp < max_hp:
		s.injured_seconds += dt
	if s.duration >= 5.0 and (s.last_sample_ms == 0 or now - s.last_sample_ms >= int(SAMPLE_SECONDS * 1000.0)):
		s.last_sample_ms = now
		_sample_pressure(main, s, player)


func _start_battle(pi, player, main, wave, now):
	var hp = float(player.current_stats.health)
	var max_hp = float(player.max_stats.health)
	var healed = float(player.get("_total_healed_this_wave")) if "_total_healed_this_wave" in player else 0.0
	battles[pi] = {
		"wave":wave, "scene_id":main.get_instance_id(), "hp":hp, "max_hp":max_hp, "min_hp":hp,
		"damage":0.0, "max_hit":0.0, "healing":0.0, "duration":0.0, "injured_seconds":0.0,
		"collected":0, "last_gold":run.get_player_gold(pi), "start_healed":healed, "last_healed":healed,
		"last_ms":now, "last_sample_ms":0, "threats":0, "max_threats":0, "death_source":null,
		"clear_surplus":false,
		"enemy_pressure":{"samples":0, "low_samples":0, "decreasing_samples":0, "peak_alive":0,
			"peak_nearby":0, "last_alive":0, "last_nearby":0, "boss_alive":false, "seconds_left":0.0},
		"level_start":run.get_player_level(pi), "start_gold":run.get_player_gold(pi),
		"armor_multiplier":run.get_armor_coef(player.current_stats.armor)
	}
	if not player.is_connected("took_damage", self, "_on_took_damage"):
		player.connect("took_damage", self, "_on_took_damage")
	record("wave_start", {"player_index":pi, "wave":wave, "hp":hp, "max_hp":max_hp, "gold":run.get_player_gold(pi),
		"level":run.get_player_level(pi), "character":_character_id(pi), "weapons":_weapon_details(pi),
		"items_count":run.get_player_items(pi).size(), "stats":_stats(pi)})


func _on_took_damage(player, value, _knockback, _crit, dodged, protected, _armor, args, _type, _one_shot):
	if not active or not is_instance_valid(player):
		return
	var pi = player.player_index
	if not battles.has(pi):
		return
	if dodged or protected or value <= 0:
		return
	var s = battles[pi]
	s.damage += value
	s.max_hit = max(s.max_hit, value)
	var hp = max(0.0, player.current_stats.health)
	s.hp = hp
	s.min_hp = min(s.min_hp, hp)
	if player.dead or hp == 0:
		var source = args.hitbox.get_parent() if args != null and "hitbox" in args and is_instance_valid(args.hitbox) else null
		s.death_source = "unknown"
		if is_instance_valid(source):
			s.death_source = source.filename.get_file().get_basename() if source.filename != "" else str(source.name)


func _sample_pressure(main, s, player):
	var spawner = main._entity_spawner
	var pos = player.position
	var alive = 0
	var nearby = 0
	var close = 0
	var boss_alive = false
	for unit in spawner.enemies + spawner.bosses:
		if not is_instance_valid(unit) or unit.dead or unit.is_loot:
			continue
		alive += 1
		var distance = unit.position.distance_squared_to(pos)
		if distance <= 90000:
			nearby += 1
		if distance <= 640000:
			close += 1
		if unit in spawner.bosses:
			boss_alive = true
	s.threats = close
	s.max_threats = max(s.max_threats, close)
	if pilot != null and is_instance_valid(pilot) and pilot.brain != null:
		pilot.brain.survival.record_enemy_pressure(s, alive, nearby, boss_alive, float(main._wave_timer.time_left))


func _finish_battle(pi, player = null):
	if not battles.has(pi):
		return
	var s = battles[pi]
	battles.erase(pi)
	if player != null and is_instance_valid(player):
		if player.is_connected("took_damage", self, "_on_took_damage"):
			player.disconnect("took_damage", self, "_on_took_damage")
		if "_total_healed_this_wave" in player:
			s.healing = max(0.0, float(player._total_healed_this_wave) - s.start_healed)
	record("battle_summary", {"player_index":pi, "wave":s.wave, "hp":s.hp, "max_hp":s.max_hp, "min_hp":s.min_hp,
		"damage":s.damage, "max_hit":s.max_hit, "healing":s.healing, "duration":s.duration,
		"injured_seconds":s.injured_seconds, "threats":s.threats, "max_threats":s.max_threats,
		"collected_materials":s.collected, "clear_surplus":s.clear_surplus, "death_source":s.death_source,
		"enemy_pressure":s.enemy_pressure, "armor_multiplier":s.armor_multiplier,
		"damage_per_second":s.damage / max(1.0, s.duration),
		"healing_per_second":s.healing / max(1.0, s.injured_seconds),
		"level":run.get_player_level(pi) if run != null and is_instance_valid(run) else 0,
		"gold":run.get_player_gold(pi) if run != null and is_instance_valid(run) else 0, "weapons":_weapon_ids(pi)})


# Called from mod_main._process while observing.
func poll(pilot_node):
	if not active:
		return
	pilot = pilot_node
	_services()
	var now = OS.get_ticks_msec()
	if last_poll_ms > 0 and now - last_poll_ms < POLL_MS:
		return
	last_poll_ms = now
	var scene = pilot.get_tree().current_scene
	if scene == null or run == null or not is_instance_valid(run):
		return
	var sid = scene.get_instance_id()
	if sid != last_scene:
		if last_scene != 0:
			for pi in shops.keys():
				_finish_shop(pi)
		last_scene = sid
		record("scene", {"name":scene.name})
	for pi in battles.keys():
		if battles[pi].scene_id != sid:
			_finish_battle(pi)
	if scene.has_method("_get_shop_items_container") and scene.get("_reroll_price") is Array \
		and scene.get("_reroll_count") is Array:
		_poll_shop(scene)
	if "_upgrades_ui" in scene and is_instance_valid(scene._upgrades_ui):
		_poll_upgrades(scene)
	else:
		upgrade_offer_sig.clear()


func _shop_cards(shelf):
	var result = []
	if shelf == null or not ("_shop_items" in shelf) or not shelf._shop_items is Array:
		return result
	for slot in range(shelf._shop_items.size()):
		var card = shelf._shop_items[slot]
		if not is_instance_valid(card) or card.get("active") != true or not is_instance_valid(card.get("item_data")):
			continue
		var data = card.item_data
		if not ("my_id" in data):
			continue
		var price = card.get("value")
		if typeof(price) == TYPE_REAL and price == floor(price):
			price = int(price)
		result.append({"slot":slot, "id":data.my_id, "price":price, "tier":data.get("tier"), "locked":card.get("locked") == true})
	return result


func _shop_view(scene, pi):
	var shelf = scene._get_shop_items_container(pi)
	if shelf == null:
		return {}
	var gold = run.get_player_gold(pi)
	if typeof(gold) == TYPE_REAL and gold == floor(gold):
		gold = int(gold)
	return {"gold":gold, "reroll_price":scene._reroll_price[pi], "reroll_count":scene._reroll_count[pi],
		"cards":_shop_cards(shelf), "weapons":_weapon_ids(pi), "level":int(run.get_player_level(pi)),
		"items_count":run.get_player_items(pi).size()}


static func shop_change(prev, cur):
	var prev_cards = {}
	var cur_cards = {}
	for card in prev.get("cards", []):
		prev_cards[int(card.get("slot", -1))] = card
	for card in cur.get("cards", []):
		cur_cards[int(card.get("slot", -1))] = card
	var removed = []
	var added = []
	var lock_changes = []
	for slot in prev_cards.keys():
		var a = prev_cards[slot]
		if cur_cards.has(slot):
			var b = cur_cards[slot]
			if a.get("id") != b.get("id"):
				removed.append(a)
				added.append(b)
			elif bool(a.get("locked")) != bool(b.get("locked")):
				lock_changes.append({"slot":slot, "id":b.get("id"), "locked":bool(b.get("locked"))})
		else:
			removed.append(a)
	for slot in cur_cards.keys():
		if not prev_cards.has(slot):
			added.append(cur_cards[slot])
	var gold_delta = int(cur.get("gold", 0)) - int(prev.get("gold", 0))
	var reroll_delta = int(cur.get("reroll_count", 0)) - int(prev.get("reroll_count", 0))
	var cause = "change"
	if reroll_delta > 0:
		cause = "reroll"
	elif not removed.empty() and added.empty() and gold_delta < 0:
		cause = "buy"
	elif not removed.empty() and added.empty() and gold_delta > 0:
		cause = "recycle"
	elif removed.empty() and added.empty() and not lock_changes.empty():
		cause = "lock"
	return {"cause":cause, "gold_before":prev.get("gold"), "gold_after":cur.get("gold"), "gold_delta":gold_delta,
		"reroll_count_before":prev.get("reroll_count"), "reroll_count_after":cur.get("reroll_count"),
		"reroll_price_before":prev.get("reroll_price"), "reroll_price_after":cur.get("reroll_price"),
		"removed":removed, "added":added, "lock_changes":lock_changes,
		"weapons_before":prev.get("weapons", []), "weapons_after":cur.get("weapons", []),
		"cards":cur.get("cards", [])}


func _poll_shop(scene):
	var pressed = scene.get("_player_pressed_go_button")
	for pi in range(run.get_player_count()):
		if pressed is Array and pi < pressed.size() and pressed[pi]:
			if shops.has(pi):
				_finish_shop(pi)
			continue
		var view = _shop_view(scene, pi)
		if view.empty():
			continue
		var sig = JSON.print(view, "", true)
		if not shops.has(pi):
			shops[pi] = {"wave":run.current_wave, "enter":view.duplicate(true), "last":view, "sig":sig,
				"rerolls":0, "removed_ids":[]}
			record("shop_enter", {"player_index":pi, "wave":run.current_wave, "gold":view.gold,
				"reroll_price":view.reroll_price, "reroll_count":view.reroll_count, "cards":view.cards,
				"weapons":_weapon_details(pi), "items":_item_ids(pi), "stats":_stats(pi), "level":view.level})
		elif sig != shops[pi].sig:
			_shop_change(pi, shops[pi], shops[pi].last, view)
			shops[pi].last = view
			shops[pi].sig = sig


func _shop_change(pi, state, prev, cur):
	var change = shop_change(prev, cur)
	change["player_index"] = pi
	change["wave"] = state.wave
	if prev.get("weapons", []) != cur.get("weapons", []):
		change["weapon_details"] = _weapon_details(pi)
	change["level"] = cur.get("level")
	change["items_count"] = cur.get("items_count")
	record("shop_change", change)
	if change.cause == "reroll":
		state.rerolls += int(cur.get("reroll_count", 0)) - int(prev.get("reroll_count", 0))
	for card in change.removed:
		if change.cause in ["buy", "recycle"]:
			state.removed_ids.append(card.get("id"))


func _finish_shop(pi):
	if not shops.has(pi):
		return
	var state = shops[pi]
	shops.erase(pi)
	var enter = state.enter
	var last = state.last
	record("shop_leave", {"player_index":pi, "wave":state.wave, "gold_in":enter.gold, "gold_out":last.gold,
		"spent":int(enter.gold) - int(last.gold), "rerolls":state.rerolls,
		"reroll_count":int(last.reroll_count) - int(enter.reroll_count), "bought":state.removed_ids,
		"weapons":last.weapons, "level":last.level})


func _poll_upgrades(scene):
	var ui = scene._upgrades_ui
	if ui == null or not is_instance_valid(ui) or not ui.visible:
		upgrade_offer_sig.clear()
		return
	if not ("_player_is_choosing" in ui):
		return
	var count = min(ui._player_is_choosing.size(), run.get_player_count())
	for pi in range(count):
		if not ui._player_is_choosing[pi]:
			upgrade_offer_sig.erase(pi)
			continue
		var panel = ui._get_player_container(pi)
		if panel == null:
			continue
		_hook_upgrade_panel(pi, panel)
		if panel.get("_upgrades_container") != null and panel._upgrades_container.visible:
			var ids = []
			for name in UPGRADE_CHOICES:
				var choice = panel.get(name)
				if choice != null and is_instance_valid(choice) and choice.get("upgrade_data") != null:
					var data = choice.upgrade_data
					var id = ""
					if typeof(data) == TYPE_DICTIONARY:
						id = data.get("my_id", "")
					elif "my_id" in data:
						id = data.my_id
					ids.append(id)
			var sig = str(ids)
			if sig != upgrade_offer_sig.get(pi, ""):
				upgrade_offer_sig[pi] = sig
				record("upgrade_offer", {"player_index":pi, "offers":ids, "gold":int(run.get_player_gold(pi))})
		else:
			upgrade_offer_sig.erase(pi)


func _hook_upgrade_panel(pi, panel):
	var id = panel.get_instance_id()
	if hooked_panels.has(id):
		return
	hooked_panels[id] = true
	var reroll = panel.get("_reroll_button")
	if reroll != null and is_instance_valid(reroll) and not reroll.is_connected("pressed", self, "_on_upgrade_reroll"):
		reroll.connect("pressed", self, "_on_upgrade_reroll", [pi, panel])
	for name in UPGRADE_CHOICES:
		var choice = panel.get(name)
		if choice != null and is_instance_valid(choice) and choice.get("button") != null and is_instance_valid(choice.button):
			if not choice.button.is_connected("pressed", self, "_on_upgrade_choice"):
				choice.button.connect("pressed", self, "_on_upgrade_choice", [pi, choice])
	var take = panel.get("_take_button")
	if take != null and is_instance_valid(take) and not take.is_connected("pressed", self, "_on_loot_take"):
		take.connect("pressed", self, "_on_loot_take", [pi, panel])
	var discard = panel.get("_discard_button")
	if discard != null and is_instance_valid(discard) and not discard.is_connected("pressed", self, "_on_loot_discard"):
		discard.connect("pressed", self, "_on_loot_discard", [pi, panel])


func _upgrade_id(data):
	if data == null:
		return ""
	if typeof(data) == TYPE_DICTIONARY:
		return data.get("my_id", "")
	return data.my_id if "my_id" in data else ""


func _on_upgrade_choice(pi, choice):
	if not active or choice == null or not is_instance_valid(choice):
		return
	record("upgrade", {"player_index":pi, "id":_upgrade_id(choice.get("upgrade_data")),
		"gold":int(run.get_player_gold(pi))})


func _on_upgrade_reroll(pi, panel):
	if not active or panel == null or not is_instance_valid(panel):
		return
	record("upgrade_reroll", {"player_index":pi, "price":panel.get("_reroll_price"),
		"gold":int(run.get_player_gold(pi))})


func _on_loot_take(pi, panel):
	if not active or panel == null or not is_instance_valid(panel):
		return
	record("loot", {"player_index":pi, "id":_upgrade_id(panel.get("_item_data")), "take":true})


func _on_loot_discard(pi, panel):
	if not active or panel == null or not is_instance_valid(panel):
		return
	record("loot", {"player_index":pi, "id":_upgrade_id(panel.get("_item_data")), "take":false})