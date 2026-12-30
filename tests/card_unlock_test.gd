extends "res://tests/game_test_base.gd"

# Step 12 of the plan: card skills put their card in the deck from the next round.
#   godot --headless --path . -s res://tests/card_unlock_test.gd

const ROUND_WON = 7

# Every card of the round, wherever it is
func all_cards() -> Array:
	var cards: Array = cm.draw_pile + cm.discard_pile + cm.player_hand.map(func(c): return int(c.card_type))
	cards.sort()
	return cards

func round_deck(number: int, extra: Array) -> Array:
	var cards: Array = load("res://resources/decks/round_%d.tres" % number).card_types()
	cards.append_array(extra)
	cards.sort()
	return cards

func win_and_go_on() -> void:
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)
	em.bag.clear()
	await secs(1.0)
	await press(KEY_K) # close the tree if it opened
	await press(KEY_SPACE)
	await wait_for_player_turn()
	await secs(1.0)

func run_tests() -> void:
	tower.level = 25
	tower.skill_points = 99

	print("-- one card")
	check(tower.unlock("might_1") and tower.unlock("might_3"), "Gunpowder learnt in round 1")
	check(all_cards() == round_deck(1, []), "this round's deck stays as it was")
	await win_and_go_on()
	check(all_cards() == round_deck(2, [C_CANNON]), "round 2 has one Cannonball more")

	print("-- every card skill")
	for id in ["might_2", "might_4", "might_6", "might_7", "might_8",
			"protection_1", "protection_2", "protection_3",
			"intellect_1", "intellect_2", "intellect_3", "intellect_4", "intellect_5", "intellect_6",
			"tactician_1", "tactician_2", "discard_1", "discard_2", "medic_1", "medic_2", "marshal_1"]:
		if not tower.unlock(id):
			check(false, "learns " + id)
	var unlocked := [C_CANNON, C_MINES, C_QUEEN, C_KING, C_MOAT, C_HALO, C_FOG, C_BISHOP, C_KNIGHT]
	await win_and_go_on()
	check(all_cards() == round_deck(3, unlocked), "round 3 has all nine")
	check(cm.player_hand.size() == 6, "dealt into the bigger hand")

	print("-- refunded")
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)
	em.bag.clear()
	await secs(1.0)
	check(gm.state == ROUND_WON and tower.refund("marshal_1"), "Marshal's Decree given back between rounds")
	unlocked.erase(C_KNIGHT)
	await press(KEY_K)
	await press(KEY_SPACE)
	await wait_for_player_turn()
	await secs(1.0)
	check(all_cards() == round_deck(4, unlocked), "and its card is gone from round 4")
