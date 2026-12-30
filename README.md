<div align="center">

# Saint Nicholas, Lord of Ash & Frost

**A free 3D souls-like boss fight against Santa Claus, built in Godot 4.8 with Blender 5.3 assets.**

He knows what you did. He wrote it down.

<a href="#trailer"><img src="docs/hero.jpg" alt="Title screen of Saint Nicholas, Lord of Ash and Frost, a free 3D souls-like Christmas boss fight game in Godot 4.8: a gothic cathedral glowing beneath green northern lights" width="100%"></a>

<p>
  <a href="https://godotengine.org"><img src="https://img.shields.io/badge/Godot_4.8-Forward%2B-478cbf?logo=godotengine&logoColor=white" alt="Made with Godot 4.8 Forward+"></a>
  <a href="https://www.blender.org"><img src="https://img.shields.io/badge/Blender_5.3-3D_Assets-e87d0d?logo=blender&logoColor=white" alt="3D assets built in Blender 5.3"></a>
  <img src="https://img.shields.io/badge/code-GDScript_%2B_21_Shaders-355570" alt="GDScript and 21 custom shaders">
  <img src="https://img.shields.io/badge/genre-souls--like_boss_fight-8b1e1e" alt="Genre: souls-like boss fight">
  <img src="https://img.shields.io/badge/accessibility-one--handed_mode-2e6f40" alt="Accessibility: one-handed keyboard mode">
  <img src="https://img.shields.io/badge/platform-Windows_(D3D12_%2F_Vulkan)-4a5568" alt="Platform: Windows Direct3D 12 and Vulkan">
  <img src="https://img.shields.io/badge/cookies_left_out-0-b8860b" alt="Cookies left out: 0">
</p>

<p><strong><a href="https://github.com/BMKoscak/santa/releases/latest/download/SaintNicholas-windows.zip">Download for Windows (132 MB, free)</a></strong></p>

<p>
  <a href="#trailer">Trailer</a> ·
  <a href="#what-is-this">About</a> ·
  <a href="#meet-your-boss">The Boss</a> ·
  <a href="#cinematics-and-story-acts">Cutscenes</a> ·
  <a href="#he-really-does-keep-a-list">His List</a> ·
  <a href="#how-to-play">Download &amp; Build</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#play-with-one-hand">One-Hand Mode</a> ·
  <a href="#for-developers">Architecture</a> ·
  <a href="#faq">FAQ</a>
</p>

</div>

<img src="docs/divider.svg" width="100%" alt="">

## Trailer

55 seconds. Sound on.

https://github.com/user-attachments/assets/5def7c5d-4c89-458d-a33e-c20b4bf95a8e

<img src="docs/preview.gif" alt="Gameplay preview of Saint Nicholas sweeping a candy-cane halberd at an armoured knight, slamming down ice spikes, shattering a snowman, and raining burning coal across the cathedral courtyard" width="100%">

<img src="docs/divider.svg" width="100%" alt="">

## What is this?

On the longest night of the year, the bells did not ring. You are a very small knight. He is a very large Santa with antlers, a candy-cane halberd and a sack full of burning coal.

**Saint Nicholas, Lord of Ash & Frost** is a free dark fantasy Christmas action game built around one hard third-person boss fight, in the tradition of Dark Souls, Elden Ring and Sekiro. Roll, parry, break his posture, and try not to drink in front of him. He hates that.

- **One boss, three phases, twelve attacks.** Frost first, then fire, then paperwork.
- **A gothic cathedral courtyard built to break.** Pillars shatter, icicles fall, light strings snap, braziers go out and the snow keeps your footprints.
- **Playable with one hand.** Left or right, on the keyboard alone, with the mouse untouched.
- **You can cut his beard.** Lock by lock, across 420 severable locks. He notices.
- **Six voiced in-engine cutscenes.** Curved camera shots, dynamic depth of field, handheld impact shake and a separate musical score for each phase.
- **Hybrid procedural and Blender 5.3 pipeline.** Eight sculpted and procedural `.glb` hero assets sit on articulated GDScript spring rigs, paired with 21 custom shaders and PBR texture sets.

<img src="docs/bonfire-sanctuary.jpg" alt="Pilgrim Knight kneeling at the coiled bonfire sword sanctuary outside the gargoyle-guarded gothic cathedral gatehouse at night" width="100%">

<p align="center"><em>The coiled hearth sword outside the gatehouse. Rest here before crossing the mist.</em></p>

<img src="docs/divider.svg" width="100%" alt="">

## Meet your boss

| Phase | Title | Health threshold | What to expect |
|:---:|:---|:---:|:---|
| 1 | **Lord of Ash & Frost** | 100% – 65% | Wide halberd sweeps, ice spikes, and presents thrown at speed |
| 2 | **Warlord of Blazing Coal** | 65% – 30% | You were naughty. Here is your coal. All of it. At once. |
| 3 | **The Naughty List Judgement** | 30% – 0% | The List writes itself across the floor, and he arrives from the sky |

<table>
<tr>
<td width="50%"><img src="docs/santa-staff-sweep.jpg" alt="Saint Nicholas boss in gothic cathedral pauldrons swinging the Cinderfrost candy-cane halberd at the Pilgrim Knight in the snow"></td>
<td width="50%"><img src="docs/ice-slam.jpg" alt="Saint Nicholas slamming the ground with his halberd to erupt a line of frost spikes beneath glowing astrolabe floor warnings"></td>
</tr>
<tr>
<td align="center"><em>You asked for a pony.</em></td>
<td align="center"><em>This is not a pony.</em></td>
</tr>
<tr>
<td><img src="docs/coal-delivery.jpg" alt="Phase 2 Warlord of Blazing Coal: jagged volcanic coal meteors raining and exploding around the knight in a fiery courtyard"></td>
<td><img src="docs/naughty-list-judgement.jpg" alt="Phase 3 Naughty List Judgement: crimson sky-dive shockwave and glowing names written across the cathedral courtyard snow"></td>
</tr>
<tr>
<td align="center"><em>Delivery times may vary.</em></td>
<td align="center"><em>Please sign here.</em></td>
</tr>
</table>

<details>
<summary><strong>All 12 boss attacks across three phases (combat breakdown)</strong></summary>

<br>

Attacks marked **Unblockable** flash a red cross warning above Santa and break through standard guard. Dodge roll or sprint clear of the gothic astrolabe telegraph on the snow.

| Attack ID | Phase | Defense | Behaviour |
|:---|:---:|:---|:---|
| `glacial_sweep` | 1 | Parry / Roll | Two wide alternating halberd arcs across a frontal cone |
| `permafrost_guillotine` | 1 | Parry / Side-roll | Overhead line cleave erupting frost spikes down a 18 m lane |
| `hoarfrost_stomp` | 1–2 | Unblockable (Roll) | Ground stomp radiating a 6.2 m frost shockwave ring |
| `gift_volley` | 1 | Unblockable (Roll) | High-speed wrapped presents hurled across an open cone |
| `heal_punish_impale` | All | Parry / Side-roll | Fast 12 m lunge triggered when you drink your flask in view |
| `cinder_fury` | 2–3 | Parry / Roll | Sweeping flame cut chained into a spinning hold-out cleave |
| `coal_bomb_scatter` | 2 | Unblockable (Move) | Jagged volcanic coal meteors scattered from the sack with fire trails |
| `furnace_bull_rush` | 2–3 | Parry / Side-roll | Full-court 22 m ember charge straight down a warning lane |
| `frostfire_cross_wave` | 2–3 | Unblockable (Roll) | Double-pass sweeping wave down a 15 m forward corridor |
| `sleigh_sky_dive` | 3 | Unblockable (Roll) | Airborne crimson slam onto your position heralded by sleigh bells |
| `naughty_list_pillars` | 3 | Unblockable (Move) | Ash-carved judgement pillars rising in sequence around the arena |
| `execution_flurry` | 3 | Parry / Roll | Three-hit alternating halberd combo ending on a heavy cross-cut |

</details>

<img src="docs/divider.svg" width="100%" alt="">

## Cinematics and story acts

Six choreographed in-engine cutscenes frame the fight from the bonfire to sunrise. Each scene runs through a custom `CutsceneDirector` using quadratic Bezier camera tracks, Dutch-angle rolls, handheld impact shake, screen flashes, antique-gold letterbox bars, tracked speaker captions and depth-of-field rack focus.

<img src="docs/cutscene-dawn.jpg" alt="Golden winter dawn ending cutscene: warm arctic sunrise breaking across the snow-covered gothic cathedral courtyard as the aurora fades" width="100%">

<p align="center"><em>When the Lord of Ash &amp; Frost falls, the sky shader shifts from northern lights into a golden arctic sunrise.</em></p>

| Act | Scene | Highlights |
|:---:|:---|:---|
| Title | **Cathedral Vigil** | Three-shot looping flyover past the gothic gatehouse, brooding sleigh-throne and coiled hearth bonfire |
| I | **Prologue at the Bonfire** | Four-shot opening with voiced narration, Santa inspecting the Naughty List, and the knight drawing the greatsword |
| II | **Mist Gate &amp; Boss Intro** | Five-shot arrival through the fog gate, crook-slam frost shockwave, knight wind-brace and boss title card |
| III | **Warlord of Blazing Coal** | Slow-motion impact cut with furnace roar, amber flash and heavy camera shake at 65% HP |
| IV | **Midnight Clock &amp; Blood Eclipse** | High-angle drop over the rose clock, sleigh bells, crimson judgement pillars and eclipse lighting at 30% HP |
| Defeat | **Fallen in the Snow** | Brief 2.9 s sweeping shot with Santa's verdict before resetting |
| Ending | **Golden Winter Dawn** | Kneeling farewell, crane pull-back into the breaking sunrise, and presentation of your ending gift |

You can replay any major cutscene at any time from the **Cinematics Theater** inside the Practice Menu (<kbd>F1</kbd>).

<img src="docs/divider.svg" width="100%" alt="">

## He really does keep a list

<img src="docs/naughty-list.jpg" alt="His List, an in-game parchment ledger recording player combat habits such as got greedy and cut an old man's beard" width="100%">

The game watches how you fight and writes down up to **24 habits**, naughty and nice. Press <kbd>L</kbd> to read it. When he falls, he leaves you a present, and which of the **three gifts** you receive depends on what is written on the page.

<img src="docs/divider.svg" width="100%" alt="">

## How to play

### Windows download

1. **[Download the game for Windows](https://github.com/BMKoscak/santa/releases/latest/download/SaintNicholas-windows.zip)** (132 MB, free).
2. Unzip it and run `SaintNicholas.exe`. There is nothing to install.
3. Good luck.

The first start can sit on the Godot logo for 10 to 20 seconds while Forward+ shaders compile. Windows may show a "Windows protected your PC" warning because the executable is unsigned. If you downloaded it from this repository's Releases page, choose **More info**, then **Run anyway**.

### Run or build from source

1. Install [Godot 4.8](https://godotengine.org/download) (standard edition).
2. Clone or download the repository:
   ```bash
   git clone https://github.com/BMKoscak/santa.git
   ```
   Or select the green **Code** button, then **Download ZIP**.
3. Open Godot, choose **Import**, select `project.godot`, and wait for the initial import to complete.
4. Press <kbd>F5</kbd> to play.

*(Optional)* All eight Blender `.glb` assets are already committed inside `assets/models/`. To regenerate them from source with Blender 5.3 installed:

```bash
blender --background --python tools/blender_build_assets.py
```

**System notes:** developed and tested on Windows 10 with an RTX 3060 Ti, where the fight averages 75 fps or higher at 1080p. The project uses Godot's Forward+ renderer, so it requires a GPU supporting Direct3D 12 or Vulkan.

<img src="docs/divider.svg" width="100%" alt="">

## Controls

| Action | Keyboard and mouse | Gamepad (Xbox) |
|:---|:---|:---|
| Move | <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> | Left stick |
| Look | Mouse | Right stick |
| Light attack | Left mouse | RB |
| Heavy attack | <kbd>Q</kbd> | RT or Y |
| Parry and guard | Right mouse | LB |
| Dodge roll | <kbd>Space</kbd> | B |
| Weapon art | <kbd>F</kbd> | LT |
| Drink flask | <kbd>R</kbd> | X |
| Lock on | <kbd>Tab</kbd> | Right stick click |
| Interact | <kbd>E</kbd> | A |
| His List | <kbd>L</kbd> | D-pad up |
| Menu | <kbd>Esc</kbd> | Start |
| Fullscreen | <kbd>F11</kbd> | – |
| Skip cutscene | <kbd>Space</kbd> | A |
| Practice menu / Cinematics Theater | <kbd>F1</kbd> | Back |

Every keyboard binding can be remapped in the pause menu under **Change keys**.

### Play with one hand

Santa needs one hand free for the cookies. So can you.

On the title screen, press <kbd>Esc</kbd> and set **Controls** to **Left hand only** or **Right hand only**. Neither layout uses the mouse, and you never need to press two action keys at the same time.

| Action | Left hand | Right hand |
|:---|:---|:---|
| Move | <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> | <kbd>I</kbd> <kbd>J</kbd> <kbd>K</kbd> <kbd>L</kbd> |
| Light attack | <kbd>E</kbd> | <kbd>U</kbd> |
| Heavy attack | <kbd>Q</kbd> | <kbd>O</kbd> |
| Parry and guard | <kbd>F</kbd> | <kbd>H</kbd> |
| Dodge roll | <kbd>Space</kbd> | <kbd>Space</kbd> |
| Weapon art | <kbd>C</kbd> | <kbd>N</kbd> |
| Drink flask | <kbd>R</kbd> | <kbd>Y</kbd> |
| Lock on | <kbd>Tab</kbd> | <kbd>P</kbd> |
| Interact | <kbd>X</kbd> | <kbd>M</kbd> |
| His List | <kbd>Z</kbd> | <kbd>,</kbd> |
| Menu | <kbd>Esc</kbd> | <kbd>Backspace</kbd> |

<img src="docs/one-handed-controls.jpg" alt="Accessibility options menu showing the left-hand-only keyboard control layout with every key highlighted and labelled" width="100%">

<p align="center"><em>Key names match your system layout. This screenshot uses QWERTZ, so Y and Z trade places.</em></p>

Additional accessibility options in the same menu:

- **Camera help** automatically locks on to Santa and rotates the view as you move. Enabled by default for both one-handed layouts.
- **Guard toggle** lets you tap once to raise or lower guard rather than holding a key.
- **Game speed** scales the encounter down to 60% speed.
- **Screen shake** can be reduced by half or turned off.

**Stuck?** The practice menu can make you invincible or freeze him in place. He'll still judge you.

<img src="docs/divider.svg" width="100%" alt="">

## For developers

```text
assets/models       8 Blender 5.3 sculpted & procedural .glb hero assets
assets/textures     PBR character texture sets + Poly Haven CC0 world maps
scripts/boss        Santa AI, 12 attacks, 3 phases, posture, coal meteors
scripts/cinematic   Bezier CutsceneDirector and 6 choreographed story acts
scripts/player      Pilgrim Knight controller, parry, dodge roll & cloak physics
scripts/visuals     Hybrid GLB + procedural rig builder, beard & GPU fur systems
scripts/world       Gothic cathedral arena, snow footprints, breakables & dawn sky
shaders             21 GLSL/Godot shaders (ice, aurora/dawn, fur, trails, decals)
tests               Headless engine & one-handed combat verification suites
tools               Blender asset pipeline, PBR texture generator & trailer script
```

<details>
<summary><strong>Blender 5.3 GLB asset pipeline (8 custom hero models)</strong></summary>

<br>

Generated headlessly by [`tools/blender_build_assets.py`](tools/blender_build_assets.py) and grafted directly onto articulated Godot pivot bones while preserving severable beard locks and GPU fur shells:

| Asset | Role |
|:---|:---|
| `assets/models/player_greatsword.glb` | *Ashen Hearthfire Greatsword* wielded by the Pilgrim Knight |
| `assets/models/santa_halberd.glb` | *Cinderfrost War-Crook Halberd* with candy-stripe shaft, ice blade and swinging `LanternPivot` |
| `assets/models/player_knight.glb` | Pilgrim Knight gothic plate set grafted onto torso, head, arm and knee pivots |
| `assets/models/santa_boss.glb` | Saint Nicholas cathedral pauldrons, frost crown circlet, iron furnace mantle and Naughty Ledger tome |
| `assets/models/sleigh_throne.glb` | Cursed iron sleigh-throne anchoring the north end of the cathedral arena |
| `assets/models/gothic_brazier.glb` | Tripod wrought-iron cathedral braziers lining the combat perimeter |
| `assets/models/cathedral_gargoyle.glb` | Weathered stone horned gargoyles perched along the gatehouse and twin towers |
| `assets/models/coiled_hearth_sword.glb` | Helical coiled sword planted inside the bonfire sanctuary |

</details>

<details>
<summary><strong>Shaders, procedural animation &amp; rendering highlights</strong></summary>

<br>

- **Hybrid character materials:** 7 tileable `1024x1024` PBR texture sets generated by [`tools/generate_aaa_characters.py`](tools/generate_aaa_characters.py) (`albedo`, `normal`, `roughness`, `metallic`), including scorch-reactive crimson velvet coat and burlap coal sack maps.
- **Severable beard &amp; fur:** 420 individual spring-simulated `MultiMesh` beard locks paired with over 35,000 GPU fur strands across Santa's cuffs, collar and mantle.
- **Weapon trails &amp; impacts:** Sample-reset `WeaponTrail3D` ribbons with feathered leading edges and shaft masking, jagged volcanic coal meteors with smoke/ember trails and ground shockwave rings.
- **Gothic astrolabe telegraphs:** Lighter double-rimmed circle, cone and lane floor decals with 12 clockwork ticks so snow footprints and Phase 3 Naughty List writing stay readable underneath attacks.
- **Dynamic sky transition:** `night_aurora_sky.gdshader` blends smoothly between arctic aurora, blazing ember haze, blood eclipse and a golden winter dawn via `EnvironmentController.set_dawn()`.

</details>

Run the automated checks from the repository root:

```bash
godot --headless --path . --script tests/verify_headless.gd
LAYOUT=left_hand godot --headless --fixed-fps 60 --path . --script tests/verify_controls.gd
LAYOUT=right_hand godot --headless --fixed-fps 60 --path . --script tests/verify_controls.gd
```

The trailer is filmed in-engine by [`tools/trailer.gd`](tools/trailer.gd). Bug reports, balancing notes and pull requests are welcome in [Issues](https://github.com/BMKoscak/santa/issues).

<img src="docs/divider.svg" width="100%" alt="">

## FAQ

**Is it free?**
Yes.

**Is it a full game?**
It is one boss fight, with an intro and an ending. How long it takes depends on you.

**Can I replay cutscenes or practice a single boss phase?**
Yes. Press <kbd>F1</kbd> in-game to open the Practice Menu, jump straight to any phase, toggle invincibility, freeze Santa, or watch any cutscene in the **Cinematics Theater**.

**What engine and renderer does it use?**
Godot 4.8 with the Forward+ renderer (Direct3D 12 or Vulkan) and Jolt Physics. Custom hero meshes were built in Blender 5.3.

**Is it suitable for children?**
Santa sets people on fire. Use your judgement.

**What did the snowman do?**

<img src="docs/snowman-incident.jpg" alt="The Pilgrim Knight cutting down an innocent snowman inside the cathedral arena" width="100%">

Nothing. He had a family.

<img src="docs/divider.svg" width="100%" alt="">

## Credits

- Built with [Godot Engine](https://godotengine.org) and [Blender](https://www.blender.org), with code written with the help of [Claude Code](https://claude.com/claude-code).
- Stone, snow, metal and leather textures, the statue, the chandelier and the cliff rocks are CC0 assets from [Poly Haven](https://polyhaven.com).
- Music, voices and sound effects were generated with [ElevenLabs](https://elevenlabs.io).

No licence has been chosen for the code yet, so please ask before reusing it. Not affiliated with FromSoftware, or the North Pole.

<div align="center">

<br>

**If you beat him, leave a star. If you don't, leave out some cookies.**

</div>
