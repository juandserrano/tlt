extends "res://tests/game_test_base.gd"

# Step 10 of the plan: experience and level.
#   godot --headless --path . -s res://tests/xp_test.gd

func run_tests() -> void:
	print("-- level cuts")
	var cuts := {1: 0, 2: 10, 3: 20, 4: 40, 5: 60, 24: 440, 25: 460}
	var ok := true
	for level in cuts:
		ok = ok and tower.xp_for_level(level) == cuts[level]
	check(ok, "levels start at 0, 10, 20, 40, then every 20 up to 460")

	print("-- experience by kind of enemy")
	await clear_board()
	var expected := {PAWN: 1, KNIGHT: 1, BISHOP: 2, QUEEN: 3, KING: 5}
	for kind in expected:
		var enemy = await place_enemy(kind, 4, 0)
		var before: int = tower.xp()
		enemy.take_damage(10)
		await frames(3)
		check(tower.xp() - before == expected[kind], "class %d gives %d" % [kind, expected[kind]])

	print("-- the bar")
	check(tower.level == 2 and tower.skill_points == 1 and tower.xp() == 12, "12 XP is level 2 with one point")
	await frames(2)
	check(hud.xp_label.text == "Level 2 - XP 12/20", "the label says so: " + hud.xp_label.text)
	check(hud.xp_bar.value == 2 and hud.xp_bar.max_value == 10, "the bar covers 10 to 20")

	print("-- several levels at once, and the maximum")
	tower.gain_xp(48)
	check(tower.level == 5 and tower.skill_points == 4, "60 XP is level 5")
	tower.gain_xp(1000)
	check(tower.level == 25 and tower.skill_points == 24, "it stops at level 25")
	await frames(2)
	check(hud.xp_label.text == "Level 25 (max)" and hud.xp_bar.value == hud.xp_bar.max_value, "full bar at the maximum")

	print("-- percentage bonus")
	tower.xp_hundredths = 0
	tower.level = 1
	tower.skill_points = 0
	tower.xp_bonus_percent = 15
	for i in 20:
		tower.gain_xp(1)
	check(tower.xp() == 23, "twenty pawns at +15%% give 23, not 20 (%d)" % tower.xp())
