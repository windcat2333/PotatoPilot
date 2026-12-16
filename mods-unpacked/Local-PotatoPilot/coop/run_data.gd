extends "res://singletons/run_data.gd"


func resume_from_state(state: Dictionary) -> void:
	var serialized = ProgressDataLoaderV3.new().serialize_run_state(state) if state.get("is_coop_run", false) else {}
	.resume_from_state(state)
	if CoopService.has_method("pilot_restore_roster"):
		CoopService.call("pilot_restore_roster", serialized)
