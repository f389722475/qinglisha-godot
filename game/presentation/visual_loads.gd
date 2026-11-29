extends Node
## Presentation-only, scoped loads. Resources stay alive through delivery, not in a second cache.

var _pending: Dictionary[String, bool] = {}
var _batches: Array[Dictionary] = []


static func live() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("VisualLoads")


func _ready() -> void:
	set_process(false)


func prepare(paths: PackedStringArray, deliver: Callable) -> void:
	var resources: Dictionary[String, Resource] = {}
	var waiting: Dictionary[String, bool] = {}
	for path in paths:
		if path.is_empty() or resources.has(path) or waiting.has(path):
			continue
		if not _pending.has(path):
			var cached := ResourceLoader.get_cached_ref(path)
			if cached != null:
				resources[path] = cached
				continue
			if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK:
				continue
			_pending[path] = true
		waiting[path] = true
	if waiting.is_empty():
		deliver.call(resources)
		return
	_batches.append({"waiting": waiting, "resources": resources, "deliver": deliver})
	set_process(true)


func _process(_delta: float) -> void:
	var finished: Dictionary[String, Resource] = {}
	for path in _pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		# A failed request still owns a token. Collect it as well, but never wait on I/O here.
		finished[path] = null if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else ResourceLoader.load_threaded_get(path)
		_pending.erase(path)
	if finished.is_empty():
		return

	# Delivery can enqueue another batch. Remove completed work before invoking its callback.
	var batches := _batches
	_batches = []
	set_process(not _pending.is_empty())
	for batch in batches:
		var deliver: Callable = batch.deliver
		if not deliver.is_valid():
			continue
		for path in finished:
			if batch.waiting.erase(path) and finished[path] != null:
				batch.resources[path] = finished[path]
		if batch.waiting.is_empty():
			deliver.call(batch.resources)
		else:
			_batches.append(batch)
