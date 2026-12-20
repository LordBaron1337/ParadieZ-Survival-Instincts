extends CanvasLayer

# Esc menu: pauses the world, frees the cursor. Runs while the tree is paused (process_mode = Always).

const MENU_SCENE := "res://Scenes/main_menu.tscn"

@onready var root: Control = %Root
@onready var margin: MarginContainer = %Margin
@onready var subtitle: Label = %Subtitle
@onready var btn_resume: Button = %BtnResume
@onready var btn_menu: Button = %BtnMenu
@onready var btn_quit: Button = %BtnQuit


func _ready() -> void:
	root.visible = false
	btn_resume.pressed.connect(close)
	btn_menu.pressed.connect(_on_menu_pressed)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if root.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	subtitle.text = "Take a breath, %s. Nothing moves until you do." % GameSettings.player_name
	root.visible = true
	root.modulate.a = 0.0
	# Slide via the margin constant, not position: moving an anchored container freezes its size.
	var slide := func(v: int) -> void: margin.add_theme_constant_override("margin_left", v)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(root, "modulate:a", 1.0, 0.18)
	t.tween_method(slide, 56, 88, 0.26)
	btn_resume.grab_focus()


func close() -> void:
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
