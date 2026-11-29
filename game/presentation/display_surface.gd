extends Control
## Only fits the playable canvas. Settings stay outside it so every ratio can be reverted.

signal geometry_changed

const Prefs := preload("res://application/client_preferences.gd")
const DESIGN_MIN := Vector2(1280, 720)
const RETAIL_PC := Vector2(1334, 750) # config.lua:47–51
class PcLayout:
	var unit: float
	var extent: Vector2
	var origin: Vector2

var retail_pc := false
var canvas: Control
var safe_rect := Rect2()
var fitted_rect := Rect2()
var mobile := OS.has_feature("android") or OS.has_feature("ios")


func _ready() -> void:
	var bars := ColorRect.new()
	bars.color = Color("#16110f")
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars)
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.name = "GameCanvas"
	canvas.clip_contents = true
	add_child(canvas)
	resized.connect(arrange)
	get_window().size_changed.connect(arrange)
	Prefs.live().aspect_changed.connect(arrange)
	arrange()


func arrange() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	safe_rect = Rect2(Vector2.ZERO, size)
	if mobile:
		var window := get_window()
		var pixels := Vector2(window.size)
		var raw := DisplayServer.get_display_safe_area(window.current_screen)
		if raw.has_area() and pixels.x > 0 and pixels.y > 0:
			var inset := Rect2(raw).intersection(Rect2(Vector2.ZERO, pixels))
			if inset.has_area():
				var unit := size / pixels
				safe_rect = Rect2(inset.position * unit, inset.size * unit)
	if retail_pc:
		fitted_rect = safe_rect
		var pc := retail_layout(fitted_rect)
		canvas.position = pc.origin
		canvas.scale = Vector2.ONE * pc.unit
		canvas.size = pc.extent
	else:
		fitted_rect = fit_landscape(safe_rect, Prefs.ASPECTS[Prefs.live().aspect])
		var unit := minf(fitted_rect.size.x / DESIGN_MIN.x, fitted_rect.size.y / DESIGN_MIN.y)
		canvas.position = fitted_rect.position
		canvas.scale = Vector2.ONE * unit
		canvas.size = fitted_rect.size / unit
	geometry_changed.emit()


static func retail_layout(pixels: Rect2) -> PcLayout:
	# framework.display.lua:128–131,159–178 and PC GLView at RVA 0x27CAF0:
	# FIXED_WIDTH/HEIGHT use one scale, ceil the expanded axis, center the viewport.
	var result := PcLayout.new()
	var fixed_width := pixels.size.x * RETAIL_PC.y <= pixels.size.y * RETAIL_PC.x
	result.unit = pixels.size.x / RETAIL_PC.x if fixed_width else pixels.size.y / RETAIL_PC.y
	var expanded := (pixels.size / result.unit).ceil()
	result.extent = Vector2(RETAIL_PC.x, expanded.y) if fixed_width else Vector2(expanded.x, RETAIL_PC.y)
	result.origin = pixels.get_center() - result.extent * result.unit / 2.0
	return result


static func fit_landscape(area: Rect2, ratio: Vector2i) -> Rect2:
	# Auto follows a wide window. An unusually tall desktop/embedded
	# container still receives the landscape table, with letterboxing.
	if ratio == Vector2i.ZERO and area.size.x <= area.size.y:
		ratio = Vector2i(DESIGN_MIN)
	return fit(area, ratio)


static func fit(area: Rect2, ratio: Vector2i) -> Rect2:
	if ratio == Vector2i.ZERO or not area.has_area():
		return area
	var aspect := float(ratio.x) / ratio.y
	var fitted := Vector2(minf(area.size.x, area.size.y * aspect), minf(area.size.y, area.size.x / aspect))
	return Rect2(area.get_center() - fitted * 0.5, fitted)


func device_status() -> String:
	var display := get_window().size
	var device := "移动设备" if mobile else ("触屏桌面" if DisplayServer.is_touchscreen_available() else "桌面")
	var ratio := fitted_rect.size.aspect() if fitted_rect.size.y > 0.0 else 0.0
	# Window ViewportTexture.get_size() includes a stretch transform, not raw framebuffer pixels.
	var render_size := get_window().content_scale_size if get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT else display
	return "%s · 窗口 %d × %d · 渲染 %d × %d · 画布 %.2f:1" % [
		device, display.x, display.y, render_size.x, render_size.y, ratio]
