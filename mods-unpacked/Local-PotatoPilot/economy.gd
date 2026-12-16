extends Reference

const Survival = preload("res://mods-unpacked/Local-PotatoPilot/survival.gd")
const STAT_KEYS = ["stat_max_hp", "stat_armor", "stat_dodge", "stat_hp_regeneration", "stat_lifesteal",
	"stat_ranged_damage", "stat_melee_damage", "stat_elemental_damage", "stat_percent_damage",
	"stat_crit_chance", "stat_attack_speed", "stat_speed", "stat_harvesting", "stat_luck",
	"stat_range", "stat_engineering", "stat_levels", "stat_curse", "stat_evolution", "stat_pets",
	"structure_percent_damage", "structure_attack_speed"]
const TIER_RULES = [[0, 0, 1], [0, 0.06, 0.6], [2, 0.02, 0.25], [6, 0.0023, 0.08]]
const PROFILE = "res://mods-unpacked/Local-PotatoPilot/builds/well_rounded.json"
const ROUTE_STATS = {"melee":"stat_melee_damage", "ranged":"stat_ranged_damage",
	"elemental":"stat_elemental_damage", "engineering":"stat_engineering"}
const GENERIC = {"id":"adaptive:none", "route":"adaptive", "synergy":"none", "category":"",
	"route_stats":[], "ratings":{}, "targets":[], "avoid":[], "evidence":0.0}
var survival = Survival.new()
var profiles = {}

func _init():
	var file = File.new()
	if file.open(PROFILE, File.READ) == OK:
		var profile = JSON.parse(file.get_as_text())
		file.close()
		if profile.error == OK and profile.result is Dictionary:
			profiles = profile.result

func builds(context):
	var routes = _rank(route_evidence(context))
	var synergies = _rank(_synergy_evidence(context))
	var choices = []
	if routes.empty():
		routes = [["adaptive", 0.0]]
	elif routes.size() > 1 and routes[1][1] >= routes[0][1] * 0.60:
		var balance = routes[1][1] / routes[0][1]
		var pair = [routes[0][0], routes[1][0]]
		pair.sort()
		routes.insert(0, ["mixed", routes[1][1] + routes[0][1] * (balance - 0.55), pair])
	if synergies.empty():
		synergies = [["none", 0.0]]
	elif synergies.size() < 3:
		synergies.append(["none", 0.0])
	for route in routes.slice(0, min(2, routes.size() - 1)):
		for synergy in synergies.slice(0, min(2, synergies.size() - 1)):
			choices.append(_build(route, synergy, context.character))
	return choices

func _build(route, synergy, character):
	var route_id = route[0]
	var synergy_id = synergy[0]
	var route_data = profiles.get("routes", {}).get(route_id, {})
	var synergy_data = profiles.get("synergies", {}).get(synergy_id, {})
	var ratings = route_data.get("ratings", {}).duplicate()
	for id in synergy_data.get("ratings", {}):
		ratings[id] = max(ratings.get(id, 0), synergy_data.ratings[id])
	var route_key = route_id
	var active_stats = [ROUTE_STATS[route_id]] if ROUTE_STATS.has(route_id) else []
	if route_id == "mixed":
		route_key = "mixed-%s-%s" % route[2]
		active_stats = [ROUTE_STATS[route[2][0]], ROUTE_STATS[route[2][1]]]
	return {"id":"%s:%s" % [route_key, synergy_id], "route":route_id, "synergy":synergy_id,
		"route_stats":active_stats,
		"category":synergy_data.get("set", ""), "targets":synergy_data.get("targets", []),
		"ratings":ratings if character == "character_well_rounded" else {},
		"avoid":profiles.get("avoid", []) if character == "character_well_rounded" else [],
		"evidence":route[1] + synergy[1] * 0.24}

func select_build(context, prior = ""):
	var best = GENERIC
	var best_score = -INF
	for plan in builds(context):
		var score = plan.evidence + (0.12 if plan.id == prior else 0.0)
		if score > best_score:
			best = plan
			best_score = score
	return best

func _rank(evidence):
	var ranked = []
	for id in evidence:
		if evidence[id] > 0:
			ranked.append([id, evidence[id]])
	ranked.sort_custom(self, "_higher_evidence")
	return ranked

func _higher_evidence(a, b):
	return a[1] > b[1] if a[1] != b[1] else a[0] < b[0]

func route_evidence(context):
	var evidence = {}
	var has_attack = false
	for weapon in context.weapons:
		evidence = add_stats(evidence, _weapon_routes(weapon))
		has_attack = has_attack or not weapon.get("healing", false)
	_accumulate_sources(evidence, context.get("sources", {}), has_attack)
	var result = {}
	for route in ROUTE_STATS:
		var stat = ROUTE_STATS[route]
		if evidence.get(stat, 0) > 0:
			var invested = clamp(float(context.stats.get(stat, 0)) * 0.035, -0.35, 0.8)
			result[route] = evidence[stat] * (1.0 + invested)
	return result

func _weapon_routes(weapon):
	var evidence = {}
	if not weapon.get("healing", false):
		var speed = sqrt(max(0.1, 60.0 * weapon.get("projectiles", 1) / max(2, weapon.get("cooldown", 60))))
		_accumulate_scaling(evidence, weapon.get("scaling", []), min(3.0, speed))
	_accumulate_sources(evidence, weapon.get("sources", {}))
	return evidence

func _accumulate_scaling(evidence, scaling, weight):
	for scale in scaling:
		if scale[0] in ROUTE_STATS.values() and scale[1] > 0:
			evidence[scale[0]] = evidence.get(scale[0], 0.0) + scale[1] * weight

func _accumulate_sources(evidence, sources, include_weapon_burns = true):
	for unit in sources.get("structures", []):
		_accumulate_scaling(evidence, unit.get("scaling", []), 1.45 * sqrt(max(0, unit.rate)) * unit.count)
		for burn in unit.get("burns", []):
			_accumulate_scaling(evidence, burn.get("scaling", []), unit.count)
	if include_weapon_burns:
		for burn in sources.get("burns", []):
			_accumulate_scaling(evidence, burn.get("scaling", []), 1.25 * sqrt(burn.chance * burn.duration))

func _synergy_evidence(context):
	var scores = {}
	for id in profiles.get("synergies", {}):
		var rule = profiles.synergies[id]
		var count = 0
		var effect = 0.0
		for weapon in context.weapons:
			if rule.get("family", "") != "":
				if weapon.family == rule.family and weapon.get("stack_damage", 0) > 0:
					count += 1
				continue
			if rule.get("set", "") in weapon.sets:
				count += 1
				effect += weapon.get(rule.get("effect", ""), 0.0)
		if count <= 0:
			continue
		var score = count * float(rule.get("priority", 1.0)) + min(1.0, effect)
		if id == "heavy" and context.wave >= 6 and count * 2 >= context.weapons.size():
			score += 1.5
		scores[id] = score
	return scores

func weight(context, dimension):
	return float(context.get("weights", {}).get(dimension, 1.0))

func add_stats(stats, effects, multiplier = 1.0):
	var result = stats.duplicate()
	for key in effects:
		result[key] = float(result.get(key, 0)) + float(effects[key]) * multiplier
	return result

func weapon_metrics(weapon, stats, family_count):
	if weapon.get("healing", false):
		return [0.0, 0.0]
	var damage = float(weapon.get("damage", 0))
	damage += float(weapon.get("stack_damage", 0)) * max(0, family_count - 1)
	for scale in weapon.get("scaling", []):
		damage += float(stats.get(scale[0], 0)) * scale[1]
	damage = max(1, int(damage))
	damage = max(1, round(damage * (1.0 + float(stats.get("stat_percent_damage", 0)) / 100.0)))
	var crit = clamp(float(weapon.get("crit", 0)) + clamp(float(stats.get("stat_crit_chance", 0)), 0.0, 100.0) / 100.0, 0.0, 1.0)
	var attack_speed = (float(stats.get("stat_attack_speed", 0)) + float(weapon.get("attack_speed_mod", 0))) / 100.0
	var factor = 1.0 / (1.0 + attack_speed) if attack_speed >= 0 else 1.0 - attack_speed
	var cooldown = max(2, int(max(2, weapon.get("cooldown", 60)) * factor)) / 60.0
	var reload_every = float(weapon.get("reload_every", -1))
	if reload_every > 0:
		var reload_frames = max(2, int(round(weapon.cooldown * weapon.get("reload_factor", 1)) * factor))
		cooldown += max(0.0, reload_frames / 60.0 - cooldown) / reload_every
	var animation = float(weapon.get("animation", 0.0))
	if weapon.get("ranged", false):
		animation /= 1.0 + max(0.0, attack_speed)
	var frequency = max(1, weapon.get("projectiles", 1)) / max(0.05, cooldown + animation)
	var expected_hit = damage * (1.0 + crit * max(0.0, weapon.get("crit_multiplier", 1.5) - 1.0))
	return [frequency * expected_hit, frequency]

func weapon_totals(weapons, stats, sources = {}):
	var count = {}
	for weapon in weapons:
		count[weapon.family] = int(count.get(weapon.family, 0)) + 1
	var total = [0.0, 0.0]
	var burns = []
	var global_burn = _merge_burns(sources.get("burns", []))
	_add_structure_output(total, burns, sources, stats)
	for weapon in weapons:
		var numbers = weapon_metrics(weapon, stats, count[weapon.family])
		total[0] += numbers[0]
		total[1] += numbers[1]
		var special = weapon.get("sources", {})
		_add_structure_output(total, burns, special, stats)
		_add_burn_output(burns, special, stats, numbers[1], false, global_burn)
	burns.sort()
	burns.invert()
	for i in range(burns.size()):
		# Burns compete for the same target. Additional sources may cover other enemies.
		total[0] += burns[i] * pow(0.54, i)
	return total

func _scaled_damage(source, stats):
	var damage = float(source.damage)
	for scale in source.get("scaling", []):
		damage += float(stats.get(scale[0], 0.0)) * scale[1]
	return max(1.0, floor(damage))

func _add_structure_output(total, burns, sources, stats):
	for unit in sources.get("structures", []):
		if unit.get("healing", false):
			continue
		var timed = unit.get("timed", false)
		var ticks = 1.0 if timed else 60.0
		var haste = stats.get("structure_attack_speed", 0.0)
		haste += stats.get("stat_attack_speed", 0.0) * stats.get("structure_haste_from_attack_speed", 0.0) / 100.0
		var factor = 1.0 / (1.0 + haste / 100.0) if haste >= 0 else 1.0 - haste / 100.0
		var rate = ticks / max(1 if timed else 2, int(round(ticks / max(0.001, unit.rate)) * factor))
		# Account for incomplete turret coverage and mines that do not contact an enemy.
		var hits = unit.count * rate * 0.55
		total[0] += hits * _damage_bonus(_scaled_damage(unit, stats), stats, true, unit.get("pet", false))
		_add_burn_output(burns, unit, stats, hits, true)

func _merge_burns(burns):
	if burns.empty():
		return {}
	var combined = burns[0].duplicate()
	for i in range(1, burns.size()):
		combined.damage += burns[i].damage
		combined.chance = min(1.0, combined.chance + burns[i].chance)
		combined.duration = max(combined.duration, burns[i].duration)
	return combined

func _damage_bonus(damage, stats, structure, pet = false):
	var key = "structure_percent_damage" if structure else "stat_percent_damage"
	var bonus = stats.get(key, 0.0) + (stats.get("stat_percent_damage", 0.0) if structure and pet else 0.0)
	return max(1.0, round(damage * (1.0 + bonus / 100.0)))

func _add_burn_output(output, sources, stats, hit_rate, structure, global_burn = {}):
	var local = sources.get("burns", [])
	var only_global = local.empty()
	var burns = local if not only_global else ([] if global_burn.empty() else [global_burn])
	for burn in burns:
		var uptime = min(1.0, hit_rate * burn.chance * burn.duration)
		var splash = 1.0 + min(3, burn.get("spread", 0) + stats.get("burning_spread", 0)) * 0.35
		var attack = burn.duplicate()
		if not only_global:
			attack.damage += global_burn.get("damage", 0.0)
		output.append(_damage_bonus(_scaled_damage(attack, stats), stats, structure) * uptime * splash)

func merge_sources(first, second):
	return {"burns":first.get("burns", []) + second.get("burns", []),
		"structures":first.get("structures", []) + second.get("structures", [])}

func set_stats(weapons):
	var sets = {}
	for weapon in weapons:
		for category in weapon.sets:
			var entry = sets.get(category, [0, weapon.get("set_effects", {}).get(category, [])])
			entry[0] += 1
			sets[category] = entry
	var result = {}
	for entry in sets.values():
		if entry[0] < 2 or entry[1].empty():
			continue
		result = add_stats(result, entry[1][min(entry[0] - 2, entry[1].size() - 1)])
	return result

func with_weapon_sets(stats, previous, next):
	return add_stats(add_stats(stats, set_stats(previous), -1.0), set_stats(next))

func survival_value(stats, hits, context):
	var hp = max(1.0, float(stats.get("stat_max_hp", 1)))
	var recent = context.get("combat", {}).duplicate()
	var armor = float(stats.get("stat_armor", 0))
	var dodge = float(stats.get("stat_dodge", 0))
	var regen = float(stats.get("stat_hp_regeneration", 0))
	var leech = float(stats.get("stat_lifesteal", 0))
	var seconds = context.get("seconds", 60)
	var current = survival.assess(hp, hp, armor, dodge, regen, leech, hits, seconds)
	var baseline = context.stats
	var old_armor = float(baseline.get("stat_armor", 0))
	var previous_armor = float(recent.get("armor_multiplier", 1.0 - old_armor / (15.0 + abs(old_armor))))
	var previous_hit = float(recent.get("hit_chance", 1.0 - clamp(float(baseline.get("stat_dodge", 0)), 0.0, 60.0) / 100.0))
	var hit_ratio = current.armor_multiplier / max(0.05, previous_armor)
	recent["max_hit"] = float(recent.get("max_hit", 0.0)) * hit_ratio
	recent["damage_per_second"] = float(recent.get("damage_per_second", 0.0)) * hit_ratio * current.hit_chance / max(0.05, previous_hit)
	if not context.get("combat", {}).has("max_hit"):
		recent["max_hit"] = (4.0 + context.wave * 0.8) * current.armor_multiplier
		recent["damage_per_second"] = recent.max_hit * current.hit_chance / 6.0
	var forecast = survival.assess(hp, hp, armor, dodge, regen, leech, hits, seconds, recent)
	# Revalue the margins at the next wave's pressure, favoring the worse margin.
	var safety_target = max(8.0, context.wave * 1.5)
	var burst = forecast.get("burst_margin_hp", hp - 2 * recent.max_hit)
	var sustain = forecast.get("sustained_margin_hp", hp - max(0, recent.damage_per_second - forecast.recovery_per_second) * seconds)
	var room = min(burst, sustain) + 0.25 * max(burst, sustain)
	return room - max(0.0, room - safety_target) * 0.78

func economy_open(context):
	return context.get("combat", {}).get("clear_surplus", false)

func material_value(context):
	var available = max(0, context.gold - context.reserve)
	var final_wave = context.get("final_wave", 20)
	var drops = clamp(100.0 / (100 + available), 0.1, 1.0)
	var demand = 1.15 if context.weapons.size() < context.slots else 0.8
	if context.wave >= final_wave - 1:
		drops *= 0.35
	return max(0.035, drops * demand)

func recurring_value(effects, context):
	var waves_left = max(0, int(context.get("final_wave", 20)) - context.wave)
	if waves_left == 0:
		return 0.0
	var shops_left = max(0, waves_left - 1)
	if not economy_open(context):
		# Only count near-term savings while we still need damage.
		shops_left = min(shops_left, 4)
	var horizon = (1.015 - pow(0.86, waves_left)) / 0.155
	var harvest = float(effects.get("stat_harvesting", 0)) * horizon
	var luck = float(effects.get("stat_luck", 0)) * min(8.0, waves_left) * 1.17
	var spend = max(18.0, float(context.get("income", 15.0 + context.wave * 8.0)))
	# Coupon multiplies future purchase prices. Spyglass reduces paid rolls. Bunny grants one roll per shop.
	var shop_savings = -float(effects.get("items_price", 0)) * spend * shops_left * 0.68 / 100.0
	var estimate_reroll = max(1, 1 + context.wave)
	shop_savings -= float(effects.get("reroll_price", 0)) * shops_left * estimate_reroll / 100.0
	shop_savings += float(effects.get("free_rerolls", 0)) * (shops_left + 1) * estimate_reroll
	var growth = harvest * weight(context, "harvesting") + luck * weight(context, "luck")
	# Discounts can fund combat purchases even when pure growth must wait.
	if not economy_open(context):
		growth = 0.0
	return material_value(context) * (growth + shop_savings * weight(context, "economy"))

func option_value(effects, context, weapons = null, added_sources = {}, action = null, combat_rating = 0.0):
	var old_stats = context.stats
	var new_stats = add_stats(old_stats, effects)
	if weapons == null:
		weapons = context.weapons
	else:
		new_stats = with_weapon_sets(new_stats, context.weapons, weapons)
	var sources = context.get("sources", {})
	var old_total = context.total if context.has("total") else weapon_totals(context.weapons, old_stats, sources)
	var new_total = weapon_totals(weapons, new_stats, merge_sources(sources, added_sources))
	var dps_scale = (35.0 if economy_open(context) else 60.0) / max(20.0, old_total[0])
	var damage = (new_total[0] - old_total[0]) * dps_scale
	var old_survival = context.survival if context.has("survival") else survival_value(old_stats, old_total[1], context)
	var defense = survival_value(new_stats, new_total[1], context) - old_survival
	var mobility = float(effects.get("stat_speed", 0)) * (0.48 if float(old_stats.get("stat_speed", 0)) < 20 else 0.20)
	var range_value = float(new_stats.get("stat_range", 0) - old_stats.get("stat_range", 0)) * 0.045
	# Tier attributes express their rarity through the actual amounts they provide.
	# Local material equivalents supply a smaller signal when damage is tied by integer breakpoints.
	var equivalent = 0.1 * min(12.0, abs(float(effects.get("stat_speed", 0))) + abs(float(effects.get("stat_armor", 0))) * 2.0)
	var recurring = effects.duplicate()
	for key in ["stat_luck", "stat_harvesting"]:
		recurring[key] = new_stats.get(key, 0.0) - old_stats.get(key, 0.0)
	var combat = combat_rating + damage * weight(context, "damage") + (defense * 1.38 + mobility) * weight(context, "survival") + \
		range_value + equivalent * sign(defense + mobility)
	if action != null:
		action["immediate"] = combat > 0
	return combat + recurring_value(recurring, context)

func upgrade_value(effects, context, plan):
	var value = option_value(effects, context)
	for stat in plan.route_stats:
		value += clamp(float(effects.get(stat, 0.0)) * 0.12, -0.9, 0.9)
	return value

func offer_value(offer, context, plan, action = null):
	if offer.id in context.avoid or offer.id in plan.get("avoid", []):
		return -INF
	var rating = float(plan.get("ratings", {}).get(offer.id, 0))
	if offer.id in ["item_baby_elephant", "item_cyberball"]:
		rating += max(0.0, context.stats.get("stat_luck", 0)) * 0.13
	if offer.weapon.empty():
		# Build ratings include combat effects like piercing that single-target DPS misses.
		var value = option_value(offer.effects, context, null, offer.get("sources", {}), action, rating)
		# Only count the next interest payment, on what remains after buying the item.
		if offer.effects.has("gain_pct_gold_start_wave") and economy_open(context) and context.wave + 1 < context.get("final_wave", 20):
			var interest = float(offer.effects.get("gain_pct_gold_start_wave", 0)) / 100.0
			value += floor(max(0, context.gold - offer.get("price", 0)) * interest) * material_value(context) * weight(context, "economy")
		return value
	return rating

func weapon_fit(weapon, plan, context):
	# Real set effects already enter option_value. Use the label only to break near ties.
	if not economy_open(context):
		return min(2.0, weapon.get("support", 0.0)) + (0.01 if plan.category in weapon.sets else 0.0)
	var stage = 1.0 if context.wave < 6 else 0.65
	var evidence = _weapon_routes(weapon)
	var total = 0.0
	var in_route = 0.0
	for stat in evidence:
		total += evidence[stat]
		if stat in plan.route_stats:
			in_route += evidence[stat]
	var fit = 1.7 * in_route / total if total > 0 else 0.0
	if plan.category in weapon.sets or (plan.synergy == "stick" and weapon.family == "weapon_stick"):
		fit += 2.5
	if weapon.family in plan.targets:
		fit += 0.6
	# Debuffs, healing and growth do not belong in the direct damage formula.
	var runway = max(0.0, context.get("final_wave", 20) - context.wave)
	var utility = min(2.0, weapon.get("support", 0.0)) + min(2.5, weapon.get("growth", 0.0) * runway * 0.17)
	return fit * stage + utility

func plan_fit(weapons, plan, context):
	var total = 0.0
	for weapon in weapons:
		total += weapon_fit(weapon, plan, context)
	return total

func sold_gold(context, option):
	return int(context.gold) + int(option.get("refund", 0)) - int(option.get("price", 0))

func net_value(value, context, option):
	var delta = int(option.get("price", 0)) - int(option.get("refund", 0))
	var material = material_value(context)
	var available = context.gold - context.reserve
	var income = max(1.0, float(context.get("income", 15.0 + context.wave * 8.0)))
	# Match the one-payment horizon used to price a new Piggy Bank.
	var interest = 0.0
	if context.wave + 1 < context.get("final_wave", 20):
		interest = max(0.0, float(context.get("gain_pct_gold_start_wave", 0))) / 100.0
	var saver = context.character == "character_saver"
	var after = max(0, sold_gold(context, option))
	var hp_delta = 0.0
	for link in context.get("material_hp_links", []):
		var interval = float(link[1])
		hp_delta += (floor(after / interval) - floor(context.gold / interval)) * link[0]
	var hp_cap = context.get("hp_cap", 0)
	if hp_delta != 0.0 and hp_cap > 0:
		var hp = float(context.stats.get("stat_max_hp", 1))
		hp_delta = min(hp_cap, hp + hp_delta) - min(hp_cap, hp)
	var cost = delta * material * (1.0 + interest)
	var immediate = option.get("immediate", false)
	if delta > 0 and interest == 0.0 and not saver and hp_delta >= 0.0 and (immediate or option.get("kind") == "reroll"):
		cost *= clamp(max(income, delta) / max(1.0, available), 0.10, 1.0)
		if immediate and value >= 1.0 and available - delta >= 2.0 * income:
			cost = min(cost, value * 0.65)
	var held_damage_pct = (floor(after / 25.0) - floor(context.gold / 25.0)) if saver else 0.0
	var holdings = float(option_value({"stat_percent_damage":held_damage_pct, "stat_max_hp":hp_delta}, context)) if held_damage_pct != 0.0 or hp_delta != 0.0 else 0.0
	var net = value - cost + holdings
	return net * (1.0 + clamp(option.get("tier", 0), 0, 3) * 0.05) if immediate and net > 0.0 else net

func configuration_value(weapons, original, plan, context, action):
	return option_value({}, context, weapons, {}, action) + plan_fit(weapons, plan, context) - plan_fit(original, plan, context)

func best_buy(offer, context, plan, apply_budget = true):
	var base = {"id":"buy:%d" % offer.slot, "kind":"buy", "slot":offer.slot, "item":offer.id,
		"price":offer.price, "tier":offer.get("tier", 0)}
	var value = offer_value(offer, context, plan, base)
	var best = {}
	if is_inf(value) and value < 0:
		return best
	if offer.weapon.empty() and offer.direct:
		return purchase_option(base, value, context, apply_budget)
	if offer.weapon.empty():
		return {}
	var weapon = offer.weapon
	var original = context.weapons
	var expanded = original.duplicate()
	expanded.append(weapon)
	if offer.direct:
		var gain = configuration_value(expanded, original, plan, context, base)
		best = purchase_option(base, value + gain, context, apply_budget)
	var candidate = int(offer.get("partner", -1))
	var sources = context.get("sources", {})
	var old_total = context.total if context.has("total") else weapon_totals(original, context.stats, sources)
	if not offer.direct and candidate >= 0 and weapon.has("upgraded"):
		var final = original.duplicate()
		final[candidate] = weapon.upgraded
		if weapon_totals(final, with_weapon_sets(context.stats, original, final), sources)[0] >= old_total[0]:
			var action = base.duplicate()
			var combine_gain = configuration_value(final, original, plan, context, action)
			if combine_gain > 0:
				action["id"] = "buy:%d:merge:%d" % [offer.slot, candidate]
				action["combines"] = true
				best = purchase_option(action, value + combine_gain, context, apply_budget)
	if offer.direct or not offer.get("reconfigure", false):
		return best
	for i in range(original.size()):
		var held = original[i]
		for method in ["combine", "recycle"]:
			var final = original.duplicate()
			var action = base.duplicate()
			action["id"] = "buy:%d:%s:%d" % [offer.slot, method, i]
			action["mode"] = method
			action["weapon_index"] = i
			if method == "combine":
				var partner = int(held.get("partner", -1))
				if partner < 0 or not held.has("upgraded"):
					continue
				final[i] = held.upgraded
				final.remove(partner)
			else:
				action["refund"] = int(held.get("refund", 0))
				final.remove(i)
			final.append(weapon)
			if weapon_totals(final, with_weapon_sets(context.stats, original, final), sources)[0] < old_total[0]:
				continue
			var offer_value = value + configuration_value(final, original, plan, context, action)
			if offer_value <= value:
				continue
			var option = purchase_option(action, offer_value, context, apply_budget)
			if not option.empty() and (best.empty() or option.net > best.net):
				best = option
	return best

func purchase_option(action, value, context, apply_budget):
	if action.price < 0 or (apply_budget and sold_gold(context, action) < context.reserve):
		return {}
	var option = action.duplicate()
	option["value"] = value
	option["net"] = net_value(value, context, action)
	return option

func tier_distribution(wave, luck, forced = -1):
	var odds = [0.0, 0.0, 0.0, 0.0]
	if forced in range(4):
		odds[forced] = 1.0
		return odds
	var higher = 0.0
	var modifier = 1.0 + luck / 100.0 if luck >= 0 else 1.0 / (1.0 - luck / 100.0)
	for tier in range(3, 0, -1):
		var rule = TIER_RULES[tier]
		var cumulative = clamp(max(0, wave - 1 - rule[0]) * rule[1] * modifier, 0.0, rule[2])
		odds[tier] = max(0.0, cumulative - higher)
		higher = max(higher, cumulative)
	odds[0] = 1.0 - higher
	return odds

func expected_best(outcomes, draws):
	# outcomes are nonnegative value/probability pairs with omitted mass scoring zero.
	var sorted = outcomes.duplicate()
	sorted.sort_custom(self, "_value_order")
	var remaining = 1.0
	var expectation = 0.0
	for item in sorted:
		var previous = remaining
		remaining = max(0.0, remaining - item[1])
		expectation += item[0] * (pow(previous, draws) - pow(remaining, draws))
	return expectation

func _value_order(a, b):
	return a[0] > b[0]

func can_lock(offer, option, context):
	if not offer.get("lockable", false) or offer.get("expired", false) or option.empty():
		return false
	var missing = offer.price - (context.gold - context.reserve)
	var future_shop = context.wave < context.get("final_wave", 20) - 1
	var expected_income = context.get("income", 15 + context.wave * 8)
	return future_shop and missing > 0 and missing <= expected_income * 1.8 and option.value > 3 and option.net > 0

func lock_expired(wave, started_at, already_locked):
	return wave - started_at >= 2 if started_at >= 0 else already_locked

func allow_reroll(cost, context, reroll_budget, expectation, current_best, unlocked):
	if current_best > 0.0 or unlocked <= 0 or cost < 0 or cost > context.gold - context.reserve or cost > reroll_budget:
		return false
	if cost == 0:
		return true
	return net_value(expectation, context, {"price":cost, "kind":"reroll"}) > 0.0

func remaining_reroll_budget(state, available):
	if not state.has("reroll_budget"):
		return available
	return clamp(int(state.reroll_budget) - int(state.get("reroll_spent", 0)), 0, available)

