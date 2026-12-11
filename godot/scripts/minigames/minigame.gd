class_name Minigame
extends Control
## Base for the overlay minigames. Main listens to `hint` (shows the simple
## dialog panel, or hides it with an empty dictionary) and `completed`.

signal completed
signal hint(panel: Dictionary)

## True while a story dialog is on screen — minigames pause and dim.
var dialog_active := false:
	set(v):
		var changed := dialog_active != v
		dialog_active = v
		if changed:
			_on_dialog_active_changed()
			queue_redraw()

var _done := false


func _ready() -> void:
	size = Vector2(1066, 600)
	mouse_filter = Control.MOUSE_FILTER_STOP


## The minigame's id in MinigameData (its own `const ID`), "" without one.
func data_id() -> String:
	var v: Variant = get("ID")
	return str(v) if v != null else ""


## An uploaded / picked image for one of its image slots (MinigameData, Developer mode >
## Minigames), null while the slot is empty: then the minigame draws its own code art.
func image(key: String) -> Texture2D:
	var id := data_id()
	return MinigameData.texture(id, key) if id != "" else null


## Draws the slot's image into rect and returns true; false (nothing drawn) when the slot is
## empty, so the caller draws its code art:  if not draw_image("card", r): <code art>
## fit: "contain" (whole image, centred, keeps its shape), "cover" (fills, cropped) or "stretch".
func draw_image(key: String, rect: Rect2, modulate := Color.WHITE, fit := "contain") -> bool:
	var tex := image(key)
	if tex == null:
		return false
	draw_texture_fit(self, tex, rect, modulate, fit)
	return true


static func draw_texture_fit(ci: CanvasItem, tex: Texture2D, rect: Rect2, modulate := Color.WHITE, fit := "contain") -> void:
	var ts := tex.get_size()
	if ts.x <= 0 or ts.y <= 0:
		return
	match fit:
		"stretch":
			ci.draw_texture_rect(tex, rect, false, modulate)
		"cover":
			var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
			var src_size := rect.size / k
			ci.draw_texture_rect_region(tex, rect, Rect2((ts - src_size) / 2, src_size), modulate)
		_:
			var k := minf(rect.size.x / ts.x, rect.size.y / ts.y)
			var sz := ts * k
			ci.draw_texture_rect(tex, Rect2(rect.position + (rect.size - sz) / 2, sz), false, modulate)


## The full-screen backdrop slot ("background", cover). True when drawn: the caller then skips
## its own dimming of the game behind it.
func draw_backdrop() -> bool:
	return draw_image("background", Rect2(0, 0, 1066, 600), Color.WHITE, "cover")


func _on_dialog_active_changed() -> void:
	pass


func finish(delay := 0.0) -> void:
	if _done:
		return
	_done = true
	if delay > 0:
		await get_tree().create_timer(delay).timeout
	completed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# X skips the minigame (a debug shortcut: developer mode / ?dev=1 only, Game.dev_unlocked).
	if Game.dev_unlocked and not dialog_active and event.is_action_pressed("skip_minigame"):
		finish()
