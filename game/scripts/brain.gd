extends Node
## Local LLM client (autoload "Brain"). Talks to llama.cpp's server
## (OpenAI-compatible) on 127.0.0.1:8089. Starts it if it isn't running and
## stops it on exit. If the model is unavailable every call falls back to a
## written line, so the game always works.

const HOST := "http://127.0.0.1:8089"
const PORT := 8089

var online := false
var _pid := -1
var _busy := false
var _queue: Array = []
var _http: HTTPRequest
var _health: HTTPRequest
var _cur: Dictionary = {}

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	add_child(_http)
	_http.request_completed.connect(_on_done)
	_health = HTTPRequest.new()
	_health.timeout = 2.0
	add_child(_health)
	_health.request_completed.connect(_on_health)
	if "--no-llm" in OS.get_cmdline_user_args():
		return
	_health.request(HOST + "/health")
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(_poll_health)
	add_child(t)

func _poll_health() -> void:
	if _health.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_health.request(HOST + "/health")

var _tried_start := false
func _on_health(result: int, code: int, _h, _b) -> void:
	var was := online
	online = result == HTTPRequest.RESULT_SUCCESS and code == 200
	if online and not was:
		print("[brain] LLM online")
		_pump()
	if not online and not _tried_start and not ("--no-autostart" in OS.get_cmdline_user_args()):
		_tried_start = true
		_start_server()

func _start_server() -> void:
	var root := Game.root()
	var model := root.path_join("llm/models/qwen3-4b-instruct-q4km.gguf")
	# newer llama.cpp builds have one llama.exe with a "serve" command
	var exe := root.path_join("llm/llama-server.exe")
	var args: Array[String] = []
	if not FileAccess.file_exists(exe):
		exe = root.path_join("llm/llama.exe")
		args = ["serve"]
	if not FileAccess.file_exists(exe) or not FileAccess.file_exists(model):
		print("[brain] no local LLM found, using written lines")
		return
	args.append_array(["-m", model, "-ngl", "99", "-c", "4096", "-np", "1",
		"--port", str(PORT), "--host", "127.0.0.1", "--log-disable"])
	_pid = OS.create_process(exe, args, false)
	print("[brain] started llama-server pid ", _pid)

func _exit_tree() -> void:
	if _pid > 0:
		OS.kill(_pid)

## Ask for one line. `cb` receives the text (or `fallback` if offline/failed).
## Low-priority requests (barks) are dropped if the queue is long.
func ask(system: String, messages: Array, cb: Callable, fallback: String, priority := false, max_tokens := 70) -> void:
	if not online:
		cb.call.call_deferred(fallback)
		return
	if not priority and _queue.size() >= 2:
		cb.call.call_deferred(fallback)
		return
	var job := {"system": system, "messages": messages, "cb": cb, "fallback": fallback, "max": max_tokens}
	if priority:
		_queue.push_front(job)
	else:
		_queue.append(job)
	_pump()

func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	_cur = _queue.pop_front()
	var msgs: Array = [{"role": "system", "content": _cur["system"]}]
	msgs.append_array(_cur["messages"])
	var body := JSON.stringify({
		"messages": msgs, "max_tokens": _cur["max"], "temperature": 0.85,
		"top_p": 0.9, "repeat_penalty": 1.1, "stream": false,
	})
	_busy = true
	var err := _http.request(HOST + "/v1/chat/completions", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_finish(_cur["fallback"])

func _on_done(result: int, code: int, _h, body: PackedByteArray) -> void:
	var text: String = _cur.get("fallback", "")
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var j = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary and j.has("choices"):
			text = _clean(str(j["choices"][0]["message"]["content"]), text)
	else:
		online = false
	_finish(text)

func _finish(text: String) -> void:
	var cb: Callable = _cur.get("cb", Callable())
	_busy = false
	_cur = {}
	if cb.is_valid():
		cb.call(text)
	_pump()

func _clean(t: String, fallback: String) -> String:
	var re := RegEx.new()
	re.compile("\\*[^*]*\\*|\\([^)]*\\)|<[^>]*>")
	t = re.sub(t, "", true).strip_edges()
	if t.find(":") > 0 and t.find(":") < 18:
		t = t.substr(t.find(":") + 1).strip_edges()
	t = t.trim_prefix("\"").trim_suffix("\"").strip_edges()
	return fallback if t.length() < 2 else t
