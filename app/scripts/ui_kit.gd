class_name UIKit
extends RefCounted
## Small helpers for building the side-panel UI in code.

const LABEL_W := 108


static func header(parent: Control, text: String) -> Label:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	parent.add_child(spacer)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.96, 0.78, 0.45))
	parent.add_child(l)
	parent.add_child(HSeparator.new())
	return l


static func note(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	l.add_theme_font_size_override("font_size", 12)
	parent.add_child(l)
	return l


static func row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	parent.add_child(r)
	return r


static func _label(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = LABEL_W
	l.clip_text = true
	parent.add_child(l)
	return l


static func button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Slider + typed-in number box, kept in sync. `cb` receives the float value.
static func slider(parent: Control, text: String, min_v: float, max_v: float, step: float,
		value: float, cb: Callable) -> HSlider:
	var r := row(parent)
	_label(r, text)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.allow_greater = true
	s.allow_lesser = true
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = value
	var sp := SpinBox.new()
	sp.min_value = min_v
	sp.max_value = max_v
	sp.step = step
	sp.allow_greater = true
	sp.allow_lesser = true
	sp.custom_minimum_size.x = 86
	sp.value = value
	sp.select_all_on_focus = true
	r.add_child(s)
	r.add_child(sp)
	s.set_meta("spin", sp)
	s.drag_started.connect(func() -> void: s.set_meta("dragging", true))
	s.drag_ended.connect(func(_changed: bool) -> void: s.set_meta("dragging", false))
	s.value_changed.connect(func(v: float) -> void:
		sp.set_value_no_signal(v)
		cb.call(v))
	sp.value_changed.connect(func(v: float) -> void:
		s.value = v)
	return s


static func set_slider(s: HSlider, v: float) -> void:
	if s.get_meta("dragging", false):
		return   # the user has hold of it: playback mustn't pull it away
	s.set_value_no_signal(v)
	var sp: SpinBox = s.get_meta("spin")
	sp.set_value_no_signal(v)


static func check(parent: Control, text: String, value: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(cb)
	parent.add_child(c)
	return c


static func color(parent: Control, text: String, value: Color, cb: Callable) -> ColorPickerButton:
	var r := row(parent)
	_label(r, text)
	var c := ColorPickerButton.new()
	c.color = value
	c.custom_minimum_size = Vector2(60, 26)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.color_changed.connect(cb)
	r.add_child(c)
	return c


static func option(parent: Control, text: String, items: Array, index: int, cb: Callable) -> OptionButton:
	var r := row(parent)
	if text != "":
		_label(r, text)
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.select(index)
	o.item_selected.connect(cb)
	r.add_child(o)
	return o


static func clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()
