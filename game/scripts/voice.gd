extends Node
## Voices for the stalkers (autoload "Voice"): sends lines to the local
## Chatterbox Turbo server (voice/voice_server.py), one sentence at a time, and
## plays them from the speaker's position (or over the radio). The subtitle
## appears when the audio starts. If the server is missing, slow or out of
## memory, lines fall back to subtitles only.

signal started(npc, text: String, radio: bool)

const FIRST_TIMEOUT := 9.0    # seconds to wait for the first sentence before giving up on audio
const MAX_PENDING := 3        # barks beyond this are shown as subtitles only

var online := false
var enabled := true
var live := true              # speak improvised lines (needs Chatterbox and 3 GB of video memory)
var _pid := -1
var _port := 8090
var _http: HTTPRequest
var _health: HTTPRequest
var _queue: Array = []        # segments waiting for synthesis: {"utt", "idx"}
var _busy := false
var _cur: Dictionary = {}
var _utts: Array = []         # utterances in flight
var _radio_bus := -1
var _squelch: AudioStream

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 25.0
	add_child(_http)
	_http.request_completed.connect(_on_audio)
	_health = HTTPRequest.new()
	_health.timeout = 2.0
	add_child(_health)
	_health.request_completed.connect(_on_health)
	_make_radio_bus()
	if "--no-voice" in OS.get_cmdline_user_args():
		enabled = false
		return
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(_poll)
	add_child(t)
	# let the LLM claim its memory first, then start the voice server
	get_tree().create_timer(4.0).timeout.connect(_poll)

func _exit_tree() -> void:
	if _pid > 0:
		OS.kill(_pid)

## Turn Chatterbox on or off, freeing its video memory. Recorded lines still play.
func set_live(on: bool) -> void:
	if on == live:
		return
	live = on
	_tried_start = false
	if not live:
		online = false
		if _pid > 0:
			OS.kill(_pid)
			_pid = -1

func _poll() -> void:
	if not live:
		return
	if _health.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_health.request("http://127.0.0.1:%d/health" % _port)

var _tried_start := false
func _on_health(result: int, code: int, _h, _b) -> void:
	var was := online
	online = live and result == HTTPRequest.RESULT_SUCCESS and code == 200
	if online and not was:
		print("[voice] Chatterbox voices online")
		_pump()
	# no answer at all (not even "loading"): start the server once
	if live and result != HTTPRequest.RESULT_SUCCESS and not _tried_start and not ("--no-autostart" in OS.get_cmdline_user_args()):
		_tried_start = true
		_start_server()

func _start_server() -> void:
	var root := Game.root()
	var cfg_path := root.path_join("voice/voice.json")
	if not FileAccess.file_exists(cfg_path):
		return
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(cfg_path))
	if not cfg is Dictionary:
		return
	_port = int(cfg.get("port", 8090))
	var py: String = cfg.get("python", "")
	var script := root.path_join("voice").path_join(str(cfg.get("script", "voice_server.py")))
	if not FileAccess.file_exists(py) or not FileAccess.file_exists(script):
		print("[voice] Chatterbox environment not found, voices off")
		return
	_pid = OS.create_process(py, [script, "--lang=" + Loc.lang], false)
	print("[voice] started voice server pid ", _pid)

# ------------------------------------------------------------------ public
## Path of the pre-recorded (VoxCPM) take of a scripted line, or "" if none.
static func recorded(voice_id: String, text: String) -> String:
	var p := "res://assets/vo/%s_%s.ogg" % [voice_id, ("%s|%s" % [voice_id, text]).sha1_text().left(12)]
	return p if Game.has_ogg(p) else ""

## Speak `text` as `npc`. Scripted lines play their pre-recorded take; anything
## else is synthesised live by Chatterbox. Calls `on_start` (no args) when audio
## begins (or straight away when it can't be voiced) and `on_done` when it ends.
func say(npc: Node3D, voice_id: String, text: String, radio: bool, on_start: Callable, priority := false, on_done := Callable()) -> bool:
	text = Loc.line(text)          # a translated line has its own recording
	var u := {"npc": npc, "voice": voice_id, "radio": radio, "segs": [], "streams": {},
		"next": 0, "started": false, "dead": false, "on_start": on_start, "on_done": on_done,
		"t0": Time.get_ticks_msec(), "player": null}
	var rec := recorded(voice_id, text) if enabled else ""
	if rec != "":
		var st := Game.ogg(rec)
		if st:
			u["segs"] = [text]
			u["streams"][0] = st
			_utts.append(u)
			_advance(u)
			return true
	if not (enabled and online) or (not priority and _utts.size() >= MAX_PENDING):
		on_start.call()
		if on_done.is_valid():
			on_done.call()
		return false
	var segs := _split(text)
	if segs.is_empty():
		on_start.call()
		if on_done.is_valid():
			on_done.call()
		return false
	u["segs"] = segs
	_utts.append(u)
	for i in segs.size():
		var job := {"utt": u, "idx": i}
		if i == 0 and priority:
			_queue.push_front(job)
		elif i == 0:
			# a new speaker's first sentence goes ahead of other lines' later sentences
			var at := _queue.size()
			for k in _queue.size():
				if int(_queue[k]["idx"]) > 0 or _queue[k]["utt"].get("prewarm", false):
					at = k
					break
			_queue.insert(at, job)
		else:
			_queue.append(job)
	_pump()
	return true

## Synthesise a line ahead of time so it plays instantly later (disk cache).
func prewarm(voice_id: String, text: String) -> void:
	if not (enabled and online):
		return
	var u := {"voice": voice_id, "segs": _split(text), "streams": {}, "dead": true, "prewarm": true}
	for i in u["segs"].size():
		_queue.append({"utt": u, "idx": i})
	_pump()

static func strip_tags(t: String) -> String:
	var re := RegEx.new()
	re.compile("\\s*\\[[^\\]]*\\]\\s*")
	return re.sub(t, " ", true).strip_edges()

# ------------------------------------------------------------------ internals
func _split(text: String) -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.new()
	re.compile("[^.!?…]+[.!?…]*")
	for m in re.search_all(text):
		var s := m.get_string().strip_edges()
		if s.length() < 2:
			continue
		# glue very short bits ("Ha.", "Good.") to the previous sentence
		if not out.is_empty() and (s.length() < 12 or out[-1].length() < 12):
			out[-1] = out[-1] + " " + s
		else:
			out.append(s)
	return out

func _pump() -> void:
	if _busy or _queue.is_empty() or not online:
		return
	_cur = _queue.pop_front()
	var u: Dictionary = _cur["utt"]
	if u.get("dead", false) and not u.get("prewarm", false):
		_cur = {}
		_pump()
		return
	_busy = true
	var body := JSON.stringify({"voice": u["voice"], "text": u["segs"][_cur["idx"]], "lang": Loc.lang})
	var err := _http.request("http://127.0.0.1:%d/speak" % _port, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_busy = false
		_fail(u)

func _on_audio(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var job := _cur
	_cur = {}
	_busy = false
	if job.is_empty():
		_pump()
		return
	var u: Dictionary = job["utt"]
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0:
		if not u.get("prewarm", false) and not u["dead"]:
			var sr := 24000
			for h in headers:
				if h.to_lower().begins_with("x-sample-rate:"):
					sr = int(h.split(":")[1].strip_edges())
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = sr
			w.stereo = false
			w.data = body
			u["streams"][job["idx"]] = w
			_advance(u)
	else:
		if result != HTTPRequest.RESULT_SUCCESS:
			online = false
		_fail(u)
	_pump()

func _fail(u: Dictionary) -> void:
	if u.get("prewarm", false):
		return
	if not u["started"]:
		u["started"] = true
		u["on_start"].call()
	u["dead"] = true
	_finish(u)

func _process(_dt: float) -> void:
	for u in _utts.duplicate():
		if not is_instance_valid(u["npc"]):         # whoever was speaking is gone (back to the menu, a new scene)
			u["dead"] = true
			_utts.erase(u)
			continue
		if not u["started"] and (Time.get_ticks_msec() - int(u["t0"])) / 1000.0 > FIRST_TIMEOUT:
			print("[voice] too slow, showing subtitle only")
			_fail(u)

## Play the next sentence if it has arrived and nothing is playing.
func _advance(u: Dictionary) -> void:
	if u["dead"]:
		return
	var p = u["player"]
	if p and is_instance_valid(p) and p.playing:
		return
	var i: int = u["next"]
	if i >= u["segs"].size():
		_finish(u)
		return
	if not u["streams"].has(i):
		return
	var npc = u["npc"]
	if not is_instance_valid(npc) or ("alive" in npc and not npc.alive):
		u["dead"] = true
		_finish(u)
		return
	if p == null or not is_instance_valid(p):
		p = _make_player(npc, u["radio"])
		u["player"] = p
		p.finished.connect(_on_segment_done.bind(u))
	if not u["started"]:
		u["started"] = true
		u["on_start"].call()
		if u["radio"] and _squelch:
			var sq := AudioStreamPlayer.new()
			sq.stream = _squelch
			sq.volume_db = -10.0
			sq.bus = "Radio"
			add_child(sq)
			sq.finished.connect(sq.queue_free)
			sq.play()
	p.stream = u["streams"][i]
	u["next"] = i + 1
	p.play()

func _on_segment_done(u: Dictionary) -> void:
	_advance(u)

## Cut off whatever `npc` is saying right now.
func stop(npc: Node) -> void:
	for u in _utts.duplicate():
		if u["npc"] == npc:
			u["on_done"] = Callable()
			if not u["started"]:
				u["started"] = true
				u["on_start"].call()
			u["dead"] = true
			var p = u["player"]
			if p and is_instance_valid(p):
				p.stop()
			_finish(u)

func _finish(u: Dictionary) -> void:
	if not _utts.has(u):
		return
	_utts.erase(u)
	var done: Callable = u.get("on_done", Callable())
	u["on_done"] = Callable()
	if done.is_valid():
		done.call()
	var p = u.get("player")
	if p and is_instance_valid(p):
		if p.playing:
			p.finished.connect(p.queue_free)
		else:
			p.queue_free()

func _make_player(npc: Node3D, radio: bool) -> Node:
	if radio:
		var r := AudioStreamPlayer.new()
		r.bus = "Radio"
		r.volume_db = 2.0
		add_child(r)
		return r
	var p := AudioStreamPlayer3D.new()
	p.bus = "Voice"              # not "World": its echo made every word ring across the camp
	p.unit_size = 7.0
	p.max_distance = 70.0
	p.volume_db = 4.0
	p.position = Vector3(0, 1.6, 0)
	npc.add_child(p)
	return p

func _make_radio_bus() -> void:
	if AudioServer.get_bus_index("Radio") >= 0:
		return
	AudioServer.add_bus()
	_radio_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_radio_bus, "Radio")
	AudioServer.set_bus_send(_radio_bus, "Master")
	var bp := AudioEffectBandPassFilter.new()
	bp.cutoff_hz = 1700.0
	bp.resonance = 0.6
	AudioServer.add_bus_effect(_radio_bus, bp)
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.35
	dist.post_gain = -4.0
	AudioServer.add_bus_effect(_radio_bus, dist)
	_squelch = Game.ogg("res://assets/sfx/squelch.ogg")
