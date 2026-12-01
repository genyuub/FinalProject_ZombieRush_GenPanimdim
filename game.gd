extends Node2D
## Zombie Rush - Temple Run style runner (road running toward the horizon).
## Keyboard: Left/Right (A/D) lane, Up/W/Space jump, Down/S slide, Esc/P pause.
## Touch / mouse: swipe left/right/up/down (tap = jump).

const Thing = preload("res://scripts/thing.gd")
# every object in the game is its own 2D scene (scenes/objects/*.tscn)
const PLAYER_SCENE := preload("res://scenes/objects/player.tscn")
const ZOMBIE_SCENE := preload("res://scenes/objects/zombie.tscn")
const WALL_SCENES := [preload("res://scenes/objects/barricade.tscn"), preload("res://scenes/objects/wrecked_car.tscn")]
const ROCK_SCENES := [preload("res://scenes/objects/crates.tscn"), preload("res://scenes/objects/tires.tscn"), preload("res://scenes/objects/barbed_wire.tscn")]
const OBJECT_SCENES := {
    "coin": preload("res://scenes/objects/coin.tscn"),
    "box": preload("res://scenes/objects/mystery_box.tscn"),
    "power": preload("res://scenes/objects/power_up.tscn"),
    "burst": preload("res://scenes/objects/box_burst.tscn"),
    "pit": preload("res://scenes/objects/toxic_pit.tscn"),
    "beam": preload("res://scenes/objects/gantry.tscn"),
    "tree": preload("res://scenes/objects/dead_tree.tscn"),
    "lamp": preload("res://scenes/objects/street_lamp.tscn"),
    "building": preload("res://scenes/objects/building.tscn"),
    "tomb": preload("res://scenes/objects/tombstone.tscn"),
    "fence": preload("res://scenes/objects/fence.tscn"),
    "barrel": preload("res://scenes/objects/burning_barrel.tscn"),
}
# UI scenes
const SETTINGS_SCENE := preload("res://scenes/ui/settings_popup.tscn")
const OVERLAY_SCENE := preload("res://scenes/ui/overlay.tscn")

# ---- screen / perspective ----
const W := 960.0
const H := 540.0
const CX := 480.0
const HORIZON := 140.0
const GROUND_Y := 360.0          # where the hero's feet are on screen
const SPAN := 220.0              # GROUND_Y - HORIZON
const D0 := 520.0                # perspective strength: scale = D0 / (D0 + depth)
const LANES := [-150.0, 0.0, 150.0]
const LANE_W := 150.0
const ROAD_HALF := 245.0
const SPAWN_D := 3000.0
# flat 2D view: world depth -> screen pixels
const FLAT_Y := 400.0
const FLAT_K := 0.3

# ---- gameplay ----
const BASE_SPEED := 480.0
const MAX_SPEED := 1000.0
const GRAVITY := 20.0
const JUMP_VEL := 6.0
const JUMP_AIR := 0.6
const SLIDE_TIME := 0.8
const MAX_ZOMBIES := 6
const REVIVE_COST := 100
const STUMBLE_RECOVER := 10.0   # seconds you must run clean before a stumble is forgotten

var flat := true
var running := false
var game_over := false
var speed := BASE_SPEED
var distance := 0.0
var scroll := 0.0
var cam_x := 0.0
var lane := 1
var z := 0.0
var z_vel := 0.0
var jump_t := 0.0
var jumps_used := 0
var slide_t := 0.0
var gap := 210.0
var zombie_count := 0
var attack_t := 0.0
var speed_tier := 0
var stumbles := 0
var moan_t := 3.0
var heart_t := 0.0
var stumble_t := 0.0
@onready var stumble_label: Label = $UI/StumbleLabel
@onready var speed_label: Label = $UI/SpeedLabel
var zombie_vis := 1.0     # 1 = zombies visible, 0 = faded out (running fast)
var invuln := 0.0
var shake := 0.0
var run_coins := 0
var effects := {"speed": 0.0, "shield": 0.0, "double_jump": 0.0, "magnet": 0.0}
var spawn_dist := 0.0
var next_spawn := 200.0
var deco_dist := 0.0
var combo := 0
var combo_t := 0.0
var next_milestone := 500
var revived := false
var boxes_opened := 0
var banked_m := 0
var banked_coins := 0
var banked_boxes := 0
var run_counted := false
var sky_top := Color("070b24")
var sky_hz := Color("2f5aa0")
var haze_col := Color("141a3a")
var accent := Color("40d9ff")
@onready var fx: Node2D = $FX
var themes := [
    {"top": Color("070b24"), "hz": Color("2f5aa0"), "haze": Color("141a3a"), "accent": Color("40d9ff")},
    {"top": Color("2a1040"), "hz": Color("e0703a"), "haze": Color("3a1a30"), "accent": Color("ff8a3a")},
    {"top": Color("0a0524"), "hz": Color("8a2be2"), "haze": Color("1a0f3a"), "accent": Color("ff3df2")},
]

@onready var bg: Node2D = $Background
@onready var things: Node2D = $Things
@onready var actors: Node2D = $Actors
var player: Thing
var zombies: Array = []
@onready var ui: CanvasLayer = $UI
@onready var score_label: Label = $UI/ScoreLabel
@onready var coin_label: Label = $UI/CoinLabel
var effect_rows := {}
@onready var msg_label: Label = $UI/MsgLabel
var msg_timer := 0.0
var pause_panel: Control
var over_panel: Control
var popup_open := false
var press_pos := Vector2.ZERO
var pressing := false


func _ready() -> void:
    randomize()
    flat = Global.flat_view
    process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().paused = false

    # the Background / FX / Things / Actors / UI nodes are in scenes/game.tscn
    bg.draw.connect(_draw_bg)
    fx.draw.connect(_draw_fx)

    player = PLAYER_SCENE.instantiate() as Thing
    player.entity = "chars/" + str(Global.CHARACTERS[Global.selected]["sprite"])
    var hero: Dictionary = Global.CHARACTERS[Global.selected]
    player.sprite_scale = float(hero.get("scale", 1.7))
    player.auto_fps = 12.0
    actors.add_child(player)
    _place(player)

    _add_zombie()
    # fill the roadside with scenery so the world isn't empty at the start
    var dd := -1300.0 if flat else 0.0
    while dd < SPAWN_D:
        _spawn_deco(-1, dd)
        _spawn_deco(1, dd)
        dd += 380.0 if flat else 220.0

    _setup_ui()
    Global.play_music("run", 0.8)
    gap = _target_gap()
    running = true
    _show_message("Left/Right: lane   Up: jump   Down: slide")


# ============================================================
#  MAIN LOOP
# ============================================================
func _process(delta: float) -> void:
    if msg_timer > 0.0:
        msg_timer -= delta
        msg_label.modulate.a = clampf(msg_timer, 0.0, 1.0)
    if get_tree().paused or not running:
        return

    for k in effects.keys():
        if effects[k] > 0.0:
            effects[k] = maxf(0.0, effects[k] - delta)

    stumble_t = maxf(0.0, stumble_t - delta)
    if stumble_t <= 0.0:
        stumbles = 0
    combo_t = maxf(0.0, combo_t - delta)
    if combo_t <= 0.0:
        combo = 0
    if int(distance / 100.0) >= next_milestone:
        var bonus := next_milestone / 10
        _add_coins(bonus, false)
        _show_message("%d m reached!   +%d coins" % [next_milestone, bonus])
        next_milestone += 500
    _update_theme()

    var base := minf(BASE_SPEED * Global.perk("speed_mult", 1.0) + distance * 0.02, MAX_SPEED)
    var tier := int((base - BASE_SPEED) / 110.0)
    if tier > speed_tier:
        speed_tier = tier
        _show_message("Speed up!   The zombies are falling behind")
    var mult := 1.5 if effects["speed"] > 0.0 else 1.0
    speed = move_toward(speed, base * mult, 500.0 * delta)
    distance += speed * delta
    scroll += speed * delta

    player.wx = lerpf(player.wx, LANES[lane], minf(1.0, 12.0 * delta))
    cam_x = lerpf(cam_x, player.wx * 0.45, minf(1.0, 5.0 * delta))

    if z > 0.0 or z_vel > 0.0:
        jump_t += delta
        z_vel -= GRAVITY * delta
        z += z_vel * delta
        if z <= 0.0:
            z = 0.0
            z_vel = 0.0
            jumps_used = 0
    slide_t = maxf(0.0, slide_t - delta)

    _update_player_visuals()

    invuln = maxf(0.0, invuln - delta)
    var blink := invuln > 0.0 and int(invuln * 12.0) % 2 == 0
    player.modulate.a = 0.4 if blink else 1.0
    _place(player)

    _update_things(delta)
    if not running:
        return      # a stumble in _update_things ended the run: do not touch the music / zombies again this frame
    _update_zombies(delta)
    if not running:
        return

    spawn_dist += speed * delta
    if spawn_dist >= next_spawn:
        spawn_dist = 0.0
        next_spawn = randf_range(520.0, 760.0) + speed * 0.5
        _spawn_pattern()
    deco_dist += speed * delta
    if deco_dist >= (380.0 if flat else 220.0):
        deco_dist = 0.0
        _spawn_deco(-1, SPAWN_D + randf() * 60.0)
        _spawn_deco(1, SPAWN_D + randf() * 60.0)

    shake = maxf(0.0, shake - 40.0 * delta)
    position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake

    _update_hud()
    bg.queue_redraw()
    fx.queue_redraw()


## Put a world object on screen using perspective.
func _place(t: Thing) -> void:
    if flat:
        # flat 2D: no perspective, depth is just distance up the screen
        t.scale = Vector2.ONE
        t.position = Vector2(CX + (t.wx - cam_x), FLAT_Y - t.d * FLAT_K)
    else:
        var s := D0 / (D0 + t.d)
        t.scale = Vector2(s, s)
        t.position = Vector2(CX + (t.wx - cam_x) * s, HORIZON + SPAN * s)
    t.z_index = clampi(-int(t.d), -4000, 4000)
    if t.kind == "zombie":
        t.z_index = -1   # chasers are drawn behind the hero so they never hide him


func _update_player_visuals() -> void:
    player.z = z
    player.shield_on = effects["shield"] > 0.0
    player.speed_on = effects["speed"] > 0.0
    if slide_t > 0.0:
        var n := Global.frames(player.entity, "slide").size()
        player.anim_name = "slide"
        player.auto_fps = 0.0
        player.frame_idx = maxi(0, mini(n - 1, int((1.0 - slide_t / SLIDE_TIME) * n)))
    elif z > 0.0 or z_vel > 0.0:
        var an := "double_jump" if jumps_used >= 2 else "jump"
        var n2 := Global.frames(player.entity, an).size()
        player.anim_name = an
        player.auto_fps = 0.0
        player.frame_idx = maxi(0, mini(n2 - 1, int(jump_t / JUMP_AIR * n2)))
    else:
        player.anim_name = "run"
        player.auto_fps = 10.0 + speed / 90.0


func _update_things(delta: float) -> void:
    for child in things.get_children():
        var t := child as Thing
        t.d -= speed * delta
        if t.d < (-1500.0 if flat else -260.0):
            t.queue_free()
            continue
        _place(t)
        t.modulate.a = clampf((SPAWN_D - t.d) / 350.0, 0.0, 1.0)
        if effects["magnet"] > 0.0 and t.kind == "coin" and t.d < 900.0:
            t.wx = move_toward(t.wx, player.wx, 700.0 * delta)
            t.d -= 450.0 * delta
            t.elev = move_toward(t.elev, 50.0, 220.0 * delta)
        if t.hit or t.passive:
            continue
        if absf(t.d) > t.wsize.y * 0.5 + 15.0:
            continue
        if absf(t.wx - player.wx) > t.wsize.x * 0.5 + 22.0:
            continue
        match t.kind:
            "coin":
                if absf(t.elev - (z * 110.0 + 50.0)) > 60.0:
                    continue  # too high / too low for the hero right now
                t.hit = true
                t.queue_free()
                combo += 1
                combo_t = 2.5
                _add_coins(1, true)
                Global.play_sfx("coin")
            "box":
                t.hit = true
                t.queue_free()
                _open_box(t.wx, t.d)
            "power":
                t.hit = true
                t.queue_free()
                _apply_effect(t.label)
                if t.label == "double_jump":
                    _show_message("Double Jump!   Jump twice to clear barricades and cars")
                else:
                    _show_message("%s activated!" % Global.UPGRADES[t.label]["label"])
            "rock":
                if z > 0.45:
                    continue  # jumped over it
                t.hit = true
                _hurt()
            "pit":
                if z > 0.25:
                    continue
                t.hit = true
                _hurt()
            "beam":
                if slide_t > 0.0:
                    continue  # slid underneath
                t.hit = true
                _hurt()
            "wall":
                if z > 0.95:
                    continue  # cleared the barricade / wrecked car with a double jump
                t.hit = true
                _hurt()


func _update_zombies(delta: float) -> void:
    var tg := _target_gap()
    gap = move_toward(gap, tg, (45.0 if tg > gap else 35.0) * delta)
    if gap <= 30.0:
        _end_game()
        return
    attack_t = maxf(0.0, attack_t - delta)
    # Temple Run style: when you run fast the chasers fade out so they never block the
    # hero. They reappear when you stumble (attack pose) or when they are about to catch you.
    var close := clampf((75.0 - gap) / 25.0, 0.0, 1.0)
    var fast := clampf((speed - 560.0) / 200.0, 0.0, 1.0)
    var want := maxf(close, 1.0 - fast)
    if attack_t > 0.0 or stumble_t > 0.0:
        want = 1.0
    zombie_vis = move_toward(zombie_vis, want, 2.5 * delta)
    # chase music when the zombies are right behind you, running music otherwise
    var chasing := stumble_t > 0.0 or (zombie_vis > 0.55 and gap < 130.0)
    Global.play_music("chase" if chasing else "run", 0.7)
    # scary ambience: distant moans while the zombies are around, a pounding heart after a stumble
    moan_t -= delta
    if moan_t <= 0.0:
        moan_t = randf_range(4.0, 8.0)
        if zombie_vis > 0.3 or stumble_t > 0.0:
            Global.play_sfx("moan")
    heart_t -= delta
    if stumble_t > 0.0 and heart_t <= 0.0:
        heart_t = 0.5 + 0.35 * (stumble_t / STUMBLE_RECOVER)
        Global.play_sfx("heartbeat")
    var n := zombies.size()
    for i in n:
        var zn := zombies[i] as Thing
        var offs := [-90.0, 90.0, -165.0, 165.0, -235.0, 235.0]
        var tx := clampf(player.wx + float(offs[i % 6]), -250.0, 250.0)
        var td := -minf(gap, 360.0) * 0.95 - float(i % 2) * 26.0 - (14.0 if zn.label == "fast" else 0.0)
        if flat:
            td *= 2.2   # keeps the chasers a visible distance behind the hero on the flat screen
        zn.wx = lerpf(zn.wx, tx, minf(1.0, 6.0 * delta))
        zn.d = lerpf(zn.d, td, minf(1.0, 6.0 * delta))
        var attacking := attack_t > 0.0 or gap < 75.0
        zn.modulate.a = zombie_vis
        zn.anim_name = "attack" if attacking else "run"
        var base_fps := 14.0 if zn.label == "fast" else (8.0 if zn.label == "big" else 10.0)
        zn.auto_fps = base_fps + 3.0 if attacking else base_fps + speed / 150.0
        _place(zn)


## How far behind the zombies want to be. The faster you run the further they fall back;
## every extra zombie (mystery boxes) and every stumble pulls them closer again.
func _target_gap() -> float:
    if stumble_t > 0.0:
        return 70.0
    var g := 210.0 + Global.perk("gap_bonus") - float(zombie_count - 1) * 28.0
    g += maxf(0.0, speed - BASE_SPEED) * 0.55
    if effects["speed"] > 0.0:
        g += 70.0
    return clampf(g, 95.0, 520.0)


# ============================================================
#  GAMEPLAY EVENTS
# ============================================================
func _hurt() -> void:
    if invuln > 0.0:
        return
    invuln = 1.0
    if effects["shield"] > 0.0:
        Global.play_sfx("power")  # shield blocked it
        return
    Global.play_sfx("hit")
    Global.play_sfx("growl")
    combo = 0
    stumbles += 1
    stumble_t = STUMBLE_RECOVER
    attack_t = 0.9
    speed *= 0.75
    if Global.shake:
        shake = 12.0
    if Global.vibrate:
        Input.vibrate_handheld(120)
    if stumbles >= 2:
        _end_game()      # second stumble: the zombies catch you
        return
    gap = minf(gap, 80.0)   # first stumble: the zombies are right behind you
    _show_message("You stumbled!  One more and they get you")


func _add_coins(n: int, use_combo: bool = false) -> void:
    var mult := float(mini(5, 1 + combo / 10)) if use_combo else 1.0
    var v := int(round(n * Global.perk("coin_mult", 1.0) * mult))
    run_coins += v
    Global.coins += v


func _apply_effect(id: String) -> void:
    effects[id] = Global.duration_for(id)
    Global.play_sfx("power")


func _open_box(bx: float, bd: float) -> void:
    boxes_opened += 1
    Global.play_sfx("box")
    var burst := _spawn("burst", bx, bd, Vector2(10, 10), 60.0)
    burst.passive = true
    var r := randi() % 100
    var text := ""
    if r < 30:
        var c := randi_range(20, 80)
        _add_coins(c)
        text = "+%d coins!" % c
    elif r < 42:
        _apply_effect("speed")
        text = "Speed Boost!"
    elif r < 54:
        _apply_effect("shield")
        text = "Shield!"
    elif r < 66:
        _apply_effect("double_jump")
        text = "Double Jump! (jump twice to clear barricades)"
    elif r < 78:
        _apply_effect("magnet")
        text = "Coin Magnet!"
    elif r < 93:
        text = "Empty... bad luck!"
    else:
        _add_coins(250)
        text = "JACKPOT +250 coins!"
    _add_zombie()
    _show_message("Mystery Box: %s\nA zombie joined the chase! (x%d)" % [text, zombie_count])


func _add_zombie() -> void:
    if zombie_count >= MAX_ZOMBIES:
        return
    zombie_count += 1
    var zkind := "normal"
    if zombie_count > 1:
        var zr := randf()
        zkind = "normal" if zr < 0.5 else ("fast" if zr < 0.8 else "big")
    var zn := ZOMBIE_SCENE.instantiate() as Thing
    zn.entity = "zombies/kid"
    zn.label = zkind
    zn.anim_name = "run"
    # one zombie sheet, three variants: normal, fast (cold tint, smaller) and big (red tint, larger)
    var zbase := 0.62
    zn.sprite_scale = zbase * (1.35 if zkind == "big" else (0.95 if zkind == "fast" else 1.0))
    zn.modulate = Color(1.2, 0.8, 0.8) if zkind == "big" else (Color(0.8, 0.9, 1.25) if zkind == "fast" else Color.WHITE)
    zn.auto_fps = 10.0
    zn.wx = player.wx
    zn.d = -200.0
    actors.add_child(zn)
    zombies.append(zn)


func _end_game() -> void:
    if game_over:
        return
    game_over = true
    running = false
    Global.play_sfx("gameover")
    Global.play_music("menu", 1.5)
    for zn in zombies:
        var t := zn as Thing
        t.anim_name = "attack"
        t.auto_fps = 10.0
        t.modulate.a = 1.0
    var meters := int(distance / 100.0)
    _bank_stats()
    _show_game_over(meters)


# ============================================================
#  SPAWNING
# ============================================================
func _spawn(kind: String, wx: float, d: float, wsize: Vector2, h: float = 60.0, id: String = "") -> Thing:
    var scene: PackedScene
    var step := 1
    if kind == "wall":
        scene = WALL_SCENES[randi() % WALL_SCENES.size()]
        step = 2      # keeps the variant's parity (barricade / wrecked car)
    elif kind == "rock":
        scene = ROCK_SCENES[randi() % ROCK_SCENES.size()]
        step = 3      # keeps variant % 3 (crates / tires / barbed wire)
    else:
        scene = OBJECT_SCENES[kind]
    var t := scene.instantiate() as Thing
    t.kind = kind
    t.wx = wx
    t.d = d
    t.wsize = wsize
    t.h = h
    t.label = id
    t.variant = t.variant + step * (randi() % 50)
    t.modulate.a = 0.0
    things.add_child(t)
    return t


func _spawn_pattern() -> void:
    var d := SPAWN_D
    var r := randf()
    if r < 0.26:
        _obstacle_row(d)
    elif r < 0.40:
        _spawn("pit", 0.0, d, Vector2(450, 110), 26.0)
        _coin_arc(LANES[randi() % 3], d)
    elif r < 0.52:
        _spawn("beam", 0.0, d, Vector2(450, 40), 150.0)
        _coin_line(d - 80.0, randi() % 3)
    elif r < 0.74:
        _coin_line(d, randi() % 3)
    elif r < 0.84 and zombie_count < MAX_ZOMBIES:
        _spawn("box", LANES[randi() % 3], d, Vector2(50, 50))
    elif r < 0.92:
        var ids := ["speed", "shield", "double_jump", "magnet"]
        _spawn("power", LANES[randi() % 3], d, Vector2(50, 50), 60.0, ids[randi() % ids.size()])
    else:
        var free := _obstacle_row(d)
        _coin_line(d + 120.0, free)


## Walls / rocks in two lanes; returns the free lane index.
func _obstacle_row(d: float) -> int:
    var free := randi() % 3
    for i in 3:
        if i == free:
            continue
        if randf() < 0.5:
            _spawn("wall", LANES[i], d, Vector2(100, 50), 105.0)
        else:
            _spawn("rock", LANES[i], d, Vector2(90, 50), 55.0)
            _coin_arc(LANES[i], d)
    return free


## Coins floating in an arc above a jumpable obstacle (Subway Surfers style).
func _coin_arc(wx: float, d: float) -> void:
    for k in 5:
        var u := float(k - 2) / 2.0
        var c := _spawn("coin", wx, d + float(k - 2) * (110.0 if flat else 70.0), Vector2(36, 36))
        c.elev = 45.0 + 100.0 * (1.0 - u * u)


func _coin_line(d: float, lane_idx: int) -> void:
    for k in 5:
        _spawn("coin", LANES[lane_idx], d + float(k) * (130.0 if flat else 80.0), Vector2(36, 36))


func _spawn_deco(side: int, d: float) -> void:
    var r := randf()
    var t: Thing
    if flat:
        if r < 0.25:
            t = _spawn("tree", side * (ROAD_HALF + 50.0 + randf() * 150.0), d, Vector2(60, 60), 100.0 + randf() * 70.0)
        elif r < 0.42:
            t = _spawn("lamp", side * (ROAD_HALF + 32.0), d, Vector2(20, 20), 150.0)
        elif r < 0.58:
            t = _spawn("tomb", side * (ROAD_HALF + 50.0 + randf() * 130.0), d, Vector2(40, 40), 60.0)
        elif r < 0.70:
            t = _spawn("fence", side * (ROAD_HALF + 72.0), d, Vector2(120, 20), 70.0)
        elif r < 0.82:
            t = _spawn("barrel", side * (ROAD_HALF + 40.0 + randf() * 60.0), d, Vector2(40, 40), 40.0)
        else:
            t = _spawn("building", side * (ROAD_HALF + 135.0 + randf() * 30.0), d, Vector2(150, 40), 200.0 + randf() * 160.0)
    elif r < 0.22:
        t = _spawn("tree", side * (ROAD_HALF + 90.0 + randf() * 240.0), d, Vector2(60, 60), 100.0 + randf() * 70.0)
    elif r < 0.40:
        t = _spawn("lamp", side * (ROAD_HALF + 34.0), d, Vector2(20, 20), 150.0)
    elif r < 0.55:
        t = _spawn("tomb", side * (ROAD_HALF + 60.0 + randf() * 160.0), d, Vector2(40, 40), 60.0)
    elif r < 0.68:
        t = _spawn("fence", side * (ROAD_HALF + 48.0), d, Vector2(120, 20), 70.0)
    elif r < 0.78:
        t = _spawn("barrel", side * (ROAD_HALF + 40.0 + randf() * 60.0), d, Vector2(40, 40), 40.0)
    else:
        t = _spawn("building", side * (ROAD_HALF + 330.0 + randf() * 300.0), d, Vector2(150, 40), 200.0 + randf() * 220.0)
    t.passive = true


# ============================================================
#  INPUT
# ============================================================
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_LEFT, KEY_A:
                _move(-1)
            KEY_RIGHT, KEY_D:
                _move(1)
            KEY_UP, KEY_W, KEY_SPACE:
                _jump()
            KEY_DOWN, KEY_S:
                _slide()
            KEY_ESCAPE, KEY_P:
                _toggle_pause()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            press_pos = event.position
            pressing = true
        elif pressing:
            pressing = false
            var dv: Vector2 = event.position - press_pos
            if dv.length() < 24.0:
                _jump()
            elif absf(dv.x) > absf(dv.y):
                _move(1 if dv.x > 0.0 else -1)
            elif dv.y < 0.0:
                _jump()
            else:
                _slide()


func _can_act() -> bool:
    return running and not get_tree().paused


func _move(dir: int) -> void:
    if _can_act():
        lane = clampi(lane + dir, 0, 2)


func _jump() -> void:
    if not _can_act():
        return
    if z <= 0.0 and z_vel <= 0.0:
        slide_t = 0.0
        z_vel = JUMP_VEL
        jump_t = 0.0
        jumps_used = 1
        Global.play_sfx("jump")
    elif effects["double_jump"] > 0.0 and jumps_used < 2:
        z_vel = JUMP_VEL
        jump_t = 0.0
        jumps_used = 2
        Global.play_sfx("jump")


func _slide() -> void:
    if not _can_act():
        return
    if z > 0.0 or z_vel > 0.0:
        z_vel = -9.0  # fast-fall
    else:
        slide_t = SLIDE_TIME
        Global.play_sfx("jump")


# ============================================================
#  BACKGROUND (drawn by the bg node, always behind everything)
# ============================================================
func _proj(wx: float, d: float) -> Vector2:
    var sc := D0 / (D0 + d)
    return Vector2(CX + (wx - cam_x) * sc, HORIZON + SPAN * sc)


func _ridge(par: float, amp: float, seed_v: float, col: Color) -> void:
    var pts := PackedVector2Array()
    pts.append(Vector2(-40.0, HORIZON + 4.0))
    var x := -40.0
    while x <= W + 40.0:
        var px := x + cam_x * par
        var n := sin(px * 0.011 + seed_v) * 0.5 + sin(px * 0.027 + seed_v * 1.7) * 0.3 + sin(px * 0.061 + seed_v * 3.1) * 0.2
        pts.append(Vector2(x, HORIZON - amp * (0.55 + 0.45 * n)))
        x += 20.0
    pts.append(Vector2(W + 40.0, HORIZON + 4.0))
    bg.draw_colored_polygon(pts, col)


func _draw_bg() -> void:
    if flat:
        _draw_bg_flat()
        return
    var t_ms := float(Time.get_ticks_msec())
    var tsec := t_ms * 0.001
    var acc := accent

    # ---- sky ----
    bg.draw_polygon(
        PackedVector2Array([Vector2(-40, -40), Vector2(W + 40, -40), Vector2(W + 40, HORIZON + 2), Vector2(-40, HORIZON + 2)]),
        PackedColorArray([sky_top, sky_top, sky_hz, sky_hz]))
    for i in 70:
        var hv := absi(hash(i * 31 + 7))
        var sx := float(hv % 960)
        var sy := float((hv / 7) % 150)
        var a := 0.35 + 0.35 * sin(t_ms * 0.002 + float(i))
        bg.draw_rect(Rect2(sx, sy, 2, 2), Color(1, 1, 1, a))
    # shooting star every 8 seconds
    var ph := fmod(tsec, 8.0)
    if ph < 0.7:
        var u := ph / 0.7
        var p0 := Vector2(150.0 + float(int(tsec / 8.0) % 5) * 120.0 + u * 220.0, 20.0 + u * 90.0)
        bg.draw_line(p0, p0 - Vector2(60, 25), Color(1, 1, 1, 1.0 - u), 2.0)
    # moon with halo and craters
    var mp := Vector2(800, 76)
    for i in 5:
        bg.draw_circle(mp, 74.0 - float(i) * 11.0, Color(1.0, 1.0, 0.85, 0.03 * float(i + 1)))
    bg.draw_circle(mp, 30.0, Color("f2efd4"))
    bg.draw_circle(mp + Vector2(-9, -6), 7.0, Color("d6d2b4"))
    bg.draw_circle(mp + Vector2(8, 8), 5.0, Color("d6d2b4"))
    bg.draw_circle(mp + Vector2(10, -12), 4.0, Color("d6d2b4"))
    # clouds
    for i in 4:
        var cx := fmod(float(i) * 330.0 + t_ms * 0.01, W + 240.0) - 120.0
        var cy := 55.0 + float(i) * 28.0
        var cc := Color(sky_hz.r, sky_hz.g, sky_hz.b, 0.45)
        bg.draw_circle(Vector2(cx, cy), 22.0, cc)
        bg.draw_circle(Vector2(cx + 26, cy - 8), 28.0, cc)
        bg.draw_circle(Vector2(cx + 56, cy), 22.0, cc)
        bg.draw_rect(Rect2(cx, cy, 56, 22), cc)
    # horizon glow
    bg.draw_polygon(
        PackedVector2Array([Vector2(-40, HORIZON - 70), Vector2(W + 40, HORIZON - 70), Vector2(W + 40, HORIZON + 4), Vector2(-40, HORIZON + 4)]),
        PackedColorArray([Color(sky_hz, 0.0), Color(sky_hz, 0.0), Color(sky_hz, 0.45), Color(sky_hz, 0.45)]))
    # mountains (two parallax layers) + city skyline
    _ridge(0.05, 95.0, 1.3, sky_hz.lerp(sky_top, 0.6).darkened(0.1))
    _ridge(0.10, 60.0, 4.1, sky_top.lerp(Color("04050c"), 0.55))
    for i in 25:
        var hv2 := absi(hash(i * 13 + 5))
        var bh := 14.0 + float(hv2 % 55)
        var bx := float(i) * 40.0 - cam_x * 0.08
        bg.draw_rect(Rect2(bx, HORIZON - bh, 38, bh + 3), Color("0b1030"))
        if hv2 % 3 == 0:
            bg.draw_rect(Rect2(bx + 8, HORIZON - bh + 7, 3, 4), Color("f5d76e"))
            bg.draw_rect(Rect2(bx + 22, HORIZON - bh + 14, 3, 4), Color("f5d76e"))
        if hv2 % 5 == 0:
            bg.draw_rect(Rect2(bx + 3, HORIZON - bh - 2, 32, 3), Color(acc, 0.8))

    # ---- ground ----
    bg.draw_polygon(
        PackedVector2Array([Vector2(-40, HORIZON), Vector2(W + 40, HORIZON), Vector2(W + 40, H + 40), Vector2(-40, H + 40)]),
        PackedColorArray([haze_col, haze_col, Color("06070c"), Color("06070c")]))

    # ---- road ----
    var s_far := 0.02
    var s_b := (H + 4.0 - HORIZON) / SPAN
    var y_far := HORIZON + SPAN * s_far
    var xl_f := CX + (-ROAD_HALF - cam_x) * s_far
    var xr_f := CX + (ROAD_HALF - cam_x) * s_far
    var xl_b := CX + (-ROAD_HALF - cam_x) * s_b
    var xr_b := CX + (ROAD_HALF - cam_x) * s_b
    bg.draw_polygon(
        PackedVector2Array([Vector2(xl_f, y_far), Vector2(xr_f, y_far), Vector2(xr_b, H + 4), Vector2(xl_b, H + 4)]),
        PackedColorArray([Color("1b2036"), Color("1b2036"), Color("626980"), Color("626980")]))
    # moving asphalt bands give a strong sense of speed
    var boff := fmod(scroll, 100.0)
    for k in range(-3, 24):
        var b1 := maxf(float(k) * 100.0 - boff, -250.0)
        var b2 := float(k) * 100.0 - boff + 50.0
        if b2 <= b1:
            continue
        bg.draw_polygon(
            PackedVector2Array([_proj(-ROAD_HALF, b1), _proj(ROAD_HALF, b1), _proj(ROAD_HALF, b2), _proj(-ROAD_HALF, b2)]),
            PackedColorArray([Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.035)]))
    # cracks and blood stains scrolling by
    var dec_i := int(floor(scroll / 260.0))
    var dec_off := fmod(scroll, 260.0)
    for k in range(-1, 14):
        var dd := float(k) * 260.0 - dec_off
        if dd < -250.0:
            continue
        var hv3 := absi(hash((dec_i + k) * 17 + 3))
        var dx := float(hv3 % 400) - 200.0
        var p1 := _proj(dx, dd)
        var sc1 := D0 / (D0 + dd)
        if hv3 % 3 == 0:
            bg.draw_set_transform(p1, 0.0, Vector2(1.0, 0.3))
            bg.draw_circle(Vector2.ZERO, 16.0 * sc1, Color(0.45, 0.02, 0.04, 0.45))
            bg.draw_circle(Vector2(10.0 * sc1, 4.0 * sc1), 7.0 * sc1, Color(0.45, 0.02, 0.04, 0.4))
            bg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        else:
            var p2 := _proj(dx + float(hv3 % 40) - 20.0, dd + 30.0)
            bg.draw_line(p1, p2, Color(0, 0, 0, 0.35), maxf(1.0, 2.5 * sc1))
    # red/white rumble strips on both edges
    var seg := 120.0
    var base_i := int(floor(scroll / seg))
    var off3 := fmod(scroll, seg)
    for k in range(-3, 26):
        var c1 := maxf(float(k) * seg - off3, -250.0)
        var c2 := float(k) * seg - off3 + seg
        if c2 <= c1:
            continue
        var col := Color("d93a3a") if posmod(base_i + k, 2) == 0 else Color("e8e8f0")
        for side in [-1.0, 1.0]:
            var xa: float = side * ROAD_HALF
            var xb: float = side * (ROAD_HALF + 18.0)
            bg.draw_polygon(
                PackedVector2Array([_proj(xa, c1), _proj(xb, c1), _proj(xb, c2), _proj(xa, c2)]),
                PackedColorArray([col, col, col, col]))
    # glowing neon edges
    for side2 in [-1.0, 1.0]:
        var ea := _proj(side2 * (ROAD_HALF + 18.0), -250.0)
        var eb := _proj(side2 * (ROAD_HALF + 18.0), 3000.0)
        bg.draw_line(ea, eb, Color(acc, 0.12 + 0.05 * sin(tsec * 3.0)), 16.0)
        bg.draw_line(ea, eb, Color(acc, 0.85), 3.0)
    # glowing lane dashes
    var off := fmod(scroll, 200.0)
    for k in range(-1, 16):
        var d1 := maxf(float(k) * 200.0 - off, -250.0)
        var d2 := float(k) * 200.0 - off + 90.0
        if d2 <= d1:
            continue
        var s1 := D0 / (D0 + d1)
        for sep in [-LANE_W / 2.0, LANE_W / 2.0]:
            var la := _proj(sep, d1)
            var lb := _proj(sep, d2)
            bg.draw_line(la, lb, Color(acc, 0.12), maxf(2.0, 14.0 * s1))
            bg.draw_line(la, lb, Color(1, 1, 1, 0.5), maxf(1.0, 6.0 * s1))
    # low fog near the horizon
    bg.draw_polygon(
        PackedVector2Array([Vector2(-40, HORIZON + 2), Vector2(W + 40, HORIZON + 2), Vector2(W + 40, HORIZON + 110), Vector2(-40, HORIZON + 110)]),
        PackedColorArray([Color(sky_hz, 0.4), Color(sky_hz, 0.4), Color(sky_hz, 0.0), Color(sky_hz, 0.0)]))


## Flat 2D background: a straight road scrolling down the screen.
func _draw_bg_flat() -> void:
    var tsec := float(Time.get_ticks_msec()) * 0.001
    var acc := accent
    var sy := scroll * FLAT_K
    var dark_ground := haze_col.darkened(0.35)
    bg.draw_polygon(
        PackedVector2Array([Vector2(-40, -40), Vector2(W + 40, -40), Vector2(W + 40, H + 40), Vector2(-40, H + 40)]),
        PackedColorArray([dark_ground, dark_ground, haze_col, haze_col]))
    var xl := CX - ROAD_HALF - cam_x
    var xr := CX + ROAD_HALF - cam_x

    # cracks and debris on the ground beside the road
    var step := 90.0
    var base_i := int(floor(sy / step))
    var off := fmod(sy, step)
    for row in range(-1, int(H / step) + 2):
        var idx := base_i - row
        var y := float(row) * step + off
        for col in 6:
            var hv := absi(hash(idx * 31 + col * 7))
            var gx := float(hv % 960)
            if absf(gx - (CX - cam_x)) < ROAD_HALF + 34.0:
                continue
            if hv % 3 == 0:
                bg.draw_line(Vector2(gx, y + float(hv % 40)), Vector2(gx + 18.0, y + float(hv % 40) + 6.0), Color(0, 0, 0, 0.35), 2.0)
            elif hv % 3 == 1:
                bg.draw_circle(Vector2(gx, y + float(hv % 50)), 2.0 + float(hv % 4), Color(0, 0, 0, 0.25))

    # road
    bg.draw_rect(Rect2(xl, -20, xr - xl, H + 40), Color("3a4158"))
    var edge_dark := Color(0, 0, 0, 0.3)
    var edge_clear := Color(0, 0, 0, 0.0)
    bg.draw_polygon(PackedVector2Array([Vector2(xl, -20), Vector2(xl + 70, -20), Vector2(xl + 70, H + 20), Vector2(xl, H + 20)]), PackedColorArray([edge_dark, edge_clear, edge_clear, edge_dark]))
    bg.draw_polygon(PackedVector2Array([Vector2(xr - 70, -20), Vector2(xr, -20), Vector2(xr, H + 20), Vector2(xr - 70, H + 20)]), PackedColorArray([edge_clear, edge_dark, edge_dark, edge_clear]))
    var bo := fmod(sy, 60.0)
    for k in range(-1, int(H / 60.0) + 2):
        bg.draw_rect(Rect2(xl, float(k) * 60.0 + bo, xr - xl, 30), Color(1, 1, 1, 0.03))
    # cracks and blood stains scrolling by
    var dstep := 170.0
    var dbase := int(floor(sy / dstep))
    var doff := fmod(sy, dstep)
    for row in range(-1, int(H / dstep) + 2):
        var di := dbase - row
        var dy := float(row) * dstep + doff
        var hd := absi(hash(di * 17 + 3))
        var dx := xl + 30.0 + float(hd % int(maxf(1.0, xr - xl - 60.0)))
        if hd % 3 == 0:
            bg.draw_set_transform(Vector2(dx, dy), 0.0, Vector2(1.0, 0.45))
            bg.draw_circle(Vector2.ZERO, 16.0, Color(0.45, 0.02, 0.04, 0.45))
            bg.draw_circle(Vector2(10, 4), 7.0, Color(0.45, 0.02, 0.04, 0.4))
            bg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        else:
            bg.draw_line(Vector2(dx, dy), Vector2(dx + float(hd % 40) - 20.0, dy + 26.0), Color(0, 0, 0, 0.35), 2.0)
    # red / white rumble strips along both edges
    var seg := 36.0
    var sbase := int(floor(sy / seg))
    var soff := fmod(sy, seg)
    for row in range(-1, int(H / seg) + 2):
        var scol := Color("d93a3a") if posmod(sbase - row, 2) == 0 else Color("e8e8f0")
        var syy := float(row) * seg + soff
        bg.draw_rect(Rect2(xl - 16, syy, 16, seg), scol)
        bg.draw_rect(Rect2(xr, syy, 16, seg), scol)
    # glowing neon edges
    for ex in [xl - 16.0, xr + 16.0]:
        bg.draw_line(Vector2(ex, -20), Vector2(ex, H + 20), Color(acc, 0.12 + 0.05 * sin(tsec * 3.0)), 14.0)
        bg.draw_line(Vector2(ex, -20), Vector2(ex, H + 20), Color(acc, 0.85), 3.0)
    # glowing lane dashes
    var lo := fmod(sy, 60.0)
    for row in range(-1, int(H / 60.0) + 2):
        var ly := float(row) * 60.0 + lo
        for sep in [-LANE_W / 2.0, LANE_W / 2.0]:
            var lx: float = CX + sep - cam_x
            bg.draw_line(Vector2(lx, ly), Vector2(lx, ly + 27.0), Color(acc, 0.12), 12.0)
            bg.draw_line(Vector2(lx, ly), Vector2(lx, ly + 27.0), Color(1, 1, 1, 0.5), 5.0)


## Speed streaks flying past the camera (drawn on top of the world).
func _draw_fx() -> void:
    var strength := clampf((speed - 650.0) / 350.0, 0.0, 1.0)
    if effects["speed"] > 0.0:
        strength = maxf(strength, 0.8)
    if strength <= 0.05:
        return
    if flat:
        var seed_f := int(Time.get_ticks_msec() / 60)
        for i in 18:
            var hf := absi(hash(i * 97 + seed_f))
            var fxx := float(hf % 960)
            var fyy := float((hf / 7) % 540)
            fx.draw_line(Vector2(fxx, fyy), Vector2(fxx, fyy + 40.0 + float(hf % 80)), Color(1, 1, 1, 0.14 * strength), 2.0)
        return
    var c := Vector2(CX, HORIZON + 60.0)
    var seed_t := int(Time.get_ticks_msec() / 70)
    for i in 26:
        var hv := absi(hash(i * 97 + seed_t))
        var dir := Vector2.from_angle(float(hv % 1000) / 1000.0 * TAU)
        var r0 := 300.0 + float((hv / 13) % 260)
        fx.draw_line(c + dir * r0, c + dir * (r0 + 40.0 + float(hv % 60)), Color(1, 1, 1, 0.16 * strength), 2.0)


# ============================================================
#  UI
# ============================================================
func _setup_ui() -> void:
    # HUD labels, effect rows, vignette and the pause button are real nodes in game.tscn
    for id in ["speed", "shield", "double_jump", "magnet"]:
        var row: Control = get_node("UI/EffectRows/Row_" + id)
        effect_rows[id] = [row, row.get_node("Value")]
    var pb: Button = $UI/PauseButton
    pb.theme = Global.ui_theme()
    pb.pressed.connect(func(): Global.play_sfx("click"))
    pb.pressed.connect(_toggle_pause)

    var pp := _make_overlay("PAUSED")
    pause_panel = pp[0]
    var pv: VBoxContainer = pp[1]
    Global.make_button("Resume", pv, _resume)
    Global.make_button("Restart", pv, _restart)
    Global.make_button("Settings", pv, _open_popup.bind("settings"))
    Global.make_button("Leave", pv, _leave)


func _make_overlay(title: String) -> Array:
    var root := OVERLAY_SCENE.instantiate() as Control
    root.theme = Global.ui_theme()
    root.visible = false
    (root.get_node("Center/Panel/VBox/Title/TitleLabel") as Label).text = title
    ui.add_child(root)
    return [root, root.get_node("Center/Panel/VBox")]


func _update_hud() -> void:
    score_label.text = "%d m" % int(distance / 100.0)
    speed_label.text = "SPEED %d%%" % int(speed / BASE_SPEED * 100.0)
    speed_label.add_theme_color_override("font_color", Color("9be564").lerp(Color("ff5a3a"), clampf((speed - BASE_SPEED) / (MAX_SPEED * 1.2 - BASE_SPEED), 0.0, 1.0)))
    stumble_label.visible = stumble_t > 0.0
    if stumble_t > 0.0:
        stumble_label.text = "ONE MORE STUMBLE AND THEY GET YOU!   %.0fs" % stumble_t
        stumble_label.modulate.a = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.012)
    var cm := mini(5, 1 + combo / 10)
    var ctext := "    Combo x%d" % cm if cm > 1 else ""
    coin_label.text = "Coins: %d    Zombies: %d%s" % [run_coins, zombie_count, ctext]
    for id in effect_rows.keys():
        var pair: Array = effect_rows[id]
        var active: bool = effects[id] > 0.0
        (pair[0] as Control).visible = active
        if active:
            (pair[1] as Label).text = "%.1fs" % effects[id]


func _show_message(text: String) -> void:
    msg_label.text = text
    msg_timer = 3.5
    msg_label.modulate.a = 1.0


func _show_game_over(meters: int) -> void:
    var o := _make_overlay("GAME OVER")
    over_panel = o[0]
    var v: VBoxContainer = o[1]
    Global.make_label("Distance: %d m" % meters, 24, v)
    Global.make_label("Coins collected: %d" % run_coins, 22, v, Color("ffd34d"))
    Global.make_label("Best: %d m" % Global.best, 22, v)
    if not revived and Global.coins >= REVIVE_COST:
        Global.make_button("Revive (%d coins)" % REVIVE_COST, v, _revive)
    Global.make_button("Play Again", v, _restart)
    Global.make_button("Shop", v, _goto_shop)
    Global.make_button("Main Menu", v, _leave)
    over_panel.visible = true


# ============================================================
#  PAUSE MENU
# ============================================================
func _toggle_pause() -> void:
    if game_over or popup_open:
        return
    if pause_panel.visible:
        _resume()
    else:
        get_tree().paused = true
        pause_panel.visible = true


func _resume() -> void:
    pause_panel.visible = false
    get_tree().paused = false


func _restart() -> void:
    _bank_stats()
    get_tree().paused = false
    Global.goto("res://scenes/game.tscn")


func _leave() -> void:
    _bank_stats()
    Global.goto("res://scenes/menu.tscn")


func _goto_shop() -> void:
    _bank_stats()
    Global.goto("res://scenes/shop.tscn")


func _open_popup(page: String) -> void:
    var p := SETTINGS_SCENE.instantiate()
    p.closed.connect(func(): popup_open = false)
    popup_open = true
    ui.add_child(p)


## Adds this run's progress to the lifetime stats (safe to call more than once).
func _bank_stats() -> void:
    var meters := int(distance / 100.0)
    if meters > Global.best:
        Global.best = meters
    Global.bank_run(meters - banked_m, run_coins - banked_coins, boxes_opened - banked_boxes, not run_counted)
    run_counted = true
    banked_m = meters
    banked_coins = run_coins
    banked_boxes = boxes_opened
    Global.save_game()


## One-time continue after the zombies catch you.
func _revive() -> void:
    if revived or Global.coins < REVIVE_COST:
        return
    Global.coins -= REVIVE_COST
    revived = true
    game_over = false
    running = true
    gap = 200.0
    stumbles = 0
    stumble_t = 0.0
    attack_t = 0.0
    invuln = 2.5
    speed = BASE_SPEED
    Global.play_sfx("power")
    if over_panel != null:
        over_panel.queue_free()
        over_panel = null
    for child in things.get_children():
        var t := child as Thing
        if (t.kind == "wall" or t.kind == "rock" or t.kind == "pit" or t.kind == "beam") and t.d < 500.0:
            t.queue_free()
    Global.save_game()


## Sky slowly changes: night -> sunset -> neon dusk (every 600 m).
func _update_theme() -> void:
    var phase := fmod(distance / 100.0 / 600.0, 3.0)
    var i0 := int(phase)
    var i1 := (i0 + 1) % 3
    var t := smoothstep(0.7, 1.0, phase - float(i0))
    var a: Dictionary = themes[i0]
    var b: Dictionary = themes[i1]
    sky_top = (a["top"] as Color).lerp(b["top"], t)
    sky_hz = (a["hz"] as Color).lerp(b["hz"], t)
    haze_col = (a["haze"] as Color).lerp(b["haze"], t)
    accent = (a["accent"] as Color).lerp(b["accent"], t)
