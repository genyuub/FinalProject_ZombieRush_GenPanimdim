# Zombie Rush (Godot 4.3+)

Temple Run-style endless runner: you run away from the camera up the road, zombies chase you from behind.
Open this folder in Godot (Import -> project.godot) and press F5.

## Scenes (open them in the Godot editor, then click the **2D** tab at the top)
- **scenes/main.tscn - the main scene of the whole game** (set as the project's run scene). It holds the screen that is showing (menu, game, shop or missions) inside its `Screen` node and fades to black between screens. Everything calls `Global.goto(...)` and Main does the switching.
Every object is its own 2D scene:
- scenes/menu.tscn, shop.tscn, achievements.tscn - the screens (background, plates, buttons, lists).
- scenes/game.tscn - Background, Things, Actors, FX and the HUD (an instance of scenes/ui/hud.tscn).
- scenes/objects/player.tscn, zombie.tscn - the hero and the chasing zombie.
- scenes/objects/barricade.tscn, wrecked_car.tscn (walls: change lane), crates.tscn, tires.tscn, barbed_wire.tscn (jump over), toxic_pit.tscn (jump), gantry.tscn (slide under).
- scenes/objects/coin.tscn, mystery_box.tscn, power_up.tscn, box_burst.tscn - pickups.
- scenes/objects/dead_tree.tscn, street_lamp.tscn, building.tscn, tombstone.tscn, fence.tscn, burning_barrel.tscn - roadside scenery.
- scenes/ui/hud.tscn, overlay.tscn (pause / game over panel), settings_popup.tscn.
All object scenes use scripts/thing.gd (a tool script, so they draw in the editor). Change a scene's Inspector values (kind, variant, size, height) or edit the script's drawing code to restyle an object; scripts/game.gd instances these scenes while you play.

## Controls
- Left/Right or A/D: change lane | Up/W/Space: jump | Down/S: slide | Esc/P: pause
- Touch/mouse: swipe left/right/up/down (tap = jump)

## Rules
- Walls (barricades, wrecked cars) block you: change lane, or use the Double Jump power-up and jump twice to clear them. Rocks and pits can be jumped. Yellow/black beams must be slid under.
- Stumble into an obstacle and the zombies jump right behind you (attack pose). Stumble a second time within 10 seconds and they catch you: game over. Run clean for 10 seconds and the stumble is forgotten. A shield blocks hits completely.
- Mystery boxes hide a random reward (coins, speed, shield, double jump, nothing, or jackpot)
  but every box adds +1 chasing zombie (max 6).
- Coins buy new heroes (each with a perk) in the Shop and upgrade Speed / Shield / Double Jump duration.
- Coins float in arcs above rocks, crates and pits: jump to collect them (like Subway Surfers). The camera is raised so you can see the zombies right behind you.
- View: the game is now flat 2D by default (straight road scrolling down the screen, no perspective). Settings -> "Flat 2D view" switches back to the 3D perspective camera (applies on the next run).
- The longer you run the faster you go (the speed % shows next to your distance). As you speed up the zombies fall further behind; stumbling pulls them back.
- When you run fast (or use a speed boost) the zombies behind you fade out so they never block your view of the hero. They reappear when you stumble or they are about to catch you.
- Coin Magnet pickup pulls coins to you. Grab coins quickly to build a combo (x2 at 10 coins, up to x5).
- Every 500 m pays a bonus. The sky changes from night to sunset to neon dusk as you run.
- After the zombies catch you, you can pay 100 coins once per run to revive.
- Missions (main menu): lifetime goals (distance, coins, boxes, runs) that pay coins.
- Scenery: neon road with rumble strips, mountains, skyline, moon, fog, graveyards, dead trees, burning barrels, lit buildings.
- Obstacles: barricades and wrecked cars (change lane), crates / tires / barbed wire (jump), toxic pits (jump), hazard gantries (slide).
- Main menu is animated: drifting fog, embers, lightning, pulsing logo and a glowing PLAY button. Best / Coins are live.
- Volume sliders now live inside Settings.
- Shop, Missions, Settings, Volume, Pause and Game Over all share the same look (metal buttons with green glow, brass title plates, ruined-city backdrop). Art lives in assets/ui.
- Menus: Pause, Restart, Settings (volume, fullscreen, shake, vibration), Leave. Progress is saved automatically.

## Art
- assets/chars/<boy|girl|ninja|robot|vampire|pirate|ghost>/ : idle, run, jump, double_jump, slide frames (back-facing sheets: running, jump, slide, double jump). Each hero is a shop character.
- assets/zombies/kid/ : the zombie's run frames (also used for the attack pose). Boxes add normal, fast (blue tint) and big (red tint) versions of it.
- assets/pickup/ : mystery box (last frame = burst), shield, magnet, double jump, speed, coin spin.
- assets/ui/ : menu artwork, buttons, brass plate, backdrop.
- assets/ui/portraits/<name>.png : the full-body pictures shown in the Shop (girl, boy, robot, ghost, vampire, ninja, pirate).
To swap art keep the same file names (run_0.png, run_1.png, ...). Frame counts are detected automatically.

## Music and sounds (horror mix)
- audio/music_menu.wav - dread ambient: grinding drone, ghostly choir, cold bells, heartbeat, whispers, metal scrapes, a distant moan (menu, shop, missions, game over).
- audio/music_run.wav - dark driving track: distorted bass, brass-like dissonant stabs, choir, heavy drums, risers.
- audio/music_chase.wav - terror track (fades in when the zombies catch up): racing heartbeat, shrieking strings, snarls, pounding toms, risers.
- Sound effects: hit (heavy thud + crunch), growl, moan (plays at random while zombies are near), heartbeat (pounds while you are in danger after a stumble), gameover (cluster + scream), box (creaking lid), and eerie coin / jump / power / buy / click sounds.
- Everything is synthesised by tools/make_music.py (needs numpy + scipy). Edit it and run it to change the tunes, or drop in your own .wav files with the same names.
