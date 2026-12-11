class_name BreathingGame
extends Minigame
## Forest minigame: 6 calm breathing cycles — hold ▲ 4 s (inhale), release
## 2 s (hold), hold ▼ 6 s (exhale). Port of the web `f2` component.

const ID := "mg1"
## Cycles and timings come from data/minigames/mg1.json (MinigameData, Developer mode > Minigames).
var CYCLES: int = MinigameData.int_of(ID, "cycles")
var INHALE: float = MinigameData.num(ID, "inhale_s")
var HOLD: float = MinigameData.num(ID, "hold_s")
var EXHALE: float = MinigameData.num(ID, "exhale_s")
var MISTAKE: float = MinigameData.num(ID, "mistake_s")
var IDLE: float = MinigameData.num(ID, "idle_s")
var ARROW_CYCLES: int = MinigameData.int_of(ID, "arrow_cycles")
var COUNTDOWN_CYCLES: int = MinigameData.int_of(ID, "countdown_cycles")
## Below the dialog, which sits at the top here (Kyra in the forest stays visible).
const CENTER := Vector2(842, 360)
const DOT_R := 140.0
const TEAL := Color("#5f9b99")
const RUST := Color("#b15827")

var phase := "inhale"
var progress := 0.0
var is_error := false
var cycles := 0
var waiting := true
var lost_dot := -1
var hint_key := ""
var fail_count := 0
var _err_ms := 0.0
var _idle_ms := 0.0
var _spin := 0.0
var _pop := {}
var _intro_voice_played := false


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "cycles", "default": 6, "min": 1, "max": 12, "step": 1, "tip": "Calm breathing cycles to finish (the dots in the ring)"},
			{"key": "inhale_s", "default": 4.0, "min": 1.0, "max": 10.0, "step": 0.5, "tip": "Seconds to hold UP (breathe in)"},
			{"key": "hold_s", "default": 2.0, "min": 0.5, "max": 10.0, "step": 0.5, "tip": "Seconds with no key (hold the breath)"},
			{"key": "exhale_s", "default": 6.0, "min": 1.0, "max": 12.0, "step": 0.5, "tip": "Seconds to hold DOWN (breathe out)"},
			{"key": "mistake_s", "default": 1.5, "min": 0.3, "max": 5.0, "step": 0.1, "tip": "Seconds of wrong keys before the cycle is lost (and one dot with it)"},
			{"key": "idle_s", "default": 10.0, "min": 3.0, "max": 60.0, "step": 1.0, "tip": "Seconds of waiting before a finished dot is lost again"},
			{"key": "arrow_cycles", "default": 2, "min": 0, "max": 12, "step": 1, "tip": "First cycles with arrows in the ball"},
			{"key": "countdown_cycles", "default": 2, "min": 0, "max": 12, "step": 1, "tip": "Cycles after the arrows with a seconds countdown in the ball"},
		],
		"assets": [
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the forest seen behind the ring"},
			{"key": "ball", "kind": "image", "default": "", "tip": "The breathing ball in the middle, round / square (grows on breathing in, tinted red on a mistake)"},
			{"key": "dot", "kind": "image", "default": "", "tip": "A cycle dot still to do in the ring, round / square, small (about 24 px)"},
			{"key": "dot_done", "kind": "image", "default": "", "tip": "A finished cycle's dot in the ring, round / square, small (about 24 px)"},
			{"key": "dot_lost", "kind": "image", "default": "", "tip": "The dot just lost (wrong keys / waited too long), round / square, small (about 24 px)"},
			{"key": "icon_inhale", "kind": "image", "default": "", "tip": "The breathe-in sign in the ball (the first cycles; code art: an arrow up), square, about 48 px"},
			{"key": "icon_hold", "kind": "image", "default": "", "tip": "The hold-the-breath sign in the ball (code art: a square), square, about 48 px"},
			{"key": "icon_exhale", "kind": "image", "default": "", "tip": "The breathe-out sign in the ball (code art: an arrow down), square, about 48 px"},
			{"key": "cycle_ok", "kind": "sound", "default": "breathok.wav", "tip": "A cycle finished"},
			{"key": "cycle_lost", "kind": "sound", "default": "breathoff.wav", "tip": "Wrong keys for too long: the cycle is lost"},
		],
		"texts": ["DIA_B"],
	}


func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _send_hint() -> void:
	if dialog_active or _done:
		return
	hint.emit({"title": "NAME_ESTRA", "text": hint_key if hint_key != "" else "DIA_B00", "hide_button": true})
	if hint_key == "" and cycles == 0 and waiting and not _intro_voice_played:
		_intro_voice_played = true
		Audio.play_voice("DIA_B00.wav")


func _say(key: String) -> void:
	hint_key = key
	Audio.play_voice(key + ".wav")


func _process(delta: float) -> void:
	_spin += delta * TAU / 20.0
	for k in _pop.keys():
		_pop[k] -= delta
		if _pop[k] <= 0:
			_pop.erase(k)
	queue_redraw()
	if _done or dialog_active or cycles >= CYCLES:
		return
	var ms := minf(delta * 1000.0, 100.0)
	var up := Input.is_action_pressed("move_up") or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var down := Input.is_action_pressed("move_down") or Input.is_joy_button_pressed(0, JOY_BUTTON_X)
	var old_hint := hint_key

	if waiting:
		if up:
			waiting = false
			_idle_ms = 0
		else:
			_idle_ms += ms
			if _idle_ms > IDLE * 1000.0:
				_idle_ms = 0
				if cycles > 0:
					cycles -= 1
					lost_dot = cycles
					_pop[cycles] = 0.3
					var enc: Array = Text.breathing_hints.get("encouragement", ["DIA_B10"])
					_say(enc.pick_random())
				else:
					_say("DIA_B00")
			if hint_key != old_hint:
				_send_hint()
			return
	else:
		_idle_ms = 0

	var bad := false
	match phase:
		"inhale":
			progress += ms / (INHALE * 1000.0)
			bad = not (up and not down)
			if progress >= 1:
				phase = "hold"
				progress = 0
		"hold":
			progress += ms / (HOLD * 1000.0)
			bad = up or down
			if progress >= 1:
				phase = "exhale"
				progress = 0
		"exhale":
			progress += ms / (EXHALE * 1000.0)
			bad = not (down and not up)
			if progress >= 1:
				cycles += 1
				_pop[cycles - 1] = 0.6
				if cycles < CYCLES:
					var ok: Array = Text.breathing_hints.get("success", ["DIA_B01"])
					_say(ok[cycles % ok.size()])
				else:
					hint_key = Text.dialogs.get("0D", {}).get("parts", [{"text": "0D1"}])[0].text
					finish(0.5)
				Audio.play_sfx(MinigameData.sfx(ID, "cycle_ok"), 0.6)
				phase = "inhale"
				progress = 0
				_err_ms = 0
				waiting = true
				lost_dot = -1
				fail_count = 0
	if bad:
		_err_ms += ms
		if _err_ms > MISTAKE * 1000.0:
			Audio.play_sfx(MinigameData.sfx(ID, "cycle_lost"), 0.6)
			cycles = maxi(0, cycles - 1)
			lost_dot = cycles
			_pop[cycles] = 0.3
			phase = "inhale"
			progress = 0
			_err_ms = 0
			waiting = true
			fail_count += 1
			if fail_count >= 2:
				_say(Text.breathing_hints.get("errorLong", ["DIA_B09"])[0])
				fail_count = 0
			else:
				var short: Array = Text.breathing_hints.get("errorShort", ["DIA_B06"])
				_say(short.pick_random())
	else:
		_err_ms = 0
		lost_dot = -1
	is_error = bad
	if hint_key != old_hint:
		_send_hint()


func _draw() -> void:
	# No dimming here (the forest stays visible): a backdrop only when one is set.
	draw_backdrop()
	var a := 0.5 if dialog_active else 1.0
	# Ring of cycle dots.
	for i in CYCLES:
		var ang := i / float(CYCLES) * TAU - PI / 2 + _spin
		var c := CENTER + Vector2(cos(ang), sin(ang)) * DOT_R
		var done := i < cycles
		var lost := i == lost_dot
		var pop: float = _pop.get(i, 0.0)
		var r := 12.0 * (1.0 + pop)
		if done:
			draw_circle(c, r + 6, Color(TEAL, 0.35 * a))
		var dot_key := "dot_done" if done else ("dot_lost" if lost else "dot")
		if draw_image(dot_key, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), Color(1, 1, 1, a)):
			pass
		elif done:
			draw_circle(c, r, Color("#10b981", a))
		elif lost:
			draw_circle(c, r, Color("#ef4444", a))
		else:
			draw_circle(c, r, Color(1, 1, 1, 0.2 * a))
			draw_arc(c, r, 0, TAU, 24, Color(1, 1, 1, 0.4 * a), 1.0, true)
		if pop > 0:
			draw_arc(c, r * (1 + (0.6 - pop) * 3), 0, TAU, 24, Color(1, 1, 1, pop * a), 2.0, true)
	# Breathing ball.
	var s := 1.0
	match phase:
		"inhale": s = 1.0 + progress * 0.5
		"hold": s = 1.5
		"exhale": s = 1.5 - progress * 0.5
	draw_circle(CENTER + Vector2(0, 4), 64 * s + 6, Color(0, 0, 0, 0.15 * a))
	var ball_r := 64 * s
	if not draw_image("ball", Rect2(CENTER - Vector2(ball_r, ball_r), Vector2(ball_r, ball_r) * 2), Color(1, 0.55, 0.45, a) if is_error else Color(1, 1, 1, a)):
		draw_circle(CENTER, ball_r, Color(RUST if is_error else TEAL, a))
	# Centre label: arrows for the first ARROW_CYCLES cycles, then a countdown for COUNTDOWN_CYCLES.
	if cycles >= ARROW_CYCLES and cycles < ARROW_CYCLES + COUNTDOWN_CYCLES and not waiting:
		var secs := INHALE
		match phase:
			"hold": secs = HOLD
			"exhale": secs = EXHALE
		var n := ceili(secs - progress * secs)
		var total := ceili(secs)
		Draw.text_center(self, Text.font_bold, CENTER, str(n), 72 if n == total else 48, Color(1, 1, 1, a))
	elif cycles < ARROW_CYCLES:
		var bob := sin(Time.get_ticks_msec() / 160.0) * 8 if waiting else 0.0
		var c := CENTER + Vector2(0, bob)
		var col := Color(1, 1, 1, a)
		if draw_image("icon_" + phase, Rect2(c - Vector2(24, 24), Vector2(48, 48)), col):
			return
		match phase:
			"inhale":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -24), c + Vector2(24, 18), c + Vector2(-24, 18)]), col)
			"hold":
				draw_rect(Rect2(c - Vector2(18, 18), Vector2(36, 36)), col)
			"exhale":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 24), c + Vector2(24, -18), c + Vector2(-24, -18)]), col)
