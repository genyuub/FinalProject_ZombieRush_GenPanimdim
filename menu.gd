extends Control
## Main menu. All the nodes live in scenes/menu.tscn - open it in the editor (2D tab)
## to see and move them. This script wires the buttons and animates the fog,
## the logo, the PLAY button and the lightning.

const SETTINGS_SCENE := preload("res://scenes/ui/settings_popup.tscn")
const W := 960.0
const H := 540.0

@onready var background: Control = $Background
@onready var logo: Control = $Logo
@onready var play_btn: Button = $PlayButton
@onready var flash: ColorRect = $Flash
@onready var stats_label: Label = $StatsPlate/StatsLabel

var t := 0.0
var next_flash := 4.0
var popup_open := false
var fogs: Array = []


func _ready() -> void:
    theme = Global.ui_theme()
    Global.play_music("menu", 1.0)
    stats_label.text = "BEST %d m     COINS %d" % [Global.best, Global.coins]
    for n in get_children():
        if String(n.name).begins_with("Fog"):
            fogs.append({
                "node": n, "x": (n as Control).position.x,
                "speed": float(n.get_meta("speed", 0.3)),
                "phase": float(n.get_meta("phase", 0.0)),
                "amp": float(n.get_meta("amp", 80.0))})
    _wire($PlayButton, _play)
    _wire($ShopButton, _shop)
    _wire($MissionsButton, _missions)
    _wire($SettingsButton, _open_settings)
    _wire($QuitButton, _quit)


func _wire(b: Button, cb: Callable) -> void:
    b.pressed.connect(func(): Global.play_sfx("click"))
    b.pressed.connect(cb)


# ============================================================
#  Animation
# ============================================================
func _process(delta: float) -> void:
    t += delta
    background.position.x = -W * 0.04 + sin(t * 0.15) * W * 0.03
    background.position.y = -H * 0.04 + sin(t * 0.11) * H * 0.015
    for f in fogs:
        (f["node"] as Control).position.x = float(f["x"]) + sin(t * float(f["speed"]) + float(f["phase"])) * float(f["amp"])
    logo.scale = Vector2.ONE * (1.0 + 0.012 * sin(t * 2.0))
    logo.modulate = Color.WHITE * (0.92 + 0.08 * sin(t * 3.0))
    logo.modulate.a = 1.0
    play_btn.scale = Vector2.ONE * (1.0 + 0.03 * sin(t * 3.0))
    if t >= next_flash:
        next_flash = t + randf_range(6.0, 12.0)
        _lightning()


func _lightning() -> void:
    var tw := create_tween()
    tw.tween_property(flash, "color:a", 0.35, 0.05)
    tw.tween_property(flash, "color:a", 0.0, 0.12)
    tw.tween_property(flash, "color:a", 0.22, 0.05)
    tw.tween_property(flash, "color:a", 0.0, 0.4)


# ============================================================
#  Actions
# ============================================================
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if popup_open:
            return
        if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
            _play()


func _play() -> void:
    Global.goto("res://scenes/game.tscn")


func _missions() -> void:
    Global.goto("res://scenes/achievements.tscn")


func _shop() -> void:
    Global.goto("res://scenes/shop.tscn")


func _quit() -> void:
    Global.save_game()
    get_tree().quit()


func _open_settings() -> void:
    var p := SETTINGS_SCENE.instantiate()
    popup_open = true
    p.closed.connect(func(): popup_open = false)
    add_child(p)
