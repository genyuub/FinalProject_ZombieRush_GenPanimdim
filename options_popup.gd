extends Control
## Settings screen (volume, fullscreen, shake, vibration, view). The nodes live in
## scenes/ui/settings_popup.tscn - open it in the editor to move or restyle them.

signal closed

@onready var music_slider: HSlider = $Center/Panel/VBox/MusicRow/Slider
@onready var sfx_slider: HSlider = $Center/Panel/VBox/SfxRow/Slider
@onready var fullscreen_check: CheckButton = $Center/Panel/VBox/FullscreenCheck
@onready var shake_check: CheckButton = $Center/Panel/VBox/ShakeCheck
@onready var vibrate_check: CheckButton = $Center/Panel/VBox/VibrateCheck
@onready var flat_check: CheckButton = $Center/Panel/VBox/FlatCheck
@onready var back_button: Button = $Center/Panel/VBox/BackButton


func _ready() -> void:
    theme = Global.ui_theme()
    music_slider.value = Global.music_volume
    sfx_slider.value = Global.sfx_volume
    fullscreen_check.button_pressed = Global.fullscreen
    shake_check.button_pressed = Global.shake
    vibrate_check.button_pressed = Global.vibrate
    flat_check.button_pressed = Global.flat_view
    music_slider.value_changed.connect(_set_music)
    sfx_slider.value_changed.connect(_set_sfx)
    fullscreen_check.toggled.connect(_set_fullscreen)
    shake_check.toggled.connect(_set_shake)
    vibrate_check.toggled.connect(_set_vibrate)
    flat_check.toggled.connect(_set_flat)
    back_button.pressed.connect(func(): Global.play_sfx("click"))
    back_button.pressed.connect(_close)


func _set_music(v: float) -> void:
    Global.music_volume = v
    Global.apply_volume()


func _set_sfx(v: float) -> void:
    Global.sfx_volume = v
    Global.play_sfx("coin")


func _set_fullscreen(on: bool) -> void:
    Global.fullscreen = on
    Global.apply_display()


func _set_shake(on: bool) -> void:
    Global.shake = on


func _set_flat(on: bool) -> void:
    Global.flat_view = on   # takes effect on the next run


func _set_vibrate(on: bool) -> void:
    Global.vibrate = on


func _close() -> void:
    Global.save_game()
    closed.emit()
    queue_free()
