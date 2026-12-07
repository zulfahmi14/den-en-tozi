extends SceneTree
## Smoke test: opens every screen and plays a few seconds of each level with a bot.
## Run:  godot --headless -s tests/smoke.gd     (exit code 0 = ok)
## With a display it also saves screenshots to user://shots/ when SHOTS=1.

var shots := OS.get_environment("SHOTS") == "1"
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(shot_name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://shots")
	img.save_png("user://shots/%s.png" % shot_name)
	print("shot ", shot_name)


var _router


func _open(path: String, params := {}) -> Node:
	_router.params = params
	change_scene_to_file(path)
	await _wait(0.6)
	return current_scene


func _run() -> void:
	await process_frame
	var GameState = root.get_node("GameState")
	var TiltInput = root.get_node("TiltInput")
	var SceneRouter = root.get_node("SceneRouter")
	_router = SceneRouter
	GameState.profile.name = "Tozi"
	for lang in ["ja", "en"]:
		GameState.set_language(lang)
		await _open("res://scenes/login/Login.tscn")
		await _shot("login_" + lang)
		await _open("res://scenes/hub/Hub.tscn")
		await _shot("hub_" + lang)
	await _open("res://scenes/settings/Settings.tscn")
	await _shot("settings")
	await _open("res://scenes/credits/Credits.tscn")
	await _open("res://minigames/tsurikawa/LevelSelect.tscn")
	await _shot("levels")
	for n in [1, 3, 5]:
		var game = await _open("res://minigames/tsurikawa/TsurikawaGame.tscn", {"level": n})
		await _shot("intro_%d" % n)
		game._start_calibration()
		await _wait(1.6)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < (9000 if n == 1 else 4000):
			var th: Vector2 = game.sim.model.theta
			TiltInput.touch_active = true
			TiltInput.touch_value = clampf(-(2.5 * th.x + game.sim.model.omega.x), -1, 1)
			await process_frame
		await _shot("play_%d" % n)
		game.sim.model.fallen = true
		await _wait(2.6)
		await _shot("result_%d" % n)
		TiltInput.touch_active = false
	print("SMOKE OK")
	quit(0)
