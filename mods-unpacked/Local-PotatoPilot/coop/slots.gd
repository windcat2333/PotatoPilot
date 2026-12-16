extends Reference

static func controlled_index(enabled: bool, paused: bool, coop: bool, count: int, registered: bool) -> int:
	if not enabled or paused:
		return -1
	if coop:
		return 1 if count == 2 and registered else -1
	return 0 if count == 1 else -1


static func save_fingerprint(state: Dictionary) -> String:
	# The game rebuilds derived fields such as active_sets with mixed integer/string keys.
	# Use only identity and progress fields that survive a native save/load cycle.
	if not state.has_all(["current_zone", "current_wave", "current_difficulty", "is_endless_run", "players_data"]):
		return ""
	var players = state.players_data
	if not players is Array or players.size() != 2:
		return ""
	var identity = [str(state.current_zone), int(state.current_wave), int(state.current_difficulty), bool(state.is_endless_run)]
	for player in players:
		if not player is Dictionary or not player.has_all(["current_character", "current_level", "current_xp", "gold", "weapons", "items"]):
			return ""
		if not player.current_character is String or player.current_character.empty():
			return ""
		var build = [player.current_character, int(player.current_level), int(player.current_xp), int(player.gold)]
		for inventory in [player.weapons, player.items]:
			if not inventory is Array:
				return ""
			var ids = []
			for entry in inventory:
				if not entry is Dictionary or not entry.get("my_id") is String or entry.my_id.empty():
					return ""
				ids.append(entry.my_id)
			build.append(ids)
		identity.append(build)
	return JSON.print(identity).sha256_text()


static func resume_matches(marker: String, state: Dictionary, coop: bool, count: int) -> bool:
	return coop and count == 2 and not marker.empty() and marker == save_fingerprint(state)
