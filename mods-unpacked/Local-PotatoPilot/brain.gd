extends Reference

const Survival = preload("res://mods-unpacked/Local-PotatoPilot/survival.gd")
var survival = Survival.new()

var risk = 1.0
var reserve = 0
var avoid = ["item_bait"]
var weights = {}
var damage_key = ""

func configure(plan):
	if not plan is Dictionary or not plan.get("weapon") in ["auto", "ranged", "melee"]:
		return false
	if not plan.get("weights") is Dictionary or not plan.get("avoid") is Array:
		return false
	for value in plan.weights.values() + [plan.get("risk"), plan.get("reserve")]:
		if not typeof(value) in [TYPE_INT, TYPE_REAL]:
			return false
	if plan.risk <= 0 or plan.reserve < 0:
		return false
	if not survival.configure(plan.get("combat", {})):
		return false
	risk = plan.risk
	avoid = plan.avoid
	reserve = int(plan.reserve)
	weights = plan.weights
	return true

func set_damage(style):
	damage_key = "stat_" + style + "_damage"

# A threat holds relative position, velocity, clearance radius and raw damage.
func steer(pos, limit, speed, threats, target, previous, state = {}, pickup_value = 1.0):
	var best = -INF
	var chosen = Vector2.ZERO
	var dynamic = not state.empty()
	var horizon = min(survival.options.prediction_seconds, state.seconds_left) if dynamic else 0.45
	var clearance_time = min(0.18, horizon)
	var armor_multiplier = state.get("armor_multiplier", 1.0)
	var hp = max(1.0, state.get("hp", 1.0))
	var survival_margin = max(1.0, hp - state.get("reserve_hp", 0.0))
	var time_value = state.get("time_value", 1.0)
	var recovery = state.get("recovery_per_second", 0.0) * survival.options.recovery_weight * min(2.0, state.get("seconds_left", 0.0))
	var target_direction = (limit * 0.5 - pos).normalized() if target == Vector2.ZERO else target.normalized()
	var target_weight = 0.12 if target == Vector2.ZERO else (survival.options.pickup_weight * pickup_value if dynamic else 1.0)
	for i in range(16):
		var direction = Vector2.RIGHT.rotated(i * TAU / 16)
		var motion = direction * speed
		var dest = pos + motion * 0.38
		var edge = min(min(dest.x, limit.x - dest.x), min(dest.y, limit.y - dest.y))
		if edge < 0:
			continue
		var score = direction.dot(previous) * 0.32 - max(0, 125 - edge) * 0.025
		score += direction.dot(target_direction) * target_weight
		var clearance_cost = 0.0
		var expected_damage = 0.0
		var strongest_contact = 0.0
		var strongest_hit = 0.0
		var second_hit = 0.0
		for t in threats:
			var relative = t[1] - motion
			var seconds = clamp(-t[0].dot(relative) / max(relative.length_squared(), 1), 0, horizon)
			var nearest = (t[0] + relative * seconds).length() / t[2]
			clearance_cost += max(0, 1.6 - nearest) * 5 + max(0, 2 - (t[0] + relative * clearance_time).length() / t[2])
			if dynamic and nearest < 0.9 and t.size() > 3 and t[3] > 0:
				var hit = max(1.0, round(t[3] * armor_multiplier))
				var contact = hit * clamp((0.9 - nearest) / 0.3, 0.0, 1.0)
				expected_damage += contact
				strongest_contact = max(strongest_contact, contact)
				if nearest < 0.62:
					if hit > strongest_hit:
						second_hit = strongest_hit
						strongest_hit = hit
					else:
						second_hit = max(second_hit, hit)
		if dynamic:
			# Stacked enemies can overlap the same contact window. Cap the short-horizon expectation.
			var damage_budget = min(expected_damage, strongest_contact * (1.0 + 4.0 * horizon))
			# Dodge lowers average damage. Plan for a single full hit when evaluating lethality.
			var net_damage = max(0.0, damage_budget * state.hit_chance - recovery)
			var life_cost = min(0.8, time_value * 2.0 / survival_margin)
			var clearance_weight = 0.02 + 0.35 * time_value * clamp(state.reserve_hp / hp, 0.1, 1.0)
			score -= risk * (clearance_cost * clearance_weight + net_damage * life_cost)
			if strongest_hit >= hp:
				score -= 1000.0
			elif strongest_hit + second_hit >= hp:
				score -= risk * (12.0 * state.hit_chance * state.hit_chance)
		else:
			score -= risk * clearance_cost
		if score > best:
			best = score
			chosen = direction
	return chosen

# TODO: 待清理，与 shopping.gd/economy.gd 2.0 决策冲突，仅保留用于 1.0 回归。
func stats(effects, wave):
	var score = 0.0
	for effect in effects:
		if effect == null or (effect.key != damage_key and not weights.has(effect.key)):
			continue
		if wave >= 7 and effect.key in ["stat_harvesting", "stat_luck"] and effect.value > 0:
			continue
		score += float(weights.get(effect.key, 5)) * effect.value
	return score

# A nonnegative result indexes the current shelf. -1 leaves, -2 rerolls.
# TODO: 待清理，与 shopping.gd/economy.gd 2.0 决策冲突，仅保留用于 1.0 回归。
func choose(page, gold, bought, rerolls, wave, cost):
	if bought >= 2:
		return -1
	var best = 0.0
	var slot = -1
	for i in range(page.size()):
		var card = page[i]
		if card[0] in avoid or card[1] < 0 or card[1] > gold - reserve:
			continue
		var value = card[2] / sqrt(max(1, card[1]))
		if value > best:
			best = value
			slot = i
	var budget = gold - reserve
	var affordable = cost >= 0 and cost <= budget
	var surplus = wave >= 7 and budget >= 500 and cost <= budget * 0.05
	if slot < 0 and bought == 0 and rerolls == 0 and affordable and ((wave < 7 and cost <= 5) or surplus):
		return -2
	return slot
