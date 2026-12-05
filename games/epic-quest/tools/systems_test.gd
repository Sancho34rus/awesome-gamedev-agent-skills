extends SceneTree
## Systems test: every class in combat with every skill, every item, the whole
## quest chain through dialogue, talents, trade, crafting, stash, chests, font
## glyph coverage, icons and a combat soak against live monster AI.
## Any engine or script error logged during the run counts as a failure.
##   godot --headless --path . --script res://tools/systems_test.gd
## The test itself is systems_runner.gd (loaded at runtime, after autoloads).


func _initialize() -> void:
	var script := load("res://tools/systems_runner.gd") as GDScript
	if script == null or not script.can_instantiate():
		printerr("[systems] systems_runner.gd failed to compile")
		quit(2)
		return
	var runner: Node = script.new()
	runner.name = "SystemsRunner"
	root.add_child.call_deferred(runner)
	create_timer(1500.0, true, false, true).timeout.connect(func() -> void:
		printerr("[systems] timeout")
		quit(3))
