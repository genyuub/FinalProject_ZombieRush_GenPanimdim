extends Control
## Shop: heroes + power-up upgrades. Same look as the main menu.

# size of the Select / Buy / Selected buttons next to each hero - change this to resize them
const CHAR_BUTTON_SIZE := Vector2(200, 76)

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

    # ---- characters ----
    Global.make_label("Characters", 26, content, Color("9be564"), HORIZONTAL_ALIGNMENT_LEFT)
    for i in Global.CHARACTERS.size():
        var ch: Dictionary = Global.CHARACTERS[i]
        var row := _make_row()
        # shop picture: the character's full-body portrait if there is one, else the idle sprite.
        # (only the shop uses these - the in-game animations are unchanged)
        var face_path := "res://assets/ui/portraits/%s.png" % str(ch["sprite"])
        var fr := Global.frames("chars/" + str(ch["sprite"]), "idle")
        if ResourceLoader.exists(face_path) or fr.size() > 0:
            var tr := TextureRect.new()
            tr.texture = load(face_path) if ResourceLoader.exists(face_path) else fr[0]
            tr.custom_minimum_size = Vector2(96, 128) if ResourceLoader.exists(face_path) else Vector2(70, 64)
            tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            row.add_child(tr)
        else:
            var sw := ColorRect.new()
            sw.custom_minimum_size = Vector2(36, 36)
            sw.color = ch["color"]
            row.add_child(sw)
        var info := _make_info(row, ch["name"], ch["perk"])
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var btn: Button
        if i in Global.owned:
            if Global.selected == i:
                btn = Global.make_button("Selected", row, Callable(), CHAR_BUTTON_SIZE)
                btn.disabled = true
            else:
                btn = Global.make_button("Select", row, _select.bind(i), CHAR_BUTTON_SIZE)
        else:
            btn = Global.make_button("Buy %d" % ch["price"], row, _buy.bind(i), CHAR_BUTTON_SIZE)
            btn.disabled = Global.coins < int(ch["price"])
        btn.add_theme_font_size_override("font_size", 26)
        btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

    # ---- upgrades ----
    Global.make_label("Upgrades (longer power-ups)", 26, content, Color("9be564"), HORIZONTAL_ALIGNMENT_LEFT)
    for id in Global.UPGRADES.keys():
        var u: Dictionary = Global.UPGRADES[id]
        var lvl: int = Global.levels[id]
        var row2 := _make_row()
        var ic := Global.pickup_icon(id)
        if ic != null:
            var ir := TextureRect.new()
            ir.texture = ic
            ir.custom_minimum_size = Vector2(56, 56)
            ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            row2.add_child(ir)
        var info2 := _make_info(row2, "%s   Lv %d/%d" % [u["label"], lvl, Global.MAX_LEVEL], "%s - lasts %.0fs" % [u["desc"], Global.duration_for(id)])
        info2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var b2: Button
        if lvl >= Global.MAX_LEVEL:
            b2 = Global.make_button("MAX", row2, Callable(), Vector2(150, 50))
            b2.disabled = true
        else:
            var cost := Global.upgrade_cost(id)
            b2 = Global.make_button("Upgrade %d" % cost, row2, _upgrade.bind(id), Vector2(150, 50))
            b2.disabled = Global.coins < cost


## One list row drawn on a dark card; returns the HBox to fill.
func _make_row() -> HBoxContainer:
    var card := PanelContainer.new()
    card.add_theme_stylebox_override("panel", Global.card_style())
    content.add_child(card)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    card.add_child(row)
    return row


func _make_info(parent: Node, title: String, sub: String) -> VBoxContainer:
    var info := VBoxContainer.new()
    parent.add_child(info)
    Global.make_label(title, 20, info, Color("f1ead2"), HORIZONTAL_ALIGNMENT_LEFT)
    var s := Global.make_label(sub, 14, info, Color("aebdb8"), HORIZONTAL_ALIGNMENT_LEFT)
    s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    s.custom_minimum_size = Vector2(190, 0)
    return info


func _select(i: int) -> void:
    Global.selected = i
    Global.save_game()
    _refresh()


func _buy(i: int) -> void:
    var price := int(Global.CHARACTERS[i]["price"])
    if Global.coins < price:
        return
    Global.coins -= price
    Global.owned.append(i)
    Global.selected = i
    Global.save_game()
    Global.play_sfx("buy")
    _refresh()


func _upgrade(id: String) -> void:
    var cost := Global.upgrade_cost(id)
    if Global.coins < cost or Global.levels[id] >= Global.MAX_LEVEL:
        return
    Global.coins -= cost
    Global.levels[id] += 1
    Global.save_game()
    Global.play_sfx("buy")
    _refresh()


func _back() -> void:
    Global.goto("res://scenes/menu.tscn")
