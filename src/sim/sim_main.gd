extends SceneTree
## M1 模拟入口。用法：
##   Godot_v4.7.2-stable_win64_console.exe --headless --path "<工程目录>" \
##     --script res://src/sim/sim_main.gd

const SimRunner = preload("res://src/sim/sim_runner.gd")


func _initialize() -> void:
	var runner = SimRunner.new()
	runner.run_all()
	quit(0)
