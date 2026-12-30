extends Node

# Encounter states: BONFIRE, FOG_TRAVERSING, BOSS_INTRO, FIGHTING, PLAYER_DEAD, BOSS_DEFEATED
var encounter_state: String = "BONFIRE"

# Practice mode state
var practice_god_mode: bool = false
var practice_infinite_stamina: bool = false
var practice_show_hitboxes: bool = false
var practice_freeze_boss_ai: bool = false
var practice_menu_open: bool = false

# True while a cutscene, the title screen or the gift reveal owns the camera and input.
var cinematic_active: bool = false
# Title screen and cutscenes. Off under a --script test harness and in headless runs.
var cinematics_enabled: bool = true
# Act II (Krampus, Chained Nicholas & Perchten Helpers) after defeating Saint Nicholas.
# Always true in normal play; off under legacy --script harnesses unless explicitly enabled.
var act_two_enabled: bool = true


func _ready() -> void:
	var has_script_runner := get_tree().get_script() != null
	cinematics_enabled = DisplayServer.get_name() != "headless" and not has_script_runner
	act_two_enabled = not has_script_runner


func is_input_locked() -> bool:
	return practice_menu_open or cinematic_active

# Encounter & world flow
signal encounter_state_changed(new_state: String)
signal bonfire_rested()
signal fog_gate_traversed()
signal interact_prompt_changed(visible: bool, prompt_text: String)
signal banner_requested(banner_type: String, title: String, subtitle: String)

# Player signals
signal player_stats_updated(hp: float, max_hp: float, stamina: float, max_stamina: float, focus: float, max_focus: float, flasks: int, max_flasks: int)
signal player_damaged(amount: float, hit_pos: Vector3, hit_dir: Vector3, was_blocked: bool)
signal player_parried(clash_pos: Vector3, perfect: bool)
signal player_flask_started(player_pos: Vector3)
signal player_died()
signal lock_on_changed(locked: bool, target: Node3D)

# Boss signals
signal boss_activated(boss_node: Node3D, boss_name: String, boss_title: String)
signal boss_stats_updated(hp: float, max_hp: float, posture: float, max_posture: float, phase: int, is_staggered: bool)
signal boss_damaged(amount: float, posture_amount: float, hit_pos: Vector3, is_critical: bool)
signal boss_phase_changed(new_phase: int)
signal boss_posture_broken(boss_pos: Vector3)
signal boss_riposted(hit_pos: Vector3)
signal boss_taunt(line: String, phase: int)
signal boss_defeated(boss_pos: Vector3)

# Presentation & juice signals
signal vfx_requested(effect_id: String, world_pos: Vector3, direction: Vector3, scale_mult: float)
signal telegraph_requested(shape: String, world_pos: Vector3, direction: Vector3, radius_or_width: float, length_or_angle: float, duration: float, phase: int)
signal camera_juice_requested(trauma: float, hitstop_sec: float, shockwave_strength: float, chromatic_strength: float, world_origin: Vector3)
signal sfx_requested(sfx_id: String, world_pos: Vector3, pitch_scale: float, volume_db: float)
signal music_state_requested(state: String)
signal voice_requested(voice_id: String)
# Something heavy struck or trod the ground: strength 0.1 (a footstep) to 1.5 (a meteor).
signal ground_shock(world_pos: Vector3, strength: float)

# Practice menu signals
signal practice_setting_changed(setting_name: String, enabled: bool)
signal practice_command_requested(command: String)


func set_encounter_state(new_state: String) -> void:
	if encounter_state == new_state:
		return
	encounter_state = new_state
	encounter_state_changed.emit(new_state)
