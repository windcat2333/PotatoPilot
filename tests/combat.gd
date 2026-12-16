extends SceneTree

const Brain = preload("res://mods-unpacked/Local-PotatoPilot/brain.gd")
const Survival = preload("res://mods-unpacked/Local-PotatoPilot/survival.gd")
var failures = 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _clearance(survival):
	var wave = {"max_hp": 40, "min_hp": 37, "damage": 4, "clear_surplus": false,
		"enemy_pressure": {"samples": 0, "low_samples": 0, "decreasing_samples": 0, "peak_alive": 0, "peak_nearby": 0}}
	for i in range(5):
		survival.record_enemy_pressure(wave, 1 + 2 * (i % 2), 1, false, 8.0 - i)
	survival.record_enemy_pressure(wave, 1, 0, false, 3.0)
	check(not wave.clear_surplus, "a few quiet samples cannot justify long-term economy")
	wave.enemy_pressure = {"samples": 0, "low_samples": 0, "decreasing_samples": 0, "peak_alive": 0, "peak_nearby": 0}
	for i in range(13):
		survival.record_enemy_pressure(wave, 1 + 2 * (i % 2), 1, false, 17.0 - i)
	check(not wave.clear_surplus, "a quiet wave still needs a sample near the end")
	survival.record_enemy_pressure(wave, 1, 0, false, 3.0)
	check(wave.clear_surplus, "sustained low enemy counts and low damage allow economy investment")
	var clear = wave.duplicate(true)
	wave.damage = 11
	check(not survival.clear_surplus(wave), "a late hit overturns surplus even if the player healed quickly")
	wave.damage = 4
	wave.min_hp = 29
	check(not survival.clear_surplus(wave), "a health dip rules out clear surplus")
	wave.min_hp = 37
	survival.record_enemy_pressure(wave, 1, 0, true, 2.0)
	check(not wave.clear_surplus, "a surviving boss rules out clear surplus")
	survival.record_enemy_pressure(wave, 20, 0, false, 2.0)
	survival.record_enemy_pressure(wave, 1, 0, false, 1.0)
	check(not wave.clear_surplus, "distant enemy buildup rules out surplus despite high health and a quiet ending")
	wave = clear.duplicate(true)
	survival.record_enemy_pressure(wave, 7, 7, false, 2.0)
	survival.record_enemy_pressure(wave, 1, 0, false, 1.0)
	check(not wave.clear_surplus, "a close swarm rules out surplus even if the entire map never filled up")
	wave.enemy_pressure = {"samples": 0, "low_samples": 0, "decreasing_samples": 0, "peak_alive": 0, "peak_nearby": 0}
	for i in range(20):
		survival.record_enemy_pressure(wave, 0, 0, false, 20.0 - i)
	check(not wave.clear_surplus, "no observed enemies cannot establish that enemies are clearing")

func _init():
	var survival = Survival.new()
	_clearance(survival)
	var plain = survival.assess(20, 20, 0, 0, 0, 0, 0, 30)
	var late = survival.assess(20, 20, 0, 0, 0, 0, 0, 1)
	check(plain.reserve_hp > survival.assess(20, 20, 0, 0, 0, 0, 0, 6).reserve_hp and late.reserve_hp <= 2,
		"retain less health as the time to use it runs out")
	var recent = {"damage_per_second":5.0,"max_hit":8.0}
	var fragile = survival.assess(20, 20, -10, 0, 0, 0, 0, 30, recent)
	var durable = survival.assess(20, 20, 15, 60, 0, 0, 0, 30, recent)
	check(fragile.armor_multiplier > 1 and is_equal_approx(durable.armor_multiplier, 0.5),
		"armor changes the size of a landed hit even for negative armor")
	check(durable.hit_chance < plain.hit_chance and durable.burst_margin_hp == fragile.burst_margin_hp,
		"past maximum hit still threatens at any dodge chance")
	var saturated = survival.assess(20, 20, 0, 0, 10, 20, 12, 30, recent)
	check(saturated.recovery_per_second > 0 and saturated.sustained_margin_hp > fragile.sustained_margin_hp,
		"full health must not erase sustain from regeneration and leech")
	var missing = {"injured_seconds":12.0,"healing_per_second":0,"damage_per_second":5,"max_hit":8}
	check(survival.assess(10, 20, 0, 0, 10, 20, 12, 30, missing).recovery_per_second < saturated.recovery_per_second,
		"observed inability to recover while injured reduces theoretical sustain")
	check(survival.assess(20, 20, 0, 0, 0, 40, 0, 20).recovery_per_second == 0,
		"life steal cannot work without attacks that land")
	check(survival.assess(10, 20, 0, 0, 100, 100, 20, 20, {"healing_allowed":false}).recovery_per_second == 0,
		"healing prohibited by the character cannot be spent as health")
	check(not survival.configure({"prediction_seconds":5}), "reject prediction horizons that cannot track real trajectories")
	check(survival.configure({"reserve_fraction":0.25}) and survival.assess(20, 20, 0, 0, 0, 0, 0, 30).reserve_hp < plain.reserve_hp,
		"changing the strategy must affect the health reserve")
	var b = Brain.new()
	var pos = Vector2(500, 500)
	var limit = pos * 2
	var right = Vector2.RIGHT
	var threat = [[right * 160, Vector2.ZERO, 90, 12]]
	var desperate = survival.assess(9, 20, 0, 60, 0, 0, 0, 1)
	var fresh = survival.assess(15, 30, 0, 0, 0, 0, 0, 35)
	var final = survival.assess(15, 30, 0, 0, 0, 0, 0, 1)
	var safe = b.steer(pos, limit, 400, threat, right * 200, right, desperate)
	var next = b.steer(pos, limit, 400, threat, right * 200, right, fresh)
	var sweep = b.steer(pos, limit, 400, threat, right * 200, right, final)
	var duration = clamp(threat[0][0].dot(safe) / 400.0, 0.0, b.survival.options.prediction_seconds)
	check((threat[0][0] - safe * 400.0 * duration).length() >= 0.62 * threat[0][2],
		"do not run into a lethal hit in the last second even with high dodge")
	check(sweep.x > next.x and sweep.x >= 0.9, "collect reachable materials at the end if the hit is survivable")
	var crowd = []
	for i in range(100):
		crowd.append([right.rotated(i) * 320, -right * 200, 85, 9])
	var start = OS.get_ticks_usec()
	for i in range(200):
		b.steer(pos, limit, 400, crowd, right * 180, right, plain)
	var average_us = (OS.get_ticks_usec() - start) / 200.0
	print("100 threats avg us: ", average_us)
	check(average_us < 3000, "100 nearby threats still leave time in a 60 FPS frame")
	print("PILOT failures: ", failures)
	quit(failures)
