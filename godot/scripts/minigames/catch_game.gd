class_name CatchGame
extends Minigame
## Level 2, minigame 9 ("Zjedz, čo potrebuješ, vyhni sa stresu"), in the look of an early
## home console (chunky pixels, a striped playfield, square-wave blips): a big mouth moves
## freely over the field (← → ↑ ↓, the D-pad / stick or the mouse) and eats the nutrients
## flying across it in lanes; the lightning (stress) flies too and must be dodged. Every
## nutrient thickens the lining at the bottom; 20 win; 3 strikes thin it away and restart
## the round; it speeds up.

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
var MOUTH_SPEED: float = MinigameData.num(ID, "mouth_speed")
var LANES: int = MinigameData.int_of(ID, "lanes")
var THING: float = MinigameData.num(ID, "thing_size")
var MOUTH := Vector2(MinigameData.num(ID, "mouth_w"), MinigameData.num(ID, "mouth_h"))
var SPIN: float = deg_to_rad(MinigameData.num(ID, "spin"))
var FOODS: Array = MinigameData.content(ID, "foods")


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "goal", "default": 20, "min": 3, "max": 60, "step": 1, "tip": "Nutrients to eat to win"},
			{"key": "max_strikes", "default": 3, "min": 1, "max": 4, "step": 1, "tip": "Lightning strikes that restart the round"},
			{"key": "start_speed", "default": 3.0, "min": 1.0, "max": 10.0, "step": 0.1, "tip": "Flying speed at the start (px per frame at 60 fps; each thing ±25 %)"},
			{"key": "speed_step", "default": 0.4, "min": 0.0, "max": 3.0, "step": 0.1, "tip": "Flying speed added every speed_every nutrients"},
			{"key": "speed_every", "default": 5, "min": 1, "max": 20, "step": 1, "tip": "Nutrients eaten between speed-ups"},
			{"key": "bolt_chance", "default": 0.3, "min": 0.0, "max": 0.8, "step": 0.05, "tip": "Chance that a flying thing is lightning"},
			{"key": "spawn_start", "default": 0.8, "min": 0.2, "max": 3.0, "step": 0.05, "tip": "Seconds between flying things at the start"},
			{"key": "spawn_min", "default": 0.4, "min": 0.1, "max": 3.0, "step": 0.05, "tip": "The shortest time between flying things"},
			{"key": "spawn_per_catch", "default": 0.02, "min": 0.0, "max": 0.2, "step": 0.01, "tip": "Seconds less between flying things per nutrient eaten"},
			{"key": "mouth_speed", "default": 6.0, "min": 2.0, "max": 20.0, "step": 0.5, "tip": "The mouth's speed with the keys / stick (px per frame at 60 fps)"},
			{"key": "thing_size", "default": 40, "min": 20, "max": 90, "step": 1, "tip": "How big the flying things are on screen (px; their images are fitted into this square)"},
			{"key": "mouth_w", "default": 60, "min": 30, "max": 160, "step": 1, "tip": "The mouth's width on screen (px; its images are fitted into mouth_w × mouth_h)"},
			{"key": "mouth_h", "default": 40, "min": 20, "max": 120, "step": 1, "tip": "The mouth's height on screen (px)"},
			{"key": "spin", "default": 0, "min": 0, "max": 360, "step": 5, "tip": "How fast the food images turn as they fly (degrees per second; 0 = upright)"},
			{"key": "lanes", "default": 6, "min": 3, "max": 8, "step": 1, "tip": "Lanes the things fly in (even lanes left → right, odd right → left)"},
		],
		"content": [
			{"key": "foods", "tip": "The nutrients: name = i18n key (also the legend), col = colour (of the pixel art; a name without its own art is a blob of it)", "default": [
				{"name": "FOOD_BEANS", "col": "#c2410c"}, {"name": "FOOD_NUTS", "col": "#a16207"},
				{"name": "FOOD_VEG", "col": "#16a34a"}, {"name": "FOOD_FISH", "col": "#38bdf8"},
				{"name": "FOOD_FRUIT", "col": "#ef4444"},
			]},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "frame", "kind": "image", "default": "", "tip": "The console box round everything, 844 × 430 (stretched; drawn behind the counters, the field and the lining; empty = a black box)"},
			{"key": "hud_strip", "kind": "image", "default": "", "tip": "The strip at the top behind the counters and the legend, 832 × 70 (stretched; the text is drawn over it)"},
			{"key": "board", "kind": "image", "default": "", "tip": "The field the things fly across, 832 × 300 (stretched; empty = the striped lanes)"},
			{"key": "food_beans", "kind": "image", "default": "", "tip": "The beans (FOOD_BEANS), square, e.g. 128 × 128, transparent around (shown thing_size; also its legend icon)"},
			{"key": "food_nuts", "kind": "image", "default": "", "tip": "The nuts (FOOD_NUTS), square, e.g. 128 × 128, transparent around"},
			{"key": "food_veg", "kind": "image", "default": "", "tip": "The vegetables (FOOD_VEG), square, e.g. 128 × 128, transparent around"},
			{"key": "food_fish", "kind": "image", "default": "", "tip": "The fish (FOOD_FISH), square, e.g. 128 × 128, transparent around"},
			{"key": "food_fruit", "kind": "image", "default": "", "tip": "The fruit (FOOD_FRUIT), square, e.g. 128 × 128, transparent around"},
			{"key": "bolt", "kind": "image", "default": "", "tip": "The lightning (stress), square, e.g. 128 × 128, transparent around (also the stress counter, faint when not yet struck)"},
			{"key": "strike", "kind": "image", "default": "", "tip": "The stress counter's mark, square, e.g. 64 × 64 (faint = not yet struck; empty = the bolt)"},
			{"key": "mouth", "kind": "image", "default": "", "tip": "The mouth open (the player), e.g. 180 × 120 (fitted into mouth_w × mouth_h)"},
			{"key": "mouth_shut", "kind": "image", "default": "", "tip": "The mouth shut, chewing after a bite and now and then while open, same size as mouth"},
			{"key": "mouth_hurt", "kind": "image", "default": "", "tip": "The mouth after lightning (0.4 s), same size as mouth (empty = the mouth tinted green)"},
			{"key": "lining", "kind": "image", "default": "", "tip": "The full lining at the bottom, 832 × 48 (it rises from below as she eats: only its top part shows at first)"},
			{"key": "reset_note", "kind": "image", "default": "", "tip": "The note after too much stress, 460 × 70 (stretched; its text drawn over it)"},
			{"key": "eat", "kind": "sound", "default": "mg9_chomp.wav", "tip": "A nutrient eaten"},
			{"key": "zap", "kind": "sound", "default": "mg9_zap.wav", "tip": "Lightning eaten (a strike)"},
			{"key": "solved", "kind": "sound", "default": "mg9_win.wav", "tip": "Enough nutrients eaten"},
		],
		# The foods' keys (FOOD_ is shared with the iron plate, mg5: only these five are mg9's).
		"texts": ["MG9_", "FOOD_BEANS", "FOOD_NUTS", "FOOD_VEG", "FOOD_FISH", "FOOD_FRUIT"],
	}


## The whole board; the top strip holds the counters and the legend, the field the lanes,
## the bottom the lining.
const BOARD := Rect2(117, 16, 832, 418)
const TOP_H := 70.0
const FIELD := Rect2(117, 86, 832, 300)
const LINING_MAX := 48.0
const LINING_MIN := 4.0
## One art pixel on screen (things are 8 × 8 of them, the mouth 12 × 8).
const PX := 5.0
## The mouth's hitbox (half sizes) around its centre: the mouth's half size plus a bit of the thing.
func bite() -> Vector2:
	return MOUTH * Vector2(0.4, 0.35) + Vector2(THING, THING) * 0.25
## The reset note (14 px, 2 lines) is RESET_W wide.
const RESET_W := 460.0 - 36
const LINING_LABEL_W := 220.0

## The art: 8 × 8 (mouth 12 × 8); x = the food's colour, others from PALETTE, . = empty.
const PALETTE := {
	"k": Color("#1c1917"), "w": Color("#fafaf9"), "g": Color("#84cc16"), "b": Color("#78350f"),
	"y": Color("#fde047"), "r": Color("#e11d48"), "m": Color("#4c0519"), "o": Color("#fb923c"),
}
const ART := {
	"FOOD_BEANS": ["........", ".xx.....", "xwxx..xx", "xxxx.xwx", ".xx..xxx", "....xx.x", "...xwxx.", "....xx.."],
	"FOOD_NUTS": ["...b....", "..bbb...", ".xxxxx..", "xwxxxxx.", "xxxxxxx.", "xxxxxxx.", ".xxxxx..", "..xxx..."],
	"FOOD_VEG": ["..xx.x..", ".xxxxxx.", "xxwxxxxx", "xxxxxxxx", ".xxxxxx.", "...gg...", "...gg...", "..ggg..."],
	"FOOD_FISH": ["........", "...xx...", ".xxxxx.x", "xwkxxxxx", "xxxxxxxx", ".xxxxx.x", "...xx...", "........"],
	"FOOD_FRUIT": ["....b...", "...bgg..", ".xx.xx..", "xwxxxxx.", "xxxxxxx.", "xxxxxxx.", ".xxxxx..", "..x.x..."],
	"bolt": ["....yyy.", "...yyy..", "..yyy...", ".yyyyyy.", "...yyy..", "..yyy...", ".yy.....", "y......."],
	"mouth": ["..rrrrrrrr..", ".rrwwwwwwrr.", "rrmmmmmmmmrr", "rmmmmmmmmmmr", "rmmmmmmmmmmr", "rrmmmmmmmmrr", ".rrwwwwwwrr.", "..rrrrrrrr.."],
	"mouth_shut": ["............", "............", "..rrrrrrrr..", ".rrrrrrrrrr.", "rrmmmmmmmmrr", ".rrrrrrrrrr.", "..rrrrrrrr..", "............"],
}
## Blocky digits, 3 × 5.
const DIGITS := ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001",
	"111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
const SLASH := "001011010110100"


## Texts that don't fit their place in the current language ([] = all fit; the tests).
static func fit_problems() -> Array:
	var out: Array = []
	var fb: Font = Text.font_bold
	out.append(Draw.fit_problem("MG9_RESET", fb, Text.plain(Text.t("MG9_RESET")), RESET_W, 14, 2))
	out.append(Draw.fit_problem("MG9_LINING", Text.font, Text.plain(Text.t("MG9_LINING")), LINING_LABEL_W, 12))
	# The counters share the top line: nutrients + digits left, stress + its bolts right.
	var top := fb.get_string_size(Text.plain(Text.t("MG9_NUTRIENTS")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12 + digits_w(5) \
		+ fb.get_string_size(Text.plain(Text.t("MG9_STRESS")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + MinigameData.int_of(ID, "max_strikes") * 22 + 10 + 48
	if top > BOARD.size.x - 48:
		out.append("MG9 counters (%d px)" % int(top))
	var legend := 0.0
	for f in MinigameData.content(ID, "foods"):
		legend += 34 + Text.font.get_string_size(Text.plain(Text.t(f.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	if legend > BOARD.size.x - 48:
		out.append("MG9 legend (%d px)" % int(legend))
	return out.filter(func(x): return x != "")


## The mouth's centre (screen px).
var mouth := Vector2(533, 236)
var items: Array[Dictionary] = []
var caught := 0
var strikes := 0
var resets := 0
var speed: float = START_SPEED
## The lining's drawn height, easing to the eaten count.
var lining_h := LINING_MIN
var _spawn_t := 0.6
var _flash := 0.0
var _reset_flash := 0.0
var _chew := 0.0
var _t := 0.0
var _mouse := Vector2(-1, -1)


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


## The centre y of a lane.
func lane_y(lane: int) -> float:
	return FIELD.position.y + (lane + 0.5) * FIELD.size.y / LANES


## Sends a thing ("food" or "bolt") across a lane: even lanes from the left, odd from the
## right. At = where it starts (tests); default = just off the field's side.
func drop(kind: String, lane: int, at := NAN) -> Dictionary:
	var left := lane % 2 == 0
	var x := at if not is_nan(at) else (FIELD.position.x - THING / 2 - 4 if left else FIELD.end.x + THING / 2 + 4)
	var it := {"x": x, "y": lane_y(lane), "kind": kind, "type": randi_range(0, FOODS.size() - 1),
		"vx": speed * randf_range(0.75, 1.25) * (1.0 if left else -1.0)}
	items.append(it)
	return it


## The lane nearest to a y (tests: a thing right at the mouth).
func lane_at(y: float) -> int:
	return clampi(int((y - FIELD.position.y) / (FIELD.size.y / LANES)), 0, LANES - 1)


func _eat(it: Dictionary) -> void:
	_chew = 0.18
	if it.kind == "bolt":
		strikes += 1
		_flash = 0.4
		Audio.play_sfx(MinigameData.sfx(ID, "zap"), 0.5)
		if strikes >= MAX_STRIKES:
			# Too much stress: the lining thinned away, start the round over.
			strikes = 0
			caught = 0
			resets += 1
			speed = START_SPEED
			_reset_flash = 2.5
			items.clear()
	else:
		caught += 1
		Audio.play_sfx(MinigameData.sfx(ID, "eat"), 0.45)
		if caught % SPEED_EVERY == 0:
			speed += SPEED_STEP
		if caught >= GOAL:
			Audio.play_sfx(MinigameData.sfx(ID, "solved"))
			finish(1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0, _flash - delta)
	_reset_flash = maxf(0, _reset_flash - delta)
	_chew = maxf(0, _chew - delta)
	var want: float = LINING_MIN + (LINING_MAX - LINING_MIN) * clampf(float(caught) / maxf(1, GOAL), 0, 1) * (1.0 - 0.25 * strikes)
	lining_h += (want - lining_h) * minf(1, delta * 6)
	if not dialog_active and not _done:
		var d60 := minf(delta, 0.1) * 60.0
		var dir := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
		if dir.length() > 0.2:
			mouth += dir.limit_length(1.0) * MOUTH_SPEED * d60
			_mouse = Vector2(-1, -1)
		elif _mouse.x >= 0:
			mouth += (_mouse - mouth).limit_length(MOUTH_SPEED * 2.0 * d60)
		mouth.x = clampf(mouth.x, FIELD.position.x + MOUTH.x / 2, FIELD.end.x - MOUTH.x / 2)
		mouth.y = clampf(mouth.y, FIELD.position.y + MOUTH.y / 2, FIELD.end.y - MOUTH.y / 2)
		_spawn_t -= delta
		if _spawn_t <= 0:
			drop("bolt" if randf() < BOLT_CHANCE else "food", randi_range(0, LANES - 1))
			_spawn_t = maxf(SPAWN_MIN, SPAWN_START - caught * SPAWN_PER_CATCH)
		for i in range(items.size() - 1, -1, -1):
			var it: Dictionary = items[i]
			it.x += it.vx * d60
			if absf(it.x - mouth.x) < bite().x and absf(it.y - mouth.y) < bite().y:
				items.remove_at(i)
				_eat(it)
				if _reset_flash > 0 and items.is_empty():
					break
			elif it.x < FIELD.position.x - THING - 20 or it.x > FIELD.end.x + THING + 20:
				items.remove_at(i)
	queue_redraw()


## A food's image slot: FOOD_BEANS → "food_beans".
static func food_key(f: Dictionary) -> String:
	return "food_" + str(f.name).trim_prefix("FOOD_").to_lower()


## Pixel art at `pos` (its top-left), clipped to `clip` (things fly in and out at the sides).
func _pixels(rows: Array, pos: Vector2, px: float, col: Color, a: float, clip := Rect2()) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var r := Rect2(pos.x + x * px, pos.y + y * px, px, px)
			if clip.size.x > 0:
				r = r.intersection(clip)
				if r.size.x <= 0:
					continue
			var c: Color = col if ch == "x" or rows == ART.bolt else PALETTE.get(ch, col)
			draw_rect(r, Color(c, c.a * a))


## Snaps a position to the art's pixel grid (the field's origin), for the blocky look.
static func snap(p: Vector2) -> Vector2:
	return FIELD.position + ((p - FIELD.position) / PX).floor() * PX


static func digits_w(n: int) -> float:
	return n * 4 * 4.0 - 4.0


## Blocky digits (3 × 5 at `px`), "/" too; returns the width.
func _digits(s: String, pos: Vector2, px: float, col: Color) -> float:
	var x := pos.x
	for ch in s:
		if ch == "/" or (ch >= "0" and ch <= "9"):
			var bits: String = SLASH if ch == "/" else DIGITS[int(ch)]
			for k in 15:
				if bits[k] == "1":
					draw_rect(Rect2(x + (k % 3) * px, pos.y + (k / 3) * px, px, px), col)
		x += 4 * px
	return x - pos.x - px


const BLOB := ["..xxxx..", ".xxxxxx.", "xxwxxxxx", "xxxxxxxx", "xxxxxxxx", "xxxxxxxx", ".xxxxxx.", "..xxxx.."]


## A thing's art: the food's own, else a blob of its colour.
static func rows_of(name: String) -> Array:
	return ART.get(name, BLOB)


## A texture fitted (contain) into `rect`, the part outside `clip` cut off (things fly in at the sides).
func _tex_clipped(tex: Texture2D, rect: Rect2, clip: Rect2, mod: Color) -> void:
	var ts := tex.get_size()
	var k := minf(rect.size.x / ts.x, rect.size.y / ts.y)
	var r := Rect2(rect.position + (rect.size - ts * k) / 2, ts * k)
	var c := r.intersection(clip)
	if c.size.x <= 0 or c.size.y <= 0:
		return
	draw_texture_rect_region(tex, c, Rect2((c.position - r.position) / k, c.size / k), mod)


func _thing(it: Dictionary, a: float) -> void:
	var key: String = "bolt" if it.kind == "bolt" else food_key(FOODS[it.type])
	var tex := image(key)
	if tex != null:
		var box := Rect2(Vector2(it.x, it.y) - Vector2(THING, THING) / 2, Vector2(THING, THING))
		if SPIN > 0 and it.kind != "bolt" and FIELD.encloses(box):
			draw_set_transform(Vector2(it.x, it.y), _t * SPIN * (1.0 if it.vx > 0 else -1.0), Vector2.ONE)
			draw_texture_fit(self, tex, Rect2(-box.size / 2, box.size), Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		else:
			_tex_clipped(tex, box, FIELD, Color(1, 1, 1, a))
		return
	var px := THING / 8.0
	var p := snap(Vector2(it.x, it.y)) - Vector2(4, 4) * px
	if it.kind == "bolt":
		# A bolt flickers white now and then, like the old sprites did.
		_pixels(ART.bolt, p, px, PALETTE.y if int(_t * 12) % 4 != 0 else PALETTE.w, a, FIELD)
	else:
		var f: Dictionary = FOODS[it.type]
		_pixels(rows_of(f.name), p, px, Color(f.col), a, FIELD)


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active else 1.0
	var fb: Font = Text.font_bold
	var board := BOARD
	# The console's frame: a black box, the top strip, the striped field, the lining.
	var flash_on := _flash > 0 and int(_t * 20) % 2 == 0
	if draw_image("frame", board.grow(6), Color(1, 1, 1, a), "stretch"):
		if flash_on:
			draw_rect(board.grow(6), Color("#e11d48", a), false, 6)
	else:
		draw_rect(board.grow(6), Color("#e11d48", a) if flash_on else Color("#0c0a09", a))
		draw_rect(board, Color("#0c0a09", a))
	draw_image("hud_strip", Rect2(board.position, Vector2(board.size.x, TOP_H)), Color(1, 1, 1, a), "stretch")
	if not draw_image("board", FIELD, Color(1, 1, 1, a), "stretch"):
		var lh := FIELD.size.y / LANES
		for l in LANES:
			var c := Color("#1e1b4b") if l % 2 == 0 else Color("#312e81")
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + l * lh, FIELD.size.x, lh), Color(c, a))
			# A thin brighter line between the lanes.
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + l * lh, FIELD.size.x, 2), Color("#4338ca", a * 0.6))
	# Counters: nutrients + blocky digits left, stress + bolts right.
	var ty := board.position.y + 30
	var nl := Text.plain(Text.t("MG9_NUTRIENTS"))
	draw_string(fb, Vector2(board.position.x + 24, ty), nl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#a3e635", a))
	var nx := board.position.x + 24 + fb.get_string_size(nl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12
	_digits("%02d/%02d" % [caught, GOAL], Vector2(nx, ty - 18), 4, Color("#fde047", a))
	var st := Text.plain(Text.t("MG9_STRESS"))
	var sw := fb.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var bx := board.end.x - 24 - MAX_STRIKES * 22
	draw_string(fb, Vector2(bx - 10 - sw, ty), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#fb7185", a))
	var bolt_img := image("strike") if image("strike") else image("bolt")
	for k in MAX_STRIKES:
		var ba := a * (1.0 if k < strikes else 0.3)
		var bp := Vector2(bx + k * 22, ty - 18)
		if bolt_img:
			draw_texture_fit(self, bolt_img, Rect2(bp, Vector2(20, 20)), Color(1, 1, 1, ba))
		else:
			_pixels(ART.bolt, bp, 2.5, PALETTE.y, ba)
	# Legend.
	var lx := board.position.x + 24
	var ly := board.position.y + 42
	for f in FOODS:
		if not draw_image(food_key(f), Rect2(lx, ly, 16, 16), Color(1, 1, 1, a), "stretch"):
			_pixels(rows_of(f.name), Vector2(lx, ly), 2, Color(f.col), a)
		var nm := Text.plain(Text.t(f.name))
		draw_string(Text.font, Vector2(lx + 20, ly + 13), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#d6d3d1", a))
		lx += 34 + Text.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	# The flying things.
	for it in items:
		_thing(it, a)
	# The mouth: chews after a bite, otherwise opens and shuts slowly.
	var shut := _chew > 0.06 or (_chew <= 0 and int(_t * 4) % 3 == 2)
	var sick := _flash > 0
	var mbox := Rect2(mouth - MOUTH / 2, MOUTH)
	var mkey := "mouth_hurt" if sick and image("mouth_hurt") else ("mouth_shut" if shut else "mouth")
	var mtint := Color(0.6, 1, 0.4, a) if sick and mkey != "mouth_hurt" else Color(1, 1, 1, a)
	if not draw_image(mkey, mbox, mtint, "contain"):
		var mpx := minf(MOUTH.x / 12.0, MOUTH.y / 8.0)
		var mp := snap(mouth) - Vector2(6, 4) * mpx
		var mrows: Array = ART.mouth_shut if shut else ART.mouth
		if sick:
			_pixels(mrows.map(func(r): return r.replace("r", "x")), mp, mpx, Color("#65a30d"), a)
		else:
			_pixels(mrows, mp, mpx, PALETTE.r, a)
	# The lining: pink stripes, thicker with every nutrient.
	var lbot := board.end.y - 4
	var lr := Rect2(board.position.x + 8, lbot - lining_h, board.size.x - 16, lining_h)
	var ltex := image("lining")
	if ltex:
		# Full width; only its top part shows while it is thin (it rises from below).
		var lts := ltex.get_size()
		var lk := lr.size.x / lts.x
		draw_texture_rect_region(ltex, lr, Rect2(0, 0, lts.x, minf(lts.y, lr.size.y / lk)), Color(1, 1, 1, a))
	else:
		var stripe := 4.0
		var n := int(ceilf(lining_h / stripe))
		for s in n:
			var y0: float = lbot - (s + 1) * stripe
			var h := stripe
			if y0 < lr.position.y:
				h -= lr.position.y - y0
				y0 = lr.position.y
			draw_rect(Rect2(lr.position.x, y0, lr.size.x, h), Color(Color("#f472b6") if s % 2 == 0 else Color("#fbcfe8"), a))
	var ll := Text.plain(Text.t("MG9_LINING"))
	draw_string(Text.font, Vector2(lr.position.x + 6, lr.position.y - 4), ll, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f9a8d4", a))
	if _reset_flash > 0:
		var r := Rect2(1066 / 2.0 - 230, 200, 460, 70)
		if not draw_image("reset_note", r, Color(1, 1, 1, a), "stretch"):
			draw_rect(r.grow(4), Color("#e11d48", a))
			draw_rect(r, Color("#0c0a09", a))
		draw_multiline_string(fb, Vector2(r.position.x + 18, r.position.y + 28), Text.plain(Text.t("MG9_RESET")), HORIZONTAL_ALIGNMENT_LEFT, RESET_W, 14, 2, Color("#fecdd3", a))
