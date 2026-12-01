extends Node
## Autoload: save data, shop data, audio, UI helpers.

const SAVE_PATH := "user://zombie_rush.cfg"
const MAX_LEVEL := 5
const BASE_DURATION := 5.0
const DURATION_PER_LEVEL := 2.0

var CHARACTERS := [
    {"name": "Boy", "sprite": "boy", "price": 0, "color": Color("c8302e"), "perk": "Classic runner - no perk", "scale": 0.59},
    {"name": "Girl", "sprite": "girl", "price": 200, "color": Color("e88ab8"), "perk": "Zombies start further back", "gap_bonus": 40.0, "scale": 0.59},
    {"name": "Ninja", "sprite": "ninja", "price": 500, "color": Color("d0202e"), "perk": "Runs 8% faster", "speed_mult": 1.08, "scale": 0.67},
    {"name": "Robot", "sprite": "robot", "price": 800, "color": Color("46b4ff"), "perk": "Zombies start further back, +30% coins", "gap_bonus": 20.0, "coin_mult": 1.3, "scale": 0.64},
    {"name": "Vampire", "sprite": "vampire", "price": 1000, "color": Color("c01828"), "perk": "Night hunter: +10% speed, zombies start further back", "speed_mult": 1.1, "gap_bonus": 30.0, "scale": 0.74},
    {"name": "Pirate", "sprite": "pirate", "price": 1300, "color": Color("8a5a30"), "perk": "Treasure hunter: coins worth +60%", "coin_mult": 1.6, "scale": 0.75},
    {"name": "Ghost", "sprite": "ghost", "price": 1600, "color": Color("8a50e8"), "perk": "Spooky: +12% speed, zombies start much further back", "speed_mult": 1.12, "gap_bonus": 60.0, "scale": 0.74},
]

var UPGRADES := {
    "speed": {"label": "Speed Boost", "desc": "Run 50% faster", "base_cost": 60},
    "shield": {"label": "Shield", "desc": "Blocks every hit", "base_cost": 60},
    "double_jump": {"label": "Double Jump", "desc": "Jump again in mid-air", "base_cost": 80},
    "magnet": {"label": "Coin Magnet", "desc": "Pulls coins toward you", "base_cost": 70},
}

var ACHIEVEMENTS := [
    {"id": "run_1k", "label": "Run 1,000 m in total", "stat": "distance", "goal": 1000, "reward": 100},
    {"id": "run_10k", "label": "Run 10,000 m in total", "stat": "distance", "goal": 10000, "reward": 500},
    {"id": "best_1k", "label": "Reach 1,000 m in a single run", "stat": "best", "goal": 1000, "reward": 400},
    {"id": "coins_500", "label": "Collect 500 coins", "stat": "coins", "goal": 500, "reward": 150},
    {"id": "coins_5k", "label": "Collect 5,000 coins", "stat": "coins", "goal": 5000, "reward": 800},
    {"id": "boxes_10", "label": "Open 10 mystery boxes", "stat": "boxes", "goal": 10, "reward": 150},
    {"id": "boxes_50", "label": "Open 50 mystery boxes", "stat": "boxes", "goal": 50, "reward": 600},
    {"id": "runs_20", "label": "Play 20 runs", "stat": "runs", "goal": 20, "reward": 200},
]

var coins := 0
var best := 0
var owned: Array = [0]
var selected := 0
var levels := {"speed": 0, "shield": 0, "double_jump": 0, "magnet": 0}

# lifetime stats (for missions)
var total_coins := 0
var total_boxes := 0
var total_distance := 0
var total_runs := 0
var claimed: Array = []

var music_volume := 0.7
var sfx_volume := 1.0
var fullscreen := false
var shake := true
var vibrate := true
var flat_view := true     # true = flat 2D view, false = 3D perspective

var main: Node = null     # set by scenes/main.tscn
var _streams := {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer = null
var _music_cur := ""
var _music_cache := {}
var _fade_tw := {}
var _next_player := 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    load_game()
    for n in ["coin", "jump", "hit", "box", "power", "gameover", "click", "buy", "growl", "moan", "heartbeat"]:
        var path := "res://audio/%s.wav" % n
        if ResourceLoader.exists(path):
            _streams[n] = load(path)
    for i in 8:
        var p := AudioStreamPlayer.new()
        add_child(p)
        _sfx_players.append(p)
    _music_a = AudioStreamPlayer.new()
    _music_b = AudioStreamPlayer.new()
    add_child(_music_a)
    add_child(_music_b)
    apply_display()
    play_music("menu", 0.05)


# ---------- save / load ----------
func save_game() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("player", "coins", coins)
    cfg.set_value("player", "best", best)
    cfg.set_value("player", "owned", owned)
    cfg.set_value("player", "selected", selected)
    cfg.set_value("player", "char_version", 2)
    cfg.set_value("player", "levels", levels)
    cfg.set_value("stats", "coins", total_coins)
    cfg.set_value("stats", "boxes", total_boxes)
    cfg.set_value("stats", "distance", total_distance)
    cfg.set_value("stats", "runs", total_runs)
    cfg.set_value("stats", "claimed", claimed)
    cfg.set_value("audio", "music", music_volume)
    cfg.set_value("audio", "sfx", sfx_volume)
    cfg.set_value("settings", "fullscreen", fullscreen)
    cfg.set_value("settings", "shake", shake)
    cfg.set_value("settings", "vibrate", vibrate)
    cfg.set_value("settings", "flat_view", flat_view)
    cfg.save(SAVE_PATH)


func load_game() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    coins = cfg.get_value("player", "coins", 0)
    best = cfg.get_value("player", "best", 0)
    owned = cfg.get_value("player", "owned", [0])
    selected = cfg.get_value("player", "selected", 0)
    if int(cfg.get_value("player", "char_version", 1)) < 2:
        owned = [0]      # the hero list was replaced: start again with the free Boy
        selected = 0
    levels = cfg.get_value("player", "levels", levels)
    music_volume = cfg.get_value("audio", "music", 0.7)
    sfx_volume = cfg.get_value("audio", "sfx", 1.0)
    fullscreen = cfg.get_value("settings", "fullscreen", false)
    shake = cfg.get_value("settings", "shake", true)
    vibrate = cfg.get_value("settings", "vibrate", true)
    flat_view = cfg.get_value("settings", "flat_view", true)
    total_coins = cfg.get_value("stats", "coins", 0)
    total_boxes = cfg.get_value("stats", "boxes", 0)
    total_distance = cfg.get_value("stats", "distance", 0)
    total_runs = cfg.get_value("stats", "runs", 0)
    claimed = cfg.get_value("stats", "claimed", [])
    for k in UPGRADES.keys():
        if not levels.has(k):
            levels[k] = 0
    # old saves may refer to heroes that no longer exist
    owned = owned.filter(func(i): return int(i) < CHARACTERS.size())
    if not owned.has(0):
        owned.append(0)
    if selected >= CHARACTERS.size() or not owned.has(selected):
        selected = 0


# ---------- missions / stats ----------
func stat_value(stat: String) -> int:
    match stat:
        "distance":
            return total_distance
        "coins":
            return total_coins
        "boxes":
            return total_boxes
        "best":
            return best
        "runs":
            return total_runs
    return 0


func bank_run(d_meters: int, d_coins: int, d_boxes: int, new_run: bool) -> void:
    total_distance += maxi(0, d_meters)
    total_coins += maxi(0, d_coins)
    total_boxes += maxi(0, d_boxes)
    if new_run:
        total_runs += 1


# ---------- shop helpers ----------
func duration_for(id: String) -> float:
    return BASE_DURATION + DURATION_PER_LEVEL * float(levels[id])


func upgrade_cost(id: String) -> int:
    return int(UPGRADES[id]["base_cost"]) * (int(levels[id]) + 1)


func perk(key: String, default_value: float = 0.0) -> float:
    var ch: Dictionary = CHARACTERS[selected]
    return float(ch.get(key, default_value))


# ---------- audio / display ----------
func _to_db(v: float) -> float:
    return -80.0 if v <= 0.001 else linear_to_db(v)


func _music_db() -> float:
    return _to_db(music_volume) - 10.0


func apply_volume() -> void:
    if _music_active != null:
        _music_active.volume_db = _music_db()


func _load_music(track: String) -> AudioStreamWAV:
    if _music_cache.has(track):
        return _music_cache[track]
    var path := "res://audio/music_%s.wav" % track
    if not ResourceLoader.exists(path):
        return null
    var m: AudioStreamWAV = load(path)
    m.loop_mode = AudioStreamWAV.LOOP_FORWARD
    m.loop_begin = 0
    m.loop_end = int(m.get_length() * m.mix_rate)   # works for any WAV import format
    _music_cache[track] = m
    return m


## Cross-fades to another track: "menu", "run" or "chase". Does nothing if it is already playing.
func play_music(track: String, fade: float = 1.0) -> void:
    if track == _music_cur:
        return
    var stream := _load_music(track)
    if stream == null:
        return
    _music_cur = track
    var prev := _music_active
    var nxt := _music_b if _music_active == _music_a else _music_a
    for p in [nxt, prev]:
        if p != null and _fade_tw.has(p):
            (_fade_tw[p] as Tween).kill()
    nxt.stream = stream
    nxt.volume_db = -60.0
    nxt.play()
    _music_active = nxt
    var tw := create_tween()
    tw.tween_property(nxt, "volume_db", _music_db(), fade)
    _fade_tw[nxt] = tw
    if prev != null and prev.playing:
        var tw2 := create_tween()
        tw2.tween_property(prev, "volume_db", -60.0, fade)
        tw2.tween_callback(prev.stop)
        _fade_tw[prev] = tw2


func apply_display() -> void:
    var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
    DisplayServer.window_set_mode(mode)


func play_sfx(sfx_name: String) -> void:
    if not _streams.has(sfx_name) or sfx_volume <= 0.001:
        return
    var p := _sfx_players[_next_player]
    _next_player = (_next_player + 1) % _sfx_players.size()
    p.stream = _streams[sfx_name]
    p.volume_db = _to_db(sfx_volume)
    p.play()


# ---------- scene + UI helpers ----------
func goto(path: String) -> void:
    get_tree().paused = false
    if main != null:
        main.show_screen(path)      # scenes/main.tscn swaps the screen with a fade
    else:
        get_tree().change_scene_to_file(path)


func make_label(text: String, font_size: int, parent: Node, color: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_outline_color", Color.BLACK)
    l.add_theme_constant_override("outline_size", 5)
    l.horizontal_alignment = align
    parent.add_child(l)
    return l


func make_button(text: String, parent: Node, cb: Callable = Callable(), min_size: Vector2 = Vector2(240, 52)) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = min_size
    b.add_theme_font_size_override("font_size", 22)
    b.pressed.connect(func(): play_sfx("click"))
    if cb.is_valid():
        b.pressed.connect(cb)
    parent.add_child(b)
    return b


# ---------- sprite frames + character recolor ----------
var _tex_cache := {}


## Returns the frame textures for e.g. frames("player", "run").
func frames(entity: String, anim: String) -> Array:
    var key := entity + "/" + anim
    if not _tex_cache.has(key):
        var arr: Array = []
        var i := 0
        while ResourceLoader.exists("res://assets/%s_%d.png" % [key, i]):
            arr.append(load("res://assets/%s_%d.png" % [key, i]))
            i += 1
        _tex_cache[key] = arr
    var res: Array = _tex_cache[key]
    if res.is_empty() and anim == "attack":
        return frames(entity, "run")   # zombies have no attack art: reuse the run cycle
    return res


## First frame of a pickup icon ("box", "speed", "shield", "double_jump") or null.
func pickup_icon(id: String) -> Texture2D:
    var fr := frames("pickup", id)
    if fr.is_empty() and id == "magnet":
        return _magnet_texture()
    if fr.size() > 0:
        return fr[0]
    return null


var _magnet_tex: Texture2D = null


func _magnet_texture() -> Texture2D:
    if _magnet_tex != null:
        return _magnet_tex
    var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    img.fill(Color(0, 0, 0, 0))
    for y in 64:
        for x in 64:
            var dx := float(x) - 32.0
            var dy := float(y) - 34.0
            var r := sqrt(dx * dx + dy * dy)
            var inside := false
            if dy >= 0.0 and r <= 26.0 and r >= 13.0:
                inside = true
            if dy < 0.0 and y >= 8 and ((x >= 6 and x <= 19) or (x >= 45 and x <= 58)):
                inside = true
            if inside:
                var c := Color("e03030")
                if y < 20 and dy < 0.0:
                    c = Color("e8e8f0")
                img.set_pixel(x, y, c)
    _magnet_tex = ImageTexture.create_from_image(img)
    return _magnet_tex


# ============================================================
#  Shared UI look (matches the main-menu artwork)
# ============================================================
const UI_DIR := "res://assets/ui/"
var _theme: Theme = null


func _flat(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_color = border
    sb.set_border_width_all(bw)
    sb.set_corner_radius_all(radius)
    return sb


func steel_style() -> StyleBoxFlat:
    var sb := _flat(Color("263739"), Color("566a6c"), 4, 8)
    sb.shadow_color = Color(0, 0, 0, 0.6)
    sb.shadow_size = 14
    sb.set_content_margin_all(18)
    return sb


func card_style() -> StyleBoxFlat:
    var sb := _flat(Color(0.03, 0.07, 0.07, 0.8), Color("3d5052"), 2, 6)
    sb.set_content_margin_all(10)
    return sb


func ui_theme() -> Theme:
    if _theme != null:
        return _theme
    var t := Theme.new()
    t.default_font_size = 20
    var have_art := ResourceLoader.exists(UI_DIR + "btn_normal.png")
    for state in ["normal", "hover", "pressed", "disabled"]:
        if have_art:
            var sb := StyleBoxTexture.new()
            sb.texture = load(UI_DIR + "btn_%s.png" % state)
            sb.texture_margin_left = 22.0
            sb.texture_margin_right = 22.0
            sb.texture_margin_top = 22.0
            sb.texture_margin_bottom = 22.0
            sb.content_margin_left = 16.0
            sb.content_margin_right = 16.0
            sb.content_margin_top = 8.0
            sb.content_margin_bottom = 8.0
            t.set_stylebox(state, "Button", sb)
        else:
            var border := Color("8dff4a") if state == "hover" or state == "pressed" else Color("2a3a3a")
            var fb := _flat(Color("3a4a45"), border, 2, 6)
            fb.set_content_margin_all(8)
            t.set_stylebox(state, "Button", fb)
    t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    t.set_font_size("font_size", "Button", 22)
    t.set_color("font_color", "Button", Color("e6e0c8"))
    t.set_color("font_hover_color", "Button", Color("ffffff"))
    t.set_color("font_pressed_color", "Button", Color("c8ffa0"))
    t.set_color("font_disabled_color", "Button", Color("8a8f86"))
    t.set_color("font_outline_color", "Button", Color("0b0f0c"))
    t.set_constant("outline_size", "Button", 3)

    t.set_color("font_color", "Label", Color("e6e0c8"))
    t.set_color("font_color", "CheckButton", Color("e6e0c8"))
    t.set_color("font_hover_color", "CheckButton", Color.WHITE)
    t.set_color("font_pressed_color", "CheckButton", Color("c8ffa0"))
    t.set_color("font_outline_color", "CheckButton", Color("0b0f0c"))
    t.set_constant("outline_size", "CheckButton", 2)
    t.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())

    t.set_stylebox("panel", "PanelContainer", steel_style())

    var track := _flat(Color("0f1819"), Color("4d5f60"), 2, 4)
    track.content_margin_top = 4.0
    track.content_margin_bottom = 4.0
    t.set_stylebox("slider", "HSlider", track)
    t.set_stylebox("grabber_area", "HSlider", _flat(Color("5fbf3a"), Color("5fbf3a"), 0, 4))
    t.set_stylebox("grabber_area_highlight", "HSlider", _flat(Color("8dff4a"), Color("8dff4a"), 0, 4))

    t.set_stylebox("background", "ProgressBar", _flat(Color("0f1819"), Color("4d5f60"), 2, 4))
    t.set_stylebox("fill", "ProgressBar", _flat(Color("5fbf3a"), Color("5fbf3a"), 0, 4))

    t.set_stylebox("scroll", "VScrollBar", _flat(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 4))
    t.set_stylebox("grabber", "VScrollBar", _flat(Color("5d7072"), Color("5d7072"), 0, 4))
    t.set_stylebox("grabber_highlight", "VScrollBar", _flat(Color("8dff4a"), Color("8dff4a"), 0, 4))
    t.set_stylebox("grabber_pressed", "VScrollBar", _flat(Color("8dff4a"), Color("8dff4a"), 0, 4))
    _theme = t
    return t


## Brass title plate (same plate as the main menu) with a heading on it.
func make_title(text: String, parent: Node, min_w: float = 360.0, font_size: int = 30) -> PanelContainer:
    var pc := PanelContainer.new()
    pc.custom_minimum_size = Vector2(min_w, 48)
    pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    if ResourceLoader.exists(UI_DIR + "plate.png"):
        var sb := StyleBoxTexture.new()
        sb.texture = load(UI_DIR + "plate.png")
        sb.texture_margin_left = 26.0
        sb.texture_margin_right = 26.0
        sb.texture_margin_top = 10.0
        sb.texture_margin_bottom = 10.0
        sb.content_margin_left = 30.0
        sb.content_margin_right = 30.0
        sb.content_margin_top = 4.0
        sb.content_margin_bottom = 4.0
        pc.add_theme_stylebox_override("panel", sb)
    else:
        var fb := _flat(Color("8a6a30"), Color("3b2510"), 3, 6)
        fb.set_content_margin_all(6)
        pc.add_theme_stylebox_override("panel", fb)
    parent.add_child(pc)
    var l := make_label(text, font_size, pc, Color("f6e3ae"))
    l.add_theme_color_override("font_outline_color", Color("3b2510"))
    l.add_theme_constant_override("outline_size", 4)
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return pc


## Ruined-city backdrop (dimmed) used by every screen except the main menu.
func screen_background(parent: Control) -> void:
    var path := UI_DIR + "bg_clean.png"
    if ResourceLoader.exists(path):
        var pic := TextureRect.new()
        pic.texture = load(path)
        pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
        parent.add_child(pic)
    else:
        var flat := ColorRect.new()
        flat.color = Color("101419")
        flat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        parent.add_child(flat)
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.45)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(dim)
