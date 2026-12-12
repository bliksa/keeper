class_name MemoryGame
extends Minigame
## Level 2, minigame 8 ("Pamätaj si čo najviac"): a scene full of things is
## shown for a moment, then a list of words; pick the ones that were there.
## Three rounds (8, 12, 16 things), recognition not recall, no losing.

const ID := "mg8"
## Rounds, scenes and timings come from data/minigames/mg8.json (MinigameData, Developer mode > Minigames).
var ROUNDS: Array = MinigameData.content(ID, "rounds")
var DISTRACTORS: int = MinigameData.int_of(ID, "distractors")
var SCENES: Array = MinigameData.content(ID, "scenes")
var PER_SCENE: int = MinigameData.int_of(ID, "per_scene")
var SHOW_BASE: float = MinigameData.num(ID, "show_base")
var SHOW_PER_ITEM: float = MinigameData.num(ID, "show_per_item")
var RESULT_TIME: float = MinigameData.num(ID, "result_time")


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "distractors", "default": 4, "min": 0, "max": 8, "step": 1, "tip": "Words in the list that were not in the scene"},
			{"key": "per_scene", "default": 20, "min": 4, "max": 20, "step": 1, "tip": "How many things each scene has (its strings PREFIX_01..); a round shows at most this minus the distractors"},
			{"key": "show_base", "default": 5.0, "min": 1.0, "max": 20.0, "step": 0.5, "tip": "Seconds the scene is shown, plus show_per_item per thing"},
			{"key": "show_per_item", "default": 0.5, "min": 0.0, "max": 2.0, "step": 0.1, "tip": "Extra seconds of showing per thing in the scene"},
			{"key": "result_time", "default": 2.5, "min": 0.5, "max": 8.0, "step": 0.5, "tip": "Seconds the round's result stays before the next round"},
		],
		"content": [
			{"key": "rounds", "default": [8, 12, 16], "tip": "Things shown in each round (one number per round; plus the distractors, at most 25 fit the board)"},
			{"key": "scenes", "tip": "The scene of each round (the last one repeats): name = i18n key, prefix = its things' keys (PREFIX_01..), col = dot colour", "default": [
				{"name": "SCENE_ROOM", "prefix": "ROOM", "col": "#c084fc"},
				{"name": "SCENE_BAG", "prefix": "BAG", "col": "#60a5fa"},
				{"name": "SCENE_MARKET", "prefix": "MARKET", "col": "#fb923c"},
			]},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "scene_1", "kind": "image", "default": "", "tip": "Round 1's scene (the room by default), shown behind its things while she looks: wide, about 960 × 360 (cropped to the board)"},
			{"key": "scene_2", "kind": "image", "default": "", "tip": "Round 2's scene (the bag by default), behind its things while she looks: about 960 × 360 (cropped)"},
			{"key": "scene_3", "kind": "image", "default": "", "tip": "Round 3's scene (the market by default; also later rounds), behind its things while she looks: about 960 × 360 (cropped)"},
			{"key": "tile", "kind": "image", "default": "", "tip": "A thing's tile while looking, about 230 × 70 (3:1 to 4:1, stretched; its dot and word drawn over it)"},
			{"key": "option", "kind": "image", "default": "", "tip": "A word tile to pick, about 230 × 70 (stretched; the word, the cursor and the tick drawn over it)"},
			{"key": "option_marked", "kind": "image", "default": "", "tip": "A word tile once marked, about 230 × 70 (stretched); empty = the option image (or the code tile)"},
			{"key": "result", "kind": "image", "default": "", "tip": "The round's result card, 400 × 120 (10:3, stretched; the text and score drawn over it)"},
		] + _thing_slots() + [
			{"key": "mark", "kind": "sound", "default": "click.wav", "tip": "A word marked / unmarked"},
			{"key": "solved", "kind": "sound", "default": "finished.wav", "tip": "The last round is over"},
		],
		"texts": ["MG8_", "SCENE_", "ROOM_", "BAG_", "MARKET_", "BTN_I_REMEMBER", "BTN_DONE"],
	}

## One picture slot per thing of the default scenes (`thing_ROOM_01` …): the thing's picture on its card,
## in place of the coloured dot, while looking and in the word list.
static func _thing_slots() -> Array:
	var out: Array = []
	for pre in ["ROOM", "BAG", "MARKET"]:
		for i in 20:
			var k := "%s_%02d" % [pre, i + 1]
			out.append({"key": "thing_" + k, "kind": "image", "default": "",
				"tip": "Card %s (“%s”): its picture, square, about 64 px, at the card's left in place of the dot (the word stays beside it)" % [k, Text.plain(Text.t(k))]})
	return out


## The left part of a card that its picture / dot takes, and the picture's rect.
const THING_PAD := 6.0
const THING_MAX := 56.0


static func thing_rect(r: Rect2) -> Rect2:
	var s := minf(r.size.y - 2 * THING_PAD, THING_MAX)
	return Rect2(r.position.x + THING_PAD, r.get_center().y - s / 2, s, s)


var round_i := 0
var phase := "show" # show | pick | result
var shown: Array = []
var options: Array = []
var marked := {}
var cursor := 0
var show_left := 0.0
var result_left := 0.0
var found := 0
var found_total := 0
var shown_total := 0


func _ready() -> void:
	super()
	_start_round()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _scene() -> Dictionary:
	return SCENES[mini(round_i, SCENES.size() - 1)]


func _key(i: int) -> String:
	return "%s_%02d" % [_scene().prefix, i + 1]


func _start_round() -> void:
	phase = "show"
	marked = {}
	cursor = 0
	var all := range(PER_SCENE)
	all.shuffle()
	shown = []
	options = []
	# Never more things than the scene has.
	var n := mini(int(ROUNDS[round_i]), all.size())
	for i in n:
		shown.append(_key(all[i]))
	for i in range(n, mini(n + DISTRACTORS, all.size())):
		options.append(_key(all[i]))
	options.append_array(shown)
	options.shuffle()
	show_left = SHOW_BASE + n * SHOW_PER_ITEM
	_send_hint()


func _send_hint() -> void:
	if dialog_active or _done:
		return
	match phase:
		"show":
			hint.emit({"title": "NAME_ESTRA", "text": "MG8_LOOK", "hide_button": true,
				"choices": [{"text": "BTN_I_REMEMBER", "action": skip_show}]})
		"pick":
			hint.emit({"title": "NAME_ESTRA", "text": "MG8_PICK", "hide_button": true,
				"choices": [{"text": "BTN_DONE", "action": done_round}]})
		_:
			hint.emit({})


## The scene is hidden; the word list appears.
func skip_show() -> void:
	if phase != "show" or dialog_active:
		return
	phase = "pick"
	cursor = 0
	_send_hint()


func mark(key: String) -> void:
	if phase != "pick" or dialog_active:
		return
	marked[key] = not marked.get(key, false)
	Audio.play_sfx(MinigameData.sfx(ID, "mark"), 0.1)


func done_round() -> void:
	if phase != "pick" or dialog_active:
		return
	found = 0
	for k in shown:
		if marked.get(k, false):
			found += 1
	found_total += found
	shown_total += shown.size()
	phase = "result"
	result_left = RESULT_TIME
	Audio.play_sfx("cink-%02d.wav" % (1 + found % 11), 0.5)
	_send_hint()


func _next() -> void:
	round_i += 1
	if round_i >= ROUNDS.size():
		Audio.play_sfx(MinigameData.sfx(ID, "solved"))
		finish(0.5)
		return
	_start_round()


## Below the board: the status line (+26) and the timer bar (+40, 8 px high);
## the whole block is centred in the free area y 16–434 (the hint panel covers
## y 450–600).
const BELOW_GRID := 48.0


func _grid_layout(n: int) -> Dictionary:
	var cols := 4 if n <= 12 else 5
	var rows := int(ceil(n / float(cols)))
	var h := minf(76.0, (340.0 - (rows - 1) * 10) / rows)
	var gh := rows * h + (rows - 1) * 10
	return {"cols": cols, "h": h, "top": 16.0 + (418.0 - gh - BELOW_GRID) / 2, "bottom": 16.0 + (418.0 - gh - BELOW_GRID) / 2 + gh}


## The board: x 60–1006.
func _grid_rect(i: int, n: int) -> Rect2:
	var g := _grid_layout(n)
	var cols: int = g.cols
	var h: float = g.h
	var w := (946.0 - (cols - 1) * 10) / cols
	var y0: float = g.top
	return Rect2(60.0 + (i % cols) * (w + 10), y0 + (i / cols) * (h + 10), w, h)


## The smallest label size; the narrowest tile text (5 columns, a shown tile: the dot
## takes 52 px of it).
const LABEL_MIN := 9
const NARROW_W := (946.0 - 4 * 10) / 5 - 52
## The narrowest word beside a picture (5 columns, 4 rows: the picture is THING_MAX); two lines there.
const NARROW_PIC_W := (946.0 - 4 * 10) / 5 - THING_PAD - THING_MAX - 24


## Texts that don't fit their place in the current language ([] = all fit; the tests).
static func fit_problems() -> Array:
	var out: Array = []
	var n_rounds: int = MinigameData.content(ID, "rounds").size()
	for sc in MinigameData.content(ID, "scenes"):
		out.append(Draw.fit_problem(sc.name, Text.font, Text.plain(Text.t(sc.name)) + "  ·  " + Text.plain(Text.t("MG8_ROUND")) + " %d / %d" % [n_rounds, n_rounds], 900, 12))
		for i in MinigameData.int_of(ID, "per_scene"):
			var k := "%s_%02d" % [sc.prefix, i + 1]
			out.append(Draw.fit_problem(k, Text.font_bold, Text.plain(Text.t(k)), NARROW_W, LABEL_MIN))
			out.append(Draw.fit_problem(k + " (beside its picture)", Text.font_bold, Text.plain(Text.t(k)), NARROW_PIC_W, LABEL_MIN, 2))
	out.append(Draw.fit_problem("MG8_RESULT", Text.font_bold, Text.plain(Text.t("MG8_RESULT")), 400 - 32, 16))
	return out.filter(func(x): return x != "")


## A label left-aligned in a tile: steps the size down until it fits the width.
func _label(font: Font, x: float, cy: float, width: float, s: String, col: Color) -> void:
	var size := Draw.fit_size(font, s, width, 13, LABEL_MIN)
	draw_string(font, Vector2(x, cy + size * 0.38), s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)


## A word beside a card's picture: one line if it fits at 11 px or more, else up to two lines.
func _label_beside(font: Font, x: float, cy: float, width: float, s: String, col: Color) -> void:
	var size := Draw.fit_size(font, s, width, 13, LABEL_MIN)
	if size >= 11 or not " " in s:
		draw_string(font, Vector2(x, cy + size * 0.38), s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)
		return
	size = 13
	while size > LABEL_MIN and Draw.line_count(font, s, width, size) > 2:
		size -= 1
	var lines := Draw.line_count(font, s, width, size)
	var lh := font.get_height(size)
	draw_multiline_string(font, Vector2(x, cy - lh * lines / 2.0 + font.get_ascent(size)), s, HORIZONTAL_ALIGNMENT_LEFT, width, size, 2, col)


func _gui_input(event: InputEvent) -> void:
	if dialog_active or phase != "pick":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in options.size():
			if _grid_rect(i, options.size()).has_point(event.position):
				cursor = i
				mark(options[i])


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if dialog_active:
		return
	if phase == "show" and (event.is_action_pressed("confirm") or (event is InputEventJoypadButton and event.pressed)):
		skip_show()
		return
	if phase != "pick":
		return
	var cols := 4 if options.size() <= 12 else 5
	if event.is_action_pressed("move_right"): cursor = mini(options.size() - 1, cursor + 1)
	elif event.is_action_pressed("move_left"): cursor = maxi(0, cursor - 1)
	elif event.is_action_pressed("move_down"): cursor = mini(options.size() - 1, cursor + cols)
	elif event.is_action_pressed("move_up"): cursor = maxi(0, cursor - cols)
	elif event.is_action_pressed("confirm") or (event is InputEventJoypadButton and event.pressed and event.button_index <= JOY_BUTTON_Y):
		mark(options[cursor])


func _process(delta: float) -> void:
	if not dialog_active and not _done:
		if phase == "show":
			show_left -= delta
			if show_left <= 0:
				skip_show()
		elif phase == "result":
			result_left -= delta
			if result_left <= 0:
				_next()
	queue_redraw()


## The scene's image slot of the current round (the last slot for later rounds).
func _scene_key() -> String:
	return "scene_%d" % (mini(round_i, 2) + 1)


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active else 1.0
	var fb: Font = Text.font_bold
	var sc := _scene()
	# Compact status right under the board (no heading at the top).
	var status := "%s  ·  %s %d / %d" % [Text.plain(Text.t(sc.name)), Text.plain(Text.t("MG8_ROUND")), round_i + 1, ROUNDS.size()]
	var gb: float = _grid_layout(shown.size() if phase == "show" else options.size()).bottom
	var status_y := 290.0 if phase == "result" else gb + 26
	Draw.text_center(self, Text.font, Vector2(533, status_y), status, 12, Color("#a7f3d0", a))
	match phase:
		"show":
			# The scene's picture behind its things (then the tiles let it show through).
			var gl := _grid_layout(shown.size())
			var g_top: float = gl.top
			var g_bottom: float = gl.bottom
			var pic := draw_image(_scene_key(), Rect2(60, g_top, 946, g_bottom - g_top).grow(10), Color(1, 1, 1, a), "cover")
			for i in shown.size():
				var r := _grid_rect(i, shown.size())
				if draw_image("tile", r, Color(1, 1, 1, a), "stretch"):
					Draw.panel(self, r, Color(0, 0, 0, 0), 10, Color(sc.col), 2)
				else:
					Draw.panel(self, r, Color("#f0eee9", a * (0.85 if pic else 1.0)), 10, Color(sc.col), 2)
				var tr := thing_rect(r)
				if draw_image("thing_" + str(shown[i]), tr, Color(1, 1, 1, a)):
					_label_beside(fb, tr.end.x + 8, r.get_center().y, r.end.x - tr.end.x - 16, Text.plain(Text.t(shown[i])), Color("#064e3b", a))
				else:
					draw_circle(Vector2(r.position.x + 22, r.get_center().y), 12, Color(sc.col, a))
					_label(fb, r.position.x + 42, r.get_center().y, r.size.x - 52, Text.plain(Text.t(shown[i])), Color("#064e3b", a))
			var bar := Rect2(60, gb + 40, 946, 8)
			Draw.panel(self, bar, Color("#d1fae5", a), 4)
			Draw.panel(self, Rect2(bar.position, Vector2(bar.size.x * clampf(show_left / maxf(0.01, SHOW_BASE + shown.size() * SHOW_PER_ITEM), 0, 1), 8)), Color("#10b981", a), 4)
		"pick":
			for i in options.size():
				var r := _grid_rect(i, options.size())
				var on: bool = marked.get(options[i], false)
				var sel := i == cursor
				var border := Color("#065f46") if sel else (Color("#10b981") if on else Color("#d1fae5"))
				if (on and draw_image("option_marked", r, Color(1, 1, 1, a), "stretch")) or draw_image("option", r, Color(1, 1, 1, a), "stretch"):
					if sel or on:
						Draw.panel(self, r, Color(0, 0, 0, 0), 10, border, 3)
				else:
					Draw.panel(self, r, Color("#ecfdf5", a) if on else Color("#f0eee9", a), 10, border, 3 if (sel or on) else 1)
				var tr := thing_rect(r)
				if draw_image("thing_" + str(options[i]), tr, Color(1, 1, 1, a)):
					if on:
						# The tick on a small badge over the picture's corner.
						var bc := tr.position + Vector2(tr.size.x - 4, 6)
						draw_circle(bc, 10, Color("#ecfdf5", a))
						Draw.text_center(self, fb, bc + Vector2(0, 5), "✓", 14, Color("#059669", a))
					_label_beside(fb, tr.end.x + 8, r.get_center().y, r.end.x - tr.end.x - 16, Text.plain(Text.t(options[i])), Color("#064e3b", a))
				else:
					if on:
						Draw.text_center(self, fb, Vector2(r.position.x + 20, r.get_center().y + 6), "✓", 16, Color("#059669", a))
					_label(fb, r.position.x + 36, r.get_center().y, r.size.x - 46, Text.plain(Text.t(options[i])), Color("#064e3b", a))
		"result":
			var r := Rect2(1066 / 2 - 200, 144, 400, 120)
			if not draw_image("result", r, Color(1, 1, 1, a), "stretch"):
				Draw.panel(self, r, Color("#f0eee9", a), 16, Color("#10b981"), 3)
			Draw.text_center(self, fb, r.get_center() + Vector2(0, -12), Text.plain(Text.t("MG8_RESULT")), 16, Color("#065f46", a))
			Draw.text_center(self, fb, r.get_center() + Vector2(0, 26), "%d / %d" % [found, shown.size()], 30, Color("#064e3b", a))
