class_name Skills extends RefCounted

# The skill tree. "effect" and "value" say what a skill adds up to; "pos" places
# it on the screen, measured from the root. "card" skills carry a CardType.

const ROOT = "root"

const ALL = {
	"root": {"title": "Citadel Core", "desc": "Heart of the tower", "cost": 0, "level": 1, "requires": [], "effect": "", "value": 0, "icon": "root", "branch": "root", "pos": Vector2(0, 0)},

	"might_1": {"title": "Sharp Vengeance", "desc": "+1 damage with attack cards", "cost": 1, "level": 2, "requires": ["root"], "effect": "damage", "value": 1, "icon": "sword", "branch": "war", "pos": Vector2(-150, 0)},
	"might_2": {"title": "Knightbreaker", "desc": "+1 extra damage to knights", "cost": 1, "level": 3, "requires": ["might_1"], "effect": "knight_damage", "value": 1, "icon": "sword", "branch": "war", "pos": Vector2(-300, -70)},
	"might_3": {"title": "Gunpowder", "desc": "Unlock the Cannonball card", "cost": 1, "level": 2, "requires": ["might_1"], "effect": "card", "value": CardManager.CardType.Cannonball, "icon": "bomb", "branch": "war", "pos": Vector2(-300, 70)},
	"might_4": {"title": "Demolition", "desc": "Unlock the Landmines card", "cost": 2, "level": 4, "requires": ["might_3"], "effect": "card", "value": CardManager.CardType.Landmines, "icon": "bomb", "branch": "war", "pos": Vector2(-460, 20)},
	"might_5": {"title": "Blast Mastery", "desc": "Cannonball deals +1 damage", "cost": 2, "level": 5, "requires": ["might_4"], "effect": "cannonball_damage", "value": 1, "icon": "bomb", "branch": "war", "pos": Vector2(-610, 20)},
	"might_6": {"title": "Siegebreaker", "desc": "Landmines deal +1 damage", "cost": 2, "level": 5, "requires": ["might_2", "might_4"], "effect": "landmine_damage", "value": 1, "icon": "bomb", "branch": "war", "pos": Vector2(-460, -120)},
	"might_7": {"title": "Royal Writ", "desc": "Unlock the Attack Queen card", "cost": 3, "level": 7, "requires": ["might_6"], "effect": "card", "value": CardManager.CardType.Queen, "icon": "crown", "branch": "war", "pos": Vector2(-610, -120)},
	"might_8": {"title": "Warlord", "desc": "Unlock the Attack King card", "cost": 3, "level": 9, "requires": ["might_7"], "effect": "card", "value": CardManager.CardType.King, "icon": "crown", "branch": "war", "pos": Vector2(-610, -260)},

	"vitality_1": {"title": "Iron Skin I", "desc": "+2 max health", "cost": 1, "level": 1, "requires": ["root"], "effect": "health", "value": 2, "icon": "heart", "branch": "bastion", "pos": Vector2(-70, 150)},
	"vitality_2": {"title": "Iron Skin II", "desc": "+2 max health", "cost": 1, "level": 3, "requires": ["vitality_1"], "effect": "health", "value": 2, "icon": "heart", "branch": "bastion", "pos": Vector2(-120, 300)},
	"vitality_3": {"title": "Iron Skin III", "desc": "+3 max health", "cost": 2, "level": 6, "requires": ["vitality_2"], "effect": "health", "value": 3, "icon": "heart", "branch": "bastion", "pos": Vector2(-170, 450)},
	"protection_1": {"title": "Spike Walls", "desc": "Attackers take 1 damage", "cost": 1, "level": 2, "requires": ["root"], "effect": "spikes", "value": 1, "icon": "shield", "branch": "bastion", "pos": Vector2(70, 150)},
	"protection_2": {"title": "Barbed Ramparts", "desc": "Spike Walls deal +1 damage", "cost": 2, "level": 4, "requires": ["protection_1"], "effect": "spikes", "value": 1, "icon": "shield", "branch": "bastion", "pos": Vector2(120, 300)},
	"protection_3": {"title": "Moatworks", "desc": "Unlock the Moat card", "cost": 2, "level": 5, "requires": ["protection_2"], "effect": "card", "value": CardManager.CardType.Moat, "icon": "moat", "branch": "bastion", "pos": Vector2(170, 450)},
	"protection_4": {"title": "Drowning Grounds", "desc": "Moat deals +1 damage", "cost": 2, "level": 7, "requires": ["protection_3"], "effect": "moat_damage", "value": 1, "icon": "moat", "branch": "bastion", "pos": Vector2(300, 560)},

	"intellect_1": {"title": "Fast Learner I", "desc": "+15% XP gain", "cost": 1, "level": 1, "requires": ["root"], "effect": "xp", "value": 15, "icon": "xp", "branch": "wisdom", "pos": Vector2(150, 0)},
	"intellect_2": {"title": "Fast Learner II", "desc": "+15% XP gain", "cost": 1, "level": 4, "requires": ["intellect_1"], "effect": "xp", "value": 15, "icon": "xp", "branch": "wisdom", "pos": Vector2(300, -60)},
	"intellect_3": {"title": "Divine Intervention", "desc": "Unlock the Halo card", "cost": 2, "level": 3, "requires": ["intellect_1"], "effect": "card", "value": CardManager.CardType.Halo, "icon": "halo", "branch": "wisdom", "pos": Vector2(300, 60)},
	"intellect_4": {"title": "Veilcraft", "desc": "Unlock the Fog card", "cost": 2, "level": 5, "requires": ["intellect_3"], "effect": "card", "value": CardManager.CardType.Fog, "icon": "book", "branch": "wisdom", "pos": Vector2(450, 20)},
	"intellect_5": {"title": "Battle Planning", "desc": "Hold +1 card in hand", "cost": 3, "level": 7, "requires": ["intellect_2"], "effect": "hand", "value": 1, "icon": "card", "branch": "wisdom", "pos": Vector2(450, -140)},
	"intellect_6": {"title": "Royal Study", "desc": "Unlock the Attack Bishop card", "cost": 2, "level": 6, "requires": ["intellect_5"], "effect": "card", "value": CardManager.CardType.Bishop, "icon": "crown", "branch": "wisdom", "pos": Vector2(600, -140)},

	"tactician_1": {"title": "Tactician I", "desc": "+1 action per turn", "cost": 2, "level": 4, "requires": ["root"], "effect": "actions", "value": 1, "icon": "card", "branch": "command", "pos": Vector2(-110, -150)},
	"tactician_2": {"title": "Tactician II", "desc": "+1 action per turn", "cost": 3, "level": 8, "requires": ["tactician_1"], "effect": "actions", "value": 1, "icon": "card", "branch": "command", "pos": Vector2(-110, -300)},
	"discard_1": {"title": "Quartermaster I", "desc": "+1 discard per turn", "cost": 1, "level": 3, "requires": ["root"], "effect": "discards", "value": 1, "icon": "discard", "branch": "command", "pos": Vector2(110, -150)},
	"discard_2": {"title": "Quartermaster II", "desc": "+1 discard per turn", "cost": 2, "level": 6, "requires": ["discard_1"], "effect": "discards", "value": 1, "icon": "discard", "branch": "command", "pos": Vector2(110, -300)},
	"medic_1": {"title": "Field Medic I", "desc": "Repair 1 health each turn", "cost": 1, "level": 3, "requires": ["root"], "effect": "regen", "value": 1, "icon": "regen", "branch": "command", "pos": Vector2(0, -170)},
	"medic_2": {"title": "Field Medic II", "desc": "Repair 1 more health each turn", "cost": 2, "level": 7, "requires": ["medic_1"], "effect": "regen", "value": 1, "icon": "regen", "branch": "command", "pos": Vector2(0, -320)},
	"marshal_1": {"title": "Marshal's Decree", "desc": "Unlock the Attack Knight card", "cost": 3, "level": 8, "requires": ["tactician_2", "discard_2", "medic_2"], "effect": "card", "value": CardManager.CardType.Knight, "icon": "crown", "branch": "command", "pos": Vector2(0, -470)},
}
