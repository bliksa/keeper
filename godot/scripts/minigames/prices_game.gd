class_name PricesGame
extends Minigame
## Minigame 4 ("Ceny"): guess what a lifetime of period products costs.
## Port of the web `m2` component.

const ID := "mg4"
## The slider's range, its steps and the products come from data/minigames/mg4.json
## (MinigameData, Developer mode > Minigames).
var MAX: int = MinigameData.int_of(ID, "max")
var KEY_STEP: int = MinigameData.int_of(ID, "key_step")
var DRAG_STEP: int = MinigameData.int_of(ID, "drag_step")
var PRODUCTS: Array = MinigameData.content(ID, "products")

var guesses := {}
var cursor := 0
var evaluated := false
var _dragging := -1
var _reveal := 0.0


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "max", "default": 2000, "min": 100, "max": 9000, "step": 50, "tip": "The slider's top value (€); keep it above every price"},
			{"key": "key_step", "default": 50, "min": 10, "max": 500, "step": 10, "tip": "€ per press of LEFT / RIGHT"},
			{"key": "drag_step", "default": 10, "min": 1, "max": 100, "step": 1, "tip": "Dragging with the mouse snaps to this many €"},
		],
		"content": [
			{"key": "products", "tip": "The rows (3 fit the screen): id (unique), name and impact (text keys), price (€ over a lifetime)",
				"default": [
					{"id": "p1", "name": "PRODUCT_PADS", "price": 1500, "impact": "IMPACT_HIGH"},
					{"id": "p2", "name": "PRODUCT_PANTIES", "price": 150, "impact": "IMPACT_MEDIUM"},
					{"id": "p3", "name": "PRODUCT_CUP", "price": 30, "impact": "IMPACT_LOW"},
				]},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "row", "kind": "image", "default": "", "tip": "One product's row panel under its name and slider, wide: 832 × 92 while guessing, 832 × 128 once evaluated (stretched)"},
			{"key": "product_p1", "kind": "image", "default": "", "tip": "Picture of product p1 (pads), square, about 84 px: shown left of its row (empty = no picture)"},
			{"key": "product_p2", "kind": "image", "default": "", "tip": "Picture of product p2 (period panties), square, about 84 px: shown left of its row (empty = no picture)"},
			{"key": "product_p3", "kind": "image", "default": "", "tip": "Picture of product p3 (the cup), square, about 84 px: shown left of its row (empty = no picture). A product added in Content gets a picture by a slot product_<its id>"},
			{"key": "knob", "kind": "image", "default": "", "tip": "The guess's knob on the slider, round / square, small (about 18 px)"},
			{"key": "price_marker", "kind": "image", "default": "", "tip": "The real price's marker on the slider once evaluated, round / square, small (about 18 px)"},
			{"key": "impact", "kind": "image", "default": "", "tip": "The box with the product's impact once evaluated, about 160 × 104 (stretched, under its text)"},
			{"key": "tick", "kind": "sound", "default": "click.wav", "tip": "A guess moved (by 50 € or more)"},
		],
		"texts": ["DIA_038", "MG4_", "PRODUCT_", "IMPACT_", "BTN_EVALUATE"],
	}


func _ready() -> void:
	super()
	for pr in PRODUCTS:
		guesses[pr.id] = 0
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _any_guess() -> bool:
	for v in guesses.values():
		if v > 0:
			return true
	return false


func _send_hint() -> void:
	if dialog_active or _done:
		return
	if evaluated:
		hint.emit({})
		return
	var choices := []
	if _any_guess():
		choices.append({"text": "BTN_EVALUATE", "action": _evaluate})
	hint.emit({"title": "NAME_ESTRA", "text": "DIA_038", "hide_button": true, "choices": choices})


func _evaluate() -> void:
	if evaluated or not _any_guess():
		return
	evaluated = true
	hint.emit({})
	finish()


func _set_guess(i: int, v: int) -> void:
	if dialog_active or evaluated:
		return
	var id: String = PRODUCTS[i].id
	var had := _any_guess()
	v = clampi(v, 0, MAX)
	if absi(guesses[id] - v) >= mini(50, KEY_STEP):
		Audio.play_sfx(MinigameData.sfx(ID, "tick"), 0.1)
	guesses[id] = v
	if had != _any_guess():
		_send_hint()


## A product's name: 16 px, down to NAME_MIN beside the guess.
const NAME_MIN := 12


## Texts that don't fit their place in the current language ([] = all fit; the tests).
## A row: the product's name (≥ NAME_MIN) left, "Your guess: 2000 €" right while guessing (MAX)
## (744 px), "2000 €  /  1500 €" once evaluated (602 px); the impact box (14 px, 160 px).
static func fit_problems() -> Array:
	var out: Array = []
	var fb: Font = Text.font_bold
	var top := MinigameData.int_of(ID, "max")
	var products: Array = MinigameData.content(ID, "products")
	var dearest := 0
	for pr in products:
		dearest = maxi(dearest, int(pr.price))
	var guessing := fb.get_string_size("%d €" % top, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x \
		+ Text.font.get_string_size(Text.plain(Text.t("MG4_YOUR_GUESS")) + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 4
	var shown := fb.get_string_size("%d €  /  %d €" % [top, dearest], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	for pr in products:
		var nw := fb.get_string_size(Text.plain(Text.t(pr.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_MIN).x
		for room_value in [[832.0 - 40 - 48, guessing], [832.0 - 40 - 190, shown]]:
			if nw + 16 + room_value[1] > room_value[0]:
				out.append("%s + the guess (%d > %d px)" % [pr.name, int(nw + 16 + room_value[1]), int(room_value[0])])
		for line in Text.plain(Text.t(pr.impact)).split("\n"):
			out.append(Draw.fit_problem(pr.impact, fb, line, 160 - 12, 14))
	return out.filter(func(x): return x != "")


func _row_rect(i: int) -> Rect2:
	# Rows sit above the dialog panel (bottom 150 px).
	var h := 128.0 if evaluated else 92.0
	var gap := 12.0
	var total := h * PRODUCTS.size() + gap * (PRODUCTS.size() - 1)
	var top := (450 - total) / 2
	return Rect2(117, top + i * (h + gap), 832, h)


func _slider_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	var w := r.size.x - 40 - (190 if evaluated else 48)
	return Rect2(r.position.x + 20, r.position.y + r.size.y / 2 + 6, w, 8)


func _gui_input(event: InputEvent) -> void:
	if dialog_active or evaluated:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for i in PRODUCTS.size():
				if _row_rect(i).has_point(event.position):
					cursor = i
					if _slider_rect(i).grow(14).has_point(event.position):
						_dragging = i
						_drag_to(event.position)
		else:
			_dragging = -1
	elif event is InputEventMouseMotion and _dragging >= 0:
		_drag_to(event.position)


func _drag_to(pos: Vector2) -> void:
	var s := _slider_rect(_dragging)
	var k := clampf((pos.x - s.position.x) / s.size.x, 0, 1)
	_set_guess(_dragging, int(roundf(k * MAX / float(DRAG_STEP))) * DRAG_STEP)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if dialog_active or evaluated:
		return
	if event.is_action_pressed("move_down", true): cursor = mini(PRODUCTS.size() - 1, cursor + 1)
	elif event.is_action_pressed("move_up", true): cursor = maxi(0, cursor - 1)
	elif event.is_action_pressed("move_right", true): _set_guess(cursor, guesses[PRODUCTS[cursor].id] + KEY_STEP)
	elif event.is_action_pressed("move_left", true): _set_guess(cursor, guesses[PRODUCTS[cursor].id] - KEY_STEP)
	elif event is InputEventJoypadButton and event.pressed and event.button_index <= JOY_BUTTON_Y:
		_evaluate()


func _process(delta: float) -> void:
	if evaluated:
		_reveal = minf(1, _reveal + delta * 2)
	queue_redraw()


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active and not evaluated else 1.0
	var fb: Font = Text.font_bold
	for i in PRODUCTS.size():
		var pr: Dictionary = PRODUCTS[i]
		var r := _row_rect(i)
		var sel := i == cursor and not evaluated
		if not draw_image("row", r, Color(1, 1, 1, a), "stretch"):
			Draw.panel(self, r, Color("#f0eee9", a), 12, Color("#10b981") if sel else Color("#d1fae5"), 3 if sel else 1)
		elif sel:
			Draw.panel(self, r, Color(0, 0, 0, 0), 12, Color("#10b981"), 3)
		# Its picture (only with an image: no code art) in the margin left of the row.
		draw_image("product_" + str(pr.id), Rect2(r.position.x - 96, r.get_center().y - 42, 84, 84), Color(1, 1, 1, a))
		var g: int = guesses[pr.id]
		var right := r.position.x + 20 + _slider_rect(i).size.x
		var txt := "%d €" % g
		if evaluated:
			txt += "  /  %d €" % int(pr.price)
		var tw := fb.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(fb, Vector2(right - tw, r.position.y + 32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#065f46", a))
		# "Your guess:" while guessing (after it the line reads guess / price).
		var lw := 0.0
		if not evaluated:
			var lbl := Text.plain(Text.t("MG4_YOUR_GUESS")) + " "
			lw = Text.font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 4
			draw_string(Text.font, Vector2(right - tw - lw, r.position.y + 31), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#059669", a))
		var nm := Text.plain(Text.t(pr.name))
		var nroom := right - tw - lw - 16 - (r.position.x + 20)
		draw_string(fb, r.position + Vector2(20, 32), nm, HORIZONTAL_ALIGNMENT_LEFT, nroom, Draw.fit_size(fb, nm, nroom, 16, NAME_MIN), Color("#064e3b", a))
		var s := _slider_rect(i)
		Draw.panel(self, s, Color("#a7f3d0", a), 4)
		var kx := s.position.x + s.size.x * g / float(MAX)
		if evaluated:
			var px: float = s.position.x + s.size.x * float(pr.price) / float(MAX)
			var lo := minf(kx, px)
			Draw.panel(self, Rect2(lo, s.position.y, absf(px - kx) * _reveal, s.size.y), Color("#f43f5e"), 4)
			if not draw_image("price_marker", Rect2(px - 9, s.get_center().y - 9, 18, 18)):
				draw_circle(Vector2(px, s.get_center().y), 9, Color.WHITE)
				draw_circle(Vector2(px, s.get_center().y), 7, Color("#e11d48"))
		if not draw_image("knob", Rect2(kx - 9, s.get_center().y - 9, 18, 18), Color(1, 1, 1, a)):
			draw_circle(Vector2(kx, s.get_center().y), 9, Color("#059669", a))
		draw_string(Text.font, Vector2(s.position.x, s.end.y + 18), "0 €", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#10b981", a))
		var top_txt := "%d €" % MAX
		var mw := Text.font.get_string_size(top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(Text.font, Vector2(s.end.x - mw, s.end.y + 18), top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#10b981", a))
		if evaluated:
			var box := Rect2(r.end.x - 20 - 160 * _reveal, r.position.y + 12, 160 * _reveal, r.size.y - 24)
			if not draw_image("impact", box, Color.WHITE, "stretch"):
				Draw.panel(self, box, Color("#ecfdf5"), 8, Color("#d1fae5"), 1)
			if _reveal > 0.8:
				var lines := Text.plain(Text.t(pr.impact)).split("\n")
				for li in lines.size():
					Draw.text_center(self, fb, Vector2(box.get_center().x, box.get_center().y + (li - (lines.size() - 1) / 2.0) * 18), lines[li], 14, Color("#065f46"))
