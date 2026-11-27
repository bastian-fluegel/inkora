extends TestCase
## Fokus (was im Blick liegt) und Reichweite.

const EYE := Vector3(0.0, 1.6, 0.0)
const FORWARD := Vector3(0.0, 0.0, -1.0)


func test_focus_picks_item_on_the_line_of_sight() -> void:
	var candidates: Array = [{"id": "a", "position": Vector3(0.0, 1.5, -2.0)}]
	check(Interaction.pick_focus(EYE, FORWARD, candidates) == "a", "Gegenstand vor dem Auge im Fokus")


func test_focus_ignores_items_behind_beside_or_too_far() -> void:
	var candidates: Array = [
		{"id": "behind", "position": Vector3(0.0, 1.6, 1.0)},
		{"id": "beside", "position": Vector3(1.0, 1.6, -1.5)},
		{"id": "far", "position": Vector3(0.0, 1.6, -5.0)},
	]
	check(Interaction.pick_focus(EYE, FORWARD, candidates) == "", "nichts davon im Fokus")


func test_focus_prefers_the_nearest() -> void:
	var candidates: Array = [
		{"id": "back", "position": Vector3(0.0, 1.6, -2.2)},
		{"id": "front", "position": Vector3(0.1, 1.6, -1.0)},
	]
	check(Interaction.pick_focus(EYE, FORWARD, candidates) == "front", "der nähere gewinnt")


func test_server_reach_has_tolerance() -> void:
	check(Interaction.in_reach(EYE, EYE + Vector3(0.0, 0.0, -2.9)), "knapp über REACH noch erlaubt")
	check(not Interaction.in_reach(EYE, EYE + Vector3(0.0, 0.0, -3.1)), "weiter weg nicht")
