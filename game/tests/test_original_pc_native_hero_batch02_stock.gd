extends "res://tests/test_original_pc_native_hero_batch02.gd"
## Optional half-open range uses the same seeds and modes as the full roster sweep.

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_batch02_stock()
	elif args.size() == 2 and args[0].is_valid_int() and args[1].is_valid_int() and int(args[1]) >= 0:
		_batch02_stock(int(args[0]), int(args[1]))
	else:
		_ok(false, "expected an optional stock range: -- FIRST LAST_EXCLUSIVE")
	quit(int(_failures > 0))
