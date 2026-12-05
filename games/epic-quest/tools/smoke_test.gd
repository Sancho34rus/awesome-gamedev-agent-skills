extends SceneTree
## End-to-end playthrough of the vertical slice, driven through the real scenes
## and the real buttons, like a player would:
##   godot --headless --path . --script res://tools/smoke_test.gd
##
## main menu (fresh) -> settings (every option) -> about -> new game ->
## character creator (all classes, options) -> world -> every window -> shop,
## forge, equipment visuals -> combat, XP, loot -> dragon boss (3 phases) ->
## victory window -> touch HUD -> pause -> main menu -> continue -> save/load.
## Uses its own save/settings files, so a player's real save is never touched.
## Exit code 0 = all checks passed.
##
## The real test lives in smoke_runner.gd: a script passed with --script is
## compiled before the autoloads exist, so it only loads the runner.


func _initialize() -> void:
	var script := load("res://tools/smoke_runner.gd") as GDScript
	if script == null or not script.can_instantiate():
		printerr("[smoke] smoke_runner.gd failed to compile")
		quit(2)
		return
	var runner: Node = script.new()
	runner.name = "SmokeRunner"
	root.add_child.call_deferred(runner)
	# watchdog: never hang CI
	create_timer(600.0, true, false, true).timeout.connect(func() -> void:
		printerr("[smoke] timeout")
		quit(3))
