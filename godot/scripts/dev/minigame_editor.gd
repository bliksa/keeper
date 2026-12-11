class_name MinigameEditor
extends Control
## Developer mode > Minigames: every minigame with its own data file
## (data/minigames/<id>.json, MinigameData) and the assets and texts it uses.
##
##  * Left: the minigames. Middle: a live preview (playable: click, arrows, Space) with its
##    hint line and buttons, and under it the minigame's assets (images: pick from the asset
##    browser or upload; sounds: pick from assets/audio, ▶ plays).
##  * Right: Parameters (numbers), Content (its lists as JSON) and Texts (its strings in
##    SK / EN / PT, with the minigame's fit check).
##  * Bar: test (the minigame full screen with the real dialog box), use in game (this
##    session), save to repo (commits data/minigames/<id>.json, uploaded images to
##    assets/minigames/ and changed strings to data/i18n/*.json).
## Edits are kept in this browser (user://minigames_edit.json) until saved or reset.

const LANGS := ["sk", "en", "pt"]
const EDIT_FILE := "user://minigames_edit.json"
const PREVIEW_K := 0.42
const LEFT_W := 196.0
const MID_X := 204.0
const RIGHT_X := 660.0
const IMG_MAX_PX := 2048

## Space reserved at the top (the developer menu's tab bar).
var top := 0.0
## The developer menu's header slot for this tab's own tools.
var header: HBoxContainer
## The developer menu's test / use / save slot.
var top_actions: HBoxContainer

var current := "mg2"
## The values being edited: id -> {params, content, assets, texts: {key: {lang: s}}}.
var edits := {}
## The strings as built (to tell what changed and to restore them): key -> {lang: s}.
var _orig_texts := {}
## "Use in game" was pressed: the texts stay when the editor closes.
var _used := false
var section := "params"

var _gh: GitHubSave
var _list: VBoxContainer
var _list_buttons := {}
var _title: Label
var _where: Label
var _holder: Control
var _game: Minigame
var _hint_text: Label
var _hint_buttons: HBoxContainer
var _assets_box: VBoxContainer
var _right: VBoxContainer
var _section_buttons := {}
var _status: Label
var _restart_timer := 0.0
var _assets_dlg: AssetBrowser
var _test_layer: CanvasLayer
var _test_game: Minigame
var _content_marks := {}


func _ready() -> void:
	size = Vector2(1066, 600)
	_gh = GitHubSave.new()
	add_child(_gh)
	_gh.progress.connect(_say)
	var bg := ColorRect.new()
	bg.color = Color("#0f172a")
	bg.position = Vector2(0, top)
	bg.size = Vector2(1066, 600 - top)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_snapshot_texts()
	_load_local()
	_build_left()
	_build_middle()
	_build_right()
	_build_header()
	select(current)


func _exit_tree() -> void:
	MinigameData.editing.clear()
	if not _used:
		_restore_texts()


# --- data -----------------------------------------------------------------------------

## The strings as built (the repo's i18n files, not what "use in game" put in the game).
func _snapshot_texts() -> void:
	var built := {}
	for l in LANGS:
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/%s.json" % l))
		built[l] = v if v is Dictionary else {}
	for id in MinigameData.ids():
		for k in MinigameData.text_keys(id):
			if _orig_texts.has(k):
				continue
			var t := {}
			for l in LANGS:
				t[l] = str(built[l].get(k, Text._strings.get(l, {}).get(k, "")))
			_orig_texts[k] = t


func _restore_texts() -> void:
	for k in _orig_texts:
		for l in LANGS:
			Text._strings.get_or_add(l, {})[k] = _orig_texts[k][l]


## The values of a minigame as the repo (and "use in game") has them now.
func fresh(id: String) -> Dictionary:
	var e := {}
	for sec in ["params", "content", "assets"]:
		var v := {}
		var live: Dictionary = MinigameData.live.get(id, {}).get(sec, {})
		for k in MinigameData.base_values(id, sec):
			v[k] = live.get(k, MinigameData.base_value(id, sec, k))
		e[sec] = v.duplicate(true)
	var texts := {}
	for k in MinigameData.text_keys(id):
		var t := {}
		for l in LANGS:
			t[l] = str(Text._strings.get(l, {}).get(k, ""))
		texts[k] = t
	e["texts"] = texts
	return e


func model(id: String) -> Dictionary:
	if not edits.has(id):
		edits[id] = fresh(id)
	return edits[id]


## What differs from the repo: {params: [keys], content: [...], assets: [...], texts: [...]}.
func changes(id: String) -> Dictionary:
	var out := {"params": [], "content": [], "assets": [], "texts": []}
	if not edits.has(id):
		return out
	var m: Dictionary = edits[id]
	for sec in ["params", "content", "assets"]:
		for k in m[sec]:
			if JSON.stringify(m[sec][k]) != JSON.stringify(MinigameData.base_value(id, sec, k)):
				out[sec].append(k)
	for k in m.texts:
		if m.texts[k] != _orig_texts.get(k, {}):
			out.texts.append(k)
	return out


func is_changed(id: String) -> bool:
	var c := changes(id)
	return not (c.params.is_empty() and c.content.is_empty() and c.assets.is_empty() and c.texts.is_empty())


func changed_ids() -> Array:
	return MinigameData.ids().filter(func(id): return is_changed(id))


func _load_local() -> void:
	if not FileAccess.file_exists(EDIT_FILE):
		return
	var d: Variant = MinigameData.whole(JSON.parse_string(FileAccess.get_file_as_string(EDIT_FILE)))
	if not d is Dictionary:
		return
	for id in d:
		if not id in MinigameData.ids() or not d[id] is Dictionary:
			continue
		var m := fresh(id)
		for sec in ["params", "content", "assets", "texts"]:
			var src: Dictionary = d[id].get(sec, {})
			for k in src:
				if m[sec].has(k):
					m[sec][k] = src[k]
		edits[id] = m
		_apply_texts(id)


func _save_local() -> void:
	var out := {}
	for id in changed_ids():
		var c := changes(id)
		var e := {}
		for sec in c:
			var part := {}
			for k in c[sec]:
				part[k] = edits[id][sec][k]
			e[sec] = part
		out[id] = e
	var f := FileAccess.open(EDIT_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out))


## The edited strings into the game's tables (the preview shows them; restored on close).
func _apply_texts(id: String) -> void:
	var m := model(id)
	for k in m.texts:
		for l in LANGS:
			Text._strings.get_or_add(l, {})[k] = m.texts[k][l]


func _changed() -> void:
	_save_local()
	_mark_list()
	_restart_timer = 0.5


# --- layout ---------------------------------------------------------------------------

func _build_left() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, top + 8)
	scroll.size = Vector2(LEFT_W - 8, 600 - top - 16)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = LEFT_W - 16
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	for e in MinigameData.LIST:
		var b := UiKit.dev_button("", Vector2(LEFT_W - 16, 40), 12, Color("#1e293b"), Color("#cbd5e1"))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(select.bind(e[0]))
		_list.add_child(b)
		_list_buttons[e[0]] = b
	_mark_list()


func _mark_list() -> void:
	for id in _list_buttons:
		var b: Button = _list_buttons[id]
		b.text = "%s%s  %s\n%s" % ["* " if is_changed(id) else "", id.to_upper(), MinigameData.name_of(id), MinigameData.where_of(id)]
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		sb.bg_color = Color("#334155") if id == current else Color("#1e293b")
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_color_override("font_color", Color.WHITE if id == current else Color("#94a3b8"))


func _build_middle() -> void:
	_title = UiKit.dev_label("", 16, Color.WHITE, true)
	_title.position = Vector2(MID_X, top + 4)
	_title.size = Vector2(440, 24)
	add_child(_title)
	_where = UiKit.dev_label("", 10, Color("#64748b"))
	_where.position = Vector2(MID_X, top + 26)
	_where.size = Vector2(440, 16)
	add_child(_where)
	var frame := ColorRect.new()
	frame.color = Color("#1e293b")
	frame.position = Vector2(MID_X - 2, top + 44)
	frame.size = Vector2(1066 * PREVIEW_K + 4, 600 * PREVIEW_K + 4)
	add_child(frame)
	_holder = Control.new()
	_holder.position = Vector2(MID_X, top + 46)
	_holder.size = Vector2(1066 * PREVIEW_K, 600 * PREVIEW_K)
	_holder.clip_contents = true
	add_child(_holder)
	var hy := top + 46 + 600 * PREVIEW_K + 6
	_hint_text = UiKit.dev_label("", 10, Color("#cbd5e1"))
	_hint_text.position = Vector2(MID_X, hy)
	_hint_text.size = Vector2(1066 * PREVIEW_K, 30)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint_text)
	_hint_buttons = HBoxContainer.new()
	_hint_buttons.position = Vector2(MID_X, hy + 30)
	_hint_buttons.add_theme_constant_override("separation", 4)
	add_child(_hint_buttons)
	_status = UiKit.dev_label("", 10, Color("#94a3b8"))
	_status.position = Vector2(MID_X, 600 - 22)
	_status.size = Vector2(1066 - MID_X - 8, 18)
	add_child(_status)


func _build_right() -> void:
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(RIGHT_X, top + 8)
	tabs.add_theme_constant_override("separation", 4)
	add_child(tabs)
	for t in [["params", "Numbers"], ["content", "Content"], ["assets", "Images & sounds"], ["texts", "Texts"]]:
		var b := UiKit.dev_button(t[1], Vector2(0, 30), 11, Color("#1e293b"), Color("#94a3b8"))
		b.pressed.connect(func():
			section = t[0]
			_fill_right())
		tabs.add_child(b)
		_section_buttons[t[0]] = b
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(RIGHT_X, top + 46)
	scroll.size = Vector2(1066 - RIGHT_X - 8, 600 - top - 46 - 28)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_right = VBoxContainer.new()
	_right.custom_minimum_size.x = 1066 - RIGHT_X - 22
	_right.add_theme_constant_override("separation", 6)
	scroll.add_child(_right)


func _build_header() -> void:
	if header:
		var r := UiKit.dev_button("Restart", Vector2(70, 32), 11)
		r.tooltip_text = "Restart the preview"
		r.pressed.connect(restart_preview)
		header.add_child(r)
		var d := UiKit.dev_button("Reset", Vector2(64, 32), 11)
		d.tooltip_text = "Forget this minigame's edits (back to the repo's values)"
		d.pressed.connect(reset_current)
		header.add_child(d)
	if top_actions:
		DevMenu.action_buttons(top_actions, ["Test the minigame full screen", test_play],
			["Use in game (until reload)", use_in_game], save_to_repo,
			"Save to repo: data/minigames/<id>.json, its images and texts (the game rebuilds in ~2 min)")


func _say(t: String) -> void:
	if _status:
		_status.text = t


# --- selecting, preview ---------------------------------------------------------------

func select(id: String) -> void:
	current = id
	var m := model(id)
	MinigameData.editing.clear()
	MinigameData.editing[id] = m
	_apply_texts(id)
	_title.text = "%s · %s" % [id.to_upper(), MinigameData.name_of(id)]
	_where.text = "%s · data/minigames/%s.json" % [MinigameData.where_of(id), id]
	_mark_list()
	_fill_right()
	restart_preview()


func restart_preview() -> void:
	_restart_timer = 0.0
	if _game:
		_game.queue_free()
		_game = null
	_hint_text.text = ""
	for c in _hint_buttons.get_children():
		c.queue_free()
	var g := MinigameData.create(current)
	if g == null:
		return
	_game = g
	g.scale = Vector2(PREVIEW_K, PREVIEW_K)
	g.hint.connect(_show_hint)
	g.completed.connect(func():
		_say("%s completed OK (restarting the preview)" % MinigameData.name_of(current))
		_restart_timer = 1.5)
	_holder.add_child(g)


func _show_hint(panel: Dictionary) -> void:
	for c in _hint_buttons.get_children():
		c.queue_free()
	if panel.is_empty():
		_hint_text.text = ""
		return
	_hint_text.text = Text.plain(Text.t(str(panel.get("text", ""))))
	for ch in panel.get("choices", []):
		var b := UiKit.dev_button(Text.plain(Text.t(str(ch.text))), Vector2(0, 24), 10)
		var act: Callable = ch.get("action", Callable())
		b.pressed.connect(func():
			if act.is_valid():
				act.call())
		_hint_buttons.add_child(b)


func _process(delta: float) -> void:
	if _restart_timer > 0:
		_restart_timer -= delta
		if _restart_timer <= 0:
			restart_preview()


# --- assets ---------------------------------------------------------------------------

func _fill_assets() -> void:
	for c in _assets_box.get_children():
		c.queue_free()
	var sc := MinigameData.schema(current)
	if sc.assets.is_empty():
		_empty("No image slots or sounds in this minigame yet.")
		return
	_empty("Images replace the art drawn in code (an empty slot = the code art). Pick one from the game's assets or upload a PNG / JPG / WebP; the tip says where it goes and its shape.")
	var m := model(current)
	var assets: Array = sc.assets.filter(func(a): return a.kind == "image") + sc.assets.filter(func(a): return a.kind != "image")
	var kind0 := ""
	for a in assets:
		if a.kind != kind0:
			kind0 = a.kind
			_assets_box.add_child(UiKit.dev_label("Images" if kind0 == "image" else "Sounds", 12, Color("#94a3b8"), true))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var key: String = a.key
		var val: String = str(m.assets.get(key, ""))
		var changed := val != str(MinigameData.base_value(current, "assets", key))
		if a.kind == "image":
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(40, 40)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture = MinigameData.texture(current, key)
			if tr.texture == null:
				var code := UiKit.dev_label("code", 9, Color("#64748b"))
				code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				code.set_anchors_preset(Control.PRESET_FULL_RECT)
				tr.add_child(code)
			row.add_child(tr)
		else:
			var play := UiKit.icon_button("res://assets/ui/icons/play.svg", "Play the sound", 32)
			play.pressed.connect(func(): Audio.play_sfx(str(model(current).assets[key]), 0.6))
			row.add_child(play)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.custom_minimum_size.x = 120
		info.add_theme_constant_override("separation", 0)
		info.add_child(UiKit.dev_label(("* " if changed else "") + key, 11, Color("#fde68a") if changed else Color.WHITE, true))
		var shown := (AssetBrowser.label(val) if val != "" else "drawn in code") if a.kind == "image" else val
		var p := UiKit.dev_label(shown, 9, Color("#cbd5e1"))
		p.clip_text = true
		info.add_child(p)
		var tip := UiKit.dev_label(str(a.get("tip", "")), 9, Color("#94a3b8"))
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(tip)
		row.add_child(info)
		if a.kind == "image":
			var pick := UiKit.icon_button("res://assets/ui/icons/image-plus.svg", "Pick an image from the game's assets or upload one", 32)
			pick.pressed.connect(open_assets.bind(key))
			row.add_child(pick)
			var clear := UiKit.icon_button("res://assets/ui/icons/x.svg", "No image: the art drawn in code", 32)
			clear.disabled = val == ""
			clear.pressed.connect(func(): set_asset(key, ""))
			row.add_child(clear)
		else:
			var opt := OptionButton.new()
			opt.custom_minimum_size = Vector2(130, 28)
			opt.add_theme_font_size_override("font_size", 10)
			var files := sound_files()
			if not val in files:
				files.push_front(val)
			for f in files:
				opt.add_item(f)
			opt.select(files.find(val))
			opt.item_selected.connect(func(i: int):
				set_asset(key, opt.get_item_text(i))
				Audio.play_sfx(opt.get_item_text(i), 0.6))
			row.add_child(opt)
		var reset := UiKit.icon_button("res://assets/ui/icons/undo-2.svg", "Back to the repo's file", 32)
		reset.disabled = not changed
		reset.pressed.connect(func(): set_asset(key, str(MinigameData.base_value(current, "assets", key))))
		row.add_child(reset)
		_assets_box.add_child(row)


## Sound files in assets/audio (not the recorded dialog lines).
static func sound_files() -> Array:
	var out: Array = []
	for f in ResourceLoader.list_directory("res://assets/audio/"):
		var ext := f.get_extension().to_lower()
		if not ext in ["wav", "ogg", "mp3"]:
			continue
		var stem := f.get_basename()
		if stem.begins_with("DIA_") or Text._strings.get("en", {}).has(stem):
			continue
		out.append(f)
	out.sort()
	return out


func set_asset(key: String, val: String) -> void:
	model(current).assets[key] = val
	_changed()
	_fill_right()


func open_assets(key: String) -> void:
	if _assets_dlg:
		_assets_dlg.queue_free()
	_assets_dlg = AssetBrowser.new()
	_assets_dlg.top = top
	_assets_dlg.title = "Image for %s · %s" % [MinigameData.name_of(current), key]
	_assets_dlg.start_path = str(model(current).assets.get(key, ""))
	_assets_dlg.none_label = "Drawn in code"
	_assets_dlg.in_use = func(path: String) -> bool:
		for id in edits:
			if path in edits[id].assets.values():
				return true
		return false
	_assets_dlg.picked.connect(func(path: String):
		set_asset(key, path)
		_assets_dlg.queue_free()
		_assets_dlg = null)
	_assets_dlg.closed.connect(func(): _assets_dlg = null)
	add_child(_assets_dlg)


# --- the right column -----------------------------------------------------------------

func _fill_right() -> void:
	for k in _section_buttons:
		var b: Button = _section_buttons[k]
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		sb.bg_color = Color("#334155") if k == section else Color("#1e293b")
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_color_override("font_color", Color.WHITE if k == section else Color("#94a3b8"))
	for c in _right.get_children():
		c.queue_free()
	_content_marks = {}
	match section:
		"params": _fill_params()
		"content": _fill_content()
		"assets":
			_assets_box = _right
			_fill_assets()
		"texts": _fill_texts()


func _empty(t: String) -> void:
	var l := UiKit.dev_label(t, 11, Color("#64748b"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _right.custom_minimum_size.x
	_right.add_child(l)


func _fill_params() -> void:
	var sc := MinigameData.schema(current)
	if sc.params.is_empty():
		_empty("No numbers to tune in this minigame yet.")
		return
	var m := model(current)
	for p in sc.params:
		var key: String = p.key
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var changed := JSON.stringify(m.params[key]) != JSON.stringify(MinigameData.base_value(current, "params", key))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		info.add_child(UiKit.dev_label(("* " if changed else "") + key, 12, Color("#fde68a") if changed else Color.WHITE, true))
		var tip := UiKit.dev_label("%s (default %s)" % [str(p.get("tip", "")), str(p.default)], 9, Color("#94a3b8"))
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size.x = 250
		info.add_child(tip)
		row.add_child(info)
		var sp := SpinBox.new()
		var step: float = float(p.get("step", 1))
		sp.min_value = float(p.get("min", 0))
		sp.max_value = float(p.get("max", 100))
		sp.step = step
		sp.value = float(m.params[key])
		sp.custom_minimum_size = Vector2(110, 30)
		sp.value_changed.connect(func(v: float):
			model(current).params[key] = int(roundf(v)) if is_equal_approx(step, roundf(step)) else v
			_changed())
		row.add_child(sp)
		_right.add_child(row)


func _fill_content() -> void:
	var sc := MinigameData.schema(current)
	if sc.content.is_empty():
		_empty("No content lists in this minigame yet.")
		return
	var m := model(current)
	_empty("Lists as JSON. Text keys (e.g. PRODUCT_…) are edited under Texts. A list must stay valid JSON of the same shape.")
	for c in sc.content:
		var key: String = c.key
		var changed := JSON.stringify(m.content[key]) != JSON.stringify(MinigameData.base_value(current, "content", key))
		_right.add_child(UiKit.dev_label(("* " if changed else "") + key, 12, Color("#fde68a") if changed else Color.WHITE, true))
		if str(c.get("tip", "")) != "":
			var tip := UiKit.dev_label(str(c.tip), 9, Color("#94a3b8"))
			tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tip.custom_minimum_size.x = _right.custom_minimum_size.x
			_right.add_child(tip)
		var te := TextEdit.new()
		te.text = JSON.stringify(m.content[key], "  ", false)
		te.custom_minimum_size = Vector2(_right.custom_minimum_size.x, 180)
		te.add_theme_font_size_override("font_size", 11)
		_right.add_child(te)
		var mark := UiKit.dev_label("", 10, Color("#4ade80"))
		_right.add_child(mark)
		_content_marks[key] = mark
		te.text_changed.connect(func():
			var v: Variant = MinigameData.whole(JSON.parse_string(te.text))
			var d: Variant = c.default
			if v == null or typeof(v) != typeof(d):
				mark.text = "! not valid JSON of the same kind (%s): not used" % ("a list" if d is Array else "an object")
				mark.add_theme_color_override("font_color", Color("#f87171"))
				return
			mark.text = "OK valid"
			mark.add_theme_color_override("font_color", Color("#4ade80"))
			model(current).content[key] = v
			_changed())
		var reset := UiKit.dev_button("Back to the repo's list", Vector2(0, 26), 10)
		reset.disabled = not changed
		reset.pressed.connect(func():
			model(current).content[key] = MinigameData.base_value(current, "content", key)
			_changed()
			_fill_right())
		_right.add_child(reset)


func _fill_texts() -> void:
	var m := model(current)
	if m.texts.is_empty():
		_empty("No strings of its own (its talk is in Developer mode > Dialogs).")
		return
	var probs: Array = []
	var lang0: String = Text.language
	for l in LANGS:
		Text.language = l
		for p in MinigameData.fit_problems(current):
			probs.append("%s: %s" % [l, str(p)])
	Text.language = lang0
	var fit := UiKit.dev_label("OK every text fits (sk / en / pt)" if probs.is_empty() else "! doesn't fit: " + "; ".join(probs), 10, Color("#4ade80") if probs.is_empty() else Color("#f87171"))
	fit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fit.custom_minimum_size.x = _right.custom_minimum_size.x
	_right.add_child(fit)
	for k in m.texts:
		var key: String = k
		var changed: bool = m.texts[key] != _orig_texts.get(key, {})
		_right.add_child(UiKit.dev_label(("* " if changed else "") + key, 11, Color("#fde68a") if changed else Color.WHITE, true))
		for l in LANGS:
			var row := HBoxContainer.new()
			row.add_child(UiKit.dev_label(l.to_upper(), 10, Color("#64748b")))
			var te := TextEdit.new()
			te.text = str(m.texts[key][l])
			te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			te.scroll_fit_content_height = true
			te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			te.add_theme_font_size_override("font_size", 11)
			var lang: String = l
			te.text_changed.connect(func():
				model(current).texts[key][lang] = te.text
				Text._strings.get_or_add(lang, {})[key] = te.text
				_changed())
			row.add_child(te)
			_right.add_child(row)


# --- actions --------------------------------------------------------------------------

func reset_current() -> void:
	edits.erase(current)
	for k in MinigameData.text_keys(current):
		for l in LANGS:
			Text._strings.get_or_add(l, {})[k] = _orig_texts.get(k, {}).get(l, "")
	MinigameData.live.erase(current)
	_save_local()
	select(current)
	_say("%s is back to the repo's values." % MinigameData.name_of(current))


## The minigame full screen with the real dialog box (Esc / Close test ends it).
func test_play() -> void:
	close_test()
	_test_layer = CanvasLayer.new()
	_test_layer.layer = 30
	add_child(_test_layer)
	var bg := ColorRect.new()
	bg.color = Color("#1e293b")
	bg.size = Vector2(1066, 600)
	_test_layer.add_child(bg)
	var box := DialogBox.new()
	var g := MinigameData.create(current)
	_test_game = g
	g.hint.connect(func(panel: Dictionary):
		if panel.is_empty():
			box.close()
		else:
			box.show_panel(panel))
	g.completed.connect(func():
		_say("%s completed OK" % MinigameData.name_of(current))
		await get_tree().create_timer(0.8).timeout
		close_test())
	# The box first: the minigame sends its hint as soon as it is ready.
	_test_layer.add_child(box)
	_test_layer.add_child(g)
	_test_layer.move_child(box, -1)
	var x := UiKit.dev_button("Close test (Esc)", Vector2(130, 30), 11)
	x.position = Vector2(1066 - 138, 8)
	x.pressed.connect(close_test)
	_test_layer.add_child(x)
	_say("Testing %s: Esc or Close test ends it." % MinigameData.name_of(current))


func close_test() -> void:
	if _test_layer:
		_test_layer.queue_free()
		_test_layer = null
		_test_game = null


func testing() -> bool:
	return _test_layer != null


func _unhandled_key_input(event: InputEvent) -> void:
	if _test_layer and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_test()
		get_viewport().set_input_as_handled()


## This session's game uses the edits (all edited minigames) until the page reloads.
func use_in_game() -> void:
	for id in changed_ids():
		var m: Dictionary = edits[id]
		MinigameData.live[id] = {"params": m.params.duplicate(true), "content": m.content.duplicate(true), "assets": m.assets.duplicate(true)}
	_used = true
	_say("The game uses these minigame values now (until reload).")


## Files to commit: each changed minigame's file, uploaded images, the i18n files merged
## into the repo's current ones (path -> bytes). {"_error": …} when something can't be saved.
func build_commit(remote_strings: Dictionary) -> Dictionary:
	var files := {}
	var named := {}
	var text_changed := false
	for id in changed_ids():
		var m: Dictionary = edits[id]
		var assets: Dictionary = m.assets.duplicate(true)
		for k in assets:
			var path: String = str(assets[k])
			if not AssetBrowser.is_local(path):
				continue
			if named.has(path):
				assets[k] = named[path]
				continue
			var img := AssetBrowser.decode(AssetBrowser.bytes_of(path))
			if img == null:
				return {"_error": "%s can't be read in this browser any more" % AssetBrowser.label(path)}
			AssetBrowser.fit(img, IMG_MAX_PX)
			var png := img.save_png_to_buffer()
			var stem := AssetBrowser.label(path).get_basename().to_lower().validate_filename().replace(" ", "-")
			var name := "%s-%s-%s.png" % [id, stem, png.hex_encode().md5_text().substr(0, 8)]
			files["godot/assets/minigames/" + name] = png
			named[path] = "res://assets/minigames/" + name
			assets[k] = named[path]
		files["godot/data/minigames/%s.json" % id] = MinigameData.to_json(m.params, m.content, assets).to_utf8_buffer()
		for k in changes(id).texts:
			text_changed = true
			for l in LANGS:
				remote_strings[l][k] = m.texts[k][l]
	if text_changed:
		for l in LANGS:
			files["godot/data/i18n/%s.json" % l] = (JSON.stringify(remote_strings[l], " ", false) + "\n").to_utf8_buffer()
	return files


func save_to_repo() -> void:
	var ids := changed_ids()
	if ids.is_empty():
		_say("Nothing to save: no minigame was changed.")
		return
	if not GitHubSave.has_token():
		GitHubSave.token_dialog(self, func(ok):
			if ok:
				save_to_repo())
		return
	var strings := {}
	var need_texts := ids.any(func(id): return not changes(id).texts.is_empty())
	if need_texts:
		_say("Reading the repo…")
		for l in LANGS:
			var r := await _gh.read_text("godot/data/i18n/%s.json" % l)
			if not r.ok:
				_say("Save failed: " + str(r.error))
				if "token" in str(r.error):
					GitHubSave.forget_token()
				return
			var s: Variant = JSON.parse_string(r.text)
			if not s is Dictionary:
				_say("Save failed: data/i18n/%s.json can't be read." % l)
				return
			strings[l] = s
	var files := build_commit(strings)
	if files.has("_error"):
		_say("Save failed: " + str(files._error))
		return
	var res := await _gh.commit(files, "Minigame editor: update %s\n\nSaved from Developer mode > Minigames in the browser." % ", ".join(ids.map(func(id): return "%s (%s)" % [id, MinigameData.name_of(id)])))
	if not res.ok:
		_say("Save failed: " + str(res.error))
		if "token" in str(res.error):
			GitHubSave.forget_token()
		return
	# Until the next build the saved values are the base.
	for id in ids:
		var m: Dictionary = edits[id]
		MinigameData.set_file(id, {"params": m.params.duplicate(true), "content": m.content.duplicate(true), "assets": m.assets.duplicate(true)})
		for k in m.texts:
			_orig_texts[k] = m.texts[k].duplicate()
	_save_local()
	_mark_list()
	_fill_right()
	_say("Saved %s · the game rebuilds in ~2 min." % ", ".join(ids))
