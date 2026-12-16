extends "res://singletons/progress_data.gd"


func save_run_state(shop_items := [], reroll_count := [], paid_reroll_count := [], initial_free_rerolls := [], free_rerolls := [], item_steals := []) -> void:
	.save_run_state(shop_items, reroll_count, paid_reroll_count, initial_free_rerolls, free_rerolls, item_steals)
	if saved_run_state is Dictionary and CoopService.has_method("pilot_save_roster"):
		CoopService.call("pilot_save_roster", saved_run_state)
