class_name Player extends StaticBody3D

signal leveled_up(level: int)

const MAX_LEVEL: int = 25
# Indexed by EnemyManager.EnemyClass: pawn, knight, bishop, queen, king
const XP_BY_CLASS = [1, 1, 2, 3, 5]

var current_tile: Vector2i
var max_health: int = 20
var current_health: int
# Spent in the skill tree (plan step 11)
var skill_points: int = 0
# Kept in hundredths so a percentage bonus adds up instead of being rounded away
var xp_hundredths: int = 0
var xp_bonus_percent: int = 0
var level: int = 1

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	current_health = max_health
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

# Total XP needed to reach a level
static func xp_for_level(n: int) -> int:
	if n <= 1: return 0
	if n == 2: return 10
	if n == 3: return 20
	return 40 + (n - 4) * 20

func xp() -> int:
	@warning_ignore("integer_division")
	return xp_hundredths / 100

func gain_xp(amount: int) -> void:
	xp_hundredths += amount * (100 + xp_bonus_percent)
	while level < MAX_LEVEL and xp() >= xp_for_level(level + 1):
		level += 1
		skill_points += 1
		leveled_up.emit(level)

func damage_player(damage: int):
	current_health = maxi(0, current_health - damage)
	Signals.player_damaged.emit(self, damage)