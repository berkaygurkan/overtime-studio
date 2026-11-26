class_name KartDugme
extends Control
## Yalnız bildirim modunda kartın sağ üstündeki küçük "⌂ plazaya dön" düğmesi.
## Kart penceresi tamamen tıklama geçirir; bu düğme ayrı, küçük bir Window'dur (odak almaz ama tıklanır).

const W := 28
const H := 22

var app: Node
var hover := false

func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = Dil.t("Plaza moduna dön")

func _ready() -> void:
	mouse_entered.connect(func(): hover = true; queue_redraw())
	mouse_exited.connect(func(): hover = false; queue_redraw())

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		tikla()

func tikla() -> void:
	if app != null:
		app.mod_uygula.call_deferred("plaza")

func _draw() -> void:
	var bg := Color("34406a") if hover else Yazi.KOYU
	Yazi.kutu(self, Rect2(1, 1, W - 2, H - 2), bg, 8.0, Color("9fb4ff") if hover else Color(1, 1, 1, 0.5), 1.5)
	Yazi.ikon(self, "ev", Vector2(W * 0.5, H * 0.5 + 0.5), 5.2, Color.WHITE, bg)
