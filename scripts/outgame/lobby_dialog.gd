extends RefCounted

const UI = preload("res://scripts/outgame/page_ui.gd")
const DIALOG_NAME := "LobbyDialog"


static func _lobby(host: Control) -> Control:
	var fallback := host
	var node: Node = host
	while node != null:
		if node.is_in_group("outgame_lobby"):
			return node as Control
		if node is DialogLayer:
			fallback = node.get_parent() as Control
		node = node.get_parent()
	return fallback


static func show(host: Control, title: String, on_dismissed: Callable = Callable()) -> VBoxContainer:
	var parent := _lobby(host)
	var node: Node = host
	while node != null and node != parent:
		if node is DialogLayer:
			parent = node as Control
			break
		node = node.get_parent()
	# A modal opened by content inside another modal covers that modal. Reopening
	# from its original screen replaces the previous dialog at the same depth.
	var previous := parent.get_node_or_null(NodePath(DIALOG_NAME)) as DialogLayer
	if previous != null:
		previous.dismiss()
	var layer := DialogLayer.new()
	layer.name = DIALOG_NAME
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if host != parent:
		host.tree_exiting.connect(layer.origin_left, CONNECT_ONE_SHOT)
	if on_dismissed.is_valid():
		layer.tree_exited.connect(on_dismissed, CONNECT_ONE_SHOT)
	return layer.build(title)


static func close(host: Control) -> bool:
	var layer := _lobby(host).get_node_or_null(NodePath(DIALOG_NAME)) as DialogLayer
	if layer == null:
		return false
	while layer.has_node(NodePath(DIALOG_NAME)):
		layer = layer.get_node(NodePath(DIALOG_NAME)) as DialogLayer
	layer.dismiss()
	return true


class DialogLayer extends ColorRect:
	var panel: PanelContainer
	var scroll: ScrollContainer
	var content: VBoxContainer
	var close_button: Button
	var previous_focus: Control

	func build(title: String) -> VBoxContainer:
		color = Color(0.025, 0.12, 0.14, 0.68)
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 10
		previous_focus = get_viewport().gui_get_focus_owner()

		var center := CenterContainer.new()
		add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel = PanelContainer.new()
		center.add_child(panel)
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var style := UI.box(UI.PAPER, 22, UI.EDGE, 2)
		style.shadow_color = Color(0.0, 0.08, 0.09, 0.30)
		style.shadow_size = 10
		panel.add_theme_stylebox_override("panel", style)
		var margin := UI.padding(panel, 18, 16)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 12)
		margin.add_child(column)
		var header := HBoxContainer.new()
		column.add_child(header)
		UI.heading(header, title)
		close_button = UI.action(header, "닫기", dismiss)
		close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		close_button.custom_minimum_size = Vector2(80, 54)
		scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		column.add_child(scroll)
		content = VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 12)
		scroll.add_child(content)
		resized.connect(_fit)
		content.minimum_size_changed.connect(_fit)
		_fit()
		close_button.grab_focus()
		get_viewport().gui_focus_changed.connect(_keep_focus)
		return content

	func _fit() -> void:
		panel.custom_minimum_size.x = minf(620.0, size.x * 0.90)
		var max_height := maxf(40.0, size.y * 0.85 - 104.0)
		scroll.custom_minimum_size.y = clampf(content.get_combined_minimum_size().y, minf(76.0, max_height), max_height)

	func _keep_focus(focused: Control) -> void:
		if is_visible_in_tree() and not has_node(NodePath(DIALOG_NAME)) and focused != null and not is_ancestor_of(focused):
			close_button.grab_focus()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			accept_event()
			dismiss()
		elif event is InputEventScreenTouch and not event.pressed:
			accept_event()
			dismiss()

	func origin_left() -> void:
		hide()
		queue_free()

	func dismiss() -> void:
		hide()
		get_parent().remove_child(self)
		queue_free()
		if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
			previous_focus.grab_focus()
