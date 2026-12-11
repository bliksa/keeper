class_name ChocoPuzzle
extends Minigame
## Minigame 2 ("Matica"): put the 15 chocolate pieces back in order by
## swapping two at a time. Port of the web `d2` component.

const ID := "mg2"
## Board size and its art come from data/minigames/mg2.json (MinigameData, Developer mode > Minigames).
var COLS: int = MinigameData.int_of(ID, "cols")
var ROWS: int = MinigameData.int_of(ID, "rows")
const TILE := 80.0
const GAP := 4.0
const PAD := 12.0

var tiles: Array[int] = []
var cursor := 0
var selected := -1
var solved := false
var _solve_flash := 0.0
var _choco: Texture2D


## What Developer mode > Minigames can tune (MinigameData).
static func data_schema() -> Dictionary:
	return {
		"params": [
			{"key": "cols", "default": 5, "min": 2, "max": 8, "step": 1, "tip": "Columns of chocolate pieces"},
			{"key": "rows", "default": 3, "min": 2, "max": 4, "step": 1, "tip": "Rows of chocolate pieces"},
		],
		"assets": [
			{"key": "chocolate", "kind": "image", "default": "res://assets/images/choco.png", "tip": "The whole bar, shown while the dialog talks"},
			{"key": "background", "kind": "image", "default": "", "tip": "Full-screen backdrop, 1066 × 600 (cropped to fill); empty = the game dimmed behind"},
			{"key": "picture", "kind": "image", "default": "", "tip": "A picture cut into the pieces (cols × rows, e.g. 5:3): the puzzle shows parts of it instead of numbers"},
			{"key": "board", "kind": "image", "default": "", "tip": "The tray under the pieces (stretched to the board)"},
			{"key": "piece", "kind": "image", "default": "", "tip": "One piece's background, square (under its number)"},
			{"key": "swap", "kind": "sound", "default": "click.wav", "tip": "Two pieces swapped"},
			{"key": "solved", "kind": "sound", "default": "finished.wav", "tip": "The bar is whole again"},
		],
		"texts": ["DIA_018"],
	}


func _ready() -> void:
	super()
	_choco = MinigameData.texture(ID, "chocolate")
	for i in COLS * ROWS:
		tiles.append(i)
	while _is_solved():
		tiles.shuffle()
	_send_hint()


func _on_dialog_active_changed() -> void:
	if not dialog_active:
		_send_hint()


func _send_hint() -> void:
	if not dialog_active and not _done:
		hint.emit({"title": "NAME_ESTRA", "text": "DIA_018", "hide_button": true})


func _is_solved() -> bool:
	for i in tiles.size():
		if tiles[i] != i:
			return false
	return true


func _board_rect() -> Rect2:
	var w := COLS * TILE + (COLS - 1) * GAP + PAD * 2
	var h := ROWS * TILE + (ROWS - 1) * GAP + PAD * 2
	# Centred in the space above the dialog panel (y 0–450).
	return Rect2((1066 - w) / 2, (450 - h) / 2, w, h)


func _tile_rect(i: int) -> Rect2:
	var b := _board_rect()
	var cx := i % COLS
	var cy := i / COLS
	return Rect2(b.position.x + PAD + cx * (TILE + GAP), b.position.y + PAD + cy * (TILE + GAP), TILE, TILE)


func _move(dx: int, dy: int) -> void:
	var cx := cursor % COLS + dx
	var cy := cursor / COLS + dy
	if cx >= 0 and cx < COLS and cy >= 0 and cy < ROWS:
		cursor = cy * COLS + cx


func _pick(i: int) -> void:
	cursor = i
	if solved or dialog_active:
		return
	if selected == -1:
		selected = i
	else:
		var t := tiles[selected]
		tiles[selected] = tiles[i]
		tiles[i] = t
		selected = -1
		Audio.play_sfx(MinigameData.sfx(ID, "swap"), 0.2)
		if _is_solved():
			solved = true
			Audio.play_sfx(MinigameData.sfx(ID, "solved"), 0.5)
			_solve_flash = 1.5
			finish(1.0)


func _gui_input(event: InputEvent) -> void:
	if dialog_active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in tiles.size():
			if _tile_rect(i).has_point(event.position):
				_pick(i)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if dialog_active or solved:
		return
	if event.is_action_pressed("move_right"): _move(1, 0)
	elif event.is_action_pressed("move_left"): _move(-1, 0)
	elif event.is_action_pressed("move_down"): _move(0, 1)
	elif event.is_action_pressed("move_up"): _move(0, -1)
	elif event.is_action_pressed("confirm") or (event is InputEventJoypadButton and event.pressed and event.button_index <= JOY_BUTTON_Y):
		_pick(cursor)


func _process(delta: float) -> void:
	_solve_flash = maxf(0, _solve_flash - delta)
	queue_redraw()


func _draw() -> void:
	if not draw_backdrop():
		draw_rect(Rect2(0, 0, 1066, 600), Color(0, 0, 0, 0.6))
	if dialog_active and _choco:
		var w := 448.0
		var h := w * _choco.get_height() / _choco.get_width()
		draw_texture_rect(_choco, Rect2((1066 - w) / 2, (450 - h) / 2, w, h), false, Color(1, 1, 1, 0.9))
		return
	var b := _board_rect()
	var border := Color("#1a0a04")
	if _solve_flash > 0:
		border = Color("#1a0a04").lerp(Color("#5f9b99"), sin(_solve_flash / 1.5 * PI))
	if not draw_image("board", b, Color.WHITE, "stretch"):
		Draw.panel(self, b, Color("#2a1307"), 10, border, 4)
	elif _solve_flash > 0:
		Draw.panel(self, b, Color(0, 0, 0, 0), 10, border, 4)
	var pic := image("picture")
	for i in tiles.size():
		var r := _tile_rect(i)
		var sel := i == selected
		if sel:
			r = r.grow(-2)
		if pic:
			# The picture cut into COLS × ROWS: this tile shows the part of the piece it holds.
			var ps := pic.get_size() / Vector2(COLS, ROWS)
			var src := Rect2(Vector2(tiles[i] % COLS, tiles[i] / COLS) * ps, ps)
			draw_texture_rect_region(pic, r, src, Color(1, 1, 1, 0.75) if sel else Color.WHITE)
			if sel:
				Draw.panel(self, r, Color(0, 0, 0, 0), 3, Color.WHITE, 3)
		else:
			if not draw_image("piece", r, Color(1.3, 1.3, 1.3) if sel else Color.WHITE, "stretch"):
				Draw.panel(self, r, Color.WHITE if sel else Color("#3e1f0e"), 3)
				draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y / 2)), Color(1, 1, 1, 0.06))
		if i == cursor and not sel:
			Draw.panel(self, r.grow(2), Color(0, 0, 0, 0), 4, Color.WHITE, 3)
		if pic:
			continue
		Draw.text_center(self, Text.font_bold, r.get_center() + Vector2(1, 1), str(tiles[i] + 1), 30, Color(0, 0, 0, 0.6))
		Draw.text_center(self, Text.font_bold, r.get_center(), str(tiles[i] + 1), 30, Color("#3e1f0e") if sel else Color("#ddb892"))
