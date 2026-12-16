extends SceneTree

const Brain = preload("res://mods-unpacked/Local-PotatoPilot/brain.gd")
var failures = 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)

func _init():
	var b = Brain.new()
	var center = Vector2(500, 500)
	var limit = center * 2
	var right = Vector2.RIGHT
	check(b.steer(center, limit, 400, [], right * 180, right).x > 0, "collect nearby material")
	check(b.steer(Vector2(975,500), limit, 400, [], right * 90, right).x < 0, "escape wall")
	var crowd = []
	for i in range(35):
		crowd.append([Vector2((i % 7 - 3) * 35, -95 - (i / 7) * 20), Vector2.DOWN * 200, 90])
	var escape = b.steer(Vector2(1304,1523), Vector2(2048,1536), 525, crowd, Vector2.ZERO, Vector2.DOWN)
	check(escape.y < 0.001, "wave 16: never run through bottom wall when crowded")
	var dodge = b.steer(center, limit, 400, [[right * 100, Vector2.ZERO, 90]], right * 180, right)
	check((right * 100 - dodge * 60).length() > 100, "increase clearance from enemy guarding material")
	check(abs(b.steer(center, limit, 400, [[right * 250, -right * 800, 65]], Vector2.ZERO, right).y) > 0.5, "sidestep incoming projectile")
	var page = [["weapon_smg_1", 23, 8], ["item_bait", 1, 100], ["item_coffee", 28, 7]]
	check(b.choose(page, 54, 0, 0, 1, 1) == 0, "skip bait even with high score")
	check(b.choose(page, 9, 0, 1, 1, 1) == -1, "no unaffordable purchases or second reroll")
	check(b.choose(page, 54, 2, 0, 1, 1) == -1, "two buys then leave")
	check(b.choose([], 20, 0, 0, 1, 5) == -2, "one cheap early reroll")
	check(b.choose([], 20, 0, 0, 7, 5) == -1, "protect late economy")
	check(b.choose([], 1610, 0, 0, 13, 18) == -2, "wave 13: spend surplus on another shelf")
	check(b.choose([], 1610, 0, 1, 13, 18) == -1, "no repeated surplus rerolls")
	check(b.choose([], 20, 0, 0, 3, 6) == -1, "reject costly reroll")
	var plan = File.new()
	check(plan.open("res://strategy.json", File.READ) == OK, "read strategy")
	var settings = JSON.parse(plan.get_as_text()).result
	plan.close()
	check(b.configure(settings), "accept shipped strategy")
	check(not b.configure({"weapon":"auto"}), "no control with incomplete strategy")
	b.set_damage("ranged")
	var upgrade = [{"key":"stat_ranged_damage", "value":2}]
	check(b.stats(upgrade, 2) > b.stats([{"key":"stat_luck", "value":5}], 2), "favor main damage")
	b.set_damage("melee")
	check(b.stats(upgrade, 2) == 0, "do not favor off-build damage")
	check(b.stats([{"key":"stat_luck", "value":5}], 7) == 0, "no late luck spending")
	check(b.stats([{"key":"stat_armor", "value":-2}], 1) < 0, "penalize negative armor")
	settings.reserve = 4
	check(b.configure(settings) and b.choose(page, 25, 0, 1, 3, 1) == -1, "respect material reserve")
	settings.risk = -1
	check(not b.configure(settings), "reject negative danger weight")
	var threats = []
	for i in range(100):
		threats.append([right.rotated(i) * 320, -right * 200, 85])
	var start = OS.get_ticks_usec()
	for i in range(200):
		b.steer(center, limit, 400, threats, right * 180, right)
	print("100 threats avg us: ", (OS.get_ticks_usec() - start) / 200)
	print("PILOT failures: ", failures)
	quit(failures)
