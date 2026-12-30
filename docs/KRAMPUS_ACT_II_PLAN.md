# Act II: Krampus, Chained Saint Nicholas & the Perchten Pack — Handoff & Architecture Plan

> **Purpose:** Complete, self-contained design spec, contract reference, and live progress/credit ledger so any agent or developer can continue, debug, or resume Act II without guessing state or re-spending paid API credits.

---

## 1. Live Progress Checklist

- [x] **Step 1:** Write this master handoff document (`docs/KRAMPUS_ACT_II_PLAN.md`) before any paid MCP call or code edit.
- [x] **Step 2:** Generate 3D assets (`hyper3d` MCP, max 2 calls / `<= 3.0` credits) + process raw GLBs and build 3 weapons/props in Blender 5.3 (`tools/blender_build_krampus_assets.py`). Import in Godot 4.8.
- [x] **Step 3:** Generate 8 ElevenLabs `eleven_v4` voice lines (`generations_count: 1`, hard cap `<= 1,000` credits total), convert to mono 44.1 kHz `.ogg` in `assets/audio/voice/`, import in Godot 4.8.
- [x] **Step 4:** Build hybrid rigs (`scripts/visuals/krampus_sculptor.gd`, `scripts/visuals/model_factory.gd`), chained Nicholas set-piece (`scripts/boss/santa_boss.gd`), `PHASE_PRESETS[4]` (`scripts/world/environment_controller.gd`), `KRAMPUS_PACK` / `KRAMPUS_DUEL` tracks (`scripts/audio/music_conductor.gd`), and dynamic lock-on framing (`scripts/player/camera_rig.gd`).
- [x] **Step 5:** Implement `scripts/boss/krampus_helper.gd` (pack combat + perimeter spectator mode) and `scripts/boss/krampus_boss.gd` (3-stage encounter coordinator + 8-move 1v1 boss AI).
- [x] **Step 6:** Choreograph 3 Act II cutscenes (`scripts/cinematic/cutscenes.gd`), wire two-act flow & checkpointing (`scripts/main.gd`, `scripts/core/game_bus.gd`), add Practice Menu controls (`scripts/ui/practice_menu.gd`), and add freed-brother gift postscript (`scripts/ui/story_overlay.gd`, `scripts/boss/naughty_list.gd`).
- [x] **Step 7:** Extend & run `tests/verify_headless.gd` (Section 7: `PASSED: 149 | FAILED: 0 | WARNED: 0`) and `tests/verify_controls.gd` (`left_hand: 27/0`, `right_hand: 27/0`), capture & inspect `docs/krampus-chained-nicholas.jpg` and `docs/krampus-watchers-duel.jpg`, update `README.md`, finalize this ledger.
- [x] **Step 8:** Commit and push cleanly to `origin/main` (`BMKoscak/santa`).

---

## 2. Paid MCP Credit Ledger

### Hard Caps
- **Hyper3D (`hyper3d` MCP):** `<= 3.0` credits total (max **2** `rodin_generate` calls, `tier: "Gen-2.5-Medium"`, `mesh_mode: "Raw"`, `geometry_file_format: "glb"`). **Never retry a timed-out `rodin_generate` call.**
- **ElevenLabs (`elevenlabs` MCP):** `<= 1,000` credits total (`model_id: "eleven_v4"`, **`generations_count: 1`** on every call). Verify exact delta via `account_get_usage`.

### Hyper3D Generation Log
*(Note: `rodin_get_credit_balance` returns HTTP 403 `Missing OAuth scope: account:read`; spend is tracked strictly by call count & tier.)*

| Asset | Tier | `generation_id` | Status | `display_url` | Output GLB |
|---|---|---|---|---|---|
| Krampus Hero Mesh | `Gen-2.5-Medium` (`Raw`, 25k) | `b4a0729d-bf8d-419f-bb23-bbfddf6e482f` | completed | https://hyper3d.ai/workspace/rodin/b4a0729d-bf8d-419f-bb23-bbfddf6e482f | `assets/models/krampus_boss.glb` (via Blender) |
| Perchten Helper Mesh | `Gen-2.5-Medium` (`Raw`, 16k) | `21345bf8-066f-4b5a-9fd9-7660eb464d03` | completed | https://hyper3d.ai/workspace/rodin/21345bf8-066f-4b5a-9fd9-7660eb464d03 | `assets/models/krampus_helper.glb` (via Blender) |

Raw downloads are stored temporarily in `<Artifact Directory Path>/scratch/` (never committed inside the repository).

### ElevenLabs Generation Log
- **Baseline `account_get_usage`:** `character_count = 63688`, `character_limit = 138222`, `tier = creator`, 50% MCP speech discount active.
- **Flow ID:** `ACsRnrYC4zoE2P6dq3Uo`
- **Pre-batch `character_count`:** `63688` (verified via `account_get_usage` right before creating speech nodes)
- **Post-batch `character_count`:** `64000`
- **Total credits spent:** `312` (`<= 1000` budget cap — `31.2%` of budget used!)

| Voice ID (File) | Speaker (`voice_id`) | Text Prompt | Duration / Cost | Output |
|---|---|---|---|---|
| `krampus_usurp_1` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[low guttural growl] Enough mercy, brother. Give me the ledger... and take the chains.` | `5.20s` / `43.0` cr | `assets/audio/voice/krampus_usurp_1.ogg` |
| `krampus_usurp_2` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[snarling laugh] Ring the bells, my little Perchten. Drag this knight into the basket.` | `7.04s` / `43.0` cr | `assets/audio/voice/krampus_usurp_2.ogg` |
| `krampus_helpers_taunt` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[dark chuckle] Dance for the birch-rods, little tin soldier.` | `4.72s` / `30.0` cr | `assets/audio/voice/krampus_helpers_taunt.ogg` |
| `krampus_spectate_order` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[thunderous roar] Back! To the walls, all of you! Watch how the old horn breaks bone!` | `6.16s` / `42.5` cr | `assets/audio/voice/krampus_spectate_order.ogg` |
| `krampus_enrage` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[furious snarl] Your sins belong to the dark! Kneel before the Longest Night!` | `6.16s` / `38.5` cr | `assets/audio/voice/krampus_enrage.ogg` |
| `krampus_death` | Krampus (`C6J5avpvCt5D3XfSKeaC`) | `[raspy dying exhale] The chains... are broken... brother...` | `4.16s` / `29.5` cr | `assets/audio/voice/krampus_death.ogg` |
| `santa_chained` | Nicholas (`PabL40IP77ALStcdM4Xw`) | `[strained, breathless] Run, little cinder... my brother does not forgive.` | `3.92s` / `36.5` cr | `assets/audio/voice/santa_chained.ogg` |
| `santa_freed_dawn` | Nicholas (`PabL40IP77ALStcdM4Xw`) | `[weary, gentle relief] Thirty winters in his iron shadow... Thank you, little knight. Look... the sun.` | `6.80s` / `51.0` cr | `assets/audio/voice/santa_freed_dawn.ogg` |

---

## 3. Blender 5.3 Assets (`0` Credits)

Built by `tools/blender_build_krampus_assets.py` (invoked via `"C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe" --background --python tools/blender_build_krampus_assets.py`):

| Output Path | Purpose | Details |
|---|---|---|
| `assets/models/krampus_boss.glb` | Normalized Hyper3D Krampus mesh | Height ~`3.95m`, feet at `y=0`, facing Godot `-Z`, centered X/Z, embedded PBR preserved. |
| `assets/models/krampus_helper.glb` | Normalized Hyper3D Perchten mesh | Height ~`1.55m`, feet at `y=0`, facing Godot `-Z`, centered X/Z, embedded PBR preserved. |
| `assets/models/krampus_chain_hook.glb` | Krampus hero weapon | *Alpine Punisher Scythe-Hook & Iron Birch Staff* (~`4.2m`), iron shaft, rune bands, curved meat-hook blade, wrapped chain, brass `BellPivot`, `WeaponTip`. |
| `assets/models/helper_birch_cleaver.glb` | Helper weapon | *Iron-Bound Birch-Switch Cleaver* (~`1.35m`), bound dark birch rods, rusted iron cleaver head, brass collar ring. |
| `assets/models/binding_shackle_pillar.glb` | Chained Nicholas set-piece | Heavy gothic iron torture stake (`~2.8m`) with glowing crimson/frost shackle ring + modular taut chain segment. |

---

## 4. Two-Act State Machine & Test Compatibility

### `GameBus` Flag
- Add `var act_two_enabled: bool = true` to `scripts/core/game_bus.gd`.
- Set in `GameBus._ready()`: `act_two_enabled = (get_tree().get_script() == null)`.
  - Normal gameplay (`F5` / `SaintNicholas.exe`): **`true`** (full Act I -> Act II -> Unchaining Dawn saga, even if cutscenes are skipped).
  - Legacy `--script` test harnesses (`tests/verify_controls.gd`): **`false`** by default so existing Act I-only assertions stay green.
  - `tests/verify_headless.gd` Section 7 explicitly sets `_game_bus.act_two_enabled = true` to test the full Act II encounter.

### `Main` Flow (`scripts/main.gd`)
Tracks:
- `_current_act: int = 1` (`1` = Saint Nicholas, `2` = Krampus & Perchten Pack)
- `_act_two_checkpoint: bool = false`

Key invariant: During active Act II combat, **`GameBus.encounter_state` remains `"FIGHTING"`** (and `"BOSS_INTRO"` during `play_krampus_intro`). That keeps one-handed `camera_help` auto-lock, `NaughtyList._fighting`, `SoulsHud` boss bar, and `BonfireStation` lockouts working identically with zero special cases.

Transitions:
1. **Act I `boss_defeated` with `act_two_enabled == true`:**
   - `_current_act = 2`, `_act_two_checkpoint = true`
   - Clear lock-on, award grace refill (`+2` Hearth Flasks if below max, banner optional/subtitled).
   - Call `boss.enter_chained_state(Vector3(0.0, 0.0, -16.2))` (removes Nicholas from `"boss"` group, places taut glowing iron chains from flanking shackle pillars + Sleigh-Throne).
   - Set environment Phase `4` (*Abyssal Hellbell Storm*).
   - Transition to `"BOSS_INTRO"` and run `cutscenes.play_krampus_intro(...)` (if `cutscenes.wants("krampus_intro")`), then `krampus.activate_stage(1, player)` and `GameBus.set_encounter_state("FIGHTING")`.
2. **Player dies while `_act_two_checkpoint == true`:**
   - `_reset_to_bonfire()` preserves `_act_two_checkpoint = true` and keeps Nicholas visibly chained at `(0, 0, -16.2)` (`enter_chained_state`).
   - Re-entering the Fog Gate resumes Act II Stage 1 directly.
3. **Act II `boss_defeated` (Krampus reaches `0 HP`):**
   - `_act_two_checkpoint = false`.
   - Call `boss.break_chains_for_dawn()` (shatters chains in sparks, moves Nicholas to freed pose).
   - Set `GameBus.encounter_state = "BOSS_DEFEATED"`, music `"VICTORY"`, unlock fog gate.
   - If `cutscenes.wants("krampus_ending")`, run `cutscenes.play_krampus_ending(_bring_dawn, _show_rematch_prompt)` and pass `freed_nicholas = true` in the gift report.
   - Otherwise call `_bring_dawn()`, emit `"CHAINS OF THE LONGEST NIGHT SHATTERED"` / `"DAWN RETURNS TO SAINT NICHOLAS"`, and show rematch prompt.
4. **Full Reset (`reset_fight` or Bonfire rest after `BOSS_DEFEATED`):**
   - `_current_act = 1`, `_act_two_checkpoint = false`, reset both `SantaBoss` (restores `"boss"` group & clears chains) and `KrampusBoss` (dormant, helpers dormant & cleared from `"boss"` group).

---

## 5. Act II Encounter & Combat Contracts

### Chained Saint Nicholas (`scripts/boss/santa_boss.gd`)
- Poses added to `set_cutscene_pose(pose_id)`: `"chained_throne"`, `"freed_kneel"`, `"freed_stand"`.
- Methods:
  - `enter_chained_state(throne_pos: Vector3) -> void`
  - `break_chains_for_dawn() -> void`
  - `is_chained() -> bool`
- When chained: `position = Vector3(0.0, 0.0, -16.2)`, `rotation.y = 0.0` (faces `+Z`), `is_dead = true`, removed from `"boss"` group, collision/hurtbox disabled, subtle strained breathing idle.
- When `shatter_chains()` runs on the attached chain rig: spawns gold/frost/ember burst particles and hides the chains.

### Stage 1 — Pack Assault (`stage = 1`)
- HUD Title: `"PERCHTEN OF KRAMPUS"` / `"HERALDS OF BIRCH & BELL"`
- Music: `"KRAMPUS_PACK"`
- Krampus stands overseer at `(0.0, 0.0, -13.6)` (NOT in `"boss"` group, invulnerable). Every `7.5s` casts a telegraphed *Hellbell Cinder Ring* at player position.
- 4 `KrampusHelper` minions enter combat (`max_hp = 240.0` each, combined pool `960.0`, `max_posture = 56.0`).
- Pack coordinator token limits concurrent attackers to **2**; others circle at `6.5–8.5m` rattling bells.
- Stage 1 ends when combined Pack HP `<= 240.0` OR `>= 3` Helpers have fallen.

### Stage 2 — Iron-Bell Vanguard (`stage = 2`)
- HUD Title: `"IRON-BELL VANGUARD"` / `"SCOURGE OF THE LONGEST NIGHT"`
- Music: `"KRAMPUS_PACK"`
- All 4 Helpers rally/revive at ember-horned frenzy (`max_hp = 220.0` each, Stage 2 pool `880.0`, faster recovery).
- Krampus advances to `(0.0, 0.0, -10.5)` and casts telegraphed *Iron Chain Lash* lanes every `5.5s` alongside cinder rings.
- Stage 2 ends when Stage 2 pool reaches `0` (all 4 Vanguard Helpers down).

### Stage 3 — The Last Stage: Watchers & 1v1 Duel (`stage = 3`)
- Cutscene `play_krampus_duel`: Krampus vaults to `(0.0, 0.0, -3.5)`, bellows `krampus_spectate_order`: *"Back! To the walls, all of you! Watch how the old horn breaks bone!"*
- All 4 `KrampusHelper` nodes call `enter_spectator_mode(watch_pos, focus_cb)`:
  - Immediately removed from `"boss"` group.
  - Hurtbox & body collision disabled against player/boss.
  - Sprint (`speed = 10.5`) to perimeter ring spots:
    - Helper 0: `Vector3(-14.2, 0.0, -7.2)`
    - Helper 1: `Vector3(14.2, 0.0, -7.2)`
    - Helper 2: `Vector3(-14.8, 0.0, 4.5)`
    - Helper 3: `Vector3(14.8, 0.0, 4.5)`
  - Enter `SPECTATING`: always face duel midpoint, crouch/sway, cheer & rattle bells on Krampus slams, recoil/flinch on `GameBus.player_parried` or `GameBus.boss_riposted`.
- Krampus 1v1 Duel:
  - Joins group `"boss"`, `max_hp = 1950.0`, `hp = 1950.0`, `max_posture = 135.0`, `posture = 0.0`.
  - HUD Title: `"KRAMPUS"` / `"LORD OF CHAINS & BIRCH"`
  - Music: `"KRAMPUS_DUEL"`
  - `get_lock_on_point()`: `global_position + Vector3(0.0, 2.35, 0.0)`
  - 8 Attacks:
    1. `punisher_double_reap` (parryable 2-hit wide sweep)
    2. `cloven_thunder_stomp` (unblockable 6.6m shockwave ring)
    3. `iron_chain_lash` (parryable 16m line reach lash)
    4. `birch_frenzy_combo` (parryable 3-hit rapid combo)
    5. `hellbell_toll_nova` (unblockable expanding nova + bell toll)
    6. `alpine_horn_gore_charge` (parryable 20m charging gore)
    7. `basket_snatch_leap` (unblockable leaping impact slam)
    8. `flask_punish_hook` (parryable lunge on player flask use)
  - 50% HP **Hellbell Enrage**: emits `krampus_enrage` voice line, boosts aura/weapon glow via `ModelFactory.apply_krampus_enrage_visuals()`, shortens cooldowns by ~20%.

### Helpers Scatter & Epic Unchaining Ending
- On Krampus defeat (`0 HP`), all 4 watching Helpers run `scatter_on_krampus_death()` (panic leap + ash/shadow dissolve).
- `play_krampus_ending` (5 Bezier shots): Krampus collapses (`krampus_death`) -> shackles on Nicholas glow white-hot and explode -> Nicholas rises (`santa_freed_dawn`) -> crane pull-back as Golden Winter Dawn breaks (`EnvironmentController.set_dawn(false)`) + `CHAINS OF THE LONGEST NIGHT SHATTERED` -> `StoryOverlay.show_gift()` with `freed_nicholas = true` postscript: *"Beneath the ribbon, a broken iron link from Krampus's chain, still cold."*

---

## 6. Key File Map

- `docs/KRAMPUS_ACT_II_PLAN.md` (this file)
- `tools/blender_build_krampus_assets.py` (new)
- `assets/models/krampus_boss.glb`, `krampus_helper.glb`, `krampus_chain_hook.glb`, `helper_birch_cleaver.glb`, `binding_shackle_pillar.glb` (+ `.import`)
- `assets/audio/voice/krampus_*.ogg`, `santa_chained.ogg`, `santa_freed_dawn.ogg` (+ `.import`)
- `scripts/core/game_bus.gd` (`act_two_enabled`)
- `scripts/visuals/krampus_sculptor.gd` (new)
- `scripts/visuals/model_factory.gd` (Krampus, Helper, Chain Rig builders & phase/flash helpers)
- `scripts/boss/santa_boss.gd` (`chained_throne`, `freed_kneel`, `freed_stand`, `enter_chained_state`, `break_chains_for_dawn`, `is_chained`)
- `scripts/boss/krampus_helper.gd` (new)
- `scripts/boss/krampus_boss.gd` (new)
- `scripts/world/environment_controller.gd` (`PHASE_PRESETS[4]`)
- `scripts/audio/music_conductor.gd` (`KRAMPUS_PACK`, `KRAMPUS_DUEL`)
- `scripts/player/camera_rig.gd` (dynamic `get_lock_on_point()`)
- `scripts/cinematic/cutscenes.gd` (`play_krampus_intro`, `play_krampus_duel`, `play_krampus_ending`, replays)
- `scripts/main.gd` (two-act orchestration, checkpointing, practice commands)
- `scripts/ui/practice_menu.gd` (Act II jumps + Cinematics Theater replays)
- `scripts/ui/story_overlay.gd` (freed Nicholas postscript)
- `tests/verify_headless.gd` (Section 7 Act II checks + new GLB/audio checks)
- `README.md` (Act II showcase section + updated tables/screenshots)

---

## 7. Verification Commands (PowerShell 5.1)

```powershell
# Import newly added models/audio
& "C:\Users\kBen\Desktop\Godot_v4.8-stable_win64.exe" --headless --path "c:\Users\kBen\Downloads\small-test\santa-main" --import 2>&1 | Out-String

# Headless contract tests (Sections 1-7)
& "C:\Users\kBen\Desktop\Godot_v4.8-stable_win64.exe" --headless --path "c:\Users\kBen\Downloads\small-test\santa-main" --script "res://tests/verify_headless.gd" 2>&1 | Out-String

# One-handed keyboard control playthroughs (Act I compatibility)
$env:LAYOUT="left_hand"; & "C:\Users\kBen\Desktop\Godot_v4.8-stable_win64.exe" --headless --fixed-fps 60 --path "c:\Users\kBen\Downloads\small-test\santa-main" --script "res://tests/verify_controls.gd" 2>&1 | Out-String
$env:LAYOUT="right_hand"; & "C:\Users\kBen\Desktop\Godot_v4.8-stable_win64.exe" --headless --fixed-fps 60 --path "c:\Users\kBen\Downloads\small-test\santa-main" --script "res://tests/verify_controls.gd" 2>&1 | Out-String
```
