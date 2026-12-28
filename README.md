<div align="center">

# Saint Nicholas, Lord of Ash & Frost

**A free souls-like boss fight against Santa Claus, made in Godot 4.**

He knows what you did. He wrote it down.

<a href="#trailer"><img src="docs/hero.jpg" alt="Title screen of Saint Nicholas, Lord of Ash and Frost, a souls-like Christmas boss fight game: a gothic cathedral under the northern lights" width="100%"></a>

[![Made with Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org)
![GDScript](https://img.shields.io/badge/code-GDScript-355570)
![Genre: souls-like](https://img.shields.io/badge/genre-souls--like-8b1e1e)
![Cookies left out: 0](https://img.shields.io/badge/cookies_left_out-0-b8860b)

### [⬇ Download for Windows](https://github.com/BMKoscak/santa/releases/latest/download/SaintNicholas-windows.zip)

[Trailer](#trailer) · [Play it](#how-to-play) · [Controls](#controls) · [One hand](#play-with-one-hand) · [The boss](#meet-your-boss) · [His List](#he-really-does-keep-a-list) · [FAQ](#faq)

</div>

---

## Trailer

55 seconds. Sound on.

https://github.com/user-attachments/assets/5def7c5d-4c89-458d-a33e-c20b4bf95a8e

<img src="docs/preview.gif" alt="Gameplay: Santa sweeps a candy-cane halberd at a knight, slams down ice spikes, a snowman is destroyed and coal rains from the sky" width="100%">

## What is this?

On the longest night of the year, the bells did not ring. You are a very small knight. He is a very large Santa with antlers, a candy-cane halberd and a sack full of burning coal.

**Saint Nicholas, Lord of Ash & Frost** is a third-person action game built around one hard boss fight, in the spirit of Dark Souls, Elden Ring and Sekiro. Roll, parry, break his posture, and try not to drink in front of him. He hates that.

- **One boss, three phases, twelve attacks.** Frost first, then fire, then paperwork.
- **An arena that takes damage.** Pillars shatter, icicles fall, light strings snap, braziers go out and the snow keeps your footprints.
- **Playable with one hand.** Left or right, on the keyboard alone, with no mouse.
- **You can cut his beard.** Lock by lock. He notices.
- **Real cutscenes, voices and music**, with a different score for each phase.
- **Almost everything is procedural.** The characters, animation, arena and effects are built in GDScript and shaders.

## Meet your boss

| Phase | Name | What to expect |
|:---:|:---|:---|
| 1 | **Lord of Ash & Frost** | Wide halberd sweeps, ice spikes, and presents thrown at speed |
| 2 | **Warlord of Blazing Coal** | You were naughty. Here is your coal. All of it. At once. |
| 3 | **The Naughty List Judgement** | The List writes itself across the floor, and he arrives from the sky |

<table>
<tr>
<td width="50%"><img src="docs/santa-staff-sweep.jpg" alt="Santa Claus boss swinging a candy-cane halberd at an armoured knight in the snow"></td>
<td width="50%"><img src="docs/ice-slam.jpg" alt="Saint Nicholas slamming the ground and raising a line of ice spikes"></td>
</tr>
<tr>
<td align="center"><em>You asked for a pony.</em></td>
<td align="center"><em>This is not a pony.</em></td>
</tr>
<tr>
<td><img src="docs/coal-delivery.jpg" alt="Second phase of the Santa boss fight, with burning coal exploding around the player"></td>
<td><img src="docs/naughty-list-judgement.jpg" alt="Third phase of the boss fight: Santa crashes down on a floor covered in glowing names from the naughty list"></td>
</tr>
<tr>
<td align="center"><em>Delivery times may vary.</em></td>
<td align="center"><em>Please sign here.</em></td>
</tr>
</table>

## He really does keep a list

<img src="docs/naughty-list.jpg" alt="His List, an in-game parchment that records the player's habits such as got greedy and cut an old man's beard" width="100%">

The game watches how you fight and writes down up to **24 habits**, naughty and nice. Press <kbd>L</kbd> to read it. When he falls, he leaves you a present, and which of the **three gifts** you get depends on what's on the page.

## How to play

### Windows download

1. **[Download the game for Windows](https://github.com/BMKoscak/santa/releases/latest/download/SaintNicholas-windows.zip)** (132 MB, free).
2. Unzip it and run `SaintNicholas.exe`. There's nothing to install.
3. Good luck.

The first start can sit on the Godot logo for 10 to 20 seconds. Windows may show a "Windows protected your PC" message because the game isn't signed. If you downloaded it from this page, choose **More info**, then **Run anyway**.

### Run it from source

1. Install [Godot 4.8](https://godotengine.org/download) (the standard version).
2. Get the game:
   ```bash
   git clone https://github.com/BMKoscak/santa.git
   ```
   Or use the green **Code** button, then **Download ZIP**.
3. In Godot, choose **Import**, pick `project.godot`, and wait for the first import to finish.
4. Press <kbd>F5</kbd>.

**System notes:** developed and tested only on Windows 10 with an RTX 3060 Ti, where the fight averages 75 fps or more at 1080p. It uses Godot's Forward+ renderer, so you need a graphics card with Direct3D 12 or Vulkan support.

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
| Practice menu | <kbd>F1</kbd> | Back |

Every keyboard key can be changed in the menu, under **Change keys**.

### Play with one hand

Santa needs one hand free for the cookies. So can you.

On the title screen, press <kbd>Esc</kbd> and set **Controls** to **Left hand only** or **Right hand only**. You never need the mouse, and never two action keys at once.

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

<img src="docs/one-handed-controls.jpg" alt="Options menu of the Santa boss fight game showing the left-hand-only keyboard layout with each key lit and named" width="100%">

*The names follow your own keyboard. This one is a QWERTZ, so Y and Z trade places.*

More help, in the same menu:

- **Camera help** locks on to Santa for you and turns the view as you move. It switches on with the one-handed layouts.
- **Guard** can be tap on, tap off, so there's nothing to hold down.
- **Game speed** slows the fight to as low as 60%.
- **Screen shake** can be halved or switched off.

**Stuck?** The practice menu can make you invincible or freeze him in place. He'll still judge you.

## FAQ

**Is it free?**
Yes.

**Is it a full game?**
It's one boss fight, with an intro and an ending. How long it takes depends on you.

**Is it suitable for children?**
Santa sets people on fire. Use your judgement.

**What did the snowman do?**

<img src="docs/snowman-incident.jpg" alt="A knight cutting down a snowman in the arena" width="100%">

Nothing. He had a family.

## For developers

```text
scripts/boss      Santa: attacks, phases, posture
scripts/player    the knight's controller and combat
scripts/world     arena, snow, breakables and arena reactions
scripts/visuals   procedural characters and spring animation
shaders           ice, fur, snow, fire, aurora
tests             headless checks
tools             asset fetcher and the trailer script
```

Run the checks:

```bash
godot --headless --path . --script tests/verify_headless.gd
LAYOUT=left_hand godot --headless --fixed-fps 60 --path . --script tests/verify_controls.gd
```

The trailer is filmed inside the game by [`tools/trailer.gd`](tools/trailer.gd). Bug reports and ideas are welcome in [Issues](https://github.com/BMKoscak/santa/issues).

## Credits

- Built with [Godot Engine](https://godotengine.org), with code written with the help of [Claude Code](https://claude.com/claude-code).
- Stone, snow, metal and leather textures, the statue, the chandelier and the cliff rocks are CC0 assets from [Poly Haven](https://polyhaven.com).
- Music, voices and sound effects were generated with [ElevenLabs](https://elevenlabs.io).

No licence has been chosen for the code yet, so please ask before reusing it. Not affiliated with FromSoftware, or the North Pole.

<div align="center">

**If you beat him, leave a star. If you don't, leave out some cookies.**

</div>
