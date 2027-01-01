extends "res://tests/game_test_base.gd"

# The board shows its tile colours: the tile mesh keeps the material that uses them.
# Headless rendering does not keep instance colours, so the look itself is checked by eye.
#   godot --headless --path . -s res://tests/board_test.gd

func run_tests() -> void:
	var material = grid.multimesh.mesh.surface_get_material(0)
	check(grid.material_override == null and material is StandardMaterial3D and material.vertex_color_use_as_albedo, "the tile material shows per-tile colour")
	check(grid.multimesh.use_colors, "the tiles carry a colour each")
