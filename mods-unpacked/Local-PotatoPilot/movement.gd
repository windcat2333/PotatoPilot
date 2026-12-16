extends "res://entities/units/movement_behaviors/player_movement_behavior.gd"

var pilot_direction = Vector2.RIGHT
var pilot_last_sample = -1000
var pilot_last_heartbeat = -1
var pilot_timings = []
var pilot_positions = {}
var pilot_tick = 0
var pilot_state = {}
var pilot_summary = {}
var pilot_last_model = 0
var pilot_rolling_damage = 0.0
var pilot_rolling_heal = 0.0
var pilot_last_gold = 0
var pilot_last_healed = 0.0
var pilot_last_damage = 0.0
var pilot_last_injured = 0.0

func get_movement() -> Vector2:
	var root = get_tree().root
	if not root.has_meta("potato_pilot"):
		return .get_movement()
	var pilot = root.get_meta("potato_pilot")
	var player = get_parent()
	if pilot.observing:
		pilot.observer.on_player_tick(player, get_tree().current_scene)
	if not pilot.controls(player.player_index):
		return .get_movement()
	var main = get_tree().current_scene
	if main == null or not ("_entity_spawner" in main) or not main._entity_spawner:
		return .get_movement()
	if not ("_wave_timer" in main) or not main._wave_timer or main._wave_timer.is_stopped():
		return .get_movement()
	var now = OS.get_ticks_usec()
	var hp = player.current_stats.health
	var max_hp = player.max_stats.health
	if pilot_summary.get("wave") != RunData.current_wave:
		pilot_start_wave(player, pilot, hp, max_hp)
	var seconds_left = float(main._wave_timer.time_left)
	var pos = player.position
	var spawner = main._entity_spawner
	var threats = []
	var positions = {}
	var delta = (now - pilot_tick) * 0.000001
	pilot_tick = now
	var sample = now - pilot_last_sample >= 1000000 or pilot_last_sample < 0
	var sample_pressure = sample and pilot_summary.duration >= 5.0
	var alive = 0
	var nearby = 0
	var boss_alive = false
	for unit in spawner.enemies + spawner.bosses:
		if not is_instance_valid(unit) or unit.dead or unit.is_loot:
			continue
		var offset = unit.position - pos
		var distance = offset.length_squared()
		if sample_pressure:
			alive += 1
			if distance <= 90000:
				nearby += 1
			boss_alive = boss_alive or unit in spawner.bosses
		if distance > 640000:
			continue
		var id = unit.get_instance_id()
		positions[id] = unit.position
		var velocity = Vector2.ZERO
		if delta > 0 and delta < 0.1 and pilot_positions.has(id):
			velocity = (unit.position - pilot_positions[id]) / delta
		var damage = unit.current_stats.damage if unit.current_stats else 0.0
		threats.append([offset, velocity, 145 if unit in spawner.bosses else 90, damage])
	pilot_positions = positions
	var shots = main.get_node_or_null("EnemyProjectiles")
	if shots:
		for shot in shots.get_children():
			if shot is Projectile and shot._hitbox and shot._hitbox.active:
				var offset = shot.position - pos
				if offset.length_squared() < 1000000:
					var damage = shot._hitbox.damage if "damage" in shot._hitbox else 0.0
					threats.append([offset, shot.velocity, 68, damage])
	pilot_summary.hp = hp
	pilot_summary.max_hp = max_hp
	pilot_summary.min_hp = min(pilot_summary.min_hp, hp)
	if sample_pressure:
		pilot.brain.survival.record_enemy_pressure(pilot_summary, alive, nearby, boss_alive, seconds_left)
	elif pilot_summary.clear_surplus and pilot_summary.min_hp < max_hp * 0.75:
		pilot_summary.clear_surplus = false
	pilot_summary.threats = threats.size()
	pilot_summary.max_threats = max(pilot_summary.max_threats, threats.size())
	if delta > 0.0 and delta < 0.25:
		pilot_summary.duration += delta
		if hp < max_hp:
			pilot_summary.injured_seconds += delta
	if pilot_state.empty() or now - pilot_last_model >= 250000:
		pilot_update_model(player, pilot, now, hp, max_hp, seconds_left)
	pilot_state.hp = hp
	pilot_state.seconds_left = seconds_left
	var target = Vector2.ZERO
	var pickup_value = 1.0
	var best_distance = INF
	var can_heal = hp < max_hp and pilot_summary.healing_allowed
	var missing_hp = clamp(1.0 - hp / float(max(1, max_hp)), 0.0, 1.0)
	var groups = [main._active_golds, main._consumables]
	for i in range(groups.size()):
		for drop in groups[i]:
			if not is_instance_valid(drop) or drop.get("attracted_by") != null:
				continue
			var value = 1.0
			if i == 1:
				if not drop.has_method("has_healing_effect"):
					continue
				if drop.has_healing_effect():
					if not can_heal:
						continue
					value = lerp(1.0, 2.2, missing_hp)
				else:
					value = 2.0
			var offset = drop.position - pos
			var distance = offset.length_squared()
			if distance > 100 and distance / value < best_distance:
				best_distance = distance / value
				target = offset
				pickup_value = value
	pilot_direction = pilot.brain.steer(pos, ZoneService.current_zone_max_position, player.get_move_speed(), threats, target, pilot_direction, pilot_state, pickup_value)
	var us = OS.get_ticks_usec() - now
	if sample:
		pilot_last_sample = now
		pilot_timings.append(us)
		pilot_timings.sort()
		pilot_summary.p95_us = pilot_timings[int(ceil(pilot_timings.size() * 0.95)) - 1]
		pilot_summary.max_us = pilot_timings[-1]
	var heartbeat = pilot.brain.survival.options.heartbeat_seconds
	if pilot_last_heartbeat < 0 or (heartbeat > 0 and now - pilot_last_heartbeat >= heartbeat * 1000000.0):
		pilot_last_heartbeat = now
		pilot.record("battle", {"hp":hp, "max_hp":player.max_stats.health, "x":int(pos.x), "y":int(pos.y),
			"heading":pilot_direction.angle(), "threats":threats.size(), "us":us})
	return pilot_direction

func pilot_start_wave(player, pilot, hp, max_hp):
	pilot_summary = {
		"wave": RunData.current_wave, "player_index": player.player_index, "hp": hp, "max_hp": max_hp, "min_hp": hp,
		"damage": 0.0, "healing": 0.0, "max_hit": 0.0, "injured_seconds": 0.0, "duration": 0.0,
		"threats": 0, "max_threats": 0, "collected_materials": 0, "clear_surplus": false,
		"enemy_pressure": {"samples": 0, "low_samples": 0, "decreasing_samples": 0, "peak_alive": 0, "peak_nearby": 0},
		"damage_per_second": 0.0, "healing_per_second": 0.0, "healing_allowed": true, "death_source": null
	}
	pilot.battle_summary = pilot_summary
	pilot_state = {}
	pilot_positions = {}
	pilot_tick = 0
	pilot_last_sample = -1000
	pilot_last_heartbeat = -1
	pilot_timings.clear()
	pilot_last_model = 0
	pilot_rolling_damage = 0.0
	pilot_rolling_heal = 0.0
	pilot_last_gold = RunData.get_player_gold(player.player_index)
	pilot_last_healed = float(player.get("_total_healed_this_wave")) if "_total_healed_this_wave" in player else 0.0
	pilot_last_damage = 0.0
	pilot_last_injured = 0.0
	if not player.has_signal("took_damage"):
		push_warning("[PotatoPilot] took_damage unavailable, damage statistics disabled")
	elif not player.is_connected("took_damage", self, "_pilot_took_damage"):
		if player.connect("took_damage", self, "_pilot_took_damage") != OK:
			push_warning("[PotatoPilot] unable to track combat damage")

func _pilot_took_damage(player, value, _knockback, _crit, dodged, protected, _armor, args, _type, _one_shot):
	if dodged or protected or value <= 0 or pilot_summary.empty():
		return
	var root = get_tree().root
	if not root.has_meta("potato_pilot"):
		return
	var pilot = root.get_meta("potato_pilot")
	if not pilot.controls(player.player_index):
		return
	pilot_summary.damage += value
	pilot_summary.max_hit = max(pilot_summary.max_hit, value)
	pilot_summary.hp = max(0, player.current_stats.health)
	pilot_summary.min_hp = min(pilot_summary.min_hp, pilot_summary.hp)
	if pilot_summary.clear_surplus:
		pilot_summary.clear_surplus = pilot.brain.survival.clear_surplus(pilot_summary)
	pilot_summary.damage_per_second = pilot_summary.damage / max(1.0, pilot_summary.duration)
	if player.dead or pilot_summary.hp == 0:
		var source = args.hitbox.get_parent() if args != null and "hitbox" in args and is_instance_valid(args.hitbox) else null
		pilot_summary.death_source = "unknown"
		if is_instance_valid(source):
			pilot_summary.death_source = source.filename.get_file().get_basename() if source.filename != "" else str(source.name)

func pilot_update_model(player, pilot, now, hp, max_hp, seconds_left):
	var index = player.player_index
	var gold = RunData.get_player_gold(index)
	var healed = float(player.get("_total_healed_this_wave")) if "_total_healed_this_wave" in player else 0.0
	var healing = max(0.0, healed - pilot_last_healed)
	pilot_summary.collected_materials += max(0, gold - pilot_last_gold)
	pilot_summary.healing += healing
	pilot_summary.healing_per_second = pilot_summary.healing / max(1.0, pilot_summary.injured_seconds)
	if pilot_last_model > 0:
		var interval = clamp((now - pilot_last_model) * 0.000001, 0.25, 1.0)
		var sample_weight = 1.0 - exp(-interval / 4.0)
		pilot_rolling_damage = lerp(pilot_rolling_damage, (pilot_summary.damage - pilot_last_damage) / interval, sample_weight)
		var injured_time = pilot_summary.injured_seconds - pilot_last_injured
		if injured_time > 0.0:
			pilot_rolling_heal = lerp(pilot_rolling_heal, healing / interval, sample_weight)
	pilot_last_model = now
	pilot_last_gold = gold
	pilot_last_healed = healed
	pilot_last_damage = pilot_summary.damage
	pilot_last_injured = pilot_summary.injured_seconds
	var regen = Utils.get_stat(Keys.stat_hp_regeneration_hash, index)
	var healing_allowed = not RunData.get_player_effect_bool(Keys.no_heal_hash, index)
	var attacks = 0.0
	var steal = 0.0
	for weapon in player.current_weapons:
		if not is_instance_valid(weapon) or not weapon.current_stats:
			continue
		var stats = weapon.current_stats
		var projectiles = max(1, stats.nb_projectiles) if stats is RangedWeaponStats else 1
		var rate = Engine.iterations_per_second * projectiles / max(1.0, stats.cooldown)
		attacks += rate
		steal += rate * stats.lifesteal
	var recent = {
		"damage_per_second": pilot_rolling_damage, "injured_seconds": pilot_summary.injured_seconds,
		"healing_per_second": pilot_rolling_heal, "max_hit": pilot_summary.max_hit,
		"healing_allowed": healing_allowed, "dodge_cap_percent": 99.0,
		"regen_per_second": 1.0 / max(0.05, RunData.get_hp_regeneration_timer(regen)) if regen > 0 else 0.0
	}
	pilot_summary.healing_allowed = healing_allowed
	pilot_summary.armor_multiplier = RunData.get_armor_coef(player.current_stats.armor)
	pilot_state = pilot.brain.survival.assess(hp, max_hp, player.current_stats.armor, 100.0 * player.current_stats.dodge,
		regen, 100.0 * steal / max(0.001, attacks), 0.65 * attacks, seconds_left, recent)
	pilot_state.armor_multiplier = pilot_summary.armor_multiplier
	pilot_summary.hit_chance = pilot_state.hit_chance
	pilot_summary.recovery_per_second = pilot_state.recovery_per_second
	pilot_summary.reserve_hp = pilot_state.reserve_hp
