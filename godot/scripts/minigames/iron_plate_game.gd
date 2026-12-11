class_name IronPlateGame
extends Minigame
## Level 2, minigame 5 ("Tanier so železom"): put together a plate that lets
## the body absorb the iron collected in the cave. Pick 4 of 8 foods; vitamin C
## helps, tea / coffee / cola block the absorption, sweets add nothing.

const ID := "mg5"
## Top of the card grid: the grid (2 × 150 px + gap) and the plate counter
## under it sit centred in the free area above the hint panel (y 0–450).
const TOP := 50.0
## The foods come from data/minigames/mg5.json (MinigameData, Developer mode > Minigames).
var ITEMS: Array = MinigameData.content(ID, "items")
## Foods to put on the plate: all the good ones.
var PICK: int = good_count(ITEMS)

var chosen: Array[String] = []
var cursor := 0
var evaluated := false
var perfect := false
var _reveal := 0.0
var _order: Array = []


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"content": [
			{"key": "items", "tip": "The food cards (8 fit, 4 × 2): id (unique), name and fact (text keys), good (helps the iron: the plate needs every good one and nothing else), col (the blob's colour, #rrggbb)",
				"default": [
					{"id": "lentils", "name": "FOOD_LENTILS", "good": true, "fact": "FOOD_LENTILS_FACT", "col": "#b45309"},
					{"id": "seeds", "name": "FOOD_SEEDS", "good": true, "fact": "FOOD_SEEDS_FACT", "col": "#4d7c0f"},
					{"id": "orange", "name": "FOOD_ORANGE", "good": true, "fact": "FOOD_ORANGE_FACT", "col": "#ea580c"},
					{"id": "pepper", "name": "FOOD_PEPPER", "good": true, "fact": "FOOD_PEPPER_FACT", "col": "#dc2626"},
					{"id": "tea", "name": "FOOD_TEA", "good": false, "fact": "FOOD_TEA_FACT", "col": "#78350f"},
					{"id": "coffee", "name": "FOOD_COFFEE", "good": false, "fact": "FOOD_COFFEE_FACT", "col": "#44403c"},
					{"id": "cola", "name": "FOOD_COLA", "good": false, "fact": "FOOD_COLA_FACT", "col": "#7f1d1d"},
					{"id": "candy", "name": "FOOD_CANDY", "good": false, "fact": "FOOD_CANDY_FACT", "col": "#db2777"},
				]},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "card", "kind": "image", "default": "", "tip": "A food card's background, 196 × 150 (stretched; the chosen / right / wrong outline is drawn over it)"},
			{"key": "plate", "kind": "image", "default": "", "tip": "The plate counter's pill under the cards, wide (about 180 × 30, stretched, under its text)"},
			{"key": "food_lentils", "kind": "image", "default": "", "tip": "The lentils' picture on their card (code art: a coloured blob), square, about 52 px, top left of the card"},
			{"key": "food_seeds", "kind": "image", "default": "", "tip": "The pumpkin seeds' picture on their card, square, about 52 px"},
			{"key": "food_orange", "kind": "image", "default": "", "tip": "The orange's picture on its card, square, about 52 px"},
			{"key": "food_pepper", "kind": "image", "default": "", "tip": "The pepper's picture on its card, square, about 52 px"},
			{"key": "food_tea", "kind": "image", "default": "", "tip": "The tea's picture on its card, square, about 52 px"},
			{"key": "food_coffee", "kind": "image", "default": "", "tip": "The coffee's picture on its card, square, about 52 px"},
			{"key": "food_cola", "kind": "image", "default": "", "tip": "The cola's picture on its card, square, about 52 px"},
			{"key": "food_candy", "kind": "image", "default": "", "tip": "The candy's picture on its card, square, about 52 px. A food added in Content gets a picture by a slot food_<its id>"},
			{"key": "pick", "kind": "sound", "default": "click.wav", "tip": "A food put on / taken off the plate"},
			{"key": "perfect", "kind": "sound", "default": "finished.wav", "tip": "The plate is right"},
			{"key": "wrong", "kind": "sound", "default": "breathoff.wav", "tip": "The plate is wrong"},
		],
		"texts": ["MG5_", "BTN_SERVE", "FOOD_LENTILS", "FOOD_SEEDS", "FOOD_ORANGE", "FOOD_PEPPER", "FOOD_TEA", "FOOD_COFFEE", "FOOD_COLA", "FOOD_CANDY"],
	}


## How many of the foods are good (= how many go on the plate).
static func good_count(items: Array) -> int:
	var n := 0
	for it in items:
		if it.get("good", false):
			n += 1
	return maxi(1, n)


func _ready() -> void:
	super()
	_order = range(ITEMS.size())
	_order.shuffle()
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _send_hint() -> void:
	if dialog_active or _done:
		return
	if evaluated:
		if perfect:
			hint.emit({})
		else:
			hint.emit({"title": "NAME_ESTRA", "text": "MG5_WRONG", "hide_button": true,
				"choices": [{"text": "BTN_TRY_AGAIN", "action": _retry}]})
		return
	var choices := []
	if chosen.size() == PICK:
		choices.append({"text": "BTN_SERVE", "action": _evaluate})
	hint.emit({"title": "NAME_ESTRA", "text": "MG5_HINT", "hide_button": true, "choices": choices})


func _item(i: int) -> Dictionary:
	return ITEMS[_order[i]]


func toggle(i: int) -> void:
	if dialog_active or evaluated:
		return
	cursor = i
	var id: String = _item(i).id
	if chosen.has(id):
		chosen.erase(id)
	elif chosen.size() < PICK:
		chosen.append(id)
	else:
		return
	Audio.play_sfx(MinigameData.sfx(ID, "pick"), 0.1)
	_send_hint()


func _evaluate() -> void:
	if evaluated or chosen.size() != PICK:
		return
	evaluated = true
	perfect = true
	for it in ITEMS:
		if bool(it.get("good", false)) != chosen.has(it.id):
			perfect = false
	_reveal = 0
	Audio.play_sfx(MinigameData.sfx(ID, "perfect" if perfect else "wrong"), 0.5)
	_send_hint()
	if perfect:
		finish(2.5)


func _retry() -> void:
	evaluated = false
	chosen.clear()
	_send_hint()


## A food's name (beside its blob): 14 px, down to NAME_MIN when it is long, else two
## lines at NAME_MIN (Tekvicové semienka); the fact /
## the pick hint under it wrap at TEXT_W (11 px, FACT_LINES / 3 lines).
const CARD := Vector2(196, 150)
const NAME_W := CARD.x - 80
const NAME_MIN := 12
const TEXT_W := CARD.x - 24
const FACT_LINES := 4


## Texts that don't fit their place in the current language ([] = all fit; the tests).
static func fit_problems() -> Array:
	var out: Array = []
	var fb: Font = Text.font_bold
	for it in MinigameData.content(ID, "items"):
		out.append(Draw.fit_problem(it.name, fb, Text.plain(Text.t(it.name)), NAME_W, NAME_MIN, 2))
		out.append(Draw.fit_problem(it.fact, Text.font, Text.plain(Text.t(it.fact)), TEXT_W, 11, FACT_LINES))
	out.append(Draw.fit_problem("MG5_PICK_HINT", Text.font, Text.plain(Text.t("MG5_PICK_HINT")), TEXT_W, 11, 3))
	return out.filter(func(x): return x != "")


func _card_rect(i: int) -> Rect2:
	var w := CARD.x
	var h := CARD.y
	var gap := 12.0
	var x0 := (1066 - (4 * w + 3 * gap)) / 2
	return Rect2(x0 + (i % 4) * (w + gap), TOP + (i / 4) * (h + gap), w, h)


func _gui_input(event: InputEvent) -> void:
	if dialog_active or evaluated:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in ITEMS.size():
			if _card_rect(i).has_point(event.position):
				toggle(i)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if dialog_active or evaluated:
		return
	if event.is_action_pressed("move_right"): cursor = (cursor + 1) % ITEMS.size()
	elif event.is_action_pressed("move_left"): cursor = posmod(cursor - 1, ITEMS.size())
	elif event.is_action_pressed("move_down"): cursor = (cursor + 4) % ITEMS.size()
	elif event.is_action_pressed("move_up"): cursor = posmod(cursor - 4, ITEMS.size())
	elif event.is_action_pressed("confirm") or (event is InputEventJoypadButton and event.pressed and event.button_index <= JOY_BUTTON_Y):
		toggle(cursor)


func _process(delta: float) -> void:
	if evaluated:
		_reveal = minf(1, _reveal + delta * 2)
	queue_redraw()


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active and not evaluated else 1.0
	var fb: Font = Text.font_bold
	# The plate counter: a small line under the cards.
	var grid_end := _card_rect(ITEMS.size() - 1).end.y
	var plate := "%s  %d / %d" % [Text.plain(Text.t("MG5_PLATE")), chosen.size(), PICK]
	var pw := maxf(180.0, fb.get_string_size(plate, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 32)
	var pr := Rect2(1066 / 2 - pw / 2, grid_end + 14, pw, 30)
	if not draw_image("plate", pr, Color(1, 1, 1, a), "stretch"):
		Draw.panel(self, pr, Color("#f0eee9", a), 15, Color("#d1fae5"), 1)
	Draw.text_center(self, fb, pr.get_center(), plate, 14, Color("#064e3b", a))
	for i in ITEMS.size():
		var it := _item(i)
		var r := _card_rect(i)
		var on := chosen.has(it.id)
		var sel := i == cursor and not evaluated
		var border := Color("#d1fae5")
		var bw := 1.0
		if evaluated:
			var right: bool = it.good == on
			border = Color("#10b981") if right else Color("#f43f5e")
			bw = 3
		elif on:
			border = Color("#10b981")
			bw = 3
		if sel:
			border = Color("#065f46")
			bw = 3
		if not draw_image("card", r, Color(1, 1, 1, a), "stretch"):
			Draw.panel(self, r, Color("#f0eee9", a) if not on else Color("#ecfdf5", a), 12, border, bw)
		elif bw > 1:
			# The image is the card: only the chosen / cursor / right-wrong outline over it.
			Draw.panel(self, r, Color(0, 0, 0, 0), 12, border, bw)
		# A simple food blob in its colour (or the food's picture).
		var c := Vector2(r.position.x + 36, r.position.y + 40)
		if not draw_image("food_" + str(it.id), Rect2(c - Vector2(26, 26), Vector2(52, 52)), Color(1, 1, 1, a)):
			draw_circle(c, 22, Color(it.col, a))
			draw_circle(c + Vector2(-7, -7), 7, Color(1, 1, 1, 0.35 * a))
		var nm := Text.plain(Text.t(it.name))
		var ns := Draw.fit_size(fb, nm, NAME_W, 14, NAME_MIN)
		if fb.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x <= NAME_W:
			draw_string(fb, Vector2(r.position.x + 68, r.position.y + 46), nm, HORIZONTAL_ALIGNMENT_LEFT, NAME_W, ns, Color("#064e3b", a))
		else:
			var lh := fb.get_height(ns)
			draw_multiline_string(fb, Vector2(r.position.x + 68, r.position.y + 40 - lh / 2 + fb.get_ascent(ns) - lh / 2 + 2), nm, HORIZONTAL_ALIGNMENT_LEFT, NAME_W, ns, 2, Color("#064e3b", a))
		if on and not evaluated:
			_mark(c + Vector2(18, 18), true, Color("#059669", a))
		if evaluated and _reveal > 0.3:
			_mark(c + Vector2(18, 18), it.good, Color("#059669") if it.good else Color("#e11d48"))
			draw_multiline_string(Text.font, Vector2(r.position.x + 12, r.position.y + 84), Text.plain(Text.t(it.fact)), HORIZONTAL_ALIGNMENT_LEFT, TEXT_W, 11, FACT_LINES, Color("#065f46", _reveal))
		elif not evaluated:
			draw_multiline_string(Text.font, Vector2(r.position.x + 12, r.position.y + 84), Text.plain(Text.t("MG5_PICK_HINT")), HORIZONTAL_ALIGNMENT_LEFT, TEXT_W, 11, 3, Color("#059669", 0.7 * a))


## A tick or a cross drawn with lines (the UI font has no glyph for them).
func _mark(c: Vector2, tick: bool, col: Color) -> void:
	# A small badge on the food blob, so long names keep their whole line.
	draw_circle(c, 11, Color("#ffffff", col.a))
	draw_arc(c, 11, 0, TAU, 32, col, 2.0, true)
	if tick:
		draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -5)]), col, 3.0, true)
	else:
		draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), col, 3.0, true)
		draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), col, 3.0, true)
