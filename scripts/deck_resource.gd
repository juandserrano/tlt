class_name DeckResource extends Resource

# How many cards of each kind a deck starts with. Editable in the inspector.
@export var pawn: int = 0
@export var knight: int = 0
@export var bishop: int = 0
@export var king: int = 0
@export var queen: int = 0
@export var halo: int = 0
@export var moat: int = 0
@export var cannonball: int = 0
@export var landmines: int = 0
@export var fog: int = 0

# One CardManager.CardType entry per card, unshuffled
func card_types() -> Array[int]:
	var counts := {
		CardManager.CardType.Pawn: pawn,
		CardManager.CardType.Knight: knight,
		CardManager.CardType.Bishop: bishop,
		CardManager.CardType.King: king,
		CardManager.CardType.Queen: queen,
		CardManager.CardType.Halo: halo,
		CardManager.CardType.Moat: moat,
		CardManager.CardType.Cannonball: cannonball,
		CardManager.CardType.Landmines: landmines,
		CardManager.CardType.Fog: fog,
	}
	var types: Array[int] = []
	for type in counts:
		for i in counts[type]:
			types.append(type)
	return types
