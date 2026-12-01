@tool
extends Node2D
## One world object (hero, zombie, obstacle, pickup, scenery).
## game.gd sets position (ground point on screen) and scale (perspective) every frame.
## Everything here is drawn at scale 1 with the origin at the object's feet.

@export var kind := "":
    set(v):
        kind = v
        queue_redraw()
@export var entity := "":      # sprite folder under res://assets/, e.g. "chars/boy" or "zombies/kid"
    set(v):
        entity = v
        queue_redraw()
@export var anim_name := "run":
    set(v):
        anim_name = v
        queue_redraw()
@export var frame_idx := 0:
    set(v):
        frame_idx = v
        queue_redraw()
@export var auto_fps := 0.0    # > 0 = advance frames automatically
@export var sprite_scale := 1.5:
    set(v):
        sprite_scale = v
        queue_redraw()

var wx := 0.0             # world x (across the road)
var d := 0.0              # depth ahead of the player (0 = player, bigger = further)
@export var wsize := Vector2(60, 60):   # width across road, length along road (collision)
    set(v):
        wsize = v
        queue_redraw()
@export var h := 60.0:                  # visual height in pixels
    set(v):
        h = v
        queue_redraw()
var hit := false
@export var passive := false            # scenery: never collides

var z := 0.0              # jump height (player)
var shield_on := false
var speed_on := false
@export var label := "":                # power-up id: speed / shield / double_jump / magnet
    set(v):
        label = v
        queue_redraw()
@export var variant := 0:
    set(v):
        variant = v
        queue_redraw()
var anim := 0.0
var age := 0.0
@export var elev := 45.0:               # coin height above the road (arcs over obstacles)
    set(v):
        elev = v
        queue_redraw()

static var _frame_cache := {}


## Frame textures for e.g. ("chars/boy", "run"). Works in the editor too (no autoload needed).
static func _frames(ent: String, anim_n: String) -> Array:
    var key := ent + "/" + anim_n
    if not _frame_cache.has(key):
        var arr: Array = []
        var i := 0
        while ResourceLoader.exists("res://assets/%s/%s_%d.png" % [ent, anim_n, i]):
            arr.append(load("res://assets/%s/%s_%d.png" % [ent, anim_n, i]))
            i += 1
        _frame_cache[key] = arr
    var res: Array = _frame_cache[key]
    if res.is_empty() and anim_n == "attack":
        return _frames(ent, "run")   # zombies have no attack art: reuse the run cycle
    return res


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    anim = randf() * 10.0


func _process(delta: float) -> void:
    anim += delta
    age += delta
    if kind == "burst" and age > 0.7 and not Engine.is_editor_hint():
        queue_free()
        return
    if auto_fps > 0.0:
        var n := _frames(entity, anim_name).size()
        if n > 0:
            frame_idx = int(anim * auto_fps) % n
    queue_redraw()


func _draw() -> void:
    var font := ThemeDB.fallback_font
    match kind:
        "wall":
            if variant % 2 == 0:
                _draw_barricade()
            else:
                _draw_wreck()
        "rock":
            match variant % 3:
                0:
                    _draw_crates()
                1:
                    _draw_tires()
                _:
                    _draw_wire()
        "pit":
            _draw_toxic_pit()
        "beam":
            _draw_gantry()
        "coin":
            if elev > 60.0:
                draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.22))
                draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.3))
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
            var cf := _frames("pickup", "coin")
            if cf.size() > 0:
                var ct: Texture2D = cf[int(anim * 10.0) % cf.size()]
                var cwid := ct.get_width() * 0.43
                var chei := ct.get_height() * 0.43
                draw_texture_rect(ct, Rect2(-cwid / 2.0, -elev - chei / 2.0, cwid, chei), false)
            else:
                var cw := maxf(0.25, absf(cos(anim * 4.0)))
                draw_set_transform(Vector2(0, -elev), 0.0, Vector2(cw, 1.0))
                draw_circle(Vector2.ZERO, 15.0, Color("ffd34d"))
                draw_circle(Vector2.ZERO, 10.0, Color("f2b400"))
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        "box":
            var bf := _frames("pickup", "box")
            if bf.size() >= 5:
                _draw_icon(bf, _pingpong(bf.size() - 1), 6.0, 115.0 / float(bf[0].get_height()), -75.0)
            else:
                var yo := -50.0 + sin(anim * 3.0) * 4.0
                draw_rect(Rect2(-26, yo - 26, 52, 52), Color("ff9f1c"))
                draw_rect(Rect2(-26, yo - 26, 52, 52), Color("fff3c4"), false, 4.0)
                draw_string(font, Vector2(-14, yo + 14), "?", HORIZONTAL_ALIGNMENT_CENTER, 28, 42, Color("3b1f00"))
        "burst":
            var xf := _frames("pickup", "box")
            if xf.size() >= 5:
                var grow := (115.0 / float(xf[0].get_height())) * (1.0 + age * 0.9)
                _draw_icon(xf, [xf.size() - 1], 1.0, grow, -80.0 - age * 40.0, clampf(1.0 - age / 0.7, 0.0, 1.0), false)
        "power":
            var pf := _frames("pickup", label)
            if pf.size() > 0:
                var pk := 115.0 / float(pf[0].get_height())
                _draw_icon(pf, _pingpong(pf.size()), 7.0, pk, -75.0)
            elif label == "magnet":
                var my := -65.0 + sin(anim * 3.0) * 4.0
                draw_circle(Vector2(0, my), 36.0 + sin(anim * 5.0) * 2.0, Color(1.0, 0.3, 0.3, 0.2))
                draw_circle(Vector2(0, my), 22.0, Color("e03030"))
                draw_circle(Vector2(0, my), 10.0, Color("e8e8f0"))
            else:
                var c := Color("ffb43a")
                var txt := "SPD"
                if label == "shield":
                    c = Color("4fd8ff")
                    txt = "SHD"
                elif label == "double_jump":
                    c = Color("7dff7d")
                    txt = "2J"
                var py := -55.0 + sin(anim * 3.0) * 4.0
                draw_circle(Vector2(0, py), 24.0, c)
                draw_string(font, Vector2(-20, py + 6), txt, HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color.BLACK)
        "tree":
            _draw_dead_tree()
        "lamp":
            _draw_lamp()
        "building":
            _draw_building()
        "tomb":
            _draw_tomb()
        "fence":
            _draw_fence()
        "barrel":
            _draw_barrel()
        "player", "zombie":
            var off := Vector2(0.0, -z * 110.0)
            draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.26))
            draw_circle(Vector2.ZERO, 50.0 * (1.0 - z * 0.2), Color(0, 0, 0, 0.5))
            draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
            var frs := _frames(entity, anim_name)
            if frs.size() > 0:
                var tex: Texture2D = frs[clampi(frame_idx, 0, frs.size() - 1)]
                var attacking := anim_name == "attack"
                var lunge := 1.0 + (0.08 * sin(anim * 18.0) if attacking else 0.0)
                var tint_c := Color(1.0, 0.75, 0.75) if attacking else Color.WHITE
                var tw := tex.get_width() * sprite_scale * lunge
                var th := tex.get_height() * sprite_scale * lunge
                draw_texture_rect(tex, Rect2(off + Vector2(-tw / 2.0, -th), Vector2(tw, th)), false, tint_c)
                if speed_on:
                    for i in 4:
                        var lx := -50.0 + i * 33.0
                        var ly := -th * 0.9 + fmod(anim * 300.0 + i * 37.0, 60.0)
                        draw_line(off + Vector2(lx, ly), off + Vector2(lx, ly + 28.0), Color(1, 1, 1, 0.5), 3.0)
                if shield_on:
                    draw_arc(off + Vector2(0, -th * 0.5), th * 0.65, 0.0, TAU, 40, Color(0.35, 0.85, 1.0, 0.9), 4.0)
            else:
                draw_circle(off + Vector2(0, -40), 30.0, Color("4f9a3c") if kind == "zombie" else Color("e8b070"))


## 0,1,2,..,n-1,..,2,1 so icon animations glow up and back down smoothly.
func _pingpong(n: int) -> Array:
    var seq: Array = []
    for i in n:
        seq.append(i)
    for i in range(n - 2, 0, -1):
        seq.append(i)
    return seq


## Draws one animated pickup icon centered at (0, yc), with a soft ground shadow.
func _draw_icon(frs: Array, seq: Array, fps: float, k: float, yc: float, alpha: float = 1.0, bob: bool = true) -> void:
    var idx: int = seq[int(anim * fps) % seq.size()]
    var tex: Texture2D = frs[clampi(idx, 0, frs.size() - 1)]
    var tw := tex.get_width() * k
    var th := tex.get_height() * k
    var off := sin(anim * 3.0) * 4.0 if bob else 0.0
    if bob:
        draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.25))
        draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.35))
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    draw_texture_rect(tex, Rect2(-tw / 2.0, yc + off - th / 2.0, tw, th), false, Color(1, 1, 1, alpha))


# ============================================================
#  Drawing helpers
# ============================================================
func _shadow(rx: float, a: float = 0.5) -> void:
    draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.22))
    draw_circle(Vector2.ZERO, rx, Color(0, 0, 0, a))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _glow(pos: Vector2, r: float, c: Color, a: float = 0.4) -> void:
    for i in 4:
        draw_circle(pos, r * (1.0 - i * 0.22), Color(c.r, c.g, c.b, a / 4.0))


func _stripes(rect: Rect2, n: int, c1: Color, c2: Color) -> void:
    var sw := rect.size.x / float(n)
    for i in n:
        draw_rect(Rect2(rect.position.x + i * sw, rect.position.y, sw, rect.size.y), c1 if i % 2 == 0 else c2)


# ---------------- obstacles ----------------
func _draw_barricade() -> void:
    var w := wsize.x
    var hh := h
    _shadow(w * 0.62)
    var body := PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.36, -hh * 0.55), Vector2(-w * 0.36, -hh * 0.55)])
    draw_colored_polygon(body, Color("8c92a0"))
    draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.36, -hh * 0.55), Vector2(w * 0.36, -hh * 0.55), Vector2(w * 0.3, -hh * 0.62), Vector2(-w * 0.3, -hh * 0.62)]), Color("b4bac8"))
    draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), Color("3a3f4d"), 3.0)
    _stripes(Rect2(-w * 0.41, -hh * 0.40, w * 0.82, hh * 0.18), 8, Color("f2c230"), Color("1a1a1a"))
    var pole := Color("5a6275")
    draw_rect(Rect2(-w * 0.38, -hh, 6, hh * 0.45), pole)
    draw_rect(Rect2(w * 0.38 - 6, -hh, 6, hh * 0.45), pole)
    _stripes(Rect2(-w * 0.44, -hh, w * 0.88, 12), 10, Color("d93a3a"), Color("f0f0f0"))
    var wire := PackedVector2Array()
    for i in 11:
        wire.append(Vector2(-w * 0.44 + i * w * 0.088, -hh * 0.78 + (6.0 if i % 2 == 0 else -6.0)))
    draw_polyline(wire, Color("c9ccd6"), 1.5)
    var on := sin(anim * 8.0) > 0.0
    var lp := Vector2(0, -hh - 10)
    draw_circle(lp, 7.0, Color("ff3b3b") if on else Color("5a1414"))
    if on:
        _glow(lp, 34.0, Color("ff2b2b"), 0.5)


func _draw_wreck() -> void:
    var w := wsize.x
    var hh := h
    _shadow(w * 0.6)
    var pal := [Color("7a1f2b"), Color("1f4a7a"), Color("5a5a28")]
    var body_c: Color = pal[variant % 3]
    draw_rect(Rect2(-w * 0.46, -hh * 0.16, w * 0.16, hh * 0.16), Color("111116"))
    draw_rect(Rect2(w * 0.30, -hh * 0.16, w * 0.16, hh * 0.16), Color("111116"))
    draw_rect(Rect2(-w * 0.5, -hh * 0.58, w, hh * 0.44), body_c)
    draw_rect(Rect2(-w * 0.5, -hh * 0.58, w, hh * 0.44), body_c.darkened(0.55), false, 3.0)
    var cab := PackedVector2Array([Vector2(-w * 0.4, -hh * 0.58), Vector2(w * 0.4, -hh * 0.58), Vector2(w * 0.3, -hh * 0.92), Vector2(-w * 0.3, -hh * 0.92)])
    draw_colored_polygon(cab, body_c.darkened(0.25))
    var win := PackedVector2Array([Vector2(-w * 0.32, -hh * 0.62), Vector2(w * 0.32, -hh * 0.62), Vector2(w * 0.24, -hh * 0.86), Vector2(-w * 0.24, -hh * 0.86)])
    draw_colored_polygon(win, Color("0b1420"))
    draw_line(Vector2(-w * 0.05, -hh * 0.86), Vector2(w * 0.08, -hh * 0.64), Color(1, 1, 1, 0.55), 1.5)
    draw_line(Vector2(w * 0.08, -hh * 0.64), Vector2(w * 0.2, -hh * 0.7), Color(1, 1, 1, 0.45), 1.5)
    draw_line(Vector2(-w * 0.05, -hh * 0.86), Vector2(-w * 0.2, -hh * 0.7), Color(1, 1, 1, 0.45), 1.5)
    draw_rect(Rect2(-w * 0.5, -hh * 0.2, w, hh * 0.07), Color("b9bcc8"))
    var tl := 0.6 + 0.4 * sin(anim * 6.0)
    for sx in [-1.0, 1.0]:
        var p := Vector2(sx * w * 0.38, -hh * 0.42)
        draw_rect(Rect2(p.x - 9, p.y - 5, 18, 10), Color("ff3030"))
        _glow(p, 22.0, Color("ff2020"), 0.35 * tl)
    for i in 3:
        var rise := fmod(anim * 30.0 + i * 24.0, 70.0)
        draw_circle(Vector2(sin(anim * 2.0 + i) * 8.0, -hh * 0.9 - rise), 8.0 + rise * 0.15, Color(0.6, 0.6, 0.65, 0.35 * (1.0 - rise / 70.0)))


func _crate(r: Rect2) -> void:
    draw_rect(r, Color("9b6b3c"))
    draw_rect(r, Color("3f2814"), false, 3.0)
    draw_line(r.position, r.position + r.size, Color("5a3a1c"), 3.0)
    draw_line(r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), Color("5a3a1c"), 3.0)
    draw_rect(r.grow(-4), Color("c79a62"), false, 1.0)


func _draw_crates() -> void:
    var w := wsize.x
    _shadow(w * 0.6)
    var cw := w * 0.5
    _crate(Rect2(-w * 0.5, -h * 0.5, cw, h * 0.5))
    _crate(Rect2(0, -h * 0.5, cw, h * 0.5))
    _crate(Rect2(-cw * 0.5, -h, cw, h * 0.5))


func _tire(c: Vector2, r: float) -> void:
    draw_circle(c, r, Color("141418"))
    draw_circle(c, r * 0.55, Color("3a3a44"))
    draw_circle(c, r * 0.25, Color("0c0c10"))
    draw_arc(c, r * 0.8, -2.6, -1.0, 10, Color(1, 1, 1, 0.18), 2.0)


func _draw_tires() -> void:
    _shadow(wsize.x * 0.55)
    _tire(Vector2(-22, -17), 17.0)
    _tire(Vector2(22, -17), 17.0)
    _tire(Vector2(0, -42), 16.0)


func _draw_wire() -> void:
    _shadow(wsize.x * 0.6)
    for stake_x in [-40.0, 40.0]:
        draw_rect(Rect2(stake_x - 3, -52, 6, 52), Color("5a4a3a"))
        draw_colored_polygon(PackedVector2Array([Vector2(stake_x, -52), Vector2(stake_x + 16, -46), Vector2(stake_x, -40)]), Color("e03030"))
    for i in 5:
        var c := Vector2(-36.0 + i * 18.0, -24.0)
        draw_arc(c, 19.0, 0.0, TAU, 18, Color("c4c8d4"), 2.5)
        draw_arc(c, 13.0, 0.4, TAU - 0.4, 14, Color("8a8ea0"), 1.5)
        for sp in 4:
            var ang := TAU * sp / 4.0 + float(i)
            draw_line(c + Vector2.from_angle(ang) * 19.0, c + Vector2.from_angle(ang) * 26.0, Color("e8eaf2"), 1.5)


func _draw_toxic_pit() -> void:
    var pw := wsize.x
    var ph := 36.0
    var green := Color(0.2, 1.0, 0.4, 0.38)
    var clear := Color(0.2, 1.0, 0.4, 0.0)
    draw_polygon(PackedVector2Array([Vector2(-pw / 2.0, -ph), Vector2(pw / 2.0, -ph), Vector2(pw / 2.0, -ph - 46.0), Vector2(-pw / 2.0, -ph - 46.0)]), PackedColorArray([green, green, clear, clear]))
    draw_rect(Rect2(-pw / 2.0 - 4, -ph - 4, pw + 8, ph + 8), Color("2a2a32"))
    draw_polygon(PackedVector2Array([Vector2(-pw / 2.0, -ph), Vector2(pw / 2.0, -ph), Vector2(pw / 2.0, 0), Vector2(-pw / 2.0, 0)]), PackedColorArray([Color("0a3a1a"), Color("0a3a1a"), Color("2fe36a"), Color("2fe36a")]))
    draw_rect(Rect2(-pw / 2.0 - 4, -ph - 4, pw + 8, ph + 8), Color("4a4a58"), false, 3.0)
    for i in 5:
        var sx := fmod(anim * 36.0 + i * pw / 5.0, pw) - pw / 2.0
        draw_line(Vector2(sx, -ph * 0.6), Vector2(sx + 34.0, -ph * 0.6), Color(0.75, 1.0, 0.85, 0.5), 2.0)
    for i in 8:
        var bx := -pw / 2.0 + fmod(float(i) * 97.0 + 40.0, pw)
        var rise := fmod(anim * 14.0 + float(i) * 6.0, ph * 0.7)
        draw_arc(Vector2(bx, -4.0 - rise), 3.0 + float(i % 3), 0.0, TAU, 8, Color(0.85, 1.0, 0.9, 0.7), 1.5)
    var on := sin(anim * 6.0) > 0.0
    for sx2 in [-1.0, 1.0]:
        var px: float = sx2 * (pw / 2.0 + 14.0)
        draw_rect(Rect2(px - 4, -ph - 22, 8, ph + 22), Color("3a3a44"))
        draw_circle(Vector2(px, -ph - 26), 5.0, Color("ffb020") if on else Color("5a3a08"))
        if on:
            _glow(Vector2(px, -ph - 26), 24.0, Color("ffb020"), 0.5)


func _draw_gantry() -> void:
    var bw := wsize.x
    var steel := Color("4b5365")
    _shadow(bw * 0.5, 0.3)
    for sx in [-1.0, 1.0]:
        var px: float = sx * (bw / 2.0 + 6.0)
        draw_rect(Rect2(px - 10, -h - 40, 20, h + 40), steel)
        draw_rect(Rect2(px - 10, -h - 40, 5, h + 40), Color("6b7489"))
        for i in 5:
            draw_line(Vector2(px - 10, -float(i) * (h + 40.0) / 5.0), Vector2(px + 10, -float(i + 1) * (h + 40.0) / 5.0), Color("2f3544"), 2.0)
    draw_rect(Rect2(-bw / 2.0 - 16, -h - 52, bw + 32, 16), steel)
    draw_rect(Rect2(-bw / 2.0 - 16, -h - 52, bw + 32, 4), Color("6b7489"))
    draw_rect(Rect2(-40, -h - 36, 80, 20), Color("0d0f14"))
    draw_string(ThemeDB.fallback_font, Vector2(-40, -h - 21), "SLIDE", HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color("ffd34d"))
    for cx in [-bw / 2.0 + 30.0, 0.0, bw / 2.0 - 30.0]:
        draw_line(Vector2(cx, -h - 36.0), Vector2(cx, -h), Color("9aa2b4"), 3.0)
    _stripes(Rect2(-bw / 2.0, -h, bw, 28), 15, Color("f2c230"), Color("1a1a1a"))
    draw_rect(Rect2(-bw / 2.0, -h, bw, 28), Color("0d0d0d"), false, 3.0)
    var flash := sin(anim * 7.0) > 0.0
    for sx3 in [-1.0, 1.0]:
        var lp := Vector2(sx3 * (bw / 2.0 - 14.0), -h - 10.0)
        var lit := flash if sx3 < 0.0 else not flash
        draw_circle(lp, 6.0, Color("ff3b3b") if lit else Color("4a1212"))
        if lit:
            _glow(lp, 30.0, Color("ff2b2b"), 0.55)


# ---------------- roadside scenery ----------------
func _draw_dead_tree() -> void:
    var k := h / 130.0
    var c := Color("1a1420")
    var s := 1.0 if variant % 2 == 0 else -1.0
    _shadow(30.0 * k, 0.4)
    draw_colored_polygon(PackedVector2Array([Vector2(-10 * k, 0), Vector2(10 * k, 0), Vector2(5 * k, -75 * k), Vector2(-5 * k, -75 * k)]), c)
    draw_line(Vector2(-9 * k, 0), Vector2(-4 * k, -75 * k), Color("3b3050"), 1.5)
    var branches := [
        [Vector2(0, -55), Vector2(-34 * s, -92), 5.0],
        [Vector2(-34 * s, -92), Vector2(-54 * s, -126), 3.0],
        [Vector2(-34 * s, -92), Vector2(-22 * s, -128), 2.5],
        [Vector2(0, -68), Vector2(30 * s, -104), 4.5],
        [Vector2(30 * s, -104), Vector2(52 * s, -122), 2.5],
        [Vector2(30 * s, -104), Vector2(24 * s, -142), 2.5],
        [Vector2(0, -75), Vector2(-4 * s, -152), 4.0],
    ]
    for b in branches:
        draw_line((b[0] as Vector2) * k, (b[1] as Vector2) * k, c, float(b[2]) * k)


func _draw_lamp() -> void:
    var dirn := 1.0 if wx < 0.0 else -1.0
    var flick := 1.0
    if variant % 4 == 0:
        flick = 0.65 + 0.35 * sin(anim * 31.0) * sin(anim * 7.0)
    var top := Vector2(dirn * 34.0, -158.0)
    _shadow(14.0, 0.4)
    draw_rect(Rect2(-3, -150, 6, 150), Color("2a2f3f"))
    draw_line(Vector2(0, -148), top, Color("2a2f3f"), 5.0)
    var warm := Color(1.0, 0.9, 0.55, 0.3 * flick)
    var none := Color(1.0, 0.9, 0.55, 0.0)
    draw_polygon(PackedVector2Array([top + Vector2(-5, 4), top + Vector2(5, 4), Vector2(dirn * 34.0 + 70.0, 0), Vector2(dirn * 34.0 - 70.0, 0)]), PackedColorArray([warm, warm, none, none]))
    _glow(top, 40.0, Color(1.0, 0.9, 0.5), 0.5 * flick)
    draw_circle(top, 8.0, Color("fff2b0"))


func _draw_building() -> void:
    var bw := wsize.x
    var neons := [Color("ff3df2"), Color("3df2ff"), Color("ff4d4d"), Color("7dff3d")]
    var neon: Color = neons[variant % 4]
    var top_c := Color("1a1f3d")
    var bot_c := Color("0b0e22")
    draw_polygon(PackedVector2Array([Vector2(-bw / 2.0, -h), Vector2(bw / 2.0, -h), Vector2(bw / 2.0, 0), Vector2(-bw / 2.0, 0)]), PackedColorArray([top_c, top_c, bot_c, bot_c]))
    draw_rect(Rect2(-bw / 2.0, -h, bw, h), Color("2a3160"), false, 3.0)
    var rim_x := -bw / 2.0 + (bw - 5.0 if wx < 0.0 else 0.0)
    draw_rect(Rect2(rim_x, -h, 5, h), Color(neon.r, neon.g, neon.b, 0.5))
    var cols := int(bw / 28.0)
    var rows := int(h / 34.0)
    for i in cols:
        for j in rows:
            var v := (i * 7 + j * 13 + variant) % 7
            var r := Rect2(-bw / 2.0 + 10 + i * 28, -h + 14 + j * 34, 12, 16)
            if v < 2:
                draw_rect(r, Color("f5d76e"))
            elif v == 2:
                draw_rect(r, Color("5ad7ff") if (variant + i) % 2 == 0 else Color("ffb36b"))
            elif v == 3:
                draw_rect(r, Color("07080f"))
                draw_line(r.position, r.position + r.size, Color("5a4630"), 2.0)
            else:
                draw_rect(r, Color("0d1126"))
    var signs := ["HOTEL", "BAR", "24H", "CLUB"]
    var flick := 1.0
    if variant % 5 == 0:
        flick = 0.4 + 0.6 * float(int(anim * 6.0) % 2)
    var sign_r := Rect2(-bw / 2.0 + 12, -h * 0.5, bw - 24, 22)
    draw_rect(sign_r, Color(0.05, 0.05, 0.1, 0.9))
    draw_rect(sign_r, Color(neon.r, neon.g, neon.b, flick), false, 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(sign_r.position.x, sign_r.position.y + 17), signs[variant % 4], HORIZONTAL_ALIGNMENT_CENTER, sign_r.size.x, 15, Color(neon.r, neon.g, neon.b, flick))
    _glow(sign_r.position + sign_r.size / 2.0, bw * 0.55, neon, 0.18 * flick)
    draw_line(Vector2(bw * 0.25, -h), Vector2(bw * 0.25, -h - 26), Color("2a2f3f"), 2.0)
    if sin(anim * 4.0 + variant) > 0.3:
        draw_circle(Vector2(bw * 0.25, -h - 28), 3.0, Color("ff3030"))


func _draw_tomb() -> void:
    _shadow(36.0, 0.4)
    draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.35))
    draw_circle(Vector2.ZERO, 34.0, Color("12261c"))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    var stone := Color("5d6275")
    if variant % 3 == 0:
        draw_rect(Rect2(-4, -54, 8, 54), stone)
        draw_rect(Rect2(-16, -42, 32, 8), stone)
    else:
        draw_rect(Rect2(-14, -44, 28, 44), stone)
        draw_circle(Vector2(0, -44), 14.0, stone)
        draw_line(Vector2(-6, -36), Vector2(6, -36), Color("3a3e4e"), 2.0)
        draw_line(Vector2(0, -42), Vector2(0, -28), Color("3a3e4e"), 2.0)
    draw_rect(Rect2(20, -24, 16, 24), stone.darkened(0.2))
    draw_circle(Vector2(28, -24), 8.0, stone.darkened(0.2))
    var wy := -30.0 - fmod(anim * 12.0, 40.0)
    draw_circle(Vector2(sin(anim * 1.5) * 10.0, wy), 10.0, Color(0.7, 1.0, 0.9, 0.12 * (1.0 - (-30.0 - wy) / 40.0)))


func _draw_fence() -> void:
    var dark := Color("14161f")
    for i in 7:
        var x := -60.0 + i * 20.0
        draw_line(Vector2(x, 0), Vector2(x, -62), dark, 3.0)
        draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -62), Vector2(x + 4, -62), Vector2(x, -74)]), dark)
        draw_line(Vector2(x - 1, 0), Vector2(x - 1, -62), Color("3a3f55"), 1.0)
    draw_line(Vector2(-60, -22), Vector2(60, -22), dark, 3.0)
    draw_line(Vector2(-60, -48), Vector2(60, -48), dark, 3.0)


func _draw_barrel() -> void:
    _shadow(26.0, 0.5)
    var fl := 0.8 + 0.2 * sin(anim * 23.0)
    draw_circle(Vector2(0, -40), 80.0 * fl, Color(1.0, 0.5, 0.1, 0.07))
    _glow(Vector2(0, -50), 60.0 * fl, Color(1.0, 0.55, 0.15), 0.35)
    draw_rect(Rect2(-17, -36, 34, 36), Color("5a2a1c"))
    draw_rect(Rect2(-17, -36, 34, 36), Color("2a120a"), false, 3.0)
    draw_line(Vector2(-17, -24), Vector2(17, -24), Color("2a120a"), 3.0)
    draw_line(Vector2(-17, -10), Vector2(17, -10), Color("2a120a"), 3.0)
    for i in 3:
        var x := -9.0 + i * 9.0
        var fh := 26.0 + sin(anim * 9.0 + i * 2.0) * 9.0
        draw_colored_polygon(PackedVector2Array([Vector2(x - 8, -36), Vector2(x + 8, -36), Vector2(x + sin(anim * 7.0 + i) * 4.0, -36 - fh)]), Color("ff8a1c"))
        draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -36), Vector2(x + 4, -36), Vector2(x, -36 - fh * 0.6)]), Color("ffe36b"))
