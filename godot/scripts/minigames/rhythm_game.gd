class_name RhythmGame
extends Minigame
## Level 2, minigame 6 ("Pohyb podľa fázy"): catch the rhythm. Beats travel
## towards the ring; press jump / confirm / click when a beat is inside it.
## In the follicular phase the body has more energy, so it likes moving.

const ID := "mg6"
## Tempo, window and goal come from data/minigames/mg6.json (MinigameData, Developer mode > Minigames).
var PERIOD: float = MinigameData.num(ID, "period")
var SPEED: float = MinigameData.num(ID, "speed")
var WINDOW: float = MinigameData.num(ID, "window")
var NEED: int = MinigameData.int_of(ID, "need")
var LEAD_IN: float = MinigameData.num(ID, "lead_in")
const TARGET_X := 300.0
const LINE_Y := 190.0


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "need", "default": 10, "min": 1, "max": 50, "step": 1, "tip": "Beats to catch to fill the energy bar"},
			{"key": "period", "default": 0.65, "min": 0.35, "max": 2.0, "step": 0.05, "tip": "Seconds between beats (the tempo)"},
			{"key": "speed", "default": 420.0, "min": 150.0, "max": 900.0, "step": 10.0, "tip": "How fast the beats travel to the ring (px/s)"},
			{"key": "window", "default": 0.15, "min": 0.05, "max": 0.3, "step": 0.01, "tip": "Seconds before / after a beat that still count as a hit (keep under half the period)"},
			{"key": "lead_in", "default": 1.5, "min": 0.5, "max": 5.0, "step": 0.1, "tip": "Seconds before the first beat reaches the ring"},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "board", "kind": "image", "default": "", "tip": "The board under the track and the energy bar, 832 × 370 (stretched)"},
			{"key": "track", "kind": "image", "default": "", "tip": "The line the beats travel along, a long thin strip, 772 × 16 (stretched)"},
			{"key": "target", "kind": "image", "default": "", "tip": "The ring where a beat is caught, round / square, about 88 px (it pulses on a hit; a green / red ring flashes over it)"},
			{"key": "beat", "kind": "image", "default": "", "tip": "A beat travelling to the ring, round / square, about 32 px (every 4th a bit bigger; tinted green when caught, grey when missed)"},
			{"key": "bar", "kind": "image", "default": "", "tip": "The empty energy bar, a long strip, 752 × 22 (stretched)"},
			{"key": "bar_fill", "kind": "image", "default": "", "tip": "The energy bar when full, 752 × 22 (stretched; only its left part shows, as far as it is filled)"},
			{"key": "done", "kind": "sound", "default": "finished.wav", "tip": "The energy bar is full"},
			{"key": "miss", "kind": "sound", "default": "click.wav", "tip": "A press with no beat in the ring"},
		],
		"texts": ["MG6_"],
	}


## Texts that don't fit their place in the current language ([] = all fit; the tests):
## the energy counter and the misses share the bar's width (752 px); the keys line.
static func fit_problems() -> Array:
	var out: Array = []
	var need := MinigameData.int_of(ID, "need")
	var w := Text.font_bold.get_string_size("%s  %d / %d" % [Text.plain(Text.t("MG6_ENERGY")), need, need], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x \
		+ Text.font.get_string_size("%s %d" % [Text.plain(Text.t("MG6_MISSES")), 99], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 24
	if w > 832 - 80:
		out.append("MG6 energy + misses (%d px)" % int(w))
	out.append(Draw.fit_problem("MG6_KEYS", Text.font, Text.plain(Text.t("MG6_KEYS")), 832 - 40, 13))
	return out.filter(func(x): return x != "")

var hits := 0
var misses := 0
var _time := 0.0
var _next := 0
var _flash := 0.0
var _miss_flash := 0.0
var _done_beats := {}
var _started := false


func _ready() -> void:
	super()
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _send_hint() -> void:
	if dialog_active or _done:
		return
	hint.emit({"title": "NAME_ESTRA", "text": "MG6_HINT", "hide_button": true})


func _beat_time(i: int) -> float:
	return LEAD_IN + i * PERIOD


## The player pressed: hit if a beat is inside the ring.
func tap() -> void:
	if dialog_active or _done:
		return
	var best := -1
	var best_d := WINDOW
	var near := int(roundf((_time - LEAD_IN) / PERIOD))
	for i in range(maxi(0, near - 1), near + 2):
		if _done_beats.has(i):
			continue
		var d := absf(_beat_time(i) - _time)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		_done_beats[best] = true
		hits += 1
		_flash = 0.3
		Audio.play_sfx("cink-%02d.wav" % (1 + hits % 11), 0.5)
		if hits >= NEED:
			Audio.play_sfx(MinigameData.sfx(ID, "done"))
			finish(1.2)
	else:
		misses += 1
		_miss_flash = 0.3
		Audio.play_sfx(MinigameData.sfx(ID, "miss"), 0.2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if dialog_active:
		return
	if (event.is_action_pressed("jump") or event.is_action_pressed("confirm")) and not event.is_echo():
		tap()
	elif event is InputEventJoypadButton and event.pressed and event.button_index <= JOY_BUTTON_Y:
		tap()


func _process(delta: float) -> void:
	if not dialog_active and not _done:
		_time += delta
		# Beats that passed the ring without a press count as misses (once).
		while _beat_time(_next) < _time - WINDOW:
			if not _done_beats.has(_next):
				_done_beats[_next] = false
				misses += 1
			_next += 1
	_flash = maxf(0, _flash - delta)
	_miss_flash = maxf(0, _miss_flash - delta)
	queue_redraw()


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	var a := 0.5 if dialog_active else 1.0
	var fb: Font = Text.font_bold
	var board := Rect2(117, 40, 832, 370)
	if not draw_image("board", board, Color(1, 1, 1, a), "stretch"):
		Draw.panel(self, board, Color("#f0eee9", a), 16, Color("#d1fae5"), 1)
	# Track and the ring.
	if not draw_image("track", Rect2(board.position.x + 30, LINE_Y - 8, board.size.x - 60, 16), Color(1, 1, 1, a), "stretch"):
		draw_line(Vector2(board.position.x + 30, LINE_Y), Vector2(board.end.x - 30, LINE_Y), Color("#a7f3d0", a), 4.0)
	var ring := Color("#059669", a)
	if _flash > 0:
		ring = Color("#34d399")
	elif _miss_flash > 0:
		ring = Color("#f43f5e")
	var ring_r := 44 + _flash * 20
	if draw_image("target", Rect2(Vector2(TARGET_X, LINE_Y) - Vector2(ring_r, ring_r), Vector2(ring_r, ring_r) * 2), Color(1, 1, 1, a)):
		# The hit / miss flash stays readable over the image.
		if _flash > 0 or _miss_flash > 0:
			draw_arc(Vector2(TARGET_X, LINE_Y), 34 + (_flash * 20), 0, TAU, 48, ring, 5.0, true)
	else:
		draw_arc(Vector2(TARGET_X, LINE_Y), 34 + (_flash * 20), 0, TAU, 48, ring, 5.0, true)
		draw_arc(Vector2(TARGET_X, LINE_Y), 44, 0, TAU, 48, Color(ring, 0.25), 2.0, true)
	# Beats travelling in from the right.
	for i in range(maxi(0, _next - 3), _next + 10):
		var x := TARGET_X + (_beat_time(i) - _time) * SPEED
		if x < board.position.x + 20 or x > board.end.x - 20:
			continue
		var col := Color("#f472b6", a)
		if _done_beats.has(i):
			col = Color("#34d399", 0.9) if _done_beats[i] else Color("#94a3b8", 0.5)
		var r := 16.0 + (6.0 if i % 4 == 0 else 0.0)
		var tint := Color(1, 1, 1, a)
		if _done_beats.has(i):
			tint = Color(0.6, 1, 0.75, 0.9) if _done_beats[i] else Color(0.6, 0.65, 0.7, 0.5)
		if not draw_image("beat", Rect2(x - r, LINE_Y - r, r * 2, r * 2), tint):
			draw_circle(Vector2(x, LINE_Y), r, col)
			draw_circle(Vector2(x - r * 0.3, LINE_Y - r * 0.3), r * 0.3, Color(1, 1, 1, 0.5 * a))
	# Energy bar.
	var bar := Rect2(board.position.x + 40, board.end.y - 64, board.size.x - 80, 22)
	var fill_k := minf(1, hits / float(NEED))
	if not draw_image("bar", bar, Color(1, 1, 1, a), "stretch"):
		Draw.panel(self, bar, Color("#d1fae5", a), 11)
	var fill_tex := image("bar_fill")
	if fill_tex:
		# The full bar's image, cut at the filled part.
		var fts := fill_tex.get_size()
		draw_texture_rect_region(fill_tex, Rect2(bar.position, Vector2(bar.size.x * fill_k, bar.size.y)), Rect2(Vector2.ZERO, Vector2(fts.x * fill_k, fts.y)), Color(1, 1, 1, a))
	else:
		Draw.panel(self, Rect2(bar.position, Vector2(bar.size.x * fill_k, bar.size.y)), Color("#10b981", a), 11)
	draw_string(fb, Vector2(bar.position.x, bar.position.y - 12), "%s  %d / %d" % [Text.plain(Text.t("MG6_ENERGY")), hits, NEED], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#064e3b", a))
	var mtxt := "%s %d" % [Text.plain(Text.t("MG6_MISSES")), misses]
	var mw := Text.font.get_string_size(mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(Text.font, Vector2(bar.end.x - mw, bar.position.y - 12), mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9f1239", a))
	Draw.text_center(self, Text.font, Vector2(board.get_center().x, LINE_Y + 80), Text.plain(Text.t("MG6_KEYS")), 13, Color("#059669", a))
