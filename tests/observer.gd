extends SceneTree

const Observer = preload("res://mods-unpacked/Local-PotatoPilot/observer.gd")

var failures = 0


func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)


func card(slot, id, price, locked = false):
	return {"slot":slot, "id":id, "price":price, "tier":0, "locked":locked}


func view(gold, reroll_price, reroll_count, cards, weapons = ["w1"], level = 3, items_count = 2):
	return {"gold":gold, "reroll_price":reroll_price, "reroll_count":reroll_count,
		"cards":cards, "weapons":weapons, "level":level, "items_count":items_count}


func _init():
	var base = view(100, 10, 0, [card(0, "item_a", 10), card(1, "item_b", 20)])

	var rerolled = view(90, 15, 1, [card(0, "item_c", 12), card(1, "item_d", 25)])
	var change = Observer.shop_change(base, rerolled)
	check(change.cause == "reroll" and change.gold_delta == -10, "reroll is detected from reroll count and gold")
	check(change.removed.size() == 2 and change.added.size() == 2, "reroll lists replaced cards")
	check(change.removed[0].id == "item_a" and change.added[0].id == "item_c", "reroll keeps card ids")

	var bought = view(90, 10, 0, [card(1, "item_b", 20)])
	change = Observer.shop_change(base, bought)
	check(change.cause == "buy" and change.removed.size() == 1 and change.removed[0].id == "item_a",
		"buy is detected when one card leaves and gold drops")
	check(change.added.empty() and change.gold_delta == -10, "buy reports gold delta")

	var recycled = view(115, 10, 0, [card(1, "item_b", 20)], ["w1"])
	change = Observer.shop_change(base, recycled)
	check(change.cause == "recycle" and change.removed[0].id == "item_a", "recycle is detected when gold rises")

	var locked = view(100, 10, 0, [card(0, "item_a", 10, true), card(1, "item_b", 20)])
	change = Observer.shop_change(base, locked)
	check(change.cause == "lock" and change.lock_changes.size() == 1, "lock toggle is detected")

	var combined = view(90, 10, 0, [card(1, "item_b", 20)], ["w1", "w2"])
	change = Observer.shop_change(base, combined)
	check(change.cause == "buy" and change.weapons_after.size() == 2, "weapon change is visible beside the buy")

	var same = Observer.shop_change(base, base)
	check(same.cause == "change" and same.gold_delta == 0 and same.removed.empty(), "identical views produce no action")

	print("PILOT failures: ", failures)
	quit(failures)