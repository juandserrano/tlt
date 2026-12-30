extends "res://tests/game_test_base.gd"

# Step 3 of the plan: finite deck, discard pile, two actions and one discard per turn.
#   godot --headless --path . -s res://tests/deck_test.gd

func composition(types: Array) -> Dictionary:
	var counts := {}
	for type in types:
		counts[type] = counts.get(type, 0) + 1
	return counts

func hand_types() -> Array:
	return cm.player_hand.map(func(c): return int(c.card_type))

func everything() -> Array:
	return cm.draw_pile + cm.discard_pile + hand_types()

func play_on(card, enemy) -> void:
	await click_card(card)
	await click_enemy(enemy)
	await secs(1.2)

func run_tests() -> void:
	print("-- deck contents")
	var expected := {
		1: {C_PAWN: 5, C_BISHOP: 3, C_HALO: 1, C_CANNON: 1, C_MOAT: 1},
		2: {C_PAWN: 5, C_KNIGHT: 3, C_BISHOP: 3},
		3: {C_PAWN: 5, C_KNIGHT: 3, C_BISHOP: 3, C_QUEEN: 2},
		4: {C_PAWN: 5, C_KNIGHT: 3, C_BISHOP: 3, C_QUEEN: 2, C_KING: 2, C_FOG: 1},
	}
	for n in expected:
		var types = load("res://resources/decks/round_%d.tres" % n).card_types()
		check(composition(types) == expected[n], "round %d deck" % n)
	var full: Dictionary = composition(cm.deck.card_types())
	check(cm.player_hand.size() == 5, "the opening hand has 5 cards")
	check(composition(everything()) == full, "hand and deck add up to the whole deck")

	print("-- actions")
	await clear_board()
	var pawns := []
	for q in [4, 5, 6]:
		pawns.append(await place_enemy(PAWN, q, 0))
	var cards := []
	for i in 3:
		cards.append(await give_card(C_PAWN))
	await play_on(cards[0], pawns[0])
	await play_on(cards[1], pawns[1])
	check(cm.actions_used == 2 and hud.actions_label.text == "Actions: 0/2", "two cards use both actions")
	await play_on(cards[2], pawns[2])
	check(in_hand(cards[2]) and not dead(pawns[2]), "a third card does nothing")
	check(hud.message_label.text == "No actions left!", "and says why")
	cm.clear_selection()
	var mines = await give_card(C_MINES)
	await click_card(mines)
	await click(mines.get_node("SpecialAttackButton").get_global_rect().get_center())
	check(in_hand(mines), "special cards need an action too")
	cm.clear_selection()

	print("-- fog costs no action, the hand refills")
	await clear_board()
	await give_card(C_FOG)
	await end_turn()
	await secs(1.0)
	check(cm.actions_used == 0, "playing the fog used no action")
	check(get_nodes_in_group("fog").size() == 1, "set-up: the fog was played")
	check(cm.player_hand.size() == 5, "the hand is full again on the next turn")
	check(not InputMap.has_action("Draw"), "there is no manual draw any more")

	print("-- one discard per turn")
	var first = cm.player_hand[0]
	var second = cm.player_hand[1]
	var gone: int = first.card_type
	var before: int = cm.draw_pile.size() + cm.discard_pile.size()
	await click_card(first, MOUSE_BUTTON_RIGHT)
	await click_card(second, MOUSE_BUTTON_RIGHT)
	check(cm.cards_for_discard == [first], "only one card can be marked")
	await click(hud.discard_button.get_global_rect().get_center())
	await secs(1.0)
	check(not in_hand(first) and cm.player_hand.size() == 5, "clicking the pile discards and replaces it")
	check(cm.draw_pile.size() + cm.discard_pile.size() == before, "one card left the deck and one reached the discard pile")
	check(cm.discard_pile.has(gone) or cm.draw_pile.has(gone), "the discarded card is not lost")
	await click_card(second, MOUSE_BUTTON_RIGHT)
	check(cm.cards_for_discard.is_empty(), "no second discard in the same turn")

	print("-- P key, and no discard after playing")
	await end_turn()
	await secs(1.0)
	var third = cm.player_hand[0]
	if third.card_resource.is_autoplay: third = cm.player_hand[1]
	await click_card(third, MOUSE_BUTTON_RIGHT)
	await press(KEY_P)
	await secs(1.0)
	check(not in_hand(third), "P discards the marked card")
	await end_turn()
	await secs(1.0)
	await clear_board()
	var pawn = await place_enemy(PAWN, 4, 0)
	var attack = await give_card(C_PAWN)
	var keep = await give_card(C_BISHOP)
	await play_on(attack, pawn)
	await click_card(keep, MOUSE_BUTTON_RIGHT)
	check(cm.cards_for_discard.is_empty(), "no discard after playing a card")

	print("-- reshuffle")
	await clear_board()
	cm.draw_pile.clear()
	cm.discard_pile.assign(cm.deck.card_types())
	await cm.fill_hand()
	check(cm.player_hand.size() == 5 and cm.discard_pile.is_empty(), "an empty deck takes the discard pile back")
	check(composition(everything()) == full, "and no card is lost or added")
