extends SceneTree

const Advisor = preload("res://mods-unpacked/Local-PotatoPilot/advisor.gd")

class SimulatedAdvisor:
	extends "res://mods-unpacked/Local-PotatoPilot/advisor.gd"

	var starts = 0

	func _start_http(_now) -> void:
		starts += 1

	func respond(body: String, generation: int, code := 200) -> void:
		_completed(HTTPRequest.RESULT_SUCCESS, code, [], body.to_utf8(), generation)


var failures = 0

func check(ok, label):
	if not ok:
		failures += 1
		print("FAIL ", label)


func envelope(content) -> String:
	return JSON.print({"choices":[{"message":{"content":JSON.print(content)}}]})


func _init():
	var req = {"request_id":"shop-p2-1", "snapshot":{"gold":50, "build_options":["ranged", "melee"]},
		"actions":[{"id":"buy-2"}, {"id":"depart"}]}
	var valid = {"request_id":req.request_id, "action":"buy-2", "build":"ranged",
		"weights":{"luck":1.25}, "reroll_budget":30}
	check(JSON.print(Advisor._decode(req, envelope(valid)), "", true) == JSON.print(valid, "", true),
		"legal action and strategic advice reach shopping")
	for invalid in [
		{"action":"buy-7"},
		{"build":"missing"},
		{"weights":{"luck":3.1}},
		{"weights":{"luck":"2"}},
		{"weights":{"custom":1}},
		{"reroll_budget":51},
		{"reroll_budget":1.5},
		{"unexpected":"other"}
	]:
		var response = valid.duplicate(true)
		response.merge(invalid, true)
		check(Advisor._decode(req, envelope(response)).empty(), "never forward invalid strategy %s" % invalid)
	check(Advisor._decode(req, envelope({"request_id":"old", "action":"buy-2"})).empty(),
		"valid action from another snapshot must not reach current shop")
	check(Advisor._decode(req, "{").empty(), "malformed API body falls back to local")
	check(Advisor._decode(req, '{"choices":[{"message":{"content":"not JSON"}}]}').empty(),
		"malformed model message falls back to local")
	check(Advisor._endpoint("https://provider.invalid/v1/") == "https://provider.invalid/v1/chat/completions",
		"HTTPS provider path supports normal compatible model endpoints")
	check(Advisor._endpoint("http://127.0.0.1:1234/v1") == "http://127.0.0.1:1234/v1/chat/completions",
		"explicit loopback model is usable without TLS")
	for invalid_url in ["http://provider.invalid/v1", "http://localhost.provider.invalid/v1",
		"http://localhost@provider.invalid/v1", "http://127.0.0.1:8000:1/v1", "https://"]:
		check(Advisor._endpoint(invalid_url).empty(), "avoid sending credentials to insufficiently secured endpoint")

	var advisor = SimulatedAdvisor.new()
	var now = OS.get_ticks_msec()
	check(advisor.advise(req, now + 1000) == null and advisor.starts == 1, "starting a request does not block the shop")
	check(advisor.advise(req.duplicate(true), now + 1000) == null and advisor.starts == 1,
		"polling the same snapshot does not start another HTTP request")
	var first_generation = advisor._generation
	advisor.respond(envelope(valid), first_generation)
	check(JSON.print(advisor.advise(req, now + 1000), "", true) == JSON.print(valid, "", true),
		"current response is returned while eligible")
	advisor.reset()
	advisor.advise(req, now + 1000)
	advisor.respond(envelope(valid), first_generation)
	check(advisor.advise(req, now + 1000) == null, "late callback from reset cannot affect reused request id")
	var new_generation = advisor._generation
	advisor.respond(envelope(valid), new_generation, 301)
	check(advisor.advise(req, now + 1000).empty(), "non-successful HTTP status never supplies advice")
	check(advisor.advise(req, OS.get_ticks_msec() - 1).empty(), "elapsed budget cancels the request")
	check(advisor.advise(req, now + 1000).empty(), "polling cannot extend an elapsed deadline")
	advisor.free()

	var probe = Advisor.new()
	var prev_thinking = OS.get_environment("POTATO_THINKING")
	var prev_json = OS.get_environment("POTATO_JSON_MODE")
	OS.set_environment("POTATO_THINKING", "disabled")
	check(probe._payload("deepseek-flash", "{}").get("thinking", {}).get("type", "") == "disabled",
		"configured thinking switch reaches the request body")
	OS.set_environment("POTATO_THINKING", "sideways")
	check(not probe._payload("m", "{}").has("thinking"), "unknown thinking mode is ignored")
	OS.set_environment("POTATO_THINKING", "enabled")
	OS.set_environment("POTATO_JSON_MODE", "1")
	check(probe._payload("m", "{}").get("response_format", {}).get("type", "") == "json_object",
		"JSON output mode is opt-in")
	OS.set_environment("POTATO_THINKING", prev_thinking)
	OS.set_environment("POTATO_JSON_MODE", prev_json)
	probe.free()

	var plain = Advisor.new()
	var previous_base = OS.get_environment("POTATO_API_BASE")
	OS.set_environment("POTATO_API_BASE", "")
	check(plain.advise(req, OS.get_ticks_msec() + 1000).empty() and plain.last_status == "unconfigured",
		"missing provider config falls back immediately without opening any connection")
	OS.set_environment("POTATO_API_BASE", previous_base)
	plain.free()
	print("PILOT failures: ", failures)
	quit(failures)
