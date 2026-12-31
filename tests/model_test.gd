extends "res://tests/game_test_base.gd"

# Step 16 of the plan: the click box still covers each model.
#   godot --headless --path . -s res://tests/model_test.gd

func run_tests() -> void:
	var names := ["pawn", "knight", "bishop", "queen", "king"]
	for kind in [PAWN, KNIGHT, BISHOP, QUEEN, KING]:
		await clear_board()
		var enemy = await place_enemy(kind, 4, 1)
		var mesh: Mesh = enemy.get_node("MeshInstance3D").mesh
		var box: AABB = mesh.get_aabb()
		var shape: CollisionShape3D = enemy.get_node("CollisionShape3D")
		check(shape.shape.size.is_equal_approx(box.size) and shape.position.is_equal_approx(box.get_center()),
				"%s: the box is the size of the model" % names[kind])
		check(absf(box.position.y) < 0.05 and absf(box.get_center().x) < 0.1 and absf(box.get_center().z) < 0.1,
				"%s: it stands on the middle of its tile %s" % [names[kind], box])
		# A click on any part of the model must reach the piece
		var missed := 0
		var tried := 0
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), maxi(1, points.size() / 200)):
			tried += 1
			if not cm.get_enemies_at(cam.unproject_position(enemy.to_global(points[i]))).has(enemy):
				missed += 1
		check(missed == 0, "%s: %d of %d points on the model can be clicked" % [names[kind], tried - missed, tried])
	check(load("res://resources/enemies/pawn.tres").mesh.resource_path.ends_with("pawn_gaby_mesh.tres"), "pawns use the new model")
