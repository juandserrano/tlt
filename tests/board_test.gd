extends "res://tests/game_test_base.gd"

# The board shows its tile colours whatever the last import did to the tile mesh.
# Headless rendering does not keep instance colours, so the look itself is checked by eye.
#   godot --headless --path . -s res://tests/board_test.gd

func run_tests() -> void:
	var material = grid.material_override
	check(material is StandardMaterial3D and material.vertex_color_use_as_albedo, "the tile material shows per-tile colour")
	check(grid.multimesh.use_colors, "the tiles carry a colour each")
