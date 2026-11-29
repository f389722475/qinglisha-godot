extends Node
## Desktop display policy. Changes only this game window/render target, never the OS display mode.

signal display_changed

const Prefs := preload("res://application/client_preferences.gd")
const Surface := preload("res://presentation/display_surface.gd")
var _window: Window
var _normal := Rect2i()
var _frame_extra := Vector2i.ZERO
var _frame_inset := Vector2i.ZERO
var _owns_fullscreen := false
var _apply_pending := false
var _fallback := false
var retail_pc := false


func _ready() -> void:
	_window = get_window()
	if can_change_window():
		_window.min_size = Vector2i(540, 420)
	_remember_window()
	Prefs.live().window_changed.connect(_queue_apply)
	if retail_pc:
		Prefs.live().display_output_changed.connect(_apply_output)
		_apply_output()
	_queue_apply()


func can_change_window() -> bool:
	return not _window.is_embedded() and not Engine.is_embedded_in_editor() \
		and not OS.has_feature("android") and not OS.has_feature("ios") \
		and DisplayServer.get_name().to_lower() != "headless"


func _hdr_backend_available() -> bool:
	return can_change_window() and OS.has_feature("windows") \
		and RenderingServer.get_current_rendering_driver_name() == "d3d12" \
		and RenderingServer.get_current_rendering_method() in ["mobile", "forward_plus"]


func _apply_output() -> void:
	var prefs := Prefs.live()
	Engine.max_fps = prefs.frame_cap
	if not can_change_window():
		return
	var window_id := _window.get_window_id()
	if DisplayServer.has_feature(DisplayServer.FEATURE_SWAP_BUFFERS):
		var mode := DisplayServer.VSYNC_ENABLED if prefs.vsync else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode(window_id) != mode:
			DisplayServer.window_set_vsync_mode(mode, window_id)
	if _hdr_backend_available() and _window.hdr_output_requested != prefs.hdr_output:
		# Native swap-chain request, not only Viewport.use_hdr_2d. Windows keeps
		# the request if SDR is active and can switch when the screen changes.
		_window.hdr_output_requested = prefs.hdr_output


func output_status() -> Dictionary:
	var native := can_change_window()
	var window_id := _window.get_window_id()
	var vsync_available := native and DisplayServer.has_feature(DisplayServer.FEATURE_SWAP_BUFFERS)
	var hdr_available := _hdr_backend_available()
	return {
		"frame_cap": Engine.max_fps,
		"refresh_hz": DisplayServer.screen_get_refresh_rate(_window.current_screen) if native else -1.0,
		"vsync_available": vsync_available,
		"vsync_mode": DisplayServer.window_get_vsync_mode(window_id) if vsync_available else -1,
		"hdr_available": hdr_available,
		"hdr_screen_supported": hdr_available and DisplayServer.window_is_hdr_output_supported(window_id),
		"hdr_requested": hdr_available and DisplayServer.window_is_hdr_output_requested(window_id),
		"hdr_enabled": hdr_available and DisplayServer.window_is_hdr_output_enabled(window_id),
	}


func _screen_limit(fullscreen: bool) -> Vector2i:
	if not can_change_window():
		return _window.size
	if fullscreen:
		return DisplayServer.screen_get_size(_window.current_screen)
	return DisplayServer.screen_get_usable_rect(_window.current_screen).size - _frame_extra


func _fits(value: Vector2i, limit: Vector2i) -> bool:
	return value.x <= limit.x and value.y <= limit.y and value.x >= _window.min_size.x and value.y >= _window.min_size.y


func choices() -> Dictionary:
	var fullscreen: bool = Prefs.live().display_mode == "fullscreen"
	var native_window := can_change_window()
	var render_target := fullscreen or not native_window
	var kind := "render" if render_target else "window"
	var options := {"auto": "随屏幕（原生）" if fullscreen and native_window else ("随宿主窗口" if render_target else "随窗口")}
	var limit := _screen_limit(fullscreen)
	for key: String in Prefs.RESOLUTIONS:
		var dim: Vector2i = Prefs.RESOLUTIONS[key]
		if key != "auto" and _fits(dim, limit):
			options[key] = "%d × %d" % [dim.x, dim.y]
	var key: String = Prefs.live().resolution_for(kind)
	return {
		"mode": Prefs.live().display_mode,
		"mode_available": native_window,
		"resolution_kind": kind,
		"resolution_label": "渲染分辨率" if render_target else "窗口分辨率",
		"resolution_choices": options,
		"resolution": key if options.has(key) else "auto",
		"fallback": _fallback or not options.has(key),
	}


func retail_window_choices() -> Dictionary:
	var native := can_change_window()
	var editable := native and _window.mode not in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	var limit := _screen_limit(false)
	var options := {"auto": "自定义"}
	var selected := "auto"
	for key: String in Prefs.RETAIL_WINDOW_RESOLUTIONS:
		var dim: Vector2i = Prefs.RETAIL_WINDOW_RESOLUTIONS[key]
		if key != "auto" and editable and _fits(dim, limit):
			options[key] = "%d × %d" % [dim.x, dim.y]
			if _window.size == dim:
				selected = key
	return {"available": editable, "options": options, "selected": selected, "extent": _window.size}


func _queue_apply() -> void:
	if _apply_pending:
		return
	_apply_pending = true
	_apply.call_deferred()


func _remember_window() -> void:
	if _window.mode == Window.MODE_WINDOWED:
		_normal = Rect2i(_window.position, _window.size)
		_frame_extra = (_window.get_size_with_decorations() - _window.size).max(Vector2i.ZERO)
		_frame_inset = _window.position - _window.get_position_with_decorations()


func _apply() -> void:
	_apply_pending = false
	var native_window := can_change_window()
	var fullscreen: bool = native_window and Prefs.live().display_mode == "fullscreen"
	var restore := _owns_fullscreen and not fullscreen
	if native_window:
		if fullscreen and not _owns_fullscreen:
			_remember_window()
			_window.mode = Window.MODE_FULLSCREEN
		elif restore:
			_window.mode = Window.MODE_WINDOWED
	_owns_fullscreen = fullscreen
	if retail_pc:
		# Keep native window pixels for rendering and input. PC surfaces apply
		# FIXED_AUTO once; Godot EXPAND floors, then scales X and Y separately.
		_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		if native_window and not fullscreen:
			var requested: Vector2i = Prefs.RETAIL_WINDOW_RESOLUTIONS[Prefs.live().retail_window_resolution]
			if requested != Vector2i.ZERO and _fits(requested, _screen_limit(false)):
				_window.mode = Window.MODE_WINDOWED
				_apply_window_size(requested, _normal.position if restore else _window.position)
			elif restore and _normal.size.x > 0 and _normal.size.y > 0:
				_apply_window_size(_normal.size, _normal.position)
		display_changed.emit()
		return
	var use_render := fullscreen or not native_window
	var key: String = Prefs.live().resolution_for("render" if use_render else "window")
	var requested: Vector2i = Prefs.RESOLUTIONS[key]
	var applied := requested != Vector2i.ZERO and _fits(requested, _screen_limit(fullscreen))
	_fallback = requested != Vector2i.ZERO and not applied
	if use_render and applied:
		_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		_window.content_scale_size = requested
		_window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	else:
		_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		_window.content_scale_size = Vector2i(Surface.DESIGN_MIN)
		_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		if native_window and not fullscreen and (applied or restore):
			if _window.mode != Window.MODE_WINDOWED:
				_window.mode = Window.MODE_WINDOWED
			var target := requested if applied else _normal.size
			if target.x > 0 and target.y > 0:
				_apply_window_size(target, _normal.position if restore else _window.position)
	display_changed.emit()


func _apply_window_size(dimensions: Vector2i, preferred_position: Vector2i) -> void:
	var usable := DisplayServer.screen_get_usable_rect(_window.current_screen)
	var size_to_set := dimensions.min((usable.size - _frame_extra).max(_window.min_size))
	_window.size = size_to_set
	var outer_limit := (usable.end - _frame_extra - size_to_set).max(usable.position)
	_window.position = (preferred_position - _frame_inset).clamp(usable.position, outer_limit) + _frame_inset
	_remember_window()
