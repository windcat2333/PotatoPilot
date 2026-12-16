extends Node

const WEIGHTS = ["damage", "survival", "luck", "harvesting", "economy"]
const SYSTEM_PROMPT = """You are a Brotato shop strategy advisor. Use the supplied snapshot and legal actions.
Return only a JSON object with the exact request_id and optional action (one supplied action id),
build (one supplied build_options entry), weights (damage, survival, luck, harvesting, economy from 0 to 3),
and reroll_budget (integer between 0 and current gold). All numeric weights multiply the local scores.
Prefer the local recommendation. Until combat.clear_surplus is true, prioritize immediate damage over growth
and set labels. Spend on useful combat gains, accounting for interest and damage from held materials.
No markdown or explanation."""

var last_status = "idle"
var _http: HTTPRequest
var _generation = 0
var _request = {}
var _request_json = ""
var _cutoff = 0
var _result = null


func advise(request, cutoff_ms):
	if not _valid_request(request):
		reset()
		last_status = "bad_request"
		return {}
	var now = OS.get_ticks_msec()
	if request.request_id != _request.get("request_id", ""):
		reset()
		_request = request.duplicate(true)
		_request_json = JSON.print(_request, "", true)
		_cutoff = int(cutoff_ms)
		if now < _cutoff:
			_start_http(now)
	else:
		_cutoff = min(_cutoff, int(cutoff_ms))
		if JSON.print(request, "", true) != _request_json:
			_dispose_http()
			_result = {}
			last_status = "changed_request"
	if now >= _cutoff:
		_dispose_http()
		_result = {}
		last_status = "timeout"
	return _result


func reset() -> void:
	_dispose_http()
	_request = {}
	_request_json = ""
	_cutoff = 0
	_result = null
	last_status = "idle"


func _start_http(now) -> void:
	var base = OS.get_environment("POTATO_API_BASE").strip_edges()
	var model = OS.get_environment("POTATO_MODEL").strip_edges()
	var key = OS.get_environment("POTATO_API_KEY")
	if base.empty() or model.empty() or key.empty():
		_result = {}
		last_status = "unconfigured"
		return
	var endpoint = _endpoint(base)
	if endpoint.empty() or "\r" in key or "\n" in key:
		_result = {}
		last_status = "invalid_config"
		return
	var payload = _payload(model, _request_json)
	var headers = PoolStringArray(["Content-Type: application/json", "Authorization: Bearer " + key])
	_http = HTTPRequest.new()
	_http.max_redirects = 0
	_http.body_size_limit = 65536
	_http.timeout = float(_cutoff - now) / 1000.0
	add_child(_http)
	_http.connect("request_completed", self, "_completed", [_generation], CONNECT_ONESHOT)
	if _http.request(endpoint, headers, true, HTTPClient.METHOD_POST, JSON.print(payload)) != OK:
		_dispose_http()
		_result = {}
		last_status = "request_failed"
		return
	last_status = "pending"


func _payload(model, request_json) -> Dictionary:
	var payload = {"model":model, "messages":[
		{"role":"system", "content":SYSTEM_PROMPT},
		{"role":"user", "content":request_json}
	]}
	var thinking = OS.get_environment("POTATO_THINKING").strip_edges().to_lower()
	if thinking in ["enabled", "disabled"]:
		payload["thinking"] = {"type":thinking}
	if OS.get_environment("POTATO_JSON_MODE").strip_edges() == "1":
		payload["response_format"] = {"type":"json_object"}
	return payload


func _dispose_http() -> void:
	_generation += 1
	if is_instance_valid(_http):
		_http.cancel_request()
		_http.queue_free()
		_http = null


func _completed(result, code, _headers, body, generation) -> void:
	if generation != _generation:
		return
	_dispose_http()
	_result = {}
	if OS.get_ticks_msec() >= _cutoff or result == HTTPRequest.RESULT_TIMEOUT:
		last_status = "timeout"
		return
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		last_status = "response_failed"
		return
	_result = _decode(_request, body.get_string_from_utf8())
	last_status = "valid" if not _result.empty() else "invalid_response"


static func _endpoint(base: String) -> String:
	for invalid in ["\r", "\n", "\t", " ", "?", "#", "@", "\\", "%"]:
		if invalid in base:
			return ""
	var secure = base.begins_with("https://")
	if not secure and not base.begins_with("http://"):
		return ""
	var authority = base.substr(8 if secure else 7).get_slice("/", 0)
	if authority.empty():
		return ""
	if not secure:
		var is_loopback = false
		for host in ["localhost", "127.0.0.1", "[::1]"]:
			if authority == host:
				is_loopback = true
				break
			if authority.begins_with(host + ":"):
				var port = authority.substr(host.length() + 1)
				is_loopback = port.is_valid_integer() and int(port) > 0 and int(port) <= 65535
				break
		if not is_loopback:
			return ""
	return base.rstrip("/") + "/chat/completions"


static func _valid_request(request) -> bool:
	if not request is Dictionary or not request.get("request_id") is String \
		or request.request_id.empty() or not request.get("snapshot") is Dictionary \
		or not request.get("actions") is Array:
		return false
	var snapshot = request.snapshot
	if not snapshot.get("build_options") is Array or not _number(snapshot.get("gold")) or snapshot.gold < 0:
		return false
	for candidate in request.actions:
		if not candidate is Dictionary or not candidate.get("id") is String or candidate.id.empty():
			return false
	return true


static func _decode(request: Dictionary, json: String) -> Dictionary:
	if not _valid_request(request):
		return {}
	var decoded = _object(json)
	if decoded.empty():
		return {}
	var choices = decoded.get("choices")
	if not choices is Array or choices.empty() or not choices[0] is Dictionary:
		return {}
	var message = choices[0].get("message")
	if not message is Dictionary or not message.get("content") is String:
		return {}
	var advice = _object(message.content)
	if advice.get("request_id", "") != request.request_id:
		return {}
	for field in advice:
		if not field in ["request_id", "action", "build", "weights", "reroll_budget"]:
			return {}
	if advice.has("action"):
		var legal = false
		for candidate in request.actions:
			if advice.action is String and advice.action == candidate.id:
				legal = true
				break
		if not legal:
			return {}
	if advice.has("build") and (not advice.build is String or not advice.build in request.snapshot.build_options):
		return {}
	if advice.has("weights"):
		if not advice.weights is Dictionary:
			return {}
		for key in advice.weights:
			var weight = advice.weights[key]
			if not key in WEIGHTS or not _number(weight) or weight < 0 or weight > 3:
				return {}
	if advice.has("reroll_budget"):
		var budget = advice.reroll_budget
		if not _number(budget) or budget < 0 or budget > request.snapshot.gold or floor(budget) != budget:
			return {}
		advice.reroll_budget = int(budget)
	return advice


static func _object(text: String) -> Dictionary:
	var json = text.strip_edges()
	if not json.begins_with("{") or not json.ends_with("}"):
		return {}
	var parsed = JSON.parse(json)
	return parsed.result if parsed.error == OK and parsed.result is Dictionary else {}


static func _number(value) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_REAL] and not is_nan(value) and not is_inf(value)
