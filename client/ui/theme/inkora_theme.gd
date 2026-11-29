class_name InkoraTheme
extends RefCounted
## Gemeinsames Aussehen aller Oberflächen, nach dem Vorbild von Tuschtal:
## Papier, Tusche, Indigo und Ocker, handgezeichnet wirkende Ränder (vier
## verschiedene Eckradien), Caveat für Überschriften und große Knöpfe,
## Patrick Hand für alles andere.
##
## Typ-Varianten (theme_type_variation):
##   Button:         MainButton (groß, Ocker, Caveat), HudButton (klein, fürs HUD)
##   Label:          Title, Heading, Sub, KeyCap, HudText (mit Papier-Umriss), Count
##   PanelContainer: Card (Fenster), HudCard (Uhr), Toast (Kurzmeldung)
##   ProgressBar:    StatBar (Werte oben links)

const PAPER: Color = Color("efe6d2")
const INK: Color = Color("2b2622")
const INK_SOFT: Color = Color("5a4f45")
const INDIGO: Color = Color("3f5f8a")
const INDIGO_DARK: Color = Color("24405f")
const OCHRE: Color = Color("efd29b")
const CARD: Color = Color(0.973, 0.949, 0.894, 0.92)      # Karte über der Welt
const SHEET: Color = Color("f6efdf")                      # Fenster
const SELECTED: Color = Color("dbe4ee")
const WARN: Color = Color("9c3b2a")
const WARN_BORDER: Color = Color("c0583f")
const WARN_FILL: Color = Color(0.941, 0.745, 0.667, 0.9)
const DIM: Color = Color(0.169, 0.149, 0.133, 0.3)        # Abdunklung hinter Fenstern

## Schriften werden bei Bedarf geladen statt per preload-Konstante: Konstanten
## gibt Godot erst nach dem Grafik-Server frei, das ergibt Warnungen beim Beenden.
const BODY_FONT_PATH: String = "res://client/ui/fonts/PatrickHand-Regular.ttf"
const HAND_FONT_PATH: String = "res://client/ui/fonts/Caveat-Variable.ttf"

static var _theme: Theme
static var _hand_font: FontVariation
static var _body_font: FontFile


## Gibt Theme und Schrift frei (beim Beenden), damit Godot keine
## Speicher-Warnungen für statisch gehaltene Ressourcen meldet.
static func release() -> void:
	_theme = null
	_hand_font = null
	_body_font = null


## Patrick Hand für Fließtext.
static func body_font() -> FontFile:
	if _body_font == null:
		_body_font = load(BODY_FONT_PATH) as FontFile
	return _body_font


## Caveat in Stärke 600 (wie in Tuschtal).
static func hand_font() -> FontVariation:
	if _hand_font == null:
		_hand_font = FontVariation.new()
		_hand_font.base_font = load(HAND_FONT_PATH) as FontFile
		var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		_hand_font.variation_opentype = {tag: 600}
	return _hand_font


## Handgezeichnet wirkender Rahmen: vier verschiedene Eckradien.
static func hand_box(fill: Color, border: Color = INK, border_width: int = 2,
		margin_h: float = 14.0, margin_v: float = 6.0, scale: float = 1.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.corner_radius_top_left = roundi(16 * scale)
	box.corner_radius_top_right = roundi(13 * scale)
	box.corner_radius_bottom_right = roundi(18 * scale)
	box.corner_radius_bottom_left = roundi(12 * scale)
	box.corner_detail = 6
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	return box


## Das Theme für alle Oberflächen (einmal gebaut, dann wiederverwendet).
static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func _build() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = 18

	# --- Knöpfe -------------------------------------------------------------
	_button_styles(theme, &"Button", CARD, 18, body_font(), 48.0, 14.0)
	theme.set_type_variation(&"MainButton", &"Button")
	_button_styles(theme, &"MainButton", OCHRE, 28, hand_font(), 58.0, 26.0, 2)
	theme.set_type_variation(&"HudButton", &"Button")
	_button_styles(theme, &"HudButton", CARD, 16, body_font(), 40.0, 10.0)

	# --- Schrift ------------------------------------------------------------
	theme.set_color(&"font_color", &"Label", INK)
	theme.set_type_variation(&"Title", &"Label")
	theme.set_font(&"font", &"Title", hand_font())
	theme.set_font_size(&"font_size", &"Title", 40)
	theme.set_type_variation(&"Heading", &"Label")
	theme.set_font(&"font", &"Heading", hand_font())
	theme.set_font_size(&"font_size", &"Heading", 26)
	theme.set_type_variation(&"Sub", &"Label")
	theme.set_font_size(&"font_size", &"Sub", 15)
	theme.set_color(&"font_color", &"Sub", INK_SOFT)
	theme.set_type_variation(&"Count", &"Label")
	theme.set_font(&"font", &"Count", hand_font())
	theme.set_font_size(&"font_size", &"Count", 24)
	theme.set_color(&"font_color", &"Count", INDIGO)
	# Text direkt über der Welt: Papier-Umriss für die Lesbarkeit.
	theme.set_type_variation(&"HudText", &"Label")
	theme.set_font_size(&"font_size", &"HudText", 16)
	theme.set_color(&"font_outline_color", &"HudText", Color(PAPER, 0.85))
	theme.set_constant(&"outline_size", &"HudText", 5)
	# Tasten-Hinweis wie eine kleine Taste.
	theme.set_type_variation(&"KeyCap", &"Label")
	theme.set_font_size(&"font_size", &"KeyCap", 13)
	theme.set_color(&"font_color", &"KeyCap", INK_SOFT)
	var key_box := StyleBoxFlat.new()
	key_box.bg_color = Color(1, 1, 1, 0.4)
	key_box.border_color = INK_SOFT
	key_box.set_border_width_all(1)
	key_box.border_width_bottom = 2
	key_box.set_corner_radius_all(5)
	key_box.content_margin_left = 5
	key_box.content_margin_right = 5
	key_box.content_margin_top = 0
	key_box.content_margin_bottom = 1
	theme.set_stylebox(&"normal", &"KeyCap", key_box)

	# --- Flächen ------------------------------------------------------------
	theme.set_type_variation(&"Card", &"PanelContainer")
	theme.set_stylebox(&"panel", &"Card", hand_box(SHEET, INK, 2, 22.0, 20.0, 1.25))
	theme.set_type_variation(&"HudCard", &"PanelContainer")
	theme.set_stylebox(&"panel", &"HudCard", hand_box(CARD, INK, 2, 10.0, 2.0, 0.75))
	theme.set_type_variation(&"Toast", &"PanelContainer")
	theme.set_stylebox(&"panel", &"Toast", hand_box(CARD, INK, 2, 16.0, 8.0))

	# --- Werte-Balken -------------------------------------------------------
	theme.set_type_variation(&"StatBar", &"ProgressBar")
	theme.set_stylebox(&"background", &"StatBar", hand_box(Color(CARD, 0.85), INK, 2, 0.0, 0.0, 0.5))
	theme.set_stylebox(&"fill", &"StatBar", hand_box(OCHRE, Color(0, 0, 0, 0), 0, 0.0, 0.0, 0.5))
	theme.set_constant(&"outline_size", &"StatBar", 0)

	# --- Regler -------------------------------------------------------------
	theme.set_stylebox(&"slider", &"HSlider", hand_box(OCHRE, INK, 2, 0.0, 4.0, 0.4))
	theme.set_stylebox(&"grabber_area", &"HSlider", hand_box(INDIGO, INK, 0, 0.0, 4.0, 0.4))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", hand_box(INDIGO, INK, 0, 0.0, 4.0, 0.4))
	# --- Bildlaufleiste: schmaler Tusche-Strich --------------------------------
	var track := StyleBoxEmpty.new()
	var grabber: StyleBoxFlat = hand_box(Color(INK_SOFT, 0.55), Color(0, 0, 0, 0), 0, 3.0, 0.0, 0.3)
	var grabber_hot: StyleBoxFlat = hand_box(Color(INDIGO, 0.8), Color(0, 0, 0, 0), 0, 3.0, 0.0, 0.3)
	theme.set_stylebox(&"scroll", &"VScrollBar", track)
	theme.set_stylebox(&"grabber", &"VScrollBar", grabber)
	theme.set_stylebox(&"grabber_highlight", &"VScrollBar", grabber_hot)
	theme.set_stylebox(&"grabber_pressed", &"VScrollBar", grabber_hot)
	return theme


static func _button_styles(theme: Theme, type: StringName, fill: Color, font_size: int, font: Font,
		height: float, margin_h: float, border_width: int = 2) -> void:
	var margin_v: float = maxf((height - font_size * 1.35) * 0.5, 4.0)
	theme.set_stylebox(&"normal", type, hand_box(fill, INK, border_width, margin_h, margin_v))
	theme.set_stylebox(&"hover", type, hand_box(fill.lerp(OCHRE, 0.45), INK, border_width, margin_h, margin_v))
	theme.set_stylebox(&"pressed", type, hand_box(SELECTED, INDIGO, border_width, margin_h, margin_v))
	theme.set_stylebox(&"disabled", type, hand_box(Color(fill, fill.a * 0.5), Color(INK, 0.4), border_width, margin_h, margin_v))
	var focus := hand_box(Color(0, 0, 0, 0), INDIGO, 3, margin_h, margin_v)
	focus.expand_margin_left = 2
	focus.expand_margin_right = 2
	focus.expand_margin_top = 2
	focus.expand_margin_bottom = 2
	theme.set_stylebox(&"focus", type, focus)
	theme.set_font(&"font", type, font)
	theme.set_font_size(&"font_size", type, font_size)
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		theme.set_color(color_name, type, INK if color_name != &"font_pressed_color" else INDIGO_DARK)
	theme.set_color(&"font_disabled_color", type, Color(INK, 0.45))
	theme.set_constant(&"h_separation", type, 8)
