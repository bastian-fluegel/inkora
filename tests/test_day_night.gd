extends TestCase
## Tag und Nacht (ADR-011): Uhr, Lichtkurve, Sonnenstand.


func test_hour_of_day_wraps() -> void:
	check(is_equal_approx(WorldClock.hour_of_day(0.0), 8.0), "Tag 1 beginnt um 8 Uhr")
	check(is_equal_approx(WorldClock.hour_of_day(17.5), 1.5), "über Mitternacht weiter")


func test_curve_hits_its_keys_and_blends_between() -> void:
	var noon: Dictionary = DayNightCurve.sample(12.0)
	check(is_equal_approx(noon["light_energy"], 0.5), "mittags volles Tageslicht")
	check(noon["paper_light"] == Color(1, 1, 1), "mittags ist das Papier unverändert")
	var night: Dictionary = DayNightCurve.sample(2.0)
	check(night["light_energy"] < 0.3, "nachts nur Mondlicht")
	check((night["paper_light"] as Color).v < 0.6, "nachts ist das Papier gedämpft")
	check(DayNightCurve.sample(24.0) == DayNightCurve.sample(0.0), "Mitternacht schließt nahtlos")
	var dusk: Dictionary = DayNightCurve.sample(18.3)
	check((dusk["sky_horizon"] as Color).r > (dusk["sky_horizon"] as Color).b, "Abendrot am Horizont")


func test_night_stays_readable() -> void:
	for hour: float in [0.0, 2.0, 3.0, 23.0]:
		var light: Dictionary = DayNightCurve.sample(hour)
		check(float(light["ambient_energy"]) >= 0.3, "Umgebungslicht um %.0f Uhr reicht zum Sehen" % hour)


func test_sun_path() -> void:
	check(DayNightCurve.sun_direction(6.0).x > 0.9 and absf(DayNightCurve.sun_direction(6.0).y) < 0.05, "Aufgang im Osten")
	check(DayNightCurve.sun_direction(12.0).y > 0.8, "mittags hoch")
	check(DayNightCurve.sun_direction(18.0).x < -0.9, "Untergang im Westen")
	check(DayNightCurve.light_direction(0.0).y >= 0.24, "nachts kommt Mondlicht von oben")
