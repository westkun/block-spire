extends Node
## 开发用：带 --shot 参数启动时，等画面稳定后截一张图然后退出。
##   Godot --path <工程> -- --shot
## 截图落在工程根目录的 _shot.png。

const WAIT := 1.2
const OUT_DIR := "res://_debug_shots"


func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--shot"):
		return
	await get_tree().create_timer(WAIT).timeout
	await RenderingServer.frame_post_draw

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var img := get_viewport().get_texture().get_image()
	var scene_name := "scene"
	if get_tree().current_scene != null:
		scene_name = get_tree().current_scene.name
	var err := img.save_png("%s/%s.png" % [OUT_DIR, scene_name])
	print("SCREENSHOT ", err, " ", img.get_width(), "x", img.get_height(), " -> ", scene_name)
	get_tree().quit()
