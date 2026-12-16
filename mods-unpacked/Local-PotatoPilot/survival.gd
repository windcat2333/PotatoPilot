extends Reference

const DEFAULTS = {
	"reserve_fraction": 0.55,
	"reserve_decay_seconds": 10.0,
	"recovery_weight": 0.7,
	"pickup_weight": 2.5,
	"prediction_seconds": 0.45,
	"heartbeat_seconds": 0.0
}
const BOUNDS = {
	"reserve_fraction": [0, 1],
	"reserve_decay_seconds": [1, 60],
	"recovery_weight": [0, 1],
	"pickup_weight": [0, 10],
	"prediction_seconds": [0.15, 0.7],
	"heartbeat_seconds": [0, 60]
}
var options = DEFAULTS.duplicate()

func configure(values):
	if not values is Dictionary:
		return false
	var updated = DEFAULTS.duplicate()
	for key in values:
		if not BOUNDS.has(key):
			return false
		var value = values[key]
		if not typeof(value) in [TYPE_INT, TYPE_REAL] or not (value >= BOUNDS[key][0] and value <= BOUNDS[key][1]):
			return false
		updated[key] = value
	options = updated
	return true

func record_enemy_pressure(summary, alive, nearby, boss_alive, seconds_left):
	var pressure = summary.enemy_pressure
	if pressure.samples > 0 and alive < pressure.last_alive:
		pressure.decreasing_samples += 1
	pressure.samples += 1
	if alive <= 8 and nearby <= 3:
		pressure.low_samples += 1
	pressure.peak_alive = max(pressure.peak_alive, alive)
	pressure.peak_nearby = max(pressure.peak_nearby, nearby)
	pressure["last_alive"] = alive
	pressure["last_nearby"] = nearby
	pressure["boss_alive"] = boss_alive
	pressure["seconds_left"] = seconds_left
	summary.clear_surplus = clear_surplus(summary)

func clear_surplus(summary):
	var pressure = summary.enemy_pressure
	# Enemy buildup matters even when kiting or healing keeps health high.
	return pressure.samples >= 12 and pressure.decreasing_samples >= 2 and pressure.low_samples * 5 >= pressure.samples * 4 \
		and pressure.peak_alive <= 16 and pressure.peak_nearby <= 6 and not pressure.boss_alive \
		and pressure.seconds_left <= 4.0 and pressure.last_alive <= 8 and pressure.last_nearby <= 3 \
		and summary.max_hp > 0 and summary.min_hp >= summary.max_hp * 0.75 and summary.damage <= summary.max_hp * 0.25

func assess(hp, max_hp, armor, dodge_percent, regen_stat, lifesteal_percent, hits_per_second, seconds_left, recent = {}):
	var armor_multiplier = 1.0 - armor / (15.0 + abs(armor))
	# Live combat provides the current dodge cap and the game's actual regen interval.
	var hit_chance = 1.0 - clamp(dodge_percent, 0.0, recent.get("dodge_cap_percent", 60.0)) / 100.0
	var regen = recent.get("regen_per_second", max(0.0, regen_stat) * 0.16)
	var leech = min(10.0, max(0.0, hits_per_second) * clamp(lifesteal_percent, 0.0, 100.0) / 100.0)
	var recovery = regen + leech
	if recent.get("healing_allowed", true):
		var observation_weight = 0.5 * clamp(recent.get("injured_seconds", 0.0) / 6.0, 0.0, 1.0)
		recovery = lerp(recovery, recent.get("healing_per_second", 0.0), observation_weight)
	else:
		recovery = 0.0
	var time_left = max(0.0, seconds_left)
	var time_value = time_left / (time_left + options.reserve_decay_seconds)
	var damage_rate = max(0.0, recent.get("damage_per_second", 0.0))
	var net_rate = max(0.0, damage_rate - recovery * options.recovery_weight)
	var reserve_hp = clamp((max_hp * options.reserve_fraction + 2.0 * net_rate) * time_value, 1.0, max(1.0, max_hp))
	return {
		"hp": hp, "max_hp": max_hp, "armor_multiplier": armor_multiplier, "hit_chance": hit_chance,
		"recovery_per_second": recovery, "recent_hp_loss_per_second": net_rate, "reserve_hp": reserve_hp,
		"burst_margin_hp": hp - 2.0 * recent.get("max_hit", 0.0),
		"sustained_margin_hp": hp - net_rate * min(time_left, 8.0),
		"seconds_left": time_left, "time_value": time_value
	}
