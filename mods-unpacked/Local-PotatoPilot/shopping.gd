extends Reference

const Economy = preload("res://mods-unpacked/Local-PotatoPilot/economy.gd")
const SHOP_BUDGET_MS = 10000
const LOCAL_RESERVE_MS = 2000
var economy = Economy.new()
var session = {}
var locks = {}
var current_build = {}
var rewards_wait = {}
var previous_wave = 0
var run
var items
var keys
var utils

func reset():
	session.clear()
	rewards_wait.clear()

func _services(pilot):
	if not is_instance_valid(run):
		var root = pilot.get_tree().root
		run = root.get_node("RunData")
		items = root.get_node("ItemService")
		keys = root.get_node("Keys")
		utils = root.get_node("Utils")
	if run.current_wave < previous_wave:
		locks.clear()
		current_build.clear()
		reset()
	previous_wave = run.current_wave

func _stat(key, pi):
	var stat_hash = keys.generate_hash(key)
	return utils.get_stat(stat_hash, pi) if run.get_player_effects(pi).has(stat_hash) else 0.0

func _effect(key, pi):
	return run.get_player_effects(pi).get(keys.generate_hash(key), 0)

func _effect_stats(effects, pi):
	var result = {}
	for effect in effects:
		if effect == null or "stat_scaled" in effect or "increased_stat_name" in effect or "spawn_cooldown" in effect or "burning_data" in effect:
			continue
		var key = effect.key
		if key == "stat_attack_speed" and effect.get("custom_key") == "structures_cooldown_reduction":
			result["structure_haste_from_attack_speed"] = result.get("structure_haste_from_attack_speed", 0.0) + float(effect.value)
			continue
		# Custom effects trigger separately in the game. Build ratings can cover their conditional value.
		if not (effect.get("storage_method") in [null, 0]) or not (effect.get("custom_key") in [null, ""]):
			continue
		if not key in Economy.STAT_KEYS and not key in ["items_price", "reroll_price", "free_rerolls", "burning_spread", "gain_pct_gold_start_wave"]:
			continue
		var gain = run.get_stat_gain(keys.generate_hash(key), pi) if key in Economy.STAT_KEYS else 1.0
		result[key] = result.get(key, 0.0) + float(effect.value) * gain
	return result

func _scaling(pairs):
	var scaling = []
	if pairs is Array:
		for pair in pairs:
			var name = keys.hash_to_string.get(pair[0], "") if typeof(pair[0]) == TYPE_INT else pair[0]
			if name != "":
				scaling.append([name, pair[1]])
	return scaling

func _sources(effects, global_only = false):
	var sources = {"structures":[], "burns":[]}
	for effect in effects:
		if not is_instance_valid(effect):
			continue
		var burn = effect.get("burning_data")
		if is_instance_valid(burn) and (not global_only or burn.get("is_global_burn") == true):
			sources.burns.append({"damage":burn.damage, "scaling":_scaling(burn.get("scaling_stats")),
				"duration":max(1.0, float(burn.duration)), "chance":clamp(float(burn.chance), 0.0, 1.0),
				"spread":int(burn.spread)})
		if not ("spawn_cooldown" in effect) or effect.get("is_spawning"):
			continue
		var stats = effect.get("stats")
		if not is_instance_valid(stats) or not ("damage" in stats) or not ("cooldown" in stats):
			continue
		var rate = 1.0 / effect.spawn_cooldown if effect.spawn_cooldown > 0 else 60.0 / max(2, stats.cooldown)
		var projectiles = max(1, int(stats.nb_projectiles)) if "nb_projectiles" in stats else 1
		var darts = max(1, int(effect.nb_darts)) if "nb_darts" in effect else 1
		var count = max(0, int(effect.value)) * projectiles * darts
		var nested = effect.get("effects")
		sources.structures.append({"damage":stats.damage, "scaling":_scaling(stats.get("scaling_stats")),
			"healing":stats.get("is_healing") == true, "rate":rate, "count":count,
			"timed":effect.spawn_cooldown > 0, "pet":effect.get("is_pet") == true,
			"burns":_sources(nested).burns if nested is Array else []})
	return sources

func _weapon(data, pi, include_upgrade = true):
	var s = data.stats
	var sets = []
	var set_effects = {}
	for set in data.sets:
		sets.append(set.my_id)
		set_effects[set.my_id] = []
		for bonus in set.set_bonuses:
			set_effects[set.my_id].append(_effect_stats(bonus, pi))
	var stack_damage = 0.0
	var growth = 0.0
	var support = 1.0 if s.is_healing else 0.0
	for effect in data.effects:
		if not is_instance_valid(effect):
			continue
		if ("weapon_stacked_id_hash" in effect or "weapon_stacked_id" in effect) and effect.get("stat_name") == "damage":
			stack_damage += float(effect.value)
		if effect.key == "effect_gain_stat_every_killed_enemies" and effect.value > 0:
			growth += 20.0 * max(0.0, float(effect.get("stat_nb"))) / effect.value
		if effect.key == "effect_slow_in_zone" or effect.get("is_spawning"):
			support += 0.9
		elif effect.get("custom_key") == "enemy_percent_damage_taken":
			support += min(1.4, float(effect.value) * 0.08)
	var ranged = data.type == 1
	var animation = max(0.0, s.get_base_cooldown_value(s, 1.0) - s.cooldown / 60.0)
	var result = {"id":data.my_id, "family":data.weapon_id, "sets":sets, "set_effects":set_effects, "tier":data.tier,
		"damage":s.damage, "cooldown":s.cooldown, "scaling":_scaling(s.scaling_stats), "ranged":ranged, "animation":animation,
		"crit":s.crit_chance, "crit_multiplier":s.crit_damage, "projectiles":int(s.nb_projectiles) if "nb_projectiles" in s else 1,
		"healing":s.is_healing, "attack_speed_mod":s.attack_speed_mod, "stack_damage":stack_damage,
		"sources":_sources(data.effects), "growth":growth, "support":support,
		"reload_every":s.additional_cooldown_every_x_shots, "reload_factor":s.additional_cooldown_multiplier}
	if include_upgrade and data.upgrades_into != null and not data.is_cursed and not data.is_meca and not data.is_mutant and data.upgrades_into.tier <= _effect("max_weapon_tier", pi):
		result["upgraded"] = _weapon(data.upgrades_into, pi, false)
	return result

func _context(pilot, pi, state = {}):
	var character = run.get_player_character(pi)
	var combat = pilot.battle_summary
	if combat.get("player_index") != pi or combat.get("wave") != run.current_wave:
		combat = {}
	var stats = {}
	for key in Economy.STAT_KEYS:
		stats[key] = _stat(key, pi)
	stats["stat_levels"] = run.get_player_level(pi)
	stats["burning_spread"] = _effect("burning_spread", pi)
	stats["structure_haste_from_attack_speed"] = 0.0
	for part in _scaling(_effect("structures_cooldown_reduction", pi)):
		if part[0] == "stat_attack_speed":
			stats["structure_haste_from_attack_speed"] += part[1]
	var sources = {}
	for item in run.get_player_items(pi):
		sources = economy.merge_sources(sources, _sources(item.effects, true))
	var material_hp_links = []
	var links = _effect("stat_links", pi)
	if links is Array:
		var hp_hash = keys.generate_hash("stat_max_hp")
		var materials_hash = keys.generate_hash("materials")
		for link in links:
			if link[0] == hp_hash and link[2] == materials_hash and link[3] > 0:
				material_hp_links.append([link[1], link[3]])
	var owned = run.get_player_weapons_ref(pi)
	var weapons = []
	var gear_locked = bool(_effect("lock_current_weapons", pi))
	for data in owned:
		var weapon = _weapon(data, pi)
		weapon["refund"] = items.get_recycling_value(run.current_wave, data.value, pi, true)
		if not gear_locked and weapon.has("upgraded"):
			var partner = run.get_combine_partner(data, pi)
			var partner_idx = owned.find(partner)
			if partner_idx >= 0 and not partner.is_cursed and not partner.is_meca and not partner.is_mutant:
				weapon["partner"] = partner_idx
		weapons.append(weapon)
	var gold = run.get_player_gold(pi)
	var profile = {"character":character.my_id if character != null else "", "stats":stats, "weapons":weapons,
		"wave":run.current_wave, "final_wave":run.nb_of_waves, "gold":gold, "slots":owned.size() + run.get_free_weapon_slots(pi),
		"reserve":pilot.brain.reserve, "avoid":pilot.brain.avoid, "combat":combat, "weights":state.get("weights", {}),
		"gain_pct_gold_start_wave":_effect("gain_pct_gold_start_wave", pi),
		"material_hp_links":material_hp_links, "hp_cap":_effect("hp_cap", pi),
		"income":max(20.0 + 7.0 * run.current_wave, float(combat.get("collected_materials", 0)) * 0.85),
		"gear_locked":gear_locked, "sources":sources, "seconds":max(20.0, float(combat.get("duration", 60.0)))}
	profile["total"] = economy.weapon_totals(weapons, stats, sources)
	profile["survival"] = economy.survival_value(stats, profile.total[1], profile)
	return profile

func _offer(data, slot, price, context, pi, locked = false):
	var offer = {"slot":slot, "price":price, "id":data.my_id, "tier":data.tier, "weapon":{}, "effects":{}, "direct":true, "locked":locked,
		"lockable":data.is_lockable and not bool(_effect("disable_item_locking", pi))}
	if data.is_meca:
		offer["direct"] = false
		offer["requires_choice"] = true
		return offer
	if "weapon_id" in data:
		offer.weapon = _weapon(data, pi)
		var owned = run.get_player_weapons_ref(pi)
		if data.type == 0 and _effect("no_melee_weapons", pi) or data.type == 1 and _effect("no_ranged_weapons", pi):
			offer.direct = false
			return offer
		if data.tier < _effect("min_weapon_tier", pi) or data.tier > _effect("max_weapon_tier", pi):
			offer.direct = false
			return offer
		offer.direct = run.has_weapon_slot_available(data, pi)
		var duplicate = _disallowed_weapon_family(data, pi)
		if offer.direct and duplicate:
			offer.direct = false
			return offer
		if not offer.direct and not context.gear_locked:
			var partner = run.get_combine_partner(data, pi)
			if offer.weapon.has("upgraded") and partner != null and not partner.is_cursed and not partner.is_meca and not partner.is_mutant:
				offer["partner"] = owned.find(partner)
			# The first profile uses regular six-slot rules. Special slot restrictions require a role profile.
			offer["reconfigure"] = not duplicate and context.character == "character_well_rounded" and owned.size() == context.slots
	else:
		offer.effects = _effect_stats(data.effects, pi)
		offer["sources"] = _sources(data.effects, true)
	return offer

func _disallowed_weapon_family(data, pi):
	return _effect("no_duplicate_weapons", pi) and data.weapon_id in run.get_unique_weapon_ids(pi)

func _state_stock(shelf):
	var result = []
	for card in shelf._shop_items:
		result.append([_lock_key(card), card.get("value"), card.locked] if _active_card(card) else [])
	return result

func _price(value):
	if not typeof(value) in [TYPE_INT, TYPE_REAL] or is_nan(value) or is_inf(value) or value < 0 or floor(value) != value:
		return -1
	return int(value)

func _lock_key(card):
	return "%s:%d:%d" % [card.item_data.my_id, card.wave_value, int(card.item_data.is_cursed)]

func _gear_sig(pi):
	var gear = []
	for weapon in run.get_player_weapons_ref(pi):
		gear.append([weapon.get_instance_id(), weapon.my_id])
	return gear

func _state_key(scene, shelf, pi):
	return str([run.get_player_gold(pi), scene._reroll_price[pi], scene._reroll_count[pi], _state_stock(shelf), _gear_sig(pi)])

func _plan(context, state, pi):
	var preferred = state.get("override_build", "")
	if preferred != "":
		for plan in economy.builds(context):
			if plan.id == preferred:
				return plan
	return economy.select_build(context, current_build.get(pi, ""))

func _best(actions):
	var best = actions["depart"]
	for action in actions.values():
		if action.net > best.net:
			best = action
	return best

func _offers(shelf, pi, context, plan):
	var offers = []
	var owned_locks = locks.get(pi, {})
	var wave = run.current_wave
	for slot in range(shelf._shop_items.size()):
		var card = shelf._shop_items[slot]
		if not _active_card(card):
			continue
		var offer = _offer(card.item_data, slot, _price(card.get("value")), context, pi, card.locked)
		offer["expired"] = economy.lock_expired(wave, owned_locks.get(_lock_key(card), -1), offer.locked)
		offer["forward_value"] = economy.best_buy(offer, context, plan, false) if not offer.get("requires_choice", false) else {}
		offers.append(offer)
	return offers

func _reserve_for_lock(context, offers):
	var sum = 0
	for offer in offers:
		if offer.locked and not offer.expired and offer.price > context.gold - context.reserve and not offer.forward_value.empty():
			sum += offer.price
	return min(context.gold - context.reserve, sum) if context.gold >= context.reserve else 0

func _shop_actions(scene, pi, context, plan, offers, state):
	var actions = {"depart":{"id":"depart", "kind":"depart", "net":0.0}}
	var locked_reserve = _reserve_for_lock(context, offers)
	var unlocked = items.NB_SHOP_ITEMS
	for offer in offers:
		if offer.locked:
			unlocked -= 1
	var best_buy_net = 0.0
	for offer in offers:
		var option = offer.forward_value
		if not option.empty() and option.net > 0.0 and economy.sold_gold(context, option) >= context.reserve + (0 if offer.locked else locked_reserve):
			actions[option.id] = option
			best_buy_net = max(best_buy_net, option.net)
		if offer.locked and (offer.expired or option.empty() or option.value <= 0):
			# An expired lock may still be bought now, but may not carry into a third wave.
			var id = "unlock:%d" % offer.slot
			actions[id] = {"id":id, "kind":"unlock", "slot":offer.slot, "item":offer.id, "net":1000.0}
		elif not offer.locked and economy.can_lock(offer, option, context) and unlocked > 1:
			var id = "lock:%d" % offer.slot
			var lock_value = 1.0 + max(0.0, option.net * 0.12)
			actions[id] = {"id":id, "kind":"lock", "slot":offer.slot, "item":offer.id, "price":offer.price, "net":lock_value}
	var cost = _price(scene._reroll_price[pi])
	var spendable = context.duplicate()
	spendable["reserve"] += locked_reserve
	var budget = economy.remaining_reroll_budget(state, max(0, spendable.gold - spendable.reserve))
	# Scoring the pool is useful only while a roll can leave a purchasing budget.
	if best_buy_net <= 0.0 and unlocked > 0 and cost >= 0 and cost <= budget and spendable.gold - cost >= spendable.reserve:
		var expected = 0.0
		if cost == 0 or spendable.gold - cost > spendable.reserve + max(4, context.wave):
			expected = _shop_roll_ev(spendable, plan, offers, pi, unlocked, cost)
		if economy.allow_reroll(cost, spendable, budget, expected, best_buy_net, unlocked):
			var action = {"id":"reroll", "kind":"reroll", "price":cost}
			action["net"] = max(0.01, economy.net_value(expected, spendable, action))
			actions["reroll"] = action
	return actions

func _shop_roll_ev(context, plan, offers, pi, unlocked, cost):
	var buying = context.duplicate()
	buying["gold"] -= cost
	var outcomes = []
	var held_ids = []
	var held_sets = []
	for weapon in context.weapons:
		if not weapon.family in held_ids:
			held_ids.append(weapon.family)
		for category in weapon.sets:
			if not category in held_sets:
				held_sets.append(category)
	var counts = {}
	for data in run.get_player_items(pi):
		counts[data.my_id] = int(counts.get(data.my_id, 0)) + 1
	for offer in offers:
		if offer.locked and offer.weapon.empty():
			counts[offer.id] = int(counts.get(offer.id, 0)) + 1
	var locked_weapons = 0
	for offer in offers:
		if offer.locked and not offer.weapon.empty():
			locked_weapons += 1
	var guarantee = 2 if context.wave <= 2 else (1 if context.wave <= 5 else 0)
	var bonus = max(0, 6 - context.wave)
	var unique = min(6, held_ids.size())
	var same = 0.23 + bonus * 0.014 + unique * 0.02
	var same_set = max(0.0, 0.35 + bonus * 0.04 + unique * 0.01 - same)
	var tier_odds = economy.tier_distribution(context.wave, context.stats.stat_luck)
	var tier_bumps = _effect("increase_tier_on_reroll", pi)
	if tier_bumps is Array and not tier_bumps.empty():
		var shifted = [0.0, 0.0, 0.0, 0.0]
		for tier in range(4):
			shifted[int(clamp(tier + tier_bumps[0][1], 0, 3))] += tier_odds[tier]
		tier_odds = shifted
	var weapon_share = 0.35 + 0.65 * clamp(float(guarantee - max(0, locked_weapons)) / max(1, unlocked), 0.0, 1.0)
	var banned = run.players_data[pi].banned_items
	var character = run.get_player_character(pi)
	for tier in range(4):
		if tier_odds[tier] <= 0:
			continue
		var item_pool = items.get_pool(tier, 1)
		var item_values = []
		for data in item_pool:
			if data.is_meca or banned.has(data.my_id_hash) or character.banned_items.has(data.my_id):
				continue
			if data.max_nb > 0 and counts.get(data.my_id, 0) >= data.max_nb:
				continue
			var price = items.get_value(context.wave, data.value, pi, true, false, data.my_id_hash)
			var net = 0.0
			if price <= buying.gold - buying.reserve:
				var offer = _offer(data, 0, price, buying, pi)
				var option = economy.best_buy(offer, buying, plan)
				net = max(0.0, option.get("net", 0.0))
			item_values.append(net)
		_add_outcomes(outcomes, item_values, tier_odds[tier] * (1.0 - weapon_share))
		var effective_tier = int(clamp(tier, int(_effect("min_weapon_tier", pi)), int(_effect("max_weapon_tier", pi))))
		var weapon_pool = items.get_pool(effective_tier, 2)
		var buckets = [[], [], []]
		for data in weapon_pool:
			var price = items.get_value(context.wave, data.value, pi, true, true, data.my_id_hash)
			var net = 0.0
			var reaches = 0
			var category_match = false
			for set in data.sets:
				if set.my_id in held_sets:
					category_match = true
					break
			if data.weapon_id in held_ids:
				reaches = 0
			elif category_match:
				reaches = 1
			else:
				reaches = 2
			if not data.is_meca and price <= buying.gold - buying.reserve:
				var offer = _offer(data, 0, price, buying, pi)
				var option = economy.best_buy(offer, buying, plan)
				if not option.empty():
					net = max(0.0, option.net)
			buckets[reaches].append(net)
		var all = buckets[0] + buckets[1] + buckets[2]
		# The unforced branch allows any different weapon, including same-class alternatives.
		_add_outcomes(outcomes, buckets[0] if not buckets[0].empty() else all, tier_odds[tier] * weapon_share * same)
		_add_outcomes(outcomes, buckets[1] if not buckets[1].empty() else all, tier_odds[tier] * weapon_share * same_set)
		var different = buckets[1] + buckets[2]
		_add_outcomes(outcomes, different if not different.empty() else all, tier_odds[tier] * weapon_share * (1.0 - same - same_set))
	return economy.expected_best(outcomes, unlocked)

func _add_outcomes(outcomes, values, mass):
	if values.empty() or mass <= 0:
		return
	var probability = mass / float(values.size())
	for value in values:
		if value > 0:
			outcomes.append([value, probability])

func _model(pilot, state, context, plan, offers, actions, signature, pi):
	if not pilot.has_method("shop_advice") or state.get("advisor_unavailable", false):
		return {}
	var now = OS.get_ticks_msec()
	var model_limit = state.start + SHOP_BUDGET_MS - LOCAL_RESERVE_MS
	var request = state.get("request", {})
	if now >= model_limit:
		if not request.empty():
			pilot.record("shop_model_fallback", {"player_index":pi, "request_id":request.request_id, "reason":"timeout"})
		state.erase("request")
		return {}
	if not request.empty() and state.request_signature != signature:
		pilot.record("shop_model_fallback", {"player_index":pi, "request_id":request.request_id, "reason":"stale_snapshot"})
		request = {}
		state.erase("request")
	var new_request = request.empty()
	if request.empty():
		var requests = state.get("requests", 0)
		var best = _best(actions)
		# Ask again only when a refresh reveals a high-value purchase opportunity.
		var major = state.get("refresh_discovery", false) and best.kind == "buy" and best.net >= 12.0
		if requests >= 2 or (requests > 0 and (not major or model_limit - now < 650)):
			return {}
		var cards = []
		for offer in offers:
			var details = {"slot":offer.slot, "id":offer.id, "price":offer.price, "locked":offer.locked,
				"value":offer.forward_value.get("value", 0.0), "effects":offer.get("effects", {})}
			if not offer.get("weapon", {}).empty():
				details["weapon_category"] = offer.weapon.sets
				details["weapon_scaling"] = offer.weapon.get("scaling", [])
			var sources = offer.get("sources", offer.get("weapon", {}).get("sources", {}))
			if not sources.empty():
				details["sources"] = {"burns":sources.get("burns", []).size(), "structures":sources.get("structures", []).size()}
			cards.append(details)
		var choices = []
		for action in actions.values():
			choices.append(action)
		var build_ids = []
		var build_details = []
		for candidate in economy.builds(context):
			build_ids.append(candidate.id)
			build_details.append({"id":candidate.id, "route":candidate.route, "synergy":candidate.synergy,
				"stats":candidate.route_stats, "category":candidate.category})
		var combat = {}
		for field in ["min_hp","max_hp","damage","healing","max_threats","collected_materials","clear_surplus","enemy_pressure"]:
			if context.combat.has(field):
				combat[field] = context.combat[field]
		var weapons = []
		for weapon in context.get("weapons", []):
			var specials = weapon.get("sources", {})
			weapons.append({"id":weapon.id, "family":weapon.family, "sets":weapon.sets, "scaling":weapon.get("scaling", []),
				"burns":specials.get("burns", []).size(), "structures":specials.get("structures", []).size(),
				"stack_damage":weapon.get("stack_damage", 0.0), "growth":weapon.get("growth", 0.0)})
		request = {"request_id":"%s:%d:%d" % [state.key, state.start, requests + 1],
			"snapshot":{"wave":context.wave, "player_index":pi, "gold":context.gold, "reroll_cost":state.cost,
				"character":context.character, "gain_pct_gold_start_wave":context.get("gain_pct_gold_start_wave", 0),
			"build":plan.id, "build_options":build_ids, "dps":context.total[0], "combat":combat, "offers":cards,
				"build_details":build_details, "route_evidence":economy.route_evidence(context),
				"weapons":weapons, "stats":context.get("stats", {}),
				"owned_sources":{"burns":context.get("sources", {}).get("burns", []).size(),
					"structures":context.get("sources", {}).get("structures", []).size()},
			"local_action":best.id}, "actions":choices}
		state["request"] = request
		state["request_signature"] = signature
		state["requests"] = requests + 1
		state["request_cutoff"] = min(model_limit, now + (3500 if requests == 0 else 1800))
		state["refresh_discovery"] = false
	var advice = pilot.shop_advice(request, state.request_cutoff)
	var status = pilot.advisor.last_status if ("advisor" in pilot and is_instance_valid(pilot.advisor)) else ""
	if status in ["unconfigured", "invalid_config"]:
		state.erase("request")
		state["advisor_unavailable"] = true
		if status == "invalid_config":
			pilot.record("shop_model_unavailable", {"player_index":pi, "reason":status})
		return {}
	if new_request:
		pilot.record("shop_model_requested", {"player_index":pi, "request_id":request.request_id})
	now = OS.get_ticks_msec()
	if advice == null and now < state.request_cutoff:
		return null
	state.erase("request")
	if now >= state.request_cutoff or not (advice is Dictionary) or advice.get("request_id", "") != request.request_id:
		var reason = "timeout" if now >= state.request_cutoff else status
		if reason in ["", "idle", "pending", "valid"]:
			reason = "invalid_response"
		pilot.record("shop_model_fallback", {"player_index":pi, "request_id":request.request_id, "reason":reason})
		return {}
	return advice

func shop(pilot, scene, pi):
	if not pilot.controls(pi):
		return false
	_services(pilot)
	var now = OS.get_ticks_msec()
	var scene_id = scene.get_instance_id()
	if session.get("scene_id", 0) == scene_id and session.has("ready_requested"):
		return _check_ready(pilot, scene, pi, session, now)
	if not (scene.get("_player_pressed_go_button") is Array) or pi >= scene._player_pressed_go_button.size():
		return false
	if scene._player_pressed_go_button[pi]:
		return true
	var key = "%d:%d:%d" % [scene.get_instance_id(), pi, run.current_wave]
	if session.get("key", "") != key:
		session = {"key":key, "scene_id":scene_id, "start":now, "pending":{}, "followup":{}, "cost":0}
		pilot.record("shop_enter", {"player_index":pi, "gold":run.get_player_gold(pi)})
	var state = session
	if scene.get_tree().paused:
		return false
	var shelf = scene._get_shop_items_container(pi)
	if (not is_instance_valid(shelf) or not (shelf.get("_shop_items") is Array)
			or not (scene.get("_reroll_price") is Array) or not (scene.get("_reroll_count") is Array)
			or pi >= scene._reroll_price.size() or pi >= scene._reroll_count.size()):
		if now >= state.start + SHOP_BUDGET_MS - 120:
			return _finish(pilot, scene, pi, state, "shop_state_unavailable")
		return false
	_expire_locks(pilot, shelf, pi)
	var timed_out = now >= state.start + SHOP_BUDGET_MS - 120
	var pending = state.pending
	if not pending.empty():
		if not _confirmed(scene, shelf, pi, pending):
			if not timed_out and now - pending.started < 200:
				return false
			pilot.record("shop_action_unconfirmed", {"player_index":pi, "action":pending.action,
				"actual_gold":run.get_player_gold(pi), "expected_gold":pending.expected_gold})
			return _finish(pilot, scene, pi, state, "unconfirmed_action")
		pilot.record("shop_confirmed", {"player_index":pi, "action":pending.action.id, "balance_delta":pending.gold - run.get_player_gold(pi)})
		state.pending = {}
	if timed_out:
		return _finish(pilot, scene, pi, state, "time_budget")
	if shelf._is_delay_active:
		return false
	if not _uses_materials(pi):
		return _finish(pilot, scene, pi, state, "unsupported_shop_currency")
	var signature = _state_key(scene, shelf, pi)
	var followup = state.followup
	if not followup.empty():
		state.followup = {}
		var card = _card_at(shelf, followup.slot)
		if (_active_card(card) and run.has_weapon_slot_available(card.item_data, pi)
				and _apply(pilot, scene, shelf, pi, followup, state, now)):
			return false
		pilot.record("shop_followup_invalid", {"player_index":pi, "id":followup.item})
		return _finish(pilot, scene, pi, state, "invalid_followup")
	if state.get("scored_signature","") != signature:
		_score_shop(pilot, scene, shelf, pi, state, signature)
	now = OS.get_ticks_msec()
	if now >= state.start + SHOP_BUDGET_MS - 120:
		return _finish(pilot, scene, pi, state, "time_budget")
	var actions = state.actions
	var plan = state.plan
	var context = state.context
	var action = _best(actions)
	if action.kind != "unlock":
		var advice = _model(pilot, state, context, plan, state.offers, actions, signature, pi)
		if advice == null:
			return false
		if not advice.empty():
			for build in economy.builds(context):
				if build.id == advice.get("build", ""):
					state["override_build"] = build.id
			if advice.get("weights") is Dictionary:
				state["weights"] = {}
				for dimension in ["damage", "survival", "luck", "harvesting", "economy"]:
					var value = advice.weights.get(dimension)
					if typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 0 and value <= 3:
						state.weights[dimension] = value
			if typeof(advice.get("reroll_budget")) in [TYPE_INT, TYPE_REAL] and advice.reroll_budget >= 0:
				state["reroll_budget"] = int(min(context.gold, advice.reroll_budget))
			# Document legality against the original snapshot before reranking its allowed actions.
			var direct = advice.get("action", "")
			var allowed = direct is String and actions.has(direct)
			_score_shop(pilot, scene, shelf, pi, state, signature)
			actions = state.actions
			action = actions[direct] if allowed and actions.has(direct) else _best(actions)
			pilot.record("shop_model_applied", {"player_index":pi, "request_id":advice.request_id, "action":action.id})
	now = OS.get_ticks_msec()
	if now >= state.start + SHOP_BUDGET_MS - 120:
		return _finish(pilot, scene, pi, state, "time_budget")
	if action.kind == "depart":
		return _finish(pilot, scene, pi, state, "local_choice")
	if action.has("mode") and now + 500 >= state.start + SHOP_BUDGET_MS:
		return _finish(pilot, scene, pi, state, "reconfigure_time")
	if not _apply(pilot, scene, shelf, pi, action, state, now):
		pilot.record("shop_action_rejected", {"player_index":pi, "action":action.id})
		return _finish(pilot, scene, pi, state, "invalid_action")
	return false

func _uses_materials(pi):
	return (not bool(_effect("hp_shop", pi)) and run.has_method("get_player_currency")
			and run.get_player_currency(pi) == run.get_player_gold(pi))

func _card_at(shelf, slot):
	return shelf._shop_items[slot] if typeof(slot) == TYPE_INT and slot >= 0 and slot < shelf._shop_items.size() else null

func _active_card(card):
	return (is_instance_valid(card) and card.get("active") == true and is_instance_valid(card.get("item_data"))
			and "my_id" in card.item_data and "is_cursed" in card.item_data and "wave_value" in card and "locked" in card)

func _confirmed(scene, shelf, pi, pending):
	if run.get_player_gold(pi) != pending.expected_gold:
		return false
	var action = pending.action
	if action.kind == "reroll":
		return scene._reroll_count[pi] == pending.rolls + 1
	if action.kind == "buy" and action.has("mode"):
		return run.get_player_weapons_ref(pi).size() == pending.weapons - 1
	var card = _card_at(shelf, action.slot)
	if action.kind == "buy":
		return not is_instance_valid(card) or card.get("active") == false
	return _active_card(card) and card.locked == (action.kind == "lock")

func _expire_locks(pilot, shelf, pi):
	if not locks.has(pi):
		locks[pi] = {}
	var owned_locks = locks[pi]
	for card in shelf._shop_items:
		if not _active_card(card) or not card.locked:
			continue
		var key = _lock_key(card)
		if not economy.lock_expired(run.current_wave, owned_locks.get(key, -1), true):
			continue
		card.change_lock_status(false)
		if not card.locked:
			owned_locks[key] = run.current_wave - 2
			pilot.record("unlock", {"player_index":pi, "id":card.item_data.my_id, "reason":"lock_age_limit"})
		else:
			pilot.record("shop_lock_expiry_unconfirmed", {"player_index":pi, "id":card.item_data.my_id})

func _score_shop(pilot, scene, shelf, pi, state, signature):
	var context = _context(pilot, pi, state)
	var plan = _plan(context, state, pi)
	if current_build.get(pi, "") != plan.id:
		current_build[pi] = plan.id
		pilot.record("build", {"player_index":pi, "id":plan.id, "route":plan.route,
			"synergy":plan.synergy, "dps":context.total[0]})
	var offers = _offers(shelf, pi, context, plan)
	state["context"] = context
	state["plan"] = plan
	state["offers"] = offers
	state["cost"] = _price(scene._reroll_price[pi])
	state["actions"] = _shop_actions(scene, pi, context, plan, offers, state)
	state["scored_signature"] = signature

func _apply(pilot, scene, shelf, pi, action, state, now):
	if not _uses_materials(pi):
		return false
	var kind = action.get("kind", "")
	var gold = run.get_player_gold(pi)
	var expected_gold = gold
	var price = _price(action.get("price"))
	var gear = run.get_player_weapons_ref(pi)
	var card = null
	var weapon = null
	if kind == "reroll":
		if price < 0 or price != _price(scene._reroll_price[pi]) or gold - price < pilot.brain.reserve:
			return false
		expected_gold -= price
	elif kind in ["buy", "lock", "unlock"]:
		card = _card_at(shelf, action.get("slot", -1))
		if not _active_card(card) or card.item_data.my_id != action.get("item"):
			return false
		if kind != "unlock" and (price < 0 or price != _price(card.get("value"))):
			return false
		if kind == "buy":
			if "weapon_id" in card.item_data and _disallowed_weapon_family(card.item_data, pi):
				if not action.get("combines", false) or action.has("mode") or run.has_weapon_slot_available(card.item_data, pi):
					return false
			if action.has("mode"):
				var index = action.get("weapon_index", -1)
				if typeof(index) != TYPE_INT or index < 0 or index >= gear.size() or not (action.mode in ["combine", "recycle"]):
					return false
				weapon = gear[index]
				if (not is_instance_valid(weapon) or not ("weapon_id" in card.item_data)
						or not ("my_id" in weapon) or _effect("lock_current_weapons", pi)):
					return false
				if action.mode == "recycle":
					var refund = _price(action.get("refund"))
					if (refund < 0 or not ("value" in weapon) or not is_instance_valid(items)
							or refund != _price(items.get_recycling_value(run.current_wave, weapon.value, pi, true))):
						return false
					expected_gold += refund
				elif not is_instance_valid(run.get_combine_partner(weapon, pi)):
					return false
			if expected_gold - price < pilot.brain.reserve:
				return false
			if not action.has("mode"):
				expected_gold -= price
		elif card.locked == (kind == "lock"):
			return false
	else:
		return false
	state.pending = {"action":action, "started":now, "gold":gold, "expected_gold":expected_gold,
		"rolls":scene._reroll_count[pi], "weapons":gear.size()}
	if kind == "reroll":
		state["reroll_spent"] = state.get("reroll_spent", 0) + price
		state["refresh_discovery"] = true
		pilot.record("reroll", {"player_index":pi, "price":price})
		scene._on_RerollButton_pressed(pi)
	else:
		if weapon != null:
			state.followup = {"id":action.id, "kind":"buy", "slot":action.slot, "item":action.item, "price":action.price}
			pilot.record(action.mode, {"player_index":pi, "id":weapon.my_id, "for_item":action.item})
			if action.mode == "combine":
				scene._on_item_combine_button_pressed(weapon, pi)
			else:
				scene._on_item_discard_button_pressed(weapon, pi)
		elif kind == "buy":
			var key = _lock_key(card)
			pilot.record("buy", {"player_index":pi, "id":action.item, "price":action.price})
			shelf.on_shop_item_buy_button_pressed(card)
			if not is_instance_valid(card) or not card.active:
				locks.get(pi, {}).erase(key)
		else:
			if not locks.has(pi):
				locks[pi] = {}
			var key = _lock_key(card)
			if kind == "lock" and not locks[pi].has(key):
				locks[pi][key] = run.current_wave
			elif kind == "unlock":
				locks[pi][key] = run.current_wave - 2
			pilot.record(kind, {"player_index":pi, "id":action.item})
			card.change_lock_status(kind == "lock")
	return true

func _finish(pilot, scene, pi, state, reason):
	var now = OS.get_ticks_msec()
	var request = state.get("request", {})
	if not request.empty() and reason == "time_budget":
		pilot.record("shop_model_fallback", {"player_index":pi, "request_id":request.request_id, "reason":"timeout"})
	state.erase("request")
	state["ready_requested"] = {"at":now, "wave":run.current_wave, "reason":reason}
	scene._on_GoButton_pressed(pi)
	return _check_ready(pilot, scene, pi, state, now)

func _check_ready(pilot, scene, pi, state, now):
	if state.get("departed", false):
		return true
	if state.get("ready_failed", false):
		return false
	var attempt = state.ready_requested
	var ready = scene.get("_player_pressed_go_button")
	if ready is Array and pi < ready.size() and ready[pi]:
		state["departed"] = true
		pilot.record("depart", {"player_index":pi, "wave":attempt.wave, "gold":run.get_player_gold(pi),
			"reason":attempt.reason, "shop_ms":now - state.start})
		return true
	if now - attempt.at >= 120:
		state["ready_failed"] = true
		pilot.record("shop_ready_unconfirmed", {"player_index":pi, "wave":attempt.wave, "reason":attempt.reason})
		pilot.stop("shop_ready_unconfirmed")
	return false

func _upgrade_ev(context, panel, pi, plan):
	var forced = -1
	if panel._level == 5:
		forced = 1
	elif panel._level in [10, 15, 20]:
		forced = 2
	elif panel._level % 5 == 0:
		forced = 3
	var excluded = []
	for card in panel._old_upgrades:
		if card != null:
			excluded.append(card.my_id)
	var outcomes = []
	var tier_odds = economy.tier_distribution(panel._level, context.stats.stat_luck, forced)
	var factor = 1.0 + float(_effect("level_upgrades_modifications", pi)) / 100.0
	var character = run.get_player_character(pi)
	for tier in range(4):
		if tier_odds[tier] <= 0:
			continue
		var values = []
		for data in items.get_pool(tier, 4):
			if data.my_id in excluded or items.is_upgrade_in_banned_items(character.banned_upgrades, data):
				continue
			var effects = _effect_stats(data.effects, pi)
			for stat in effects:
				effects[stat] = int(effects[stat] * factor)
			values.append(max(0.0, economy.upgrade_value(effects, context, plan)))
		_add_outcomes(outcomes, values, tier_odds[tier])
	return economy.expected_best(outcomes, panel._old_upgrades.size())

func rewards(pilot, scene, pi):
	if not pilot.controls(pi):
		return
	_services(pilot)
	var ui = scene._upgrades_ui
	if not ui.visible or pi >= ui._player_is_choosing.size() or not ui._player_is_choosing[pi]:
		rewards_wait.erase(pi)
		return
	var panel = ui._get_player_container(pi)
	if panel == null or not panel._button_delay_timer.is_stopped():
		return
	var now = OS.get_ticks_msec()
	if now < rewards_wait.get(pi, 0):
		return
	var context = _context(pilot, pi)
	var plan = _plan(context, {}, pi)
	if panel._upgrades_container.visible:
		var best = null
		var score = -INF
		for card in panel._old_upgrades:
			if card == null:
				continue
			var value = economy.upgrade_value(_effect_stats(card.effects, pi), context, plan)
			if value > score:
				best = card
				score = value
		if best == null:
			return
		var price = _price(panel.get("_reroll_price"))
		var save_floor = context.reserve + max(7, int(context.wave * 0.85))
		if price >= 0 and panel._reroll_button.visible and not panel._reroll_button.disabled and context.gold >= price + save_floor:
			if economy.net_value(_upgrade_ev(context, panel, pi, plan), context, {"price":price}) > max(0, score):
				pilot.record("upgrade_reroll", {"player_index":pi, "price":price})
				panel._on_RerollButton_pressed()
				rewards_wait[pi] = now + 150
				return
		pilot.record("upgrade", {"player_index":pi, "id":best.my_id, "value":score})
		panel._on_choose_button_pressed(best)
	elif panel._items_container.visible and panel._item_data != null:
		var data = panel._item_data
		var recoup = items.get_item_box_recycling_value(run.current_wave, data.value, pi, "weapon_id" in data)
		var offer = _offer(data, 0, recoup, context, pi)
		var candidate = economy.best_buy(offer, context, plan, false)
		var take = not panel._take_button.disabled and not offer.get("requires_choice", false) and not candidate.empty() and not candidate.has("mode") and candidate.net >= 0
		pilot.record("loot", {"player_index":pi, "id":data.my_id, "take":take, "recycling":recoup})
		if take:
			panel._on_TakeButton_pressed()
		else:
			panel._on_DiscardButton_pressed()
	rewards_wait[pi] = now + 150

