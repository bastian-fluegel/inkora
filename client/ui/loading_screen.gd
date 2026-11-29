class_name LoadingScreen
extends Control
## Ladebildschirm wie in Tuschtal: Papier, „Die Welt wird gemalt …“.
## Steht schon im ersten Bild, während Gelände und Pflanzen entstehen.

const LINES: PackedStringArray = [
	"Pinsel werden ausgewaschen",
	"Papier wird glattgestrichen",
	"Tusche wird angerieben",
]


func _ready() -> void:
	theme = InkoraTheme.get_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var paper := ColorRect.new()
	paper.color = InkoraTheme.PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override(&"separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var title := Label.new()
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override(&"font_size", 44)
	title.text = "Die Welt wird gemalt …"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var line := Label.new()
	line.theme_type_variation = &"Sub"
	line.add_theme_font_size_override(&"font_size", 17)
	line.text = LINES[randi() % LINES.size()]
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)


## Blendet den Ladebildschirm aus.
func finish() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)
