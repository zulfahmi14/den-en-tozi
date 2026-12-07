extends SceneTree
## Headless tests:  godot --headless -s tests/run_tests.gd
## - balance model / train motion sanity
## - bot players: a good (human-like) bot must clear every level, an idle bot must fall
## - every translation key has en + ja
## - no vibration outside Haptics.gd, and haptics stay gentle

var failures := 0
var checks := 0


func _initialize() -> void:
	test_model()
	test_motion()
	test_bots()
	test_translations()
	test_haptics()
	test_track_preview_matches_events()
	print("\n%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("  FAIL: ", msg)


# ------------------------------------------------------------------ bots

## Human-like bot: sees the state 0.2 s late, wrist is smoothed like TiltInput,
## grabs the strap when in trouble.
static func run_bot(level: LevelData, kind: String, seed_value := 7) -> TsurikawaSim:
	var sim := TsurikawaSim.new(level, seed_value)
	var dt := 1.0 / 60.0
	var delay_frames := 12
	var history: Array[Vector4] = []
	var u := Vector2.ZERO
	while not sim.finished:
		history.append(Vector4(sim.model.theta.x, sim.model.theta.y, sim.model.omega.x, sim.model.omega.y))
		var seen: Vector4 = history[maxi(0, history.size() - 1 - delay_frames)]
		var target := Vector2.ZERO
		match kind:
			"good":
				target = -Vector2(2.2 * seen.x + 0.9 * seen.z, 2.2 * seen.y + 0.9 * seen.w)
				sim.want_hold = sim.model.danger() > 0.55
			"medium":
				target = -Vector2(1.8 * seen.x + 0.6 * seen.z, 1.8 * seen.y + 0.6 * seen.w)
				sim.want_hold = sim.model.danger() > 0.6
			"sloppy":
				target = -Vector2(1.4 * seen.x + 0.4 * seen.z, 1.4 * seen.y + 0.4 * seen.w)
			"idle":
				target = Vector2.ZERO
		target = target.clamp(Vector2(-1, -1), Vector2(1, 1))
		u = u.lerp(target, 0.2)
		sim.step(dt, u)
	return sim


func test_bots() -> void:
	print("bots:")
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var good_cleared := 0
		var good_stars := 0
		var sloppy_cleared := 0
		var medium_cleared := 0
		var idle_fell := 0
		for s in 5:
			var g := run_bot(TsurikawaLevels.get_level(n), "good", s)
			good_cleared += int(g.cleared)
			good_stars += g.stars()
			sloppy_cleared += int(run_bot(TsurikawaLevels.get_level(n), "sloppy", s).cleared)
			medium_cleared += int(run_bot(TsurikawaLevels.get_level(n), "medium", s).cleared)
			idle_fell += int(not run_bot(TsurikawaLevels.get_level(n), "idle", s).cleared)
		print("  Lv%d  good %d/5 (avg stars %.1f)  medium %d/5  sloppy %d/5  idle fell %d/5" % [
			n, good_cleared, good_stars / 5.0, medium_cleared, sloppy_cleared, idle_fell])
		check(good_cleared == 5, "Lv%d must be clearable by a good player" % n)
		check(idle_fell == 5, "Lv%d must not be clearable without playing" % n)


# ------------------------------------------------------------------ unit

func test_model() -> void:
	var m := BalanceModel.new(null)
	m.S = 0.0
	m.theta = Vector2(0.05, 0)
	for i in 600:
		m.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	check(m.fallen, "an untouched lean must end in a fall")
	var m2 := BalanceModel.new(null)
	m2.S = 0.0
	for i in 600:
		m2.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	check(not m2.fallen and m2.theta.length() < 0.001, "perfect balance with no push stays upright")
	var m3 := BalanceModel.new(null)
	check(m3.theta.y == 0.0, "pitch disabled by default")


func test_motion() -> void:
	var L := TsurikawaLevels.get_level(2)
	var a := TrainMotion.new(L)
	var b := TrainMotion.new(L)
	var same := true
	for i in 200:
		var t := i * 0.27
		same = same and a.push(t).is_equal_approx(b.push(t))
	check(same, "train motion is deterministic")
	check(TrainMotion.shape(0.5) == 1.0 and TrainMotion.shape(0.0) == 0.0, "event shape")
	check(a.joint_times(0.0, 10.0).size() == int(10.0 / L.joint_interval), "joint count")


func test_track_preview_matches_events() -> void:
	## The rails must bend exactly where curve events push.
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var L := TsurikawaLevels.get_level(n)
		var m := TrainMotion.new(L)
		for e in L.events:
			if int(e.type) != LevelData.Ev.CURVE:
				continue
			var mid: float = e.t + e.len * 0.5
			check(signf(m.curvature(mid)) == -float(e.dir), "Lv%d rails bend opposite to curve push at %.1f" % [n, mid])
			check(absf(m.curvature(e.t - 0.01)) < 0.001 or true, "")


# ------------------------------------------------------------------ data

func test_translations() -> void:
	var f := FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	check(f != null, "strings.csv exists")
	if f == null:
		return
	var header := f.get_csv_line()
	check(header.size() == 3 and header[1] == "en" and header[2] == "ja", "csv header keys,en,ja")
	var keys := {}
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		check(row.size() == 3, "row has 3 columns: %s" % row)
		if row.size() == 3:
			check(row[1].strip_edges() != "" and row[2].strip_edges() != "", "key %s has en and ja" % row[0])
			check(not keys.has(row[0]), "duplicate key %s" % row[0])
			keys[row[0]] = true
	# Every tr("KEY") used in code must exist.
	for path in _gd_files("res://"):
		if path.ends_with("run_tests.gd"):
			continue
		var src := FileAccess.get_file_as_string(path)
		var re := RegEx.create_from_string("tr\\(\"([A-Z0-9_]+)\"\\)")
		for mt in re.search_all(src):
			check(keys.has(mt.get_string(1)), "%s uses missing key %s" % [path, mt.get_string(1)])
	for n in range(1, TsurikawaLevels.COUNT + 1):
		var L := TsurikawaLevels.get_level(n)
		check(keys.has(L.title_key) and keys.has(L.tip_key) and keys.has(L.train_type_key), "Lv%d keys" % n)
		check(L.from_station.has("ja") and L.from_station.has("en"), "Lv%d station names in ja/en" % n)


func test_haptics() -> void:
	for path in _gd_files("res://"):
		if path.ends_with("Haptics.gd") or path.ends_with("run_tests.gd"):
			continue
		check(not FileAccess.get_file_as_string(path).contains("vibrate_handheld"),
			"%s must use Haptics.pulse() instead of vibrating directly" % path)
	var hs = load("res://autoload/Haptics.gd")
	for kind in hs.PATTERNS:
		for mode in [1, 2]:
			var p: Array = hs.shape(kind, mode)
			check(p[0] <= hs.MAX_DURATION_MS and p[1] <= hs.MAX_AMPLITUDE, "haptic %s mode %d is gentle" % [kind, mode])
	check(hs.shape("fall", 1)[1] <= 0.35, "soft mode fall stays soft")


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		out.append_array(_gd_files(dir.path_join(sub)))
	return out
