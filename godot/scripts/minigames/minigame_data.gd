class_name MinigameData
## Every minigame's own data file, data/minigames/<id>.json, edited in Developer mode >
## Minigames (MinigameEditor). The file holds what can be tuned without code:
##
##   {"params": {KEY: number}, "content": {KEY: [...]}, "assets": {KEY: path or sound file}}
##
## What a minigame has is declared by its own `static func data_schema()`:
##   params:  [{key, default, min, max, step, tip}]   numbers (int when step is a whole number)
##   content: [{key, default, tip}]                     lists / dicts (plain JSON: strings, numbers)
##   assets:  [{key, kind: "image" | "sound", default, tip}]  image = res:// or user:// path,
##                                                           sound = a file in assets/audio
##   texts:   ["MG4_", "PRODUCT_", …]                 prefixes of its strings in data/i18n
## A value missing from the file is the schema's default. "Use in game" in the editor puts
## values into `live` (this session only); they win over the file.

const DIR := "res://data/minigames/"

## id, name, where it is played.
const LIST := [
	["mg1", "Breathing", "Cave (breath)"],
	["mg2", "Chocolate puzzle", "Cave"],
	["mg3", "Pipes", "Cave"],
	["mg4", "Prices", "Cave"],
	["mg5", "Iron plate", "Old summit"],
	["mg6", "Rhythm", "Old summit"],
	["mg7", "Signals", "Old summit"],
	["mg8", "Memory", "Forest run"],
	["mg9", "Catch", "Forest run"],
	["mg10", "Pairs", "Forest run"],
	["mg11", "Wheel of the cycle", "Jackpot climb"],
]

## id -> {params, content, assets} overrides from the editor ("Use in game").
static var live := {}
static var _files := {}
static var _schemas := {}


static func ids() -> Array:
	return LIST.map(func(e): return e[0])


static func name_of(id: String) -> String:
	for e in LIST:
		if e[0] == id:
			return e[1]
	return id


static func where_of(id: String) -> String:
	for e in LIST:
		if e[0] == id:
			return e[2]
	return ""


## A new instance of the minigame.
static func create(id: String) -> Minigame:
	match id:
		"mg1": return BreathingGame.new()
		"mg2": return ChocoPuzzle.new()
		"mg3": return PipesGame.new()
		"mg4": return PricesGame.new()
		"mg5": return IronPlateGame.new()
		"mg6": return RhythmGame.new()
		"mg7": return SignalsGame.new()
		"mg8": return MemoryGame.new()
		"mg9": return CatchGame.new()
		"mg10": return PairsGame.new()
		"mg11": return FertilityWheel.new()
	return null


const SCRIPTS := {
	"mg1": "breathing_game", "mg2": "choco_puzzle", "mg3": "pipes_game", "mg4": "prices_game",
	"mg5": "iron_plate_game", "mg6": "rhythm_game", "mg7": "signals_game", "mg8": "memory_game",
	"mg9": "catch_game", "mg10": "pairs_game", "mg11": "fertility_wheel",
}


## The minigame's own `static func data_schema()` ({} if it has none).
static func _raw_schema(id: String) -> Dictionary:
	if not SCRIPTS.has(id):
		return {}
	var sc: Script = load("res://scripts/minigames/%s.gd" % SCRIPTS[id])
	for m in sc.get_script_method_list():
		if m.name == "data_schema":
			var d: Variant = sc.call("data_schema")
			return d if d is Dictionary else {}
	return {}


## The minigame's schema (cached), with every section present.
static func schema(id: String) -> Dictionary:
	if not _schemas.has(id):
		var s := _raw_schema(id).duplicate(true)
		for k in ["params", "content", "assets", "texts"]:
			if not s.has(k):
				s[k] = []
		_schemas[id] = s
	return _schemas[id]


static func path_of(id: String) -> String:
	return DIR + id + ".json"


## The repo file as it was built (parsed once).
static func file(id: String) -> Dictionary:
	if not _files.has(id):
		var d := {}
		if FileAccess.file_exists(path_of(id)):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path_of(id)))
			if v is Dictionary:
				d = v
		_files[id] = d
	return _files[id]


static func _entry(id: String, section: String, key: String) -> Dictionary:
	for e in schema(id).get(section, []):
		if e.key == key:
			return e
	return {}


static func default_of(id: String, section: String, key: String) -> Variant:
	return _entry(id, section, key).get("default")


## The value the game uses: live override > the file > the schema's default.
static func value(id: String, section: String, key: String) -> Variant:
	var l: Dictionary = live.get(id, {}).get(section, {})
	if l.has(key):
		return l[key]
	var f: Dictionary = file(id).get(section, {})
	if f.has(key):
		return f[key]
	return default_of(id, section, key)


## A whole section as the game uses it now (key -> value, every schema key).
static func values(id: String, section: String) -> Dictionary:
	var out := {}
	for e in schema(id).get(section, []):
		out[e.key] = value(id, section, e.key)
	return out


static func num(id: String, key: String) -> float:
	var v: Variant = value(id, "params", key)
	return float(v) if v != null else 0.0


static func int_of(id: String, key: String) -> int:
	return int(roundf(num(id, key)))


static func content(id: String, key: String) -> Variant:
	var v: Variant = value(id, "content", key)
	return v.duplicate(true) if v is Array or v is Dictionary else v


static func asset(id: String, key: String) -> String:
	var v: Variant = value(id, "assets", key)
	return str(v) if v != null else ""


## An image asset as a texture (repo art, or an upload of this browser).
static func texture(id: String, key: String) -> Texture2D:
	var p := asset(id, key)
	if p == "":
		return null
	if p.begins_with("user://"):
		return AssetBrowser.tex(p)
	if ResourceLoader.exists(p):
		return load(p)
	return null


## A sound asset: the file name Audio.play_sfx takes.
static func sfx(id: String, key: String) -> String:
	return asset(id, key)


## Is the key one of the minigame's texts (by its prefixes)?
static func is_text(id: String, key: String) -> bool:
	for p in schema(id).texts:
		if key.begins_with(p):
			return true
	return false


## Its text keys (sorted), from the English strings.
static func text_keys(id: String) -> Array:
	var out: Array = []
	for k in Text._strings.get("en", {}):
		if is_text(id, k):
			out.append(k)
	out.sort()
	return out


## The file's content for the given values (what the editor commits): every key of the schema.
static func to_json(params: Dictionary, contents: Dictionary, assets: Dictionary) -> String:
	return JSON.stringify({"params": params, "content": contents, "assets": assets}, "  ", false) + "\n"


## Forget the cached files (tests, after the editor's save).
static func reload() -> void:
	_files.clear()
