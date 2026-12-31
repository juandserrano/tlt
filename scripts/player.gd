class_name Player extends StaticBody3D

signal leveled_up(level: int)
signal skills_changed

const MAX_LEVEL: int = 25
const BASE_HEALTH: int = 20
# Indexed by EnemyManager.EnemyClass: pawn, knight, bishop, queen, king
const XP_BY_CLASS = [1, 1, 2, 3, 5]

var current_tile: Vector2i
var max_health: int = BASE_HEALTH
var current_health: int
# Spent in the skill tree
var skill_points: int = 0
# Kept in hundredths so a percentage bonus adds up instead of being rounded away
var xp_hundredths: int = 0
var xp_bonus_percent: int = 0
var level: int = 1
# Ids from Skills.ALL, in the order they were learnt. The root is always there.
var skills: Array[String] = []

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

func has_skill(id: String) -> bool:
	return id == Skills.ROOT or skills.has(id)

# Everything the learnt skills add to one effect
func skill_bonus(effect: String) -> int:
	var total := 0
	for id in skills:
		if Skills.ALL[id].effect == effect:
			total += Skills.ALL[id].value
	return total

# One card for each card skill; they join the deck when a round is set up
func unlocked_cards() -> Array[int]:
	var cards: Array[int] = []
	for id in skills:
		if Skills.ALL[id].effect == "card":
			cards.append(Skills.ALL[id].value)
	return cards

# Why a skill cannot be learnt, or "" if it can
func unlock_block_reason(id: String) -> String:
	var skill = Skills.ALL[id]
	if has_skill(id): return "Already learnt"
	for other in skill.requires:
		if not has_skill(other):
			return "Requires %s" % Skills.ALL[other].title
	if level < skill.level: return "Reach level %d first" % skill.level
	if skill_points < skill.cost: return "Not enough skill points"
	return ""

func can_unlock(id: String) -> bool:
	return unlock_block_reason(id) == ""

func unlock(id: String) -> bool:
	if not can_unlock(id): return false
	skills.append(id)
	skill_points -= Skills.ALL[id].cost
	var before := max_health
	refresh_skill_stats()
	current_health += max_health - before
	skills_changed.emit()
	return true

# Points come back only between rounds, and only from the end of a branch
func refund_block_reason(id: String) -> String:
	if not skills.has(id): return "Not learnt"
	for other in skills:
		if Skills.ALL[other].requires.has(id):
			return "Refund %s first" % Skills.ALL[other].title
	if GameManager.state != GameManager.GameState.RoundWon:
		return "Refunds only between rounds"
	return ""

func refund(id: String) -> bool:
	if refund_block_reason(id) != "": return false
	skills.erase(id)
	skill_points += Skills.ALL[id].cost
	refresh_skill_stats()
	current_health = clampi(current_health, 1, max_health)
	skills_changed.emit()
	return true

func refresh_skill_stats() -> void:
	max_health = BASE_HEALTH + skill_bonus("health")
	xp_bonus_percent = skill_bonus("xp")

# Repairs what Field Medic gives each turn; returns how much was repaired
func regenerate() -> int:
	var healed := mini(skill_bonus("regen"), max_health - current_health)
	current_health += healed
	return healed

func damage_player(damage: int):
	current_health = maxi(0, current_health - damage)
	Signals.player_damaged.emit(self, damage)