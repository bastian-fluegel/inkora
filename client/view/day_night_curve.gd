class_name DayNightCurve
extends RefCounted
## Lichtkurve über einen Tag (ADR-011): Stützpunkte von Mitternacht bis
## Mitternacht, dazwischen wird linear gemischt. Reine Rechnung, ohne Szene,
## damit sie sich testen lässt.
##
## Jeder Stützpunkt: Stunde, Lichtfarbe, Lichtstärke, Umgebungsfarbe,
## Umgebungsstärke, Himmel oben, Himmel am Horizont, Papierlicht.

const KEYS: Array = [
	# Nacht: Mondlicht, Indigo statt Schwarz (lesbar bleiben).
	[0.0, Color(0.55, 0.62, 0.85), 0.2, Color(0.32, 0.38, 0.58), 0.4, Color(0.10, 0.13, 0.25), Color(0.24, 0.26, 0.38), Color(0.40, 0.42, 0.55)],
	[4.5, Color(0.55, 0.62, 0.85), 0.2, Color(0.32, 0.38, 0.58), 0.4, Color(0.12, 0.15, 0.28), Color(0.28, 0.28, 0.40), Color(0.42, 0.43, 0.56)],
	# Morgengrauen: rosa Horizont.
	[5.8, Color(0.75, 0.66, 0.78), 0.22, Color(0.45, 0.45, 0.60), 0.38, Color(0.30, 0.33, 0.50), Color(0.82, 0.62, 0.58), Color(0.68, 0.62, 0.66)],
	# Morgen: warmes, flaches Licht.
	[7.5, Color(1.0, 0.82, 0.62), 0.45, Color(0.55, 0.60, 0.72), 0.35, Color(0.55, 0.64, 0.78), Color(0.96, 0.84, 0.70), Color(0.97, 0.91, 0.84)],
	# Tag (wie bisher).
	[10.0, Color(1.0, 0.96, 0.88), 0.5, Color(0.55, 0.62, 0.75), 0.35, Color(0.62, 0.69, 0.79), Color(0.937, 0.902, 0.824), Color(1.0, 1.0, 1.0)],
	[16.0, Color(1.0, 0.95, 0.85), 0.5, Color(0.55, 0.62, 0.75), 0.35, Color(0.62, 0.69, 0.79), Color(0.937, 0.902, 0.824), Color(1.0, 1.0, 1.0)],
	# Abendrot.
	[18.3, Color(1.0, 0.72, 0.56), 0.38, Color(0.55, 0.50, 0.62), 0.34, Color(0.45, 0.42, 0.62), Color(0.98, 0.68, 0.55), Color(0.95, 0.80, 0.72)],
	# Abend: es wird blau.
	[20.3, Color(0.55, 0.60, 0.85), 0.2, Color(0.34, 0.38, 0.58), 0.4, Color(0.16, 0.18, 0.33), Color(0.38, 0.35, 0.48), Color(0.48, 0.48, 0.60)],
	[24.0, Color(0.55, 0.62, 0.85), 0.2, Color(0.32, 0.38, 0.58), 0.4, Color(0.10, 0.13, 0.25), Color(0.24, 0.26, 0.38), Color(0.40, 0.42, 0.55)],
]


## Alle Lichtwerte zur Stunde 0–24 als Dictionary.
static func sample(hour: float) -> Dictionary:
	var h: float = fposmod(hour, 24.0)
	var index: int = 0
	while index < KEYS.size() - 2 and h >= float(KEYS[index + 1][0]):
		index += 1
	var a: Array = KEYS[index]
	var b: Array = KEYS[index + 1]
	var t: float = clampf((h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
	return {
		"light_color": (a[1] as Color).lerp(b[1], t),
		"light_energy": lerpf(a[2], b[2], t),
		"ambient_color": (a[3] as Color).lerp(b[3], t),
		"ambient_energy": lerpf(a[4], b[4], t),
		"sky_top": (a[5] as Color).lerp(b[5], t),
		"sky_horizon": (a[6] as Color).lerp(b[6], t),
		"paper_light": (a[7] as Color).lerp(b[7], t),
	}


## Richtung zur Sonne (Einheitsvektor). Aufgang 6 Uhr im Osten (+x),
## Mittag am höchsten (etwa 55°), Untergang 18 Uhr im Westen (−x).
static func sun_direction(hour: float) -> Vector3:
	var angle: float = (fposmod(hour, 24.0) - 6.0) / 12.0 * PI
	return Vector3(cos(angle), sin(angle) * 0.85, 0.35).normalized()


## Woher das Licht kommt: tagsüber die Sonne, nachts der Mond aus der
## Gegenrichtung, immer mindestens etwas über dem Horizont.
static func light_direction(hour: float) -> Vector3:
	var sun: Vector3 = sun_direction(hour)
	if sun.y > 0.05:
		return sun
	var moon := Vector3(-sun.x, maxf(-sun.y, 0.25), -sun.z)
	return moon.normalized()
