extends Node
## The root scene of the whole game (the project's main scene).
## It shows one screen at a time - menu, game, shop or missions - inside the "Screen"
## node and fades the black "Fade" rectangle in and out between them.
## Everything else calls Global.goto("res://scenes/....tscn"), which asks this scene
## to switch screens.

const START_SCREEN := "res://scenes/menu.tscn"
const FADE_TIME := 0.25

@onready var screen_holder: Node = $Screen
@onready var fade: ColorRect = $Transition/Fade

var current: Node = null
var busy := false


func _ready() -> void:
    Global.main = self
    fade.color.a = 1.0
    show_screen(START_SCREEN)


func show_screen(path: String) -> void:
    if busy:
        return
    busy = true
    if current != null:
        var out := create_tween()
        out.tween_property(fade, "color:a", 1.0, FADE_TIME)
        await out.finished
    _swap(path)
    var back := create_tween()
    back.tween_property(fade, "color:a", 0.0, FADE_TIME)
    await back.finished
    busy = false


func _swap(path: String) -> void:
    if current != null:
        screen_holder.remove_child(current)
        current.queue_free()
        current = null
    var packed := load(path) as PackedScene
    current = packed.instantiate()
    screen_holder.add_child(current)
