extends SceneTree

const Economy = preload("res://mods-unpacked/Local-PotatoPilot/economy.gd")
const Shopping = preload("res://mods-unpacked/Local-PotatoPilot/shopping.gd")
var failures = 0

class FakeRun:
	extends Reference
	var gold = [999, 100]
	var current_wave = 8
	var currency_override = -1
	var gear = []
	var slot_available = true
	func get_player_gold(pi):
		return gold[pi]
	func get_player_currency(pi):
		return gold[pi] if currency_override < 0 else currency_override
	func get_player_weapons_ref(_pi):
		return gear
	func get_combine_partner(_weapon, _pi):
		return gear[1] if gear.size() > 1 else null
	func get_unique_weapon_ids(_pi):
		var ids = []
		for weapon in gear:
			ids.append(weapon.weapon_id)
		return ids
	func has_weapon_slot_available(_data, _pi):
		return slot_available
	func get_stat_gain(_key, _pi):
		return 1.0

class FakeData:
	extends Reference
	var my_id = "item_current"
	var is_cursed = false
	var is_lockable = true
	var is_meca = false

class FakeWeapon:
	extends FakeData
	var weapon_id = "weapon_smg"
	var value = 8
	var type = 1
	var tier = 0
	var is_mutant = false
	var damage = 4
	var upgrades_into

class FakeEffect:
	extends Reference
	var key
	var value
	var storage_method
	var custom_key
	func _init(stat, amount, storage = 0, custom = ""):
		key = stat
		value = amount
		storage_method = storage
		custom_key = custom

class FakeKeys:
	extends Reference
	func generate_hash(key):
		return key

class FakeBurn:
	extends Reference
	var damage = 3
	var duration = 3
	var chance = 1.0
	var spread = 0
	var is_global_burn = false
	var scaling_stats = [["stat_elemental_damage", 1.0]]

class FakeBurnEffect:
	extends Reference
	var burning_data = FakeBurn.new()

class FakeTurretStats:
	extends Reference
	var damage = 10
	var cooldown = 32
	var scaling_stats = [["stat_engineering", 0.8]]

class FakeTurretEffect:
	extends Reference
	var effects = []
	var stats = FakeTurretStats.new()
	var value = 1
	var spawn_cooldown = -1

class FakeItems:
	extends Reference
	const NB_SHOP_ITEMS = 4
	func get_recycling_value(_wave, value, _pi, _weapon):
		return value

class FakeCard:
	extends Reference
	var active = true
	var locked = false
	var value = 20
	var wave_value = 8
	var item_data = FakeData.new()
	func change_lock_status(lock):
		locked = lock

class FakeShelf:
	extends Reference
	var _shop_items = [FakeCard.new()]
	var _is_delay_active = false
	var run
	var bought = 0
	var should_charge = true
	func on_shop_item_buy_button_pressed(card):
		card.active = false
		bought += 1
		if should_charge:
			run.gold[1] -= card.value

class FakeScene:
	extends Node
	var shelf = FakeShelf.new()
	var _reroll_price = [3, 3]
	var _reroll_count = [0, 0]
	var _player_pressed_go_button = [false, false]
	var pressed = []
	var accept_ready = true
	var gear_calls = 0
	var reroll_debit = -1
	var reroll_increment = 1
	func _get_shop_items_container(_pi):
		return shelf
	func _on_GoButton_pressed(pi):
		pressed.append(pi)
		if accept_ready:
			_player_pressed_go_button[pi] = not _player_pressed_go_button[pi]
	func _on_RerollButton_pressed(pi):
		_reroll_count[pi] += reroll_increment
		shelf.run.gold[pi] -= _reroll_price[pi] if reroll_debit < 0 else reroll_debit
	func _on_item_combine_button_pressed(_weapon, _pi):
		gear_calls += 1
		shelf.run.gear.pop_back()
	func _on_item_discard_button_pressed(weapon, pi):
		gear_calls += 1
		shelf.run.gear.erase(weapon)
		shelf.run.gold[pi] += weapon.value

class FakeAdvisor:
	extends Reference
	var last_status = ""

class FakePilot:
	extends Reference
	var events = []
	var requests = []
	var last_request = {}
	var response = {}
	var brain = {"reserve":0}
	var advisor = FakeAdvisor.new()
	var stops = []
	func controls(pi):
		return pi == 1
	func shop_advice(request, _cutoff):
		requests.append(request.request_id)
		last_request = request
		return response
	func record(kind, fields):
		events.append([kind, fields])
	func stop(reason):
		stops.append(reason)
	func recorded(kind, reason = ""):
		for event in events:
			if event[0] == kind and (reason.empty() or event[1].get("reason") == reason):
				return true
		return false

class FakeShop:
	extends "res://mods-unpacked/Local-PotatoPilot/shopping.gd"
	var no_duplicate_weapons = false
	var roll_value = 0.0
	func _shop_roll_ev(_context, _plan, _offers, _pi, _unlocked, _cost):
		return roll_value
	func _effect(key, _pi):
		if key == "max_weapon_tier":
			return 3
		if key == "no_duplicate_weapons":
			return no_duplicate_weapons
		return 0
	func _weapon(data, pi, include_upgrade = true):
		var weapon = {"id":data.my_id, "family":data.weapon_id, "sets":["set_gun"], "damage":data.damage, "tier":data.tier}
		if include_upgrade and data.upgrades_into != null:
			weapon["upgraded"] = _weapon(data.upgrades_into, pi, false)
		return weapon
	func _score_shop(_pilot, _scene, shelf, _pi, state, signature):
		var smg = {"id":"weapon_smg_1","family":"weapon_smg","sets":["set_gun"],
			"scaling":[["stat_ranged_damage",0.5]],"cooldown":30}
		state["context"] = {"wave":run.current_wave,"character":"character_well_rounded","gold":run.gold[1],
			"total":[20,1],"combat":{},"weapons":[smg],"stats":{}}
		state["offers"] = []
		state["plan"] = economy.select_build(state.context)
		state["scored_signature"] = signature
		state["actions"] = {"depart":{"id":"depart","kind":"depart","net":0.0}}
		var card = _card_at(shelf, 0)
		if _active_card(card) and card.item_data.my_id == "item_current":
			state.actions["buy:0"] = {"id":"buy:0","kind":"buy","slot":0,"price":card.value,"item":card.item_data.my_id,"net":12.0}

func _co_op_shop():
	var scene = FakeScene.new()
	root.add_child(scene)
	var pilot = FakePilot.new()
	var local = FakeShop.new()
	local.run = FakeRun.new()
	scene.shelf.run = local.run
	check(not local.shop(pilot, scene, 0) and scene.shelf.bought == 0 and pilot.events.empty(), "automated shopping never touches the human slot")
	pilot.response = null
	local.shop(pilot, scene, 1)
	check(scene.shelf.bought == 0 and pilot.requests.size() == 1, "frame tick returns while model is pending")
	var snapshot = pilot.last_request.snapshot
	check("ranged:gun" in snapshot.build_options and snapshot.build_details[0].route == "ranged"
		and snapshot.weapons[0].scaling[0][0] == "stat_ranged_damage", "model sees legal route and synergy pairs with weapon scaling evidence")
	var request_id = pilot.requests[0]
	scene.shelf._shop_items[0].item_data.my_id = "new_stock"
	pilot.response = {"request_id":request_id,"action":"buy:0"}
	local.shop(pilot, scene, 1)
	check(scene.shelf.bought == 0 and scene.pressed == [1], "model reply for a replaced shelf cannot buy a different item")
	check(pilot.recorded("shop_model_fallback", "stale_snapshot"), "changed stock is logged with a stale-snapshot reason")
	check(scene._player_pressed_go_button == [false,true] and local.run.gold[0] == 999, "AI readiness leaves human readiness and resources alone")
	local.shop(pilot, scene, 1)
	check(scene.pressed == [1], "an already-ready AI never toggles its readiness")

	scene._player_pressed_go_button[1] = false
	scene.shelf._shop_items[0].item_data.my_id = "item_current"
	pilot.response = null
	local.reset()
	local.shop(pilot, scene, 1)
	local.session.start = OS.get_ticks_msec() - 10000
	local.shop(pilot, scene, 1)
	check(scene._player_pressed_go_button == [false,true] and scene.shelf.bought == 0, "the AI ends shopping at the total budget even when the model is still pending")
	check(pilot.recorded("shop_model_fallback", "timeout"), "an expired advisor request is logged as a timeout")

	scene._player_pressed_go_button[1] = false
	pilot.response = {}
	local.reset()
	local.shop(pilot, scene, 1)
	scene.shelf._shop_items.clear()
	local.shop(pilot, scene, 1)
	check(pilot.recorded("shop_confirmed") and local.run.gold == [999,80], "a correct debit and removed shelf slot confirm the purchase")
	check(pilot.recorded("shop_model_fallback", "invalid_response"), "malformed advice uses a separate fallback reason")

	scene._player_pressed_go_button[1] = false
	scene.shelf._shop_items.append(FakeCard.new())
	scene.shelf.should_charge = false
	local.reset()
	local.shop(pilot, scene, 1)
	local.session.pending.started = OS.get_ticks_msec() - 1000
	local.shop(pilot, scene, 1)
	check(pilot.recorded("shop_action_unconfirmed") and scene.shelf.bought == 2, "unconfirmed purchases surface and never repeat")
	scene.free()

func _native_pricing():
	var local = FakeShop.new()
	local.run = FakeRun.new()
	local.keys = FakeKeys.new()
	var effects = local._effect_stats([
		FakeEffect.new("stat_percent_damage", 1, 1, "gain_stats_on_reroll"),
		FakeEffect.new("stat_max_hp", -1, 1, "gain_stats_on_reroll"),
		FakeEffect.new("stat_percent_damage", 3, 1, "stats_end_of_wave"),
		FakeEffect.new("stat_percent_damage", 5),
		FakeEffect.new("reroll_price", -10)
	], 1)
	check(effects.size() == 2 and effects.get("stat_percent_damage") == 5 and effects.get("reroll_price") == -10,
		"Bone Dice and Vigilante Ring do not masquerade as immediate stats, while flat stats and permanent shop discounts still count")

	local.no_duplicate_weapons = true
	var weapon = FakeWeapon.new()
	var upgraded = FakeWeapon.new()
	upgraded.damage = 8
	upgraded.tier = 1
	weapon.upgrades_into = upgraded
	local.run.gear = [weapon, FakeWeapon.new()]
	var context = _context([local._weapon(weapon, 1), local._weapon(weapon, 1)])
	context.character = "character_vagabond"
	context["gear_locked"] = false
	var plan = local.economy.select_build(context)
	var duplicate = local._offer(weapon, 0, 10, context, 1)
	check(local.economy.best_buy(duplicate, context, plan).empty(), "with an empty slot Vagabond cannot buy a second weapon from the same family")
	var different = FakeWeapon.new()
	different.weapon_id = "weapon_pistol"
	check(not local.economy.best_buy(local._offer(different, 0, 10, context, 1), context, plan).empty(),
		"the restriction still allows a different weapon in the same class")
	local.run.slot_available = false
	var full = local.economy.best_buy(local._offer(weapon, 0, 10, context, 1), context, plan)
	check(full.get("combines", false) and full.get("id") == "buy:0:merge:1",
		"without an available slot a legal native purchase can upgrade its same-weapon partner")

func _shop_guards():
	var scene = FakeScene.new()
	root.add_child(scene)
	var pilot = FakePilot.new()
	var local = FakeShop.new()
	local.run = FakeRun.new()
	local.items = FakeItems.new()
	scene.shelf.run = local.run
	pilot.advisor.last_status = "unconfigured"
	scene.shelf._shop_items[0].value = -2
	scene.accept_ready = false
	local.shop(pilot, scene, 1)
	check(scene.shelf.bought == 0 and local.run.gold[1] == 100, "a malformed negative price cannot buy the item")
	check(not pilot.recorded("shop_model_requested") and not pilot.recorded("shop_model_fallback"), "unconfigured advice leaves request and fallback counts unchanged")
	check(scene.pressed == [1] and not pilot.recorded("depart"), "requesting Go does not count as native readiness")
	local.session.ready_requested.at = OS.get_ticks_msec() - 200
	local.shop(pilot, scene, 1)
	local.shop(pilot, scene, 1)
	check(scene.pressed == [1] and pilot.stops == ["shop_ready_unconfirmed"] and not scene._player_pressed_go_button[0],
		"a rejected native Go stops the pilot without retry or touching human readiness")
	local.reset()
	scene.accept_ready = true
	scene.shelf._shop_items[0].value = 20
	local.run.currency_override = 30
	local.shop(pilot, scene, 1)
	check(scene.shelf.bought == 0 and pilot.recorded("depart", "unsupported_shop_currency"), "unsupported currency is never spent")
	local.run.currency_override = -1
	var state = {}
	var missing_price = {"id":"buy:0", "kind":"buy", "slot":0, "item":"item_current"}
	check(not local._apply(pilot, scene, scene.shelf, 1, missing_price, state, 0) and scene.shelf.bought == 0,
		"missing purchase price cannot trigger a native buy")
	var reroll = {"id":"reroll", "kind":"reroll", "price":3}
	check(local._apply(pilot, scene, scene.shelf, 1, reroll, state, 0)
		and local._confirmed(scene, scene.shelf, 1, state.pending), "paid reroll confirms only with its exact debit and increment")
	scene.reroll_increment = 0
	check(local._apply(pilot, scene, scene.shelf, 1, reroll, state, 0)
		and not local._confirmed(scene, scene.shelf, 1, state.pending), "a debit without increment cannot confirm a reroll")
	reroll.price = 0
	scene._reroll_price[1] = 0
	scene.reroll_increment = 1
	scene.reroll_debit = 1
	check(local._apply(pilot, scene, scene.shelf, 1, reroll, state, 0)
		and not local._confirmed(scene, scene.shelf, 1, state.pending), "a free reroll must leave the balance unchanged")
	scene.reroll_debit = 0
	check(local._apply(pilot, scene, scene.shelf, 1, reroll, state, 0)
		and local._confirmed(scene, scene.shelf, 1, state.pending), "free reroll confirms with unchanged balance and increment")

	scene.shelf._shop_items[0].item_data = FakeWeapon.new()
	local.run.gear = [FakeWeapon.new(), FakeWeapon.new()]
	var reconfigure = {"id":"buy:0", "kind":"buy", "slot":0, "item":"item_current", "price":20, "mode":"combine", "weapon_index":0}
	check(local._apply(pilot, scene, scene.shelf, 1, reconfigure, state, 0)
		and local._confirmed(scene, scene.shelf, 1, state.pending), "combine confirms with one fewer weapon and no material transfer")
	local.run.gold[1] -= 1
	check(not local._confirmed(scene, scene.shelf, 1, state.pending), "weapon count reduction alone cannot confirm a combine")
	reconfigure.mode = "recycle"
	check(not local._apply(pilot, scene, scene.shelf, 1, reconfigure, state, 0) and scene.gear_calls == 1,
		"missing recycle credit prevents destructive gear action")
	reconfigure["refund"] = 8
	check(local._apply(pilot, scene, scene.shelf, 1, reconfigure, state, 0)
		and local._confirmed(scene, scene.shelf, 1, state.pending), "recycle confirms with one fewer weapon and its exact credit")
	local.run.gold[1] -= 1
	check(not local._confirmed(scene, scene.shelf, 1, state.pending), "wrong recycle credit cannot authorize the replacement purchase")
	scene.free()

func check(condition, label):
	if not condition:
		failures += 1
		print("FAIL ", label)

func _weapon(id, family, sets, damage, scaling = [], cooldown = 30):
	return {"id":id, "family":family, "sets":sets, "damage":damage, "scaling":scaling, "cooldown":cooldown}

func _context(gear = []):
	return {"character":"character_well_rounded", "weapons":gear, "slots":6, "gold":300, "reserve":0, "wave":4, "final_wave":20,
		"stats":{"stat_max_hp":30, "stat_percent_damage":20}, "avoid":["item_bait"], "combat":{}}

func _spending(e):
	var rich = _context()
	rich.wave = 9
	rich.gold = 1147
	rich["income"] = 300
	var purchase = {"id":"buy:0", "kind":"buy", "price":120, "immediate":true, "tier":2}
	var useful = e.net_value(1.75, rich, purchase)
	check(useful > 0.0, "a wealthy player can buy an affordable rare item with modest immediate damage")
	var bank = rich.duplicate()
	bank["gain_pct_gold_start_wave"] = 20
	check(e.net_value(1.75, bank, purchase) < 0.0, "the same marginal purchase may be skipped while saving earns interest")
	var armed = _weapon("weapon_test", "weapon_test", [], 100)
	rich.weapons = [armed]
	bank.weapons = [armed]
	var card = {"slot":0, "id":"item_test_damage", "price":120, "tier":2, "direct":true,
		"effects":{"stat_percent_damage":4}, "weapon":{}}
	var plan = e.select_build(rich)
	check(e.best_buy(card, rich, plan).net > 0.0 and e.best_buy(card, bank, plan).net < 0.0,
		"the same rare damage card is purchasable with ordinary savings but may not repay lost interest")
	var weak = card.duplicate()
	weak.effects = {"stat_range":1}
	check(e.best_buy(weak, rich, plan).net < 0.0,
		"a token range increase does not justify spending 120 materials even with surplus cash")
	var coupon = {"slot":1, "id":"item_coupon", "price":25, "weapon":{}, "direct":true, "effects":{"items_price":-5}}
	check(e.best_buy(coupon, rich, plan).net > 0, "short-term savings can repay a coupon before clear surplus")
	var gun = _weapon("weapon_smg_2", "weapon_smg", ["set_gun"], 20, [["stat_ranged_damage", 1]])
	var guns = rich.duplicate()
	guns.weapons = [gun, gun, gun, gun, gun, gun]
	var bandana = {"slot":2, "id":"item_bandana", "price":120, "weapon":{}, "direct":true, "effects":{"stat_percent_damage":-10}}
	check(e.best_buy(bandana, guns, e.select_build(guns)).net > 0,
		"gun piercing contributes immediate group damage despite lower single-target stats")
	bank.wave = 19
	rich.wave = 19
	check(e.net_value(1.75, bank, purchase) == e.net_value(1.75, rich, purchase),
		"do not value interest when there is no later shop to spend the proceeds")
	bank.character = "character_saver"
	check(e.net_value(1.75, bank, purchase) < e.net_value(1.75, rich, purchase),
		"Saver still loses immediate damage by spending money in the last shop")
	var unpadded = _context()
	unpadded.gold = 161
	var padded = unpadded.duplicate()
	padded["material_hp_links"] = [[1, 80]]
	var small_purchase = {"kind":"buy", "price":1}
	check(e.net_value(2.0, padded, small_purchase) == e.net_value(2.0, unpadded, small_purchase),
		"Padding does not penalize spending down to exactly 160 materials")
	small_purchase.price = 2
	check(is_equal_approx(e.net_value(2.0, padded, small_purchase) - e.net_value(2.0, unpadded, small_purchase),
		e.option_value({"stat_max_hp":-1}, unpadded)),
		"spending from 161 to 159 materials with Padding loses one max HP")
	padded["hp_cap"] = 29
	check(e.net_value(2.0, padded, small_purchase) == e.net_value(2.0, unpadded, small_purchase),
		"a Handcuffs cap already at 29 prevents the lost raw HP from reducing effective max HP")
	var plain = purchase.duplicate()
	plain.tier = 0
	check(e.net_value(1.75, rich, purchase) > e.net_value(1.75, rich, plain),
		"prefer the rare card when immediate gains and prices are the same")
	plain.immediate = false
	check(e.net_value(1.75, rich, plain) < 0.0 and e.net_value(-1.0, rich, purchase) < 0.0,
		"ample funds do not make weak future gains or harmful purchases worth buying")
	var local = FakeShop.new()
	local.items = FakeItems.new()
	local.roll_value = 200.0
	var scene = FakeScene.new()
	rich.wave = 9
	var speed = {"slot":1, "id":"item_test_speed", "price":90, "tier":1, "direct":true,
		"effects":{"stat_attack_speed":10}, "weapon":{}}
	weak.slot = 2
	weak.id = "item_test_range"
	var offers = [card, speed, weak]
	for preferred in [speed, card]:
		for offer in offers:
			offer["locked"] = false
			offer["forward_value"] = e.best_buy(offer, rich, plan)
		var choice = local._best(local._shop_actions(scene, 1, rich, plan, offers, {}))
		check(choice.get("item") == preferred.id, "buy both useful upgrades in combat value order before refreshing")
		rich.gold -= preferred.price
		rich.stats = e.add_stats(rich.stats, preferred.effects)
		offers.erase(preferred)
	weak.forward_value = e.best_buy(weak, rich, plan)
	var actions = local._shop_actions(scene, 1, rich, plan, offers, {})
	check(actions.has("reroll") and not actions.has("buy:2"),
		"refresh a poor shelf with a promising pool without selecting a negative purchase")
	local.roll_value = 0.0
	actions = local._shop_actions(scene, 1, rich, plan, offers, {})
	check(local._best(actions).kind == "depart", "leave the shop when the stock and refresh offer no gains")
	scene.free()

func _build_routes(e, smg, stick):
	var rail = _weapon("weapon_rail_gun_1", "weapon_rail_gun", ["set_gun","set_heavy"], 30, [["stat_ranged_damage", 0.8]], 50)
	var heavy = _context([smg, rail, rail])
	heavy.wave = 8
	check(e.select_build(heavy, "ranged:gun").id == "ranged:heavy",
		"real heavy weapon investment can change gun synergy while retaining ranged damage")
	var fighting_stick = _weapon("weapon_fighting_stick_1", "weapon_fighting_stick", ["set_primitive","set_medieval"],
		8, [["stat_melee_damage", 0.5],["stat_levels", 0.75]])
	var ghost = _weapon("weapon_ghost_flint_1", "weapon_ghost_flint", ["set_ethereal"], 6, [["stat_melee_damage", 1.0]], 30)
	ghost["growth"] = 1.0
	check(e.select_build(_context([ghost])).id == "melee:ethereal", "ethereal is a synergy alongside melee scaling")
	check(e.select_build(_context([fighting_stick])).synergy != "stick",
		"Fighting Stick does not count toward Stick stacking")
	check(e.weapon_totals([stick, fighting_stick], {})[0] == e.weapon_totals([stick], {})[0] + e.weapon_totals([fighting_stick], {})[0],
		"primitive membership does not trigger Stick damage for a different weapon family")
	var local = FakeShop.new()
	local.keys = FakeKeys.new()
	local.run = FakeRun.new()
	var burn = local._sources([FakeBurnEffect.new()])
	var turret = local._sources([FakeTurretEffect.new()])
	check(turret.structures[0].rate == 60.0 / 32.0 and turret.structures[0].scaling[0][0] == "stat_engineering",
		"adapter reads actual turret scaling and frame cooldown")
	var mine_effect = FakeTurretEffect.new()
	mine_effect.spawn_cooldown = 12
	var mine = local._sources([mine_effect])
	check(abs(mine.structures[0].rate - 1.0 / 12.0) < 0.000001,
		"timed mines use deployment rate instead of the mine's weapon cooldown")
	check(abs(e.weapon_totals([], {"structure_attack_speed":100}, mine)[0] - 2.0 * e.weapon_totals([], {}, mine)[0]) < 0.00001,
		"structure speed increases the frequency of timed deployments as well as turret fire")
	var wand = _weapon("weapon_wand_1", "weapon_wand", ["set_elemental"], 1, [["stat_elemental_damage", 0.5]], 50)
	wand["sources"] = burn
	var wand_context = _context([wand])
	var wand_plan = e.select_build(wand_context)
	check(wand_plan.id == "elemental:elemental" and e.weapon_totals([wand], {})[0] > e.weapon_metrics(wand, {}, 1)[0],
		"wand burning contributes power independently of the weak projectile")
	var snake = local._effect_stats([FakeEffect.new("burning_spread", 1)], 1)
	check(snake.get("burning_spread") == 1 and e.option_value(snake, wand_context) > 0,
		"Snake's spread survives resource extraction and increases the value of existing burns")
	var wand_dps = e.weapon_totals([wand], {})[0]
	check(abs(e.weapon_totals([wand], {"stat_percent_damage":100})[0] - 2.0 * wand_dps) < 0.00001,
		"weapon damage bonuses apply to both direct impacts and intrinsic burns")
	var sausage = FakeBurnEffect.new()
	sausage.burning_data.damage = 1
	sausage.burning_data.chance = 0.25
	sausage.burning_data.is_global_burn = true
	var proc = local._sources([sausage], true)
	check(abs(e.weapon_totals([wand], {}, proc)[0] - wand_dps - 1.0) < 0.00001,
		"global burning strengthens an intrinsic burn without adding a conflicting second proc")
	var unarmed = _context()
	unarmed["sources"] = proc
	check(e.select_build(unarmed).id == "adaptive:none",
		"Scared Sausage cannot suggest elemental investment without an attack weapon")
	unarmed.sources = e.merge_sources(proc, turret)
	check(e.select_build(unarmed).route == "engineering" and not e.route_evidence(unarmed).has("elemental"),
		"a standalone turret still supports Engineering without enabling global weapon burning")
	check(e.upgrade_value({"stat_elemental_damage":3}, wand_context, wand_plan) > e.option_value({"stat_elemental_damage":3}, wand_context),
		"level-up scoring accounts for a credible elemental plan")
	var taser = _weapon("weapon_taser_1", "weapon_taser", ["set_support","set_elemental"], 6, [["stat_elemental_damage", 0.8]], 50)
	taser["support"] = 0.9
	check(e.select_build(_context([taser])).id == "elemental:support",
		"the same elemental attribute can support a different utility synergy")
	var wrench = _weapon("weapon_wrench_1", "weapon_wrench", ["set_tool"], 12, [["stat_melee_damage", 1.0]], 55)
	wrench["sources"] = turret
	var engineering = _context([wrench])
	engineering.character = "character_engineer"
	var engineering_plan = e.select_build(engineering)
	check(engineering_plan.id == "engineering:tool" and engineering_plan.ratings.empty()
		and e.upgrade_value({"stat_engineering":4}, engineering, engineering_plan) > 0,
		"wrench turret supports Engineering without applying Well-Rounded item ratings to Engineer")
	var turret_card = {"id":"item_turret","weapon":{},"effects":{},"sources":turret}
	check(e.offer_value(turret_card, engineering, engineering_plan) > 0,
		"a structure item with zero flat stats is valued for its damage")
	check(e.weapon_totals([], {"stat_percent_damage":100}, turret)[0] == e.weapon_totals([], {}, turret)[0]
		and e.weapon_totals([], {"structure_percent_damage":100}, turret)[0] > e.weapon_totals([], {}, turret)[0],
		"regular turrets are scaled by structure damage, independent of player damage")
	var improved_tools = local._effect_stats([FakeEffect.new("stat_attack_speed", 10),
		FakeEffect.new("stat_attack_speed", 50, 1, "structures_cooldown_reduction")], 1)
	check(improved_tools.get("stat_attack_speed") == 10 and improved_tools.get("structure_haste_from_attack_speed") == 50,
		"Improved Tools inherits part of player speed without granting a flat fifty percent player bonus")
	check(e.weapon_totals([], improved_tools, turret)[0] > e.weapon_totals([], {"stat_attack_speed":10}, turret)[0],
		"the same upgrade increases turret attack rate through its conditional inheritance")
	var mixed = _context([smg, ghost])
	var mixed_plan = e.select_build(mixed)
	check(mixed_plan.route == "mixed" and mixed_plan.id.begins_with("mixed-melee-ranged:"),
		"the mixed route identifies its actual stat pair")
	var alternate = ghost.duplicate()
	alternate.scaling = [["stat_elemental_damage", 1.0]]
	var next_mix = e.select_build(_context([smg, alternate]), mixed_plan.id)
	check(next_mix.id.begins_with("mixed-elemental-ranged:") and next_mix.id != mixed_plan.id,
		"a previous mixed-build choice cannot silently attach to a different stat pair")
	mixed.stats.stat_ranged_damage = 20
	check(e.select_build(mixed).route == "ranged", "invested ranged stats can break a mixed build toward the ranged route")
	check(e.select_build(_context()).id == "adaptive:none", "no invented specialization without relevant equipment")

func _immediate_power(e):
	var knife = _weapon("weapon_knife_1", "weapon_knife", ["set_precise"], 10, [["stat_melee_damage", 1]])
	var ctx = _context([knife, knife, knife, knife, knife, knife])
	ctx.gold = 52
	ctx.combat = {"max_hit":1, "min_hp":30, "max_threats":10, "clear_surplus":false}
	var plan = e.select_build(ctx)
	var attack = {"stat_attack_speed":5}
	var luck = {"stat_luck":10}
	check(e.upgrade_value(attack, ctx, plan) > e.upgrade_value(luck, ctx, plan),
		"full health while kiting does not justify choosing luck over immediate damage")
	check(e.upgrade_value(attack, ctx, plan) > e.upgrade_value({"stat_harvesting":8}, ctx, plan),
		"early harvesting cannot outrank useful attack speed without clear surplus")
	var familiar = {"slot":0, "id":"weapon_knife_2", "weapon":_weapon("weapon_knife_2", "weapon_knife",
		["set_precise"], 11, knife.scaling), "price":20, "direct":false, "reconfigure":true}
	var stronger = familiar.duplicate()
	stronger.id = "weapon_spear_2"
	stronger.weapon = _weapon(stronger.id, "weapon_spear", ["set_primitive"], 12, knife.scaling)
	var swap = e.best_buy(stronger, ctx, plan)
	check(not swap.empty() and swap.net > e.best_buy(familiar, ctx, plan).net,
		"a full melee loadout can leave its synergy to gain more immediate damage")
	var growth = familiar.duplicate(true)
	growth.weapon["growth"] = 1.0
	check(e.best_buy(growth, ctx, plan).net < swap.get("net", -INF),
		"future growth cannot displace a stronger immediate replacement under pressure")
	ctx.combat.clear_surplus = true
	check(e.upgrade_value(luck, ctx, plan) > e.upgrade_value(attack, ctx, plan),
		"confirmed clear surplus allows an early luck investment")
	check(e.best_buy(growth, ctx, plan).net > e.best_buy(familiar, ctx, plan).net,
		"growth has upside when the current loadout clears comfortably")
	var bank = {"slot":0, "id":"item_piggy_bank", "weapon":{}, "direct":true,
		"price":80, "effects":{"gain_pct_gold_start_wave":20}}
	ctx.gold = 1147
	check(e.best_buy(bank, ctx, plan).net > 0, "a bank can pay for itself on a surplus balance")
	ctx.gold = 450
	check(e.best_buy(bank, ctx, plan).net < 0, "bank purchase cost must be removed from the interest-bearing balance")
	ctx.gold = 1147
	ctx.wave = 19
	check(e.best_buy(bank, ctx, plan).net < 0, "no shop remains to use interest after the last departure")
	ctx.wave = 9
	ctx.combat = {}
	check(e.best_buy(bank, ctx, plan).net < 0 and e.upgrade_value(luck, ctx, plan) == 0,
		"missing pressure telemetry never establishes enough surplus to chase growth")

func _init():
	var e = Economy.new()
	_immediate_power(e)
	var smg = _weapon("weapon_smg_1", "weapon_smg", ["set_gun"], 4, [["stat_ranged_damage", 1]], 30)
	var ctx = _context([smg])
	var plan = e.select_build(ctx)
	check(Shopping.new() != null, "game adapter can be loaded by Godot")
	check(plan.id == "ranged:gun", "starting SMG uses its ranged scaling and gun set")
	check(e.builds(ctx).size() >= 2, "the active route can keep its class or allow a neutral synergy")
	check(e.option_value({"stat_ranged_damage":4}, ctx) > e.option_value({"stat_attack_speed":10}, ctx), "upgrades favor scaling on low base damage")
	check(e.option_value({"stat_melee_damage":4}, ctx) == 0, "off-build scaling does not improve the gun")
	var slow = smg.duplicate()
	slow["cooldown"] = 1
	check(e.weapon_metrics(slow, {"stat_attack_speed":100}, 1)[0] == e.weapon_metrics(slow, {"stat_attack_speed":1000}, 1)[0], "attack speed cannot beat the cooldown floor")
	var power = smg.duplicate()
	power["crit"] = 0.25
	power["crit_multiplier"] = 2.0
	power["projectiles"] = 3
	check(abs(e.weapon_metrics(power, {"stat_ranged_damage":2,"stat_percent_damage":50}, 1)[0] - 67.5) < 0.001, "DPS includes scaled damage, projectile count and expected crit damage")
	var stick = _weapon("weapon_stick_1", "weapon_stick", ["set_primitive"], 8, [["stat_melee_damage", 1]])
	stick["stack_damage"] = 4
	check(e.weapon_totals([stick, stick], {})[0] > 2.0 * e.weapon_totals([stick], {})[0], "sticks gain their same-family damage")
	var stick_plan = e.select_build(_context([stick]), "ranged:gun")
	check(stick_plan.id == "melee:stick", "actual same-family stacking selects the stick synergy")
	_build_routes(e, smg, stick)
	var hp_need = ctx.duplicate(true)
	hp_need["combat"] = {"max_hit":20.0,"damage_per_second":9.0,"min_hp":2,"max_threats":55}
	var hp_safe = ctx.duplicate(true)
	hp_safe["combat"] = {"max_hit":2.0,"damage_per_second":0.1,"min_hp":27,"max_threats":10,"clear_surplus":true}
	check(e.option_value({"stat_max_hp":8}, hp_need) > e.option_value({"stat_max_hp":8}, hp_safe), "danger makes life upgrades higher priority")
	check(e.recurring_value({"stat_luck":10}, hp_safe) > e.recurring_value({"stat_luck":10}, hp_need), "surplus combat power opens long-term economy")
	var late = hp_safe.duplicate(true)
	late.wave = 18
	check(e.recurring_value({"stat_harvesting":5}, hp_safe) > e.recurring_value({"stat_harvesting":5}, late), "harvest matters earlier because of payback horizon")
	check(e.recurring_value({"free_rerolls":1,"reroll_price":-25}, ctx) > 0, "future free rolls and discounts can justify purchase")
	var roll = e.tier_distribution(13, 40)
	var plain = e.tier_distribution(13, 0)
	check(roll[3] > plain[3] and abs(roll[0] + roll[1] + roll[2] + roll[3] - 1.0) < 0.0001, "luck increases high tier probability while conserving total probability")
	check(abs(e.expected_best([[10,0.25]], 2) - 4.375) < 0.0001, "adding shop slots increases the probability of at least one good offer")
	check(e.allow_reroll(0, ctx, 0, 0, 0, 4), "a free refresh is useful when ready to leave")
	check(not e.allow_reroll(5, ctx, 4, 100, 0, 4), "refreshes share the configured budget")
	check(e.remaining_reroll_budget({"reroll_spent":17}, 20) == 20, "local rerolls use the current balance without subtracting previous payments again")
	check(e.remaining_reroll_budget({"reroll_budget":20, "reroll_spent":17}, 20) == 3, "a model cap tracks cumulative paid rerolls")
	check(not e.allow_reroll(5, ctx, 200, 20, 20, 4), "do not reroll away greater guaranteed value")
	check(not e.allow_reroll(0, ctx, 0, 100, 0, 0), "cannot refresh when every slot is locked")
	var offer = {"slot":2, "id":"weapon_smg_1", "price":25, "weapon":smg, "effects":{}, "direct":true, "lockable":true}
	var low = ctx.duplicate()
	low.gold = 20
	check(e.best_buy(offer, low, plan).empty(), "do not spend unavailable materials")
	var alt = offer.duplicate()
	alt.weapon = _weapon("weapon_pistol_1", "weapon_pistol", ["set_gun"], 6)
	alt.id = "weapon_pistol_1"
	var off = offer.duplicate()
	off.weapon = _weapon("weapon_knife_1", "weapon_knife", ["set_precise"], 6)
	off.id = "weapon_knife_1"
	check(e.best_buy(alt, ctx, plan).net > e.best_buy(off, ctx, plan).net, "fill empty slots with matching weapon class")
	var full = _context([smg,smg,smg,smg,smg,smg])
	var bad = off.duplicate()
	bad.direct = false
	bad["reconfigure"] = true
	bad.weapon = _weapon("weapon_knife_1", "weapon_knife", [], 1)
	check(e.best_buy(bad, full, plan).empty(), "never sell working equipment for an inferior replacement")
	var upgraded = smg.duplicate()
	upgraded.id = "weapon_smg_2"
	upgraded.damage = 8
	var pair = smg.duplicate()
	pair["upgraded"] = upgraded
	pair["partner"] = 1
	full.weapons[0] = pair
	var upgrade = offer.duplicate()
	upgrade.weapon = _weapon("weapon_smg_3", "weapon_smg", ["set_gun"], 11, [["stat_ranged_damage", 1.0]])
	upgrade.id = upgrade.weapon.id
	upgrade.direct = false
	upgrade["reconfigure"] = true
	var improved = e.best_buy(upgrade, full, plan)
	check(improved.get("mode") == "combine", "combine only to free a slot for a new weapon that improves the final lineup")
	var reweighted = full.duplicate(true)
	# The choice must actually trade damage for material value, outside surplus pricing.
	reweighted.gold = 100
	reweighted["income"] = 100
	for held in reweighted.weapons:
		held["refund"] = 5
	upgrade.price = 1
	var combine = e.best_buy(upgrade, reweighted, plan)
	reweighted["weights"] = {"damage":0.1}
	var recycle = e.best_buy(upgrade, reweighted, plan)
	check(combine.get("mode") == "combine" and recycle.get("mode") == "recycle" and combine.id != recycle.id,
		"model reranking cannot turn an approved combine identifier into a recycle command")
	var retained = ctx.duplicate(true)
	retained.character = "character_saver"
	var purchase = {"price":250}
	var ordinary = retained.duplicate()
	ordinary.character = "character_well_rounded"
	check(e.net_value(20, retained, purchase) < e.net_value(20, ordinary, purchase), "consider actual damage lost when spending materials on Saver")
	var crate = {"slot":0,"id":"item_bad","price":120,"weapon":{},"effects":{"stat_armor":-4},"direct":true}
	check(e.best_buy(crate, ctx, plan, false).net < 0, "crate recycling accounts for negative stats and the material opportunity cost")
	var unaffordable = offer.duplicate()
	unaffordable.price = 70
	check(e.can_lock(unaffordable, {"value":60,"net":12}, low), "save valuable weapons that expected income can cover")
	unaffordable["expired"] = true
	check(not e.can_lock(unaffordable, {"value":60,"net":12}, low), "a previously expired lock cannot be renewed for a third wave")
	check(not e.lock_expired(5, 4, true) and e.lock_expired(6, 4, true), "the same offer can only be held over two waves")
	check(e.lock_expired(14, -1, true), "a resumed lock with unknown age cannot bypass the duration limit")
	_spending(e)
	_co_op_shop()
	_shop_guards()
	_native_pricing()
	print("PILOT failures: ", failures)
	quit(failures)

