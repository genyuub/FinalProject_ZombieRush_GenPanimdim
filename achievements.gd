extends Control
## Missions screen: lifetime goals that pay out coins. Same look as the main menu.

@onready var content: VBoxContainer = $Margin/Outer/Panel/Scroll/Content
@onready var coins_label: Label = $Margin/Outer/CoinsLabel


func _ready() -> void:
    theme = Global.ui_theme()
    var back: Button = $Margin/Outer/BackButton
    back.pressed.connect(func(): Global.play_sfx("click"))
    back.pressed.connect(_back)
    _refresh()


func _refresh() -> void:
    for c in content.get_children():
        content.remove_child(c)
        c.queue_free()
    coins_label.text = "Coins: %d" % Global.coins

    for a in Global.ACHIEVEMENTS:
        var id: String = a["id"]
        var goal: int = a["goal"]
        var have := Global.stat_value(a["stat"])
        var done := have >= goal
        var is_claimed := Global.claimed.has(id)

        var card := PanelContainer.new()
        card.add_theme_stylebox_override("panel", Global.card_style())
        content.add_child(card)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 10)
        card.add_child(row)

        var info := VBoxContainer.new()
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        Global.make_label(a["label"], 20, info, Color("f1ead2"), HORIZONTAL_ALIGNMENT_LEFT)
        var bar := ProgressBar.new()
        bar.min_value = 0
        bar.max_value = goal
        bar.value = mini(have, goal)
        bar.show_percentage = false
        bar.custom_minimum_size = Vector2(0, 14)
        info.add_child(bar)
        Global.make_label("%d / %d     Reward: %d coins" % [mini(have, goal), goal, a["reward"]], 14, info, Color("aebdb8"), HORIZONTAL_ALIGNMENT_LEFT)

        var btn: Button
        if is_claimed:
            btn = Global.make_button("Claimed", row, Callable(), Vector2(150, 50))
            btn.disabled = true
        elif done:
            btn = Global.make_button("Claim", row, _claim.bind(id), Vector2(150, 50))
        else:
            btn = Global.make_button("In progress", row, Callable(), Vector2(150, 50))
            btn.disabled = true


func _claim(id: String) -> void:
    if Global.claimed.has(id):
        return
    for a in Global.ACHIEVEMENTS:
        if a["id"] == id:
            Global.coins += int(a["reward"])
            Global.claimed.append(id)
            break
    Global.save_game()
    Global.play_sfx("buy")
    _refresh()


func _back() -> void:
    Global.goto("res://scenes/menu.tscn")
