extends "res://tests/game_test_base.gd"

# Two items of the plan's difference table: enemy health (H and hover) and the
# words after the halo gauge.
#   godot --headless --path . -s res://tests/enemy_info_test.gd

func shown(enemy) -> bool:
	return enemy.health_label != null and enemy.health_label.visible

func point_at(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	await frames(3)

func said(word: String) -> bool:
	return em.get_children().any(func(c): return c is Label3D and c.text == word)

func run_tests() -> void:
	await clear_board()
	var near = await place_enemy(KNIGHT, 5, 0)
	var far = await place_enemy(PAWN, -5, 0)
	await frames(3)
	check(not shown(near) and not shown(far), "health is hidden by default")

	print("-- under the pointer")
	await point_at(screen_pos(near))
	check(shown(near) and not shown(far) and near.health_label.text == "2/2", "only the piece pointed at shows it")
	near.take_damage(1)
	await frames(2)
	check(near.health_label.text == "1/2", "and follows the damage")
	await point_at(Vector2(100, 500))
	check(not shown(near), "it goes away with the pointer")

	print("-- H")
	await press(KEY_H)
	await frames(2)
	check(shown(near) and shown(far), "H shows everyone's")
	far.set_variant(3)
	await frames(2)
	check(far.health_label.text == "1/1 +armor", "armor is marked")
	cm.get_card_resource(C_FOG).new_fog_cloud()
	var fog = get_nodes_in_group("fog")[0]
	fog.global_position = far.global_position
	await frames(2)
	check(not shown(far) and shown(near), "fog hides it")
	await press(KEY_H)
	await frames(2)
	check(not shown(near), "H again hides them")

	print("-- halo words")
	cm._on_halo_qte_result(true, cm.get_card_resource(C_HALO))
	await frames(2)
	check(said("CRITICAL!"), "a hit says CRITICAL!")
	cm._on_halo_qte_result(false, cm.get_card_resource(C_HALO))
	await frames(2)
	check(said("MISS!"), "a miss says MISS!")
