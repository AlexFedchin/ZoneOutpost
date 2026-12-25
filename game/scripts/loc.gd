extends Node
## The game's language (autoload "Loc"). The code and data are written in English; game/data/i18n/<lang>.json maps
## each English text to its translation and is loaded into the TranslationServer, so tr("...") and Controls'
## auto-translation give the chosen language. Spoken lines are translated whole by line() just before they are
## voiced or shown: a translated line has its own recording (voice.gd hashes the text it is given).
## How strings are marked: dev/i18n/RULES.md. Collecting and merging translations: dev/i18n/extract.py.

signal changed

const NAMES := {"ru": "Русский", "en": "English"}
## Fonts without Cyrillic letters, and the font that draws those letters for them.
const FALLBACK := {
	"res://assets/fonts/BigShouldersDisplay.ttf": "res://assets/fonts/Oswald.ttf",
	"res://assets/fonts/ShareTechMono-Regular.ttf": "res://assets/fonts/PTMono.ttf",
	"res://assets/fonts/SpecialElite-Regular.ttf": "res://assets/fonts/PTMono.ttf",
	"res://assets/fonts/StardosStencil-Bold.ttf": "res://assets/fonts/RussoOne-Regular.ttf",
}

var lang := "ru"
var _tags := RegEx.create_from_string("\\s*\\[[^\\]]*\\]\\s*")

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		lang = str(c.get_value("s", "lang", lang))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			lang = a.substr(7)
	if not NAMES.has(lang):
		lang = "ru"
	for code in NAMES:
		if code != "en":
			_load(code)
	for f in FALLBACK:
		var font := load(f) as FontFile
		if font:
			font.fallbacks = [load(FALLBACK[f])]
	TranslationServer.set_locale(lang)

func _load(code: String) -> void:
	var path := "res://data/i18n/%s.json" % code
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		push_warning("[loc] can't read " + path)
		return
	var t := Translation.new()
	t.locale = code
	for k in d:
		t.add_message(k, d[k])
	# subtitles show a line without its sound tags: the same line, tagless, in both languages
	for k in d:
		if "[" in k:
			var bare := strip(k)
			if bare != k and not d.has(bare):
				t.add_message(bare, strip(d[k]))
	TranslationServer.add_translation(t)
	print("[loc] %s: %d texts" % [code, d.size()])

func set_lang(code: String) -> void:
	if code == lang or not NAMES.has(code):
		return
	lang = code
	TranslationServer.set_locale(code)
	changed.emit()

func ru() -> bool:
	return lang == "ru"

## A whole spoken (or shown) line in the current language; unknown lines (the LLM's own) come back as they are.
func line(s: String) -> String:
	if lang == "en" or s.is_empty():
		return s
	return String(TranslationServer.translate(s))

## An entry of the event log in the current language. The log is kept in English (the stalkers' language
## model reads it), so an entry is matched against the patterns in data/i18n/<lang>_events.json and what
## was filled in is translated by itself.
var _patterns: Array = []           # [RegEx, translation], longest pattern first
var _patterns_for := ""

func event(s: String) -> String:
	if lang == "en" or s.is_empty():
		return s
	if _patterns_for != lang:
		_patterns_for = lang
		_patterns.clear()
		var path := "res://data/i18n/%s_events.json" % lang
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		var keys: Array = (d as Dictionary).keys() if d is Dictionary else []
		keys.sort_custom(func(a, b): return a.length() > b.length())
		for k in keys:
			var x := ""
			for bit in (k as String).split("%s"):
				x += ("" if x.is_empty() else "(.+?)") + _escape(bit)
			_patterns.append([RegEx.create_from_string("^" + x + "$"), d[k]])
	for p in _patterns:
		var m: RegExMatch = p[0].search(s)
		if m:
			var out: String = p[1]
			for i in range(1, m.get_group_count() + 1):
				out = out.replace("{%d}" % i, _part(m.get_string(i)))
			return out
	return line(s)

## Something filled into an entry: a name, "3 x vodka", or a list of them.
func _part(s: String) -> String:
	var whole := line(s)
	if whole != s:
		return whole
	if ", " in s:
		return ", ".join(Array(s.split(", ")).map(_part))
	for verb in ["sold ", "bought "]:
		if s.begins_with(verb):
			return line(verb.strip_edges()) + " " + _part(s.substr(verb.length()))
	var x := s.find(" x ")
	if x > 0 and s.left(x).is_valid_int():
		return s.left(x) + " × " + _part(s.substr(x + 3))
	return s

static func _escape(t: String) -> String:
	var out := ""
	for c in t:
		out += ("\\" + c) if c in "\\^$.|?*+()[]{}" else c
	return out

func strip(t: String) -> String:
	return _tags.sub(t, " ", true).strip_edges()
