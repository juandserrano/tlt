class_name LevelResource extends Resource

# One round: the deck you play it with and the enemies it brings.
# Rounds after the last one written repeat it.
const LAST_WRITTEN_ROUND: int = 4

@export var deck: DeckResource

@export_group("Enemy bag")
@export var pawn: int = 0
@export var knight: int = 0
@export var bishop: int = 0
@export var queen: int = 0
@export var king: int = 0

# Taken out of the bag and put on the board when the round starts
@export_group("Opening wave")
@export var start_pawn: int = 0
@export var start_knight: int = 0
@export var start_bishop: int = 0

static func for_round(number: int) -> LevelResource:
	return load("res://resources/levels/round_%d.tres" % mini(number, LAST_WRITTEN_ROUND))

# One EnemyManager.EnemyClass entry per enemy in the bag
func bag() -> Array[int]:
	return _expand({
		EnemyManager.EnemyClass.Pawn: pawn,
		EnemyManager.EnemyClass.Knight: knight,
		EnemyManager.EnemyClass.Bishop: bishop,
		EnemyManager.EnemyClass.Queen: queen,
		EnemyManager.EnemyClass.King: king,
	})

func opening_wave() -> Array[int]:
	return _expand({
		EnemyManager.EnemyClass.Pawn: start_pawn,
		EnemyManager.EnemyClass.Knight: start_knight,
		EnemyManager.EnemyClass.Bishop: start_bishop,
	})

func _expand(counts: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for kind in counts:
		for i in counts[kind]:
			found.append(kind)
	return found
