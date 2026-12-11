class_name CatchGame
extends Minigame
## Level 2, minigame 9 ("Chyť, čo potrebuješ, vyhni sa stresu"): catch the
## nutrients on the cushion (the growing lining), dodge the lightning (stress).
## 20 nutrients win; 3 lightning strikes restart the round; it speeds up.

const ID := "mg9"
## Goal, speeds and foods come from data/minigames/mg9.json (MinigameData, Developer mode > Minigames).
var GOAL: int = MinigameData.int_of(ID, "goal")
var MAX_STRIKES: int = MinigameData.int_of(ID, "max_strikes")
var START_SPEED: float = MinigameData.num(ID, "start_speed")
var SPEED_STEP: float = MinigameData.num(ID, "speed_step")
var SPEED_EVERY: int = MinigameData.int_of(ID, "speed_every")
var BOLT_CHANCE: float = MinigameData.num(ID, "bolt_chance")
var SPAWN_START: float = MinigameData.num(ID, "spawn_start")
var SPAWN_MIN: float = MinigameData.num(ID, "spawn_min")
var SPAWN_PER_CATCH: float = MinigameData.num(ID, "spawn_per_catch")
var CUSHION_W: float = MinigameData.num(ID, "cushion_w")
var CUSHION_SPEED: float = MinigameData.num(ID, "cushion_speed")
var FOODS: Array = MinigameData.content(ID, "foods")


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "goal", "default": 20, "min": 3, "max": 60, "step": 1, "tip": "Nutrients to catch to win"},
			{"key": "max_strikes", "default": 3, "min": 1, "max": 4, "step": 1, "tip": "Lightning strikes that restart the round"},
			{"key": "start_speed", "default": 3.0, "min": 1.0, "max": 10.0, "step": 0.1, "tip": "Falling speed at the start (px per frame at 60 fps)"},
			{"key": "speed_step", "default": 0.5, "min": 0.0, "max": 3.0, "step": 0.1, "tip": "Falling speed added every speed_every nutrients"},
			{"key": "speed_every", "default": 5, "min": 1, "max": 20, "step": 1, "tip": "Nutrients caught between speed-ups"},
			{"key": "bolt_chance", "default": 0.25, "min": 0.0, "max": 0.8, "step": 0.05, "tip": "Chance that a falling thing is lightning"},
			{"key": "spawn_start", "default": 0.9, "min": 0.2, "max": 3.0, "step": 0.05, "tip": "Seconds between falling things at the start"},
			{"key": "spawn_min", "default": 0.45, "min": 0.1, "max": 3.0, "step": 0.05, "tip": "The shortest time between falling things"},
			{"key": "spawn_per_catch", "default": 0.02, "min": 0.0, "max": 0.2, "step": 0.01, "tip": "Seconds less between falling things per nutrient caught"},
			{"key": "cushion_w", "default": 130, "min": 50, "max": 400, "step": 1, "tip": "Width of the cushion (px)"},
			{"key": "cushion_speed", "default": 7.0, "min": 2.0, "max": 20.0, "step": 0.5, "tip": "Cushion speed with the keys (px per frame at 60 fps)"},
		],
		"content": [
			{"key": "foods", "tip": "The nutrients: name = i18n key (also the legend), col = colour", "default": [
				{"name": "FOOD_BEANS", "col": "#b45309"}, {"name": "FOOD_NUTS", "col": "#92400e"},
				{"name": "FOOD_VEG", "col": "#15803d"}, {"name": "FOOD_FISH", "col": "#0369a1"},
				{"name": "FOOD_FRUIT", "col": "#dc2626"},
			]},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "board", "kind": "image", "default": "", "tip": "The play board behind the falling things, 832 × 418 (2:1, stretched; counters and legend drawn over it)"},
			{"key": "food_beans", "kind": "image", "default": "", "tip": "The beans falling (FOOD_BEANS), square, about 64 × 64 (shown 30 px, turning; also its legend icon)"},
			{"key": "food_nuts", "kind": "image", "default": "", "tip": "The nuts falling (FOOD_NUTS), square, about 64 × 64 (shown 30 px, turning)"},
			{"key": "food_veg", "kind": "image", "default": "", "tip": "The vegetables falling (FOOD_VEG), square, about 64 × 64 (shown 30 px, turning)"},
			{"key": "food_fish", "kind": "image", "default": "", "tip": "The fish falling (FOOD_FISH), square, about 64 × 64 (shown 30 px, turning)"},
			{"key": "food_fruit", "kind": "image", "default": "", "tip": "The fruit falling (FOOD_FRUIT), square, about 64 × 64 (shown 30 px, turning)"},
			{"key": "bolt", "kind": "image", "default": "", "tip": "The lightning (stress) falling, upright, about 1:2 (shown 22 × 40; also the stress counter's bolts, faint when not yet struck)"},
			{"key": "cushion", "kind": "image", "default": "", "tip": "The cushion that catches, with its stand, about 130 × 46 (3:1, stretched; flatter with each strike)"},
			{"key": "reset_note", "kind": "image", "default": "", "tip": "The note after too much stress, 460 × 70 (stretched; its text drawn over it)"},
			{"key": "solved", "kind": "sound", "default": "finished.wav", "tip": "Enough nutrients caught"},
		],
		# The foods' keys (FOOD_ is shared with the iron plate, mg5: only these five are mg9's).
		"texts": ["MG9_", "FOOD_BEANS", "FOOD_NUTS", "FOOD_VEG", "FOOD_FISH", "FOOD_FRUIT"],
	}


const CUSHION_Y := 372.0
## The board; the reset note (14 px, 2 lines) is RESET_W wide.
const BOARD := Rect2(117, 16, 832, 418)
const RESET_W := 460.0 - 36


## Texts that don't fit their place in the current language ([] = all fit; the tests).
static func fit_problems() -> Array:
	var out: Array = []
	var fb: Font = Text.font_bold
	out.append(Draw.fit_problem("MG9_RESET", fb, Text.plain(Text.t("MG9_RESET")), RESET_W, 14, 2))
	# The counters share the top line: nutrients left, stress (+ its bolts) right.
	var goal := MinigameData.int_of(ID, "goal")
	var top := fb.get_string_size("%s  %d / %d" % [Text.plain(Text.t("MG9_NUTRIENTS")), goal, goal], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x \
		+ fb.get_string_size(Text.plain(Text.t("MG9_STRESS")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + MinigameData.int_of(ID, "max_strikes") * 16 + 10 + 48
	if top > BOARD.size.x - 48:
		out.append("MG9 counters (%d px)" % int(top))
	var legend := 0.0
	for f in MinigameData.content(ID, "foods"):
		legend += 36 + Text.font.get_string_size(Text.plain(Text.t(f.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if legend > BOARD.size.x - 48:
		out.append("MG9 legend (%d px)" % int(legend))
	return out.filter(func(x): return x != "")

var cushion_x := 533.0
var items: Array[Dictionary] = []
var caught := 0
var strikes := 0
var resets := 0
var speed: float = START_SPEED
var _spawn_t := 1.0
var _flash := 0.0
var _reset_flash := 0.0
var _mouse_x := -1.0


func _ready() -> void:
	super()
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _send_hint() -> void:
	if dialog_active or _done:
		return
	hint.emit({"title": "NAME_ESTRA", "text": "MG9_HINT", "hide_button": true})


## Spawns a falling thing: kind "food" or "bolt".
func drop(kind: String, x: float) -> void:
	items.append({"x": x, "y": -20.0, "kind": kind, "type": randi_range(0, FOODS.size() - 1), "rot": randf() * TAU})


func _catch(it: Dictionary) -> void:
	if it.kind == "bolt":
		strikes += 1
		_flash = 0.4
		Audio.play_sfx("au%d.wav" % randi_range(1, 5), 0.6)
		if strikes >= MAX_STRIKES:
			# Too much stress: the cushion thinned, start the round over.
			strikes = 0
			caught = 0
			resets += 1
			speed = START_SPEED
			_reset_flash = 2.5
			items.clear()
	else:
		caught += 1
		Audio.play_sfx("cink-%02d.wav" % (1 + caught % 11), 0.4)
		if caught % SPEED_EVERY == 0:
			speed += SPEED_STEP
		if caught >= GOAL:
			Audio.play_sfx(MinigameData.sfx(ID, "solved"))
			finish(1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_x = event.position.x


func _process(delta: float) -> void:
	_flash = maxf(0, _flash - delta)
	_reset_flash = maxf(0, _reset_flash - delta)
	if not dialog_active and not _done:
		var d60 := minf(delta, 0.1) * 60.0
		if _mouse_x >= 0:
			cushion_x += (_mouse_x - cushion_x) * minf(1, 0.3 * d60)
			if absf(_mouse_x - cushion_x) < 2:
				_mouse_x = -1
		if Input.is_action_pressed("move_left"):
			cushion_x -= CUSHION_SPEED * d60
			_mouse_x = -1
		if Input.is_action_pressed("move_right"):
			cushion_x += CUSHION_SPEED * d60
			_mouse_x = -1
		cushion_x = clampf(cushion_x, 117 + CUSHION_W / 2, 949 - CUSHION_W / 2)
		_spawn_t -= delta
		if _spawn_t <= 0:
			drop("bolt" if randf() < BOLT_CHANCE else "food", randf_range(150, 916))
			_spawn_t = maxf(SPAWN_MIN, SPAWN_START - caught * SPAWN_PER_CATCH)
		for i in range(items.size() - 1, -1, -1):
			var it: Dictionary = items[i]
			it.y += speed * d60
			it.rot += 0.03 * d60
			if it.y > CUSHION_Y - 16 and it.y < CUSHION_Y + 14 and absf(it.x - cushion_x) < CUSHION_W / 2 + 8:
				items.remove_at(i)
				_catch(it)
			elif it.y > 420:
				items.remove_at(i)
	queue_redraw()


## A food's image slot: FOOD_BEANS → "food_beans".
static func food_key(f: Dictionary) -> String:
	return "food_" + str(f.name).trim_prefix("FOOD_").to_lower()


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active else 1.0
	var fb: Font = Text.font_bold
	var board := BOARD
	if not draw_image("board", board, Color(1, 1, 1, a), "stretch"):
		Draw.panel(self, board, Color("#f0eee9", a), 16, Color("#f43f5e") if _flash > 0 else Color("#d1fae5"), 4 if _flash > 0 else 1)
	elif _flash > 0:
		Draw.panel(self, board, Color(0, 0, 0, 0), 16, Color("#f43f5e"), 4)
	var bolt_img := image("bolt")
	# Counters.
	draw_string(fb, Vector2(board.position.x + 24, board.position.y + 34), "%s  %d / %d" % [Text.plain(Text.t("MG9_NUTRIENTS")), caught, GOAL], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#064e3b", a))
	# Stress: three small bolts, filled per strike (the fonts have no ⚡ glyph).
	var st := Text.plain(Text.t("MG9_STRESS"))
	var sw := fb.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var bx := board.end.x - 24 - MAX_STRIKES * 16
	draw_string(fb, Vector2(bx - 10 - sw, board.position.y + 34), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#9f1239", a))
	for k in MAX_STRIKES:
		var bc := Vector2(bx + 8 + k * 16, board.position.y + 28)
		if bolt_img:
			draw_texture_fit(self, bolt_img, Rect2(bc - Vector2(6, 10), Vector2(12, 20)), Color(1, 1, 1, a * (1.0 if k < strikes else 0.3)))
			continue
		var bp := PackedVector2Array([bc + Vector2(2, -9), bc + Vector2(-3, 1), bc + Vector2(0.5, 1), bc + Vector2(-2, 9), bc + Vector2(3.5, -1.5), bc + Vector2(0, -1.5)])
		if k < strikes:
			draw_colored_polygon(bp, Color("#facc15", a))
		draw_polyline(bp + PackedVector2Array([bp[0]]), Color("#9f1239", a * (1.0 if k < strikes else 0.35)), 1.5, true)
	# Falling things.
	for it in items:
		var c := Vector2(it.x, it.y)
		# Fade in at the board's top edge instead of showing outside the board.
		var ia: float = clampf((it.y - board.position.y - 18) / 24.0, 0, 1) * a
		if ia <= 0:
			continue
		if it.kind == "bolt":
			if bolt_img:
				draw_texture_fit(self, bolt_img, Rect2(c - Vector2(11, 20), Vector2(22, 40)), Color(1, 1, 1, ia))
				continue
			var pts := PackedVector2Array([c + Vector2(4, -18), c + Vector2(-6, 2), c + Vector2(1, 2), c + Vector2(-4, 18), c + Vector2(7, -3), c + Vector2(0, -3)])
			draw_colored_polygon(pts, Color("#facc15", ia))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#a16207", ia), 1.5, true)
		else:
			var f: Dictionary = FOODS[it.type]
			draw_set_transform(c, it.rot, Vector2.ONE)
			if not draw_image(food_key(f), Rect2(-15, -15, 30, 30), Color(1, 1, 1, ia)):
				draw_circle(Vector2.ZERO, 13, Color(f.col, ia))
				draw_circle(Vector2(-4, -4), 4, Color(1, 1, 1, 0.4 * ia))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# The cushion (thinner with each strike).
	var thick := 26.0 - strikes * 6
	var cr := Rect2(cushion_x - CUSHION_W / 2, CUSHION_Y - thick / 2, CUSHION_W, thick)
	if not draw_image("cushion", Rect2(cr.position, Vector2(cr.size.x, thick + 20)), Color(1, 1, 1, a), "stretch"):
		Draw.panel(self, cr, Color("#f9a8d4", a), 13, Color("#be185d"), 2)
		draw_line(Vector2(cushion_x - 10, CUSHION_Y + thick / 2), Vector2(cushion_x - 10, CUSHION_Y + thick / 2 + 20), Color("#be185d", a), 3)
		draw_line(Vector2(cushion_x + 10, CUSHION_Y + thick / 2), Vector2(cushion_x + 10, CUSHION_Y + thick / 2 + 20), Color("#be185d", a), 3)
	# Legend (under the counters).
	var lx := board.position.x + 24
	for f in FOODS:
		if not draw_image(food_key(f), Rect2(lx, board.position.y + 48, 16, 16), Color(1, 1, 1, a)):
			draw_circle(Vector2(lx + 8, board.position.y + 56), 7, Color(f.col, a))
		var nm := Text.plain(Text.t(f.name))
		draw_string(Text.font, Vector2(lx + 20, board.position.y + 61), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#065f46", a))
		lx += 36 + Text.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if _reset_flash > 0:
		var r := Rect2(1066 / 2 - 230, 200, 460, 70)
		if not draw_image("reset_note", r, Color(1, 1, 1, a), "stretch"):
			Draw.panel(self, r, Color("#fff1f2", a), 12, Color("#f43f5e"), 3)
		draw_multiline_string(fb, Vector2(r.position.x + 18, r.position.y + 28), Text.plain(Text.t("MG9_RESET")), HORIZONTAL_ALIGNMENT_LEFT, RESET_W, 14, 2, Color("#9f1239", a))
