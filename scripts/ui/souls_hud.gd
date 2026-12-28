class_name SoulsHud
extends CanvasLayer

## Dark-fantasy Soulsborne HUD for "Saint Nicholas, Lord of Ash & Frost".
## All non-interactive HUD elements ignore mouse input so camera & combat stay responsive.

const COL_BG := Color(0.051, 0.055, 0.071, 0.90)          # #0D0E12E6
const COL_BG_SOFT := Color(0.051, 0.055, 0.071, 0.84)
const COL_TROUGH := Color(0.075, 0.068, 0.082, 0.94)
const COL_GOLD := Color(0.722, 0.596, 0.353, 1.0)         # #B8985A
const COL_GOLD_BRIGHT := Color(0.945, 0.796, 0.455, 1.0)
const COL_GOLD_DIM := Color(0.49, 0.41, 0.25, 0.72)
const COL_FROST := Color(0.49, 0.639, 0.722, 1.0)         # #7DA3B8
const COL_FROST_BRIGHT := Color(0.55, 0.91, 1.0, 1.0)
const COL_HP := Color(0.659, 0.141, 0.173, 1.0)           # #A8242C
const COL_HP_GHOST := Color(0.87, 0.62, 0.24, 0.92)       # Golden-amber trail
const COL_STAM := Color(0.184, 0.541, 0.306, 1.0)         # #2F8A4E
const COL_STAM_GHOST := Color(0.62, 0.84, 0.46, 0.75)
const COL_FP := Color(0.169, 0.431, 0.659, 1.0)           # #2B6EA8
const COL_FP_GHOST := Color(0.58, 0.82, 0.96, 0.78)
const COL_BOSS_HP := Color(0.64, 0.11, 0.15, 1.0)
const COL_BOSS_TRAIL := Color(0.96, 0.86, 0.66, 0.90)     # White-amber damage trail
const COL_COAL := Color(1.0, 0.48, 0.16, 1.0)
const COL_CRIMSON := Color(0.88, 0.15, 0.20, 1.0)
const COL_TEXT := Color(0.93, 0.91, 0.86, 0.97)
const COL_TEXT_MUTED := Color(0.75, 0.73, 0.69, 0.82)

const GHOST_DELAY := 0.38
const GHOST_DRAIN_SPEED := 0.42
const COMBO_TALLY_DURATION := 1.8
const TAUNT_DURATION := 3.6

# Player state
var _hp: float = 100.0
var _max_hp: float = 100.0
var _hp_ghost: float = 100.0
var _hp_ghost_delay: float = 0.0

var _stamina: float = 100.0
var _max_stamina: float = 100.0
var _stam_ghost: float = 100.0
var _stam_ghost_delay: float = 0.0

var _focus: float = 0.0
var _max_focus: float = 100.0
var _fp_ghost: float = 0.0
var _fp_ghost_delay: float = 0.0

var _flasks: int = 5
var _max_flasks: int = 5

# Boss state
var _boss_node: Node3D = null
var _boss_active: bool = false
var _boss_visible_alpha: float = 0.0
var _boss_name: String = "SAINT NICHOLAS"
var _boss_title: String = "LORD OF ASH & FROST"
var _boss_hp: float = 2400.0
var _boss_max_hp: float = 2400.0
var _boss_hp_ghost: float = 2400.0
var _boss_hp_ghost_delay: float = 0.0
var _boss_posture: float = 0.0
var _boss_max_posture: float = 140.0
var _boss_phase: int = 1
var _boss_staggered: bool = false

# Combo tally
var _combo_damage: float = 0.0
var _combo_timer: float = 0.0
var _combo_pop: float = 0.0

# Taunt
var _taunt_timer: float = 0.0

# Lock-on
var _locked: bool = false
var _lock_target: Node3D = null
var _lock_screen_pos: Vector2 = Vector2.ZERO
var _lock_on_screen: bool = false

# Interact prompt
var _interact_target_alpha: float = 0.0

# Edge screen flash
var _edge_flash_color: Color = Color(0.8, 0.1, 0.1, 0.0)
var _edge_flash_alpha: float = 0.0

# Banner state
var _banner_active: bool = false
var _banner_type: String = ""
var _banner_timer: float = 0.0
var _banner_duration: float = 3.2
var _banner_accent: Color = COL_GOLD

# Pulse clock
var _clock: float = 0.0

# Fonts
var _font_serif: Font
var _font_serif_tracked_sm: FontVariation
var _font_serif_tracked_lg: FontVariation
var _font_serif_italic: SystemFont
var _font_sans: SystemFont

# Nodes
var _root: Control
var _edge_flash: _EdgeFlashOverlay
var _lock_reticle: _LockReticleOverlay

# Top-left player cluster
var _hearth_medallion: _HearthCrestMedallion
var _hp_bar: _OrnateStatBar
var _fp_bar: _OrnateStatBar
var _stam_bar: _OrnateStatBar
var _flask_icon: _FlaskIcon
var _flask_label: Label
var _weapon_art_panel: PanelContainer
var _weapon_art_style: StyleBoxFlat
var _weapon_art_key: Label
var _weapon_art_label: Label

# Boss cluster
var _boss_root: Control
var _taunt_label: Label
var _riposte_banner: Label
var _posture_gauge: _PostureGauge
var _boss_name_label: Label
var _phase_pips: _PhasePips
var _boss_hp_bar: _OrnateStatBar
var _combo_label: Label

# Context prompt
var _interact_panel: PanelContainer
var _interact_label: Label

# Controls legend
var _legend: Label
var _legend_time: float = 0.0
var _prompt_text: String = ""
var _flask_key: Label
var _story: StoryOverlay

# Banner nodes
var _banner_root: Control
var _banner_band: _BannerBandOverlay
var _banner_title_label: Label
var _banner_sub_label: Label


const LEGEND_SECONDS := 16.0


func _init() -> void:
	layer = 20
	name = "SoulsHud"


func _ready() -> void:
	_init_fonts()
	_build_ui()
	_connect_signals()
	_refresh_weapon_art_pill()
	_refresh_flask_ui()
	_refresh_boss_header()
	_apply_boss_visibility(0.0)


func _init_fonts() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "Serif"])
	serif.font_weight = 600
	_font_serif = serif

	_font_serif_italic = SystemFont.new()
	_font_serif_italic.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "Serif"])
	_font_serif_italic.font_italic = true
	_font_serif_italic.font_weight = 400

	_font_sans = SystemFont.new()
	_font_sans.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Arial", "Sans-Serif"])
	_font_sans.font_weight = 500

	_font_serif_tracked_sm = FontVariation.new()
	_font_serif_tracked_sm.base_font = _font_serif
	_font_serif_tracked_sm.spacing_glyph = 2

	_font_serif_tracked_lg = FontVariation.new()
	_font_serif_tracked_lg.base_font = _font_serif
	_font_serif_tracked_lg.spacing_glyph = 5


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Full-screen subtle hit/parry edge flash
	_edge_flash = _EdgeFlashOverlay.new()
	_edge_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_edge_flash)

	# 3D-projected lock-on reticle
	_lock_reticle = _LockReticleOverlay.new()
	_lock_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lock_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lock_reticle)

	_build_player_cluster()
	_build_boss_cluster()
	_build_interact_prompt()
	_build_controls_legend()
	_build_banner_overlay()

	_set_mouse_ignore_recursive(_root)
	_set_mouse_ignore_recursive(_banner_root)

	_story = StoryOverlay.new()
	add_child(_story)


func _build_player_cluster() -> void:
	# Diegetic Elden Ring / Dark Souls III top-left cluster: NO rectangular backing box.
	# Slender beveled bars anchor directly into an ornate wrought-gold Hearth-Crest Medallion.
	var cluster := Control.new()
	cluster.name = "PlayerCluster"
	cluster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cluster.offset_left = 26
	cluster.offset_top = 22
	cluster.offset_right = 472
	cluster.offset_bottom = 148
	_root.add_child(cluster)

	# Ornate Gothic Hearth-Crest Medallion (anchors left edge of HP/FP/Stamina bars)
	_hearth_medallion = _HearthCrestMedallion.new()
	_hearth_medallion.position = Vector2(0.0, 2.0)
	_hearth_medallion.size = Vector2(68.0, 68.0)
	_hearth_medallion.custom_minimum_size = Vector2(68.0, 68.0)
	cluster.add_child(_hearth_medallion)

	# Slender beveled stat bars extending right out of the medallion filigree spurs
	var bars_col := VBoxContainer.new()
	bars_col.position = Vector2(68.0, 12.0)
	bars_col.add_theme_constant_override("separation", 6)
	cluster.add_child(bars_col)

	# Vitality (HP) — widest, slightly taller
	_hp_bar = _OrnateStatBar.new(336.0, 15.0, COL_HP, COL_HP_GHOST, COL_GOLD, false, true)
	bars_col.add_child(_hp_bar)

	# Focus (FP) — slender cerulean bar
	_fp_bar = _OrnateStatBar.new(254.0, 9.0, COL_FP, COL_FP_GHOST, COL_FROST, false, true)
	bars_col.add_child(_fp_bar)

	# Endurance (Stamina) — slender emerald bar
	_stam_bar = _OrnateStatBar.new(296.0, 11.0, COL_STAM, COL_STAM_GHOST, COL_GOLD_DIM, false, true)
	bars_col.add_child(_stam_bar)

	# Diegetic Hearth-Ember Flask & Weapon Art slots tucked below bars
	var item_row := HBoxContainer.new()
	item_row.position = Vector2(68.0, 68.0)
	item_row.add_theme_constant_override("separation", 10)
	cluster.add_child(item_row)

	# Hearth-Ember Flask relic slot
	var flask_card := PanelContainer.new()
	var fstyle := _make_panel_style(Color(0.045, 0.047, 0.062, 0.86), Color(0.722, 0.596, 0.353, 0.82), 1, 2)
	fstyle.content_margin_left = 8
	fstyle.content_margin_right = 11
	fstyle.content_margin_top = 4
	fstyle.content_margin_bottom = 4
	fstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	fstyle.shadow_size = 5
	flask_card.add_theme_stylebox_override("panel", fstyle)
	item_row.add_child(flask_card)

	var flask_hbox := HBoxContainer.new()
	flask_hbox.add_theme_constant_override("separation", 7)
	flask_card.add_child(flask_hbox)

	_flask_icon = _FlaskIcon.new()
	_flask_icon.custom_minimum_size = Vector2(22, 26)
	flask_hbox.add_child(_flask_icon)

	var flask_v := VBoxContainer.new()
	flask_v.add_theme_constant_override("separation", -2)
	flask_v.alignment = BoxContainer.ALIGNMENT_CENTER
	flask_hbox.add_child(flask_v)

	var flask_key := Label.new()
	flask_key.text = "[%s]" % InputConfig.action_key("heal_flask")
	_flask_key = flask_key
	flask_key.add_theme_font_override("font", _font_sans)
	flask_key.add_theme_font_size_override("font_size", 9)
	flask_key.add_theme_color_override("font_color", COL_GOLD)
	flask_v.add_child(flask_key)

	_flask_label = Label.new()
	_flask_label.text = "5/5"
	_flask_label.add_theme_font_override("font", _font_serif)
	_flask_label.add_theme_font_size_override("font_size", 14)
	_flask_label.add_theme_color_override("font_color", COL_TEXT)
	_flask_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_flask_label.add_theme_constant_override("shadow_offset_y", 1)
	flask_v.add_child(_flask_label)

	# Weapon Art Readiness Slot
	_weapon_art_panel = PanelContainer.new()
	_weapon_art_style = _make_panel_style(Color(0.05, 0.052, 0.068, 0.84), Color(0.55, 0.48, 0.34, 0.58), 1, 2)
	_weapon_art_style.content_margin_left = 10
	_weapon_art_style.content_margin_right = 12
	_weapon_art_style.content_margin_top = 5
	_weapon_art_style.content_margin_bottom = 5
	_weapon_art_style.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	_weapon_art_style.shadow_size = 5
	_weapon_art_panel.add_theme_stylebox_override("panel", _weapon_art_style)
	_weapon_art_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item_row.add_child(_weapon_art_panel)

	var wa_hbox := HBoxContainer.new()
	wa_hbox.add_theme_constant_override("separation", 6)
	_weapon_art_panel.add_child(wa_hbox)

	_weapon_art_key = Label.new()
	_weapon_art_key.text = "[%s]" % InputConfig.action_key("weapon_art")
	_weapon_art_key.add_theme_font_override("font", _font_sans)
	_weapon_art_key.add_theme_font_size_override("font_size", 10)
	_weapon_art_key.add_theme_color_override("font_color", COL_TEXT_MUTED)
	_weapon_art_key.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_weapon_art_key.add_theme_constant_override("shadow_offset_y", 1)
	wa_hbox.add_child(_weapon_art_key)

	_weapon_art_label = Label.new()
	_weapon_art_label.text = "ASHEN HEARTHCLEAVE"
	_weapon_art_label.add_theme_font_override("font", _font_serif_tracked_sm)
	_weapon_art_label.add_theme_font_size_override("font_size", 10)
	_weapon_art_label.add_theme_color_override("font_color", COL_TEXT_MUTED)
	_weapon_art_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_weapon_art_label.add_theme_constant_override("shadow_offset_y", 1)
	wa_hbox.add_child(_weapon_art_label)


func _build_boss_cluster() -> void:
	_boss_root = Control.new()
	_boss_root.name = "BossCluster"
	_boss_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_root.offset_left = -430
	_boss_root.offset_right = 430
	_boss_root.offset_top = -185
	_boss_root.offset_bottom = -34
	_root.add_child(_boss_root)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 4)
	_boss_root.add_child(vbox)

	# Taunt subtitle above posture gauge
	_taunt_label = Label.new()
	_taunt_label.text = ""
	_taunt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_taunt_label.add_theme_font_override("font", _font_serif_italic)
	_taunt_label.add_theme_font_size_override("font_size", 19)
	_taunt_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 1.0))
	_taunt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.95))
	_taunt_label.add_theme_constant_override("outline_size", 4)
	_taunt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_taunt_label.add_theme_constant_override("shadow_offset_y", 2)
	_taunt_label.modulate.a = 0.0
	vbox.add_child(_taunt_label)

	# Riposte flashing cue above posture gauge
	_riposte_banner = Label.new()
	_riposte_banner.text = InputConfig.localise_prompt("RIPOSTE! [LMB]")
	_riposte_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_riposte_banner.add_theme_font_override("font", _font_serif_tracked_lg)
	_riposte_banner.add_theme_font_size_override("font_size", 20)
	_riposte_banner.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42, 1.0))
	_riposte_banner.add_theme_color_override("font_outline_color", Color(0.42, 0.04, 0.06, 0.95))
	_riposte_banner.add_theme_constant_override("outline_size", 5)
	_riposte_banner.visible = false
	vbox.add_child(_riposte_banner)

	# Sekiro Posture Gauge (fills outward from center)
	var posture_center := CenterContainer.new()
	vbox.add_child(posture_center)
	_posture_gauge = _PostureGauge.new()
	_posture_gauge.custom_minimum_size = Vector2(440.0, 14.0)
	posture_center.add_child(_posture_gauge)

	# Boss title + 3 Phase Diamond Pips + Combo damage tally row
	var header_holder := Control.new()
	header_holder.custom_minimum_size = Vector2(800.0, 28.0)
	vbox.add_child(header_holder)

	var header_hbox := HBoxContainer.new()
	header_hbox.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	header_hbox.offset_left = 30
	header_hbox.offset_right = 680
	header_hbox.offset_top = -26
	header_hbox.offset_bottom = 0
	header_hbox.add_theme_constant_override("separation", 12)
	header_holder.add_child(header_hbox)

	_boss_name_label = Label.new()
	_boss_name_label.text = "SAINT NICHOLAS, LORD OF ASH & FROST"
	_boss_name_label.add_theme_font_override("font", _font_serif_tracked_sm)
	_boss_name_label.add_theme_font_size_override("font_size", 16)
	_boss_name_label.add_theme_color_override("font_color", COL_TEXT)
	_boss_name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.92))
	_boss_name_label.add_theme_constant_override("outline_size", 3)
	_boss_name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_boss_name_label.add_theme_constant_override("shadow_offset_y", 2)
	header_hbox.add_child(_boss_name_label)

	_phase_pips = _PhasePips.new()
	_phase_pips.custom_minimum_size = Vector2(68.0, 20.0)
	_phase_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_hbox.add_child(_phase_pips)

	# Floating combo damage tally near right edge of boss bar
	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_combo_label.offset_left = -160
	_combo_label.offset_right = -30
	_combo_label.offset_top = -32
	_combo_label.offset_bottom = 0
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_combo_label.pivot_offset = Vector2(130, 24)
	_combo_label.text = ""
	_combo_label.add_theme_font_override("font", _font_serif)
	_combo_label.add_theme_font_size_override("font_size", 24)
	_combo_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	_combo_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03, 0.95))
	_combo_label.add_theme_constant_override("outline_size", 4)
	_combo_label.modulate.a = 0.0
	header_holder.add_child(_combo_label)

	# Wide ornate Boss Health Bar
	var bar_center := CenterContainer.new()
	vbox.add_child(bar_center)
	_boss_hp_bar = _OrnateStatBar.new(800.0, 18.0, COL_BOSS_HP, COL_BOSS_TRAIL, COL_GOLD, true)
	bar_center.add_child(_boss_hp_bar)


func _build_interact_prompt() -> void:
	var holder := CenterContainer.new()
	holder.name = "InteractHolder"
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.offset_left = -260
	holder.offset_right = 260
	holder.offset_top = -238
	holder.offset_bottom = -190
	_root.add_child(holder)

	_interact_panel = PanelContainer.new()
	var style := _make_panel_style(COL_BG, COL_GOLD, 1, 3)
	style.content_margin_left = 18
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_interact_panel.add_theme_stylebox_override("panel", style)
	_interact_panel.modulate.a = 0.0
	holder.add_child(_interact_panel)

	_interact_label = Label.new()
	_interact_label.text = InputConfig.localise_prompt("[E] Rest at Hearth Bonfire")
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_label.add_theme_font_override("font", _font_serif_tracked_sm)
	_interact_label.add_theme_font_size_override("font_size", 15)
	_interact_label.add_theme_color_override("font_color", COL_TEXT)
	_interact_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_interact_label.add_theme_constant_override("shadow_offset_y", 1)
	_interact_panel.add_child(_interact_label)


func _build_controls_legend() -> void:
	_legend = Label.new()
	_legend.name = "ControlsLegend"
	_legend.text = InputConfig.legend()
	_legend.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_legend.offset_top = -34
	_legend.offset_bottom = -14
	_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend.add_theme_font_override("font", _font_serif)
	_legend.add_theme_font_size_override("font_size", 13)
	_legend.add_theme_color_override("font_color", COL_TEXT_MUTED)
	_legend.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_root.add_child(_legend)


## Shows the player's own keys again after they change the controls.
func refresh_key_hints() -> void:
	_legend.text = InputConfig.legend()
	_legend_time = 0.0
	_flask_key.text = "[%s]" % InputConfig.action_key("heal_flask")
	_weapon_art_key.text = "[%s]" % InputConfig.action_key("weapon_art")
	_riposte_banner.text = InputConfig.localise_prompt("RIPOSTE! [LMB]")
	_interact_label.text = InputConfig.localise_prompt(_prompt_text)


## Fades the controls line out once the player has had time to read it.
func _update_legend(delta: float) -> void:
	if GameBus.cinematic_active:
		return
	_legend_time += delta
	_legend.modulate.a = 0.0 if _boss_active else clampf((LEGEND_SECONDS - _legend_time) / 1.5, 0.0, 1.0)


# --- Title, His List and the gift (drawn by StoryOverlay) ---

func get_story() -> StoryOverlay:
	return _story


func show_title_overlay() -> void:
	_story.show_title()


func dismiss_title_overlay() -> void:
	_story.dismiss_title()


func set_his_list_open(open: bool) -> void:
	var report := {}
	var boss_node := get_tree().get_first_node_in_group("boss")
	if boss_node != null and boss_node.has_method("get_naughty_list_report"):
		report = boss_node.call("get_naughty_list_report")
	_story.set_list_open(open, report)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("his_list") and not event.is_echo() and not GameBus.is_input_locked():
		set_his_list_open(not _story.is_list_open())
		get_viewport().set_input_as_handled()


func _build_banner_overlay() -> void:
	_banner_root = Control.new()
	_banner_root.name = "BannerOverlay"
	_banner_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_root.visible = false
	_banner_root.modulate.a = 0.0
	add_child(_banner_root) # beside the HUD root, so cutscenes can show banners without bars

	_banner_band = _BannerBandOverlay.new()
	_banner_band.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_root.add_child(_banner_band)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -640
	center.offset_right = 640
	center.offset_top = -90
	center.offset_bottom = 90
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 10)
	center.pivot_offset = Vector2(640, 90)
	_banner_root.add_child(center)

	_banner_title_label = Label.new()
	_banner_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title_label.pivot_offset = Vector2(640, 36)
	_banner_title_label.add_theme_font_override("font", _font_serif_tracked_lg)
	_banner_title_label.add_theme_font_size_override("font_size", 52)
	_banner_title_label.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_banner_title_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.92))
	_banner_title_label.add_theme_constant_override("outline_size", 6)
	center.add_child(_banner_title_label)

	_banner_sub_label = Label.new()
	_banner_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub_label.add_theme_font_override("font", _font_serif_tracked_sm)
	_banner_sub_label.add_theme_font_size_override("font_size", 20)
	_banner_sub_label.add_theme_color_override("font_color", COL_TEXT)
	_banner_sub_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_banner_sub_label.add_theme_constant_override("outline_size", 4)
	center.add_child(_banner_sub_label)


func _connect_signals() -> void:
	GameBus.encounter_state_changed.connect(_on_encounter_state_changed)
	GameBus.player_stats_updated.connect(_on_player_stats_updated)
	GameBus.player_damaged.connect(_on_player_damaged)
	GameBus.player_parried.connect(_on_player_parried)
	GameBus.lock_on_changed.connect(_on_lock_on_changed)
	GameBus.interact_prompt_changed.connect(_on_interact_prompt_changed)
	GameBus.boss_activated.connect(_on_boss_activated)
	GameBus.boss_stats_updated.connect(_on_boss_stats_updated)
	GameBus.boss_damaged.connect(_on_boss_damaged)
	GameBus.boss_phase_changed.connect(_on_boss_phase_changed)
	GameBus.boss_posture_broken.connect(_on_boss_posture_broken)
	GameBus.boss_riposted.connect(_on_boss_riposted)
	GameBus.boss_taunt.connect(_on_boss_taunt)
	GameBus.boss_defeated.connect(_on_boss_defeated)
	GameBus.banner_requested.connect(_on_banner_requested)


func _process(delta: float) -> void:
	_clock += delta
	_root.modulate.a = move_toward(_root.modulate.a, 0.0 if GameBus.cinematic_active else 1.0, delta * 4.0)
	_update_legend(delta)

	# Delayed ghost bar updates (player)
	if _hp_ghost_delay > 0.0:
		_hp_ghost_delay -= delta
	elif _hp_ghost > _hp:
		_hp_ghost = maxf(_hp, _hp_ghost - _max_hp * GHOST_DRAIN_SPEED * delta)
	else:
		_hp_ghost = _hp

	if _stam_ghost_delay > 0.0:
		_stam_ghost_delay -= delta
	elif _stam_ghost > _stamina:
		_stam_ghost = maxf(_stamina, _stam_ghost - _max_stamina * 0.65 * delta)
	else:
		_stam_ghost = _stamina

	if _fp_ghost_delay > 0.0:
		_fp_ghost_delay -= delta
	elif _fp_ghost > _focus:
		_fp_ghost = maxf(_focus, _fp_ghost - _max_focus * 0.65 * delta)
	else:
		_fp_ghost = _focus

	_hp_bar.set_values(_hp / maxf(_max_hp, 1.0), _hp_ghost / maxf(_max_hp, 1.0))
	_fp_bar.set_values(_focus / maxf(_max_focus, 1.0), _fp_ghost / maxf(_max_focus, 1.0))
	_stam_bar.set_values(_stamina / maxf(_max_stamina, 1.0), _stam_ghost / maxf(_max_stamina, 1.0))

	# Gentle pulse on Weapon Art slot & Hearth-Crest Medallion when ready
	var wa_ready := _focus >= 25.0 and _stamina >= 25.0
	if wa_ready:
		var pulse := 0.82 + 0.18 * sin(_clock * 4.2)
		_weapon_art_style.border_color = COL_GOLD_BRIGHT.lerp(COL_GOLD, 1.0 - pulse)
		_weapon_art_label.add_theme_color_override("font_color", COL_GOLD_BRIGHT.lerp(Color(1.0, 0.92, 0.72), 1.0 - pulse))
	_hearth_medallion.set_state(wa_ready, _hp / maxf(_max_hp, 1.0), _clock)

	# Boss fade in/out
	var target_boss_alpha := 1.0 if _boss_active else 0.0
	_boss_visible_alpha = move_toward(_boss_visible_alpha, target_boss_alpha, delta * 2.4)
	_apply_boss_visibility(_boss_visible_alpha)

	# Boss ghost bar
	if _boss_hp_ghost_delay > 0.0:
		_boss_hp_ghost_delay -= delta
	elif _boss_hp_ghost > _boss_hp:
		_boss_hp_ghost = maxf(_boss_hp, _boss_hp_ghost - _boss_max_hp * 0.28 * delta)
	else:
		_boss_hp_ghost = _boss_hp

	var boss_hp_col := COL_BOSS_HP
	match _boss_phase:
		2:
			boss_hp_col = Color(0.76, 0.18, 0.11, 1.0)
		3:
			boss_hp_col = Color(0.80, 0.09, 0.22, 1.0)
	_boss_hp_bar.set_fill_color(boss_hp_col)
	_boss_hp_bar.set_values(_boss_hp / maxf(_boss_max_hp, 1.0), _boss_hp_ghost / maxf(_boss_max_hp, 1.0))

	var posture_ratio := clampf(_boss_posture / maxf(_boss_max_posture, 1.0), 0.0, 1.0)
	_posture_gauge.set_state(posture_ratio, _boss_staggered, _clock)
	_riposte_banner.visible = _boss_staggered and _boss_active
	if _riposte_banner.visible:
		_riposte_banner.modulate.a = 0.65 + 0.35 * absf(sin(_clock * 8.5))

	# Combo tally fade & pop
	if _combo_timer > 0.0:
		_combo_timer -= delta
		_combo_pop = maxf(0.0, _combo_pop - delta * 5.0)
		var s := 1.0 + _combo_pop * 0.28
		_combo_label.scale = Vector2(s, s)
		_combo_label.modulate.a = clampf(_combo_timer / 0.45, 0.0, 1.0)
		if _combo_timer <= 0.0:
			_combo_damage = 0.0
			_combo_label.text = ""
	else:
		_combo_label.modulate.a = 0.0

	# Boss taunt fade
	if _taunt_timer > 0.0:
		_taunt_timer -= delta
		var alpha := 1.0
		if _taunt_timer > TAUNT_DURATION - 0.35:
			alpha = (TAUNT_DURATION - _taunt_timer) / 0.35
		elif _taunt_timer < 0.65:
			alpha = _taunt_timer / 0.65
		_taunt_label.modulate.a = clampf(alpha, 0.0, 1.0)
	else:
		_taunt_label.modulate.a = 0.0

	# Contextual interact prompt fade
	_interact_panel.modulate.a = move_toward(_interact_panel.modulate.a, _interact_target_alpha, delta * 5.5)

	# Edge flash decay
	if _edge_flash_alpha > 0.0:
		_edge_flash_alpha = maxf(0.0, _edge_flash_alpha - delta * 2.6)
		_edge_flash.set_flash(_edge_flash_color, _edge_flash_alpha)

	# Flask ember flicker
	_flask_icon.set_state(_flasks, _max_flasks, _clock)

	# 3D-projected Lock-On Reticle
	_update_lock_on_reticle()

	# Full-screen Banner animation
	_update_banner(delta)


func _update_lock_on_reticle() -> void:
	_lock_on_screen = false
	if _locked and is_instance_valid(_lock_target):
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var world_pos := _get_lock_target_chest(_lock_target)
			if not cam.is_position_behind(world_pos):
				_lock_screen_pos = cam.unproject_position(world_pos)
				_lock_on_screen = true
	_lock_reticle.set_reticle(_lock_on_screen, _lock_screen_pos, _boss_staggered, _clock)


func _get_lock_target_chest(target: Node3D) -> Vector3:
	if target.has_method("get_lock_on_point"):
		var pt: Variant = target.call("get_lock_on_point")
		if pt is Vector3:
			return pt
	if target.is_in_group("boss"):
		var y_off := 1.45 if _boss_staggered else 2.25
		return target.global_position + Vector3(0.0, y_off, 0.0)
	return target.global_position + Vector3(0.0, 1.2, 0.0)


func _update_banner(delta: float) -> void:
	if not _banner_active:
		return
	# In cutscenes the banner sits in the lower third, clear of his face.
	_banner_root.position.y = _root.size.y * 0.19 if GameBus.cinematic_active else 0.0
	_banner_timer += delta
	var t := _banner_timer
	var dur := _banner_duration
	if t >= dur:
		_banner_active = false
		_banner_root.visible = false
		return

	var fade_in := 0.38
	var fade_out := 0.72
	var alpha := 1.0
	if t < fade_in:
		alpha = t / fade_in
	elif t > dur - fade_out:
		alpha = (dur - t) / fade_out
	alpha = clampf(alpha, 0.0, 1.0)
	_banner_root.modulate.a = alpha

	var progress := clampf(t / dur, 0.0, 1.0)
	_banner_title_label.pivot_offset = _banner_title_label.size * 0.5
	if _banner_type == "death":
		# Iconic slow expanding tracking & scale on "YOU DIED"
		var scale_x := lerpf(0.96, 1.12, progress)
		var scale_y := lerpf(0.98, 1.05, progress)
		_banner_title_label.scale = Vector2(scale_x, scale_y)
	elif _banner_type == "victory":
		var sv := lerpf(0.97, 1.04, progress)
		_banner_title_label.scale = Vector2(sv, sv)
	else:
		var s := lerpf(0.98, 1.02, progress)
		_banner_title_label.scale = Vector2(s, s)

	_banner_band.set_band(_banner_type, _banner_accent, alpha)


func _apply_boss_visibility(alpha: float) -> void:
	_boss_root.visible = alpha > 0.01
	_boss_root.modulate.a = alpha


func _refresh_flask_ui() -> void:
	_flask_label.text = "%d/%d" % [_flasks, _max_flasks]
	if _flasks > 0:
		_flask_label.add_theme_color_override("font_color", COL_TEXT)
	else:
		_flask_label.add_theme_color_override("font_color", Color(0.55, 0.50, 0.48, 0.7))
	_flask_icon.set_state(_flasks, _max_flasks, _clock)


func _refresh_weapon_art_pill() -> void:
	var ready := _focus >= 25.0 and _stamina >= 25.0
	if ready:
		_weapon_art_style.bg_color = Color(0.18, 0.13, 0.05, 0.88)
		_weapon_art_style.border_color = COL_GOLD_BRIGHT
		_weapon_art_key.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		_weapon_art_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62, 1.0))
	else:
		_weapon_art_style.bg_color = Color(0.06, 0.06, 0.08, 0.86)
		_weapon_art_style.border_color = Color(0.45, 0.42, 0.36, 0.52)
		_weapon_art_key.add_theme_color_override("font_color", Color(0.56, 0.54, 0.50, 0.75))
		_weapon_art_label.add_theme_color_override("font_color", Color(0.58, 0.56, 0.52, 0.75))


func _refresh_boss_header() -> void:
	_boss_name_label.text = "%s, %s" % [_boss_name.to_upper(), _boss_title.to_upper()]
	_phase_pips.set_phase(_boss_phase)


# --- GameBus signal handlers ---

func _on_encounter_state_changed(new_state: String) -> void:
	match new_state:
		"BONFIRE":
			_boss_active = false
			_boss_staggered = false
			_combo_damage = 0.0
			_combo_timer = 0.0
			_taunt_timer = 0.0
		"BOSS_INTRO", "FIGHTING":
			_boss_active = true
		"PLAYER_DEAD":
			_boss_active = false
			_boss_staggered = false
			_taunt_timer = 0.0
		"BOSS_DEFEATED":
			_boss_staggered = false
			_taunt_timer = 0.0


func _on_player_stats_updated(hp: float, max_hp: float, stamina: float, max_stamina: float, focus: float, max_focus: float, flasks: int, max_flasks: int) -> void:
	if hp < _hp - 0.1:
		_hp_ghost_delay = GHOST_DELAY
	elif hp > _hp_ghost:
		_hp_ghost = hp

	if stamina < _stamina - 0.5:
		_stam_ghost_delay = 0.25
	elif stamina > _stam_ghost:
		_stam_ghost = stamina

	if focus < _focus - 0.5:
		_fp_ghost_delay = 0.28
	elif focus > _fp_ghost:
		_fp_ghost = focus

	_hp = maxf(hp, 0.0)
	_max_hp = maxf(max_hp, 1.0)
	_stamina = maxf(stamina, 0.0)
	_max_stamina = maxf(max_stamina, 1.0)
	_focus = maxf(focus, 0.0)
	_max_focus = maxf(max_focus, 1.0)
	_flasks = flasks
	_max_flasks = maxi(max_flasks, 1)

	_refresh_flask_ui()
	_refresh_weapon_art_pill()


func _on_player_damaged(amount: float, _hit_pos: Vector3, _hit_dir: Vector3, was_blocked: bool) -> void:
	if amount <= 0.1:
		return
	if was_blocked:
		_edge_flash_color = Color(0.68, 0.84, 0.96, 1.0)
		_edge_flash_alpha = 0.30
	else:
		_edge_flash_color = Color(0.76, 0.10, 0.12, 1.0)
		_edge_flash_alpha = clampf(0.28 + amount / 70.0, 0.28, 0.72)


func _on_player_parried(_clash_pos: Vector3, perfect: bool) -> void:
	_edge_flash_color = COL_GOLD_BRIGHT if perfect else COL_FROST_BRIGHT
	_edge_flash_alpha = 0.44 if perfect else 0.28


func _on_lock_on_changed(locked: bool, target: Node3D) -> void:
	_locked = locked
	_lock_target = target


func _on_interact_prompt_changed(is_visible: bool, prompt_text: String) -> void:
	if is_visible and not prompt_text.is_empty():
		_prompt_text = prompt_text
		_interact_label.text = InputConfig.localise_prompt(prompt_text)
		_interact_target_alpha = 1.0
	else:
		_interact_target_alpha = 0.0


func _on_boss_activated(boss_node: Node3D, boss_name: String, boss_title: String) -> void:
	_boss_node = boss_node
	_boss_active = true
	if not boss_name.is_empty():
		_boss_name = boss_name
	if not boss_title.is_empty():
		_boss_title = boss_title
	_refresh_boss_header()


func _on_boss_stats_updated(hp: float, max_hp: float, posture: float, max_posture: float, phase: int, is_staggered: bool) -> void:
	if hp < _boss_hp - 0.1:
		_boss_hp_ghost_delay = 0.34
	elif hp > _boss_hp_ghost:
		_boss_hp_ghost = hp

	_boss_hp = maxf(hp, 0.0)
	_boss_max_hp = maxf(max_hp, 1.0)
	_boss_posture = clampf(posture, 0.0, maxf(max_posture, 1.0))
	_boss_max_posture = maxf(max_posture, 1.0)
	if phase != _boss_phase:
		_boss_phase = clampi(phase, 1, 3)
		_refresh_boss_header()
	_boss_staggered = is_staggered


func _on_boss_damaged(amount: float, _posture_amount: float, _hit_pos: Vector3, is_critical: bool) -> void:
	if amount <= 0.1:
		return
	_combo_damage += amount
	_combo_timer = COMBO_TALLY_DURATION
	_combo_pop = 1.0 if is_critical else 0.6
	_combo_label.text = "%d" % int(round(_combo_damage))
	if is_critical:
		_combo_label.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		_combo_label.add_theme_font_size_override("font_size", 29)
	else:
		_combo_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
		_combo_label.add_theme_font_size_override("font_size", 24)


func _on_boss_phase_changed(new_phase: int) -> void:
	_boss_phase = clampi(new_phase, 1, 3)
	_refresh_boss_header()


func _on_boss_posture_broken(_boss_pos: Vector3) -> void:
	_boss_staggered = true


func _on_boss_riposted(_hit_pos: Vector3) -> void:
	_boss_staggered = false
	_edge_flash_color = COL_GOLD_BRIGHT
	_edge_flash_alpha = 0.50


func _on_boss_taunt(line: String, phase: int) -> void:
	if line.is_empty():
		return
	_taunt_label.text = "\"%s\"" % line
	match phase:
		1:
			_taunt_label.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0, 1.0))
		2:
			_taunt_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.52, 1.0))
		3:
			_taunt_label.add_theme_color_override("font_color", Color(1.0, 0.64, 0.66, 1.0))
		_:
			_taunt_label.add_theme_color_override("font_color", COL_TEXT)
	_taunt_timer = TAUNT_DURATION


func _on_boss_defeated(_boss_pos: Vector3) -> void:
	_boss_staggered = false
	_taunt_timer = 0.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void: _boss_active = false)


func _on_banner_requested(banner_type: String, title: String, subtitle: String) -> void:
	_banner_type = banner_type
	_banner_timer = 0.0
	_banner_active = true
	_banner_root.visible = true
	_banner_title_label.text = title.to_upper()
	_banner_sub_label.text = subtitle.to_upper()
	_banner_sub_label.visible = not subtitle.is_empty()
	_banner_title_label.scale = Vector2.ONE

	match banner_type:
		"boss_intro":
			_banner_duration = 3.8
			_banner_accent = COL_FROST_BRIGHT
			_banner_title_label.add_theme_font_size_override("font_size", 56)
			_banner_title_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88, 1.0))
			_banner_sub_label.add_theme_color_override("font_color", COL_FROST_BRIGHT)
		"phase":
			_banner_duration = 2.9
			var upper := (title + " " + subtitle).to_upper()
			if upper.contains("NAUGHTY") or upper.contains("JUDGEMENT") or upper.contains("ECLIPSE") or upper.contains("3"):
				_banner_accent = COL_CRIMSON
				_banner_title_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.36, 1.0))
			elif upper.contains("COAL") or upper.contains("BLAZ") or upper.contains("WARLORD") or upper.contains("2"):
				_banner_accent = COL_COAL
				_banner_title_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.32, 1.0))
			else:
				_banner_accent = COL_FROST_BRIGHT
				_banner_title_label.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0, 1.0))
			_banner_title_label.add_theme_font_size_override("font_size", 46)
			_banner_sub_label.add_theme_color_override("font_color", COL_TEXT)
		"bonfire":
			_banner_duration = 2.7
			_banner_accent = COL_GOLD_BRIGHT
			_banner_title_label.add_theme_font_size_override("font_size", 48)
			_banner_title_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.48, 1.0))
			_banner_sub_label.add_theme_color_override("font_color", COL_TEXT)
		"death":
			_banner_duration = 3.2
			_banner_accent = Color(0.72, 0.10, 0.12, 1.0)
			_banner_title_label.add_theme_font_size_override("font_size", 68)
			_banner_title_label.add_theme_color_override("font_color", Color(0.74, 0.11, 0.14, 1.0))
			_banner_sub_label.add_theme_color_override("font_color", Color(0.7, 0.35, 0.35, 0.9))
		"victory":
			_banner_duration = 4.6
			_banner_accent = COL_GOLD_BRIGHT
			_banner_title_label.add_theme_font_size_override("font_size", 50)
			_banner_title_label.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
			_banner_sub_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 1.0))
		_:
			_banner_duration = 2.8
			_banner_accent = COL_GOLD
			_banner_title_label.add_theme_font_size_override("font_size", 44)
			_banner_title_label.add_theme_color_override("font_color", COL_TEXT)
			_banner_sub_label.add_theme_color_override("font_color", COL_TEXT_MUTED)


func clear_banner() -> void:
	_banner_active = false
	_banner_timer = 0.0
	_banner_type = ""
	if _banner_root != null:
		_banner_root.visible = false
		_banner_root.modulate.a = 0.0
	if _banner_band != null:
		_banner_band.set_band("", _banner_accent, 0.0)


static func _make_panel_style(bg: Color, border: Color, border_w: int = 1, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb


static func _set_mouse_ignore_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_set_mouse_ignore_recursive(child)


# --- Custom Procedural UI Controls ---

class _HearthCrestMedallion extends Control:
	var _art_ready: bool = false
	var _hp_ratio: float = 1.0
	var _clock: float = 0.0

	func set_state(art_ready: bool, hp_ratio: float, clock: float) -> void:
		_art_ready = art_ready
		_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
		_clock = clock
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var pulse := 0.5 + 0.5 * sin(_clock * 3.8)

		# Wrought-gold connector spurs linking right side seamlessly into HP/FP/Stamina bar centers
		var spur_col := Color(0.722, 0.596, 0.353, 0.88)
		draw_line(c + Vector2(20.0, -16.5), Vector2(size.x + 1.0, 17.5), spur_col, 1.8, true)
		draw_line(c + Vector2(24.0, 1.5), Vector2(size.x + 1.0, 35.5), Color(0.49, 0.639, 0.722, 0.82), 1.4, true)
		draw_line(c + Vector2(20.0, 17.5), Vector2(size.x + 1.0, 51.5), Color(0.54, 0.45, 0.27, 0.85), 1.5, true)

		# Soft drop shadow behind medallion
		draw_circle(c + Vector2(0.0, 2.0), 31.0, Color(0.0, 0.0, 0.0, 0.52))
		draw_circle(c, 28.0, Color(0.0, 0.0, 0.0, 0.36))

		# Ready aura glow (warm ember-gold pulse)
		if _art_ready:
			var glow_r := lerpf(30.0, 34.0, pulse)
			draw_circle(c, glow_r, Color(0.95, 0.68, 0.22, lerpf(0.11, 0.22, pulse)))

		# Deep obsidian wrought-iron disc backing
		draw_circle(c, 26.5, Color(0.045, 0.047, 0.062, 0.96))
		draw_circle(c, 21.5, Color(0.08, 0.075, 0.092, 0.96))

		# Double antique-gold filigree bezel rings
		var gold_rim := Color(0.945, 0.796, 0.455, 0.96) if _art_ready else Color(0.722, 0.596, 0.353, 0.94)
		draw_arc(c, 26.5, 0.0, TAU, 48, gold_rim, 1.8, true)
		draw_arc(c, 23.0, 0.0, TAU, 48, Color(0.45, 0.37, 0.22, 0.85), 1.0, true)
		draw_arc(c, 19.2, 0.0, TAU, 40, Color(0.78, 0.65, 0.38, 0.65), 1.0, true)

		# 8 cardinal & diagonal wrought-gold filigree ticks
		for i in range(8):
			var ang: float = float(i) * (TAU / 8.0)
			var dir := Vector2(cos(ang), sin(ang))
			var inner_r := 20.5 if (i % 2 == 0) else 22.8
			var outer_r := 29.8 if (i % 2 == 0) else 27.6
			draw_line(c + dir * inner_r, c + dir * outer_r, gold_rim, 1.8 if (i % 2 == 0) else 1.2, true)
			if i % 2 == 0:
				var dp := c + dir * (outer_r + 1.5)
				_draw_mini_diamond(dp, 2.3, gold_rim)

		# Layered rotated diamond lattice inside medallion
		var d_outer := 16.5
		_draw_diamond_outline(c, d_outer, Color(gold_rim.r, gold_rim.g, gold_rim.b, 0.82), 1.3)
		var sq := 10.6
		var sq_pts := PackedVector2Array([
			c + Vector2(-sq, -sq),
			c + Vector2(sq, -sq),
			c + Vector2(sq, sq),
			c + Vector2(-sq, sq),
			c + Vector2(-sq, -sq),
		])
		draw_polyline(sq_pts, Color(0.62, 0.52, 0.32, 0.62), 1.0, true)

		# Inner hearth-ember core (warms golden-amber when ready, crimson pulse if low HP)
		var core_col := Color(1.0, 0.72, 0.24, 0.96) if _art_ready else Color(0.55, 0.72, 0.84, 0.72)
		if _hp_ratio < 0.30:
			core_col = core_col.lerp(Color(0.95, 0.16, 0.20, 1.0), 0.55 + 0.35 * pulse)
		var core_r := 8.2 if _art_ready else 6.4
		draw_circle(c, core_r + 3.0, Color(core_col.r, core_col.g, core_col.b, 0.22 if _art_ready else 0.10))
		_draw_mini_diamond(c, core_r, core_col)
		_draw_mini_diamond(c, core_r * 0.48, Color(1.0, 0.96, 0.86, 0.94))

		# Delicate vertical gothic cross hairlines
		draw_line(c + Vector2(0.0, -14.5), c + Vector2(0.0, 14.5), Color(1.0, 0.94, 0.78, 0.30), 1.0)
		draw_line(c + Vector2(-14.5, 0.0), c + Vector2(14.5, 0.0), Color(1.0, 0.94, 0.78, 0.30), 1.0)

	func _draw_mini_diamond(center: Vector2, rad: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0.0, -rad),
			center + Vector2(rad, 0.0),
			center + Vector2(0.0, rad),
			center + Vector2(-rad, 0.0),
		]), col)

	func _draw_diamond_outline(center: Vector2, rad: float, col: Color, w: float) -> void:
		draw_polyline(PackedVector2Array([
			center + Vector2(0.0, -rad),
			center + Vector2(rad, 0.0),
			center + Vector2(0.0, rad),
			center + Vector2(-rad, 0.0),
			center + Vector2(0.0, -rad),
		]), col, w, true)


class _OrnateStatBar extends Control:
	var fill_color: Color
	var ghost_color: Color
	var border_color: Color
	var is_boss: bool
	var anchored_left: bool
	var _ratio: float = 1.0
	var _ghost_ratio: float = 1.0

	func _init(w: float, h: float, p_fill: Color, p_ghost: Color, p_border: Color, p_boss: bool = false, p_anchored_left: bool = false) -> void:
		custom_minimum_size = Vector2(w, h)
		fill_color = p_fill
		ghost_color = p_ghost
		border_color = p_border
		is_boss = p_boss
		anchored_left = p_anchored_left

	func set_fill_color(col: Color) -> void:
		if fill_color != col:
			fill_color = col
			queue_redraw()

	func set_values(ratio: float, ghost_ratio: float) -> void:
		var nr := clampf(ratio, 0.0, 1.0)
		var ng := clampf(ghost_ratio, 0.0, 1.0)
		if absf(nr - _ratio) > 0.0005 or absf(ng - _ghost_ratio) > 0.0005:
			_ratio = nr
			_ghost_ratio = ng
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var inner := r.grow(-2.0)

		# Subtle outer drop shadow for crisp diegetic legibility with no backing box
		draw_rect(Rect2(Vector2(-1.0, 1.5), size + Vector2(2.0, 2.0)), Color(0.0, 0.0, 0.0, 0.50), true)

		# Deep recessed obsidian-iron trough with vertical shadow depth
		draw_rect(r, Color(0.028, 0.028, 0.038, 0.96), true)
		_draw_vgrad_rect(inner, Color(0.04, 0.036, 0.048, 0.96), Color(0.11, 0.10, 0.125, 0.96))

		# Delayed ghost / trailing damage bar with metallic sheen
		if _ghost_ratio > 0.001:
			var gw := inner.size.x * _ghost_ratio
			var g_top := ghost_color.lightened(0.22)
			var g_bot := ghost_color.darkened(0.28)
			_draw_vgrad_rect(Rect2(inner.position, Vector2(gw, inner.size.y)), g_top, g_bot)

		# Active fill with 3-stop vertical specular metal/glass gradient
		if _ratio > 0.001:
			var fw := inner.size.x * _ratio
			var split_y := inner.size.y * 0.44
			var c_top := fill_color.lightened(0.36)
			var c_mid := fill_color
			var c_bot := fill_color.darkened(0.46)
			_draw_vgrad_rect(Rect2(inner.position, Vector2(fw, split_y)), c_top, c_mid)
			_draw_vgrad_rect(Rect2(inner.position + Vector2(0.0, split_y), Vector2(fw, inner.size.y - split_y)), c_mid, c_bot)
			# Razor-crisp top glass specular glint
			draw_line(inner.position + Vector2(0.0, 0.8), inner.position + Vector2(fw, 0.8), Color(1.0, 0.97, 0.92, 0.36), 1.0)
			# Warm bottom rim bounce
			draw_line(Vector2(inner.position.x, inner.end.y - 0.6), Vector2(inner.position.x + fw, inner.end.y - 0.6), Color(1.0, 1.0, 1.0, 0.08), 1.0)
			# Bright leading edge tick
			if _ratio < 0.996:
				draw_line(Vector2(inner.position.x + fw, inner.position.y), Vector2(inner.position.x + fw, inner.end.y), Color(1.0, 0.95, 0.84, 0.55), 1.2)

		# Subtle engraved phase / proportion tick marks
		if is_boss:
			for frac: float in [0.30, 0.65]:
				var tx: float = inner.position.x + inner.size.x * frac
				draw_line(Vector2(tx, inner.position.y - 1.5), Vector2(tx, inner.end.y + 1.5), Color(0.96, 0.84, 0.52, 0.88), 1.6)
				_draw_diamond(Vector2(tx, r.position.y), 2.8, Color(0.96, 0.84, 0.52, 0.92))
				_draw_diamond(Vector2(tx, r.end.y), 2.4, Color(0.76, 0.62, 0.36, 0.85))
		else:
			for frac: float in [0.25, 0.50, 0.75]:
				var tx: float = inner.position.x + inner.size.x * frac
				draw_line(Vector2(tx, inner.position.y), Vector2(tx, inner.position.y + 3.0), Color(0.0, 0.0, 0.0, 0.34), 1.0)
				draw_line(Vector2(tx, inner.end.y - 3.0), Vector2(tx, inner.end.y), Color(0.0, 0.0, 0.0, 0.34), 1.0)

		# Beveled wrought-gold double hairline frame
		draw_rect(r, border_color, false, 1.3)
		draw_line(r.position + Vector2(1.0, 0.5), Vector2(r.end.x - 1.0, r.position.y + 0.5), border_color.lightened(0.28), 0.9)
		draw_rect(r.grow(-1.0), Color(0.04, 0.04, 0.06, 0.80), false, 1.0)

		# Ornate wrought-gold filigree end-caps
		var cy := r.size.y * 0.5
		if is_boss:
			_draw_boss_filigree_cap(Vector2(0.0, cy), -1.0, border_color)
			_draw_boss_filigree_cap(Vector2(r.size.x, cy), 1.0, border_color)
		else:
			if not anchored_left:
				_draw_diamond(Vector2(0.0, cy), 3.6, border_color)
			_draw_spear_cap(Vector2(r.size.x, cy), 6.5, 4.0, border_color)

	func _draw_vgrad_rect(rect: Rect2, top_col: Color, bot_col: Color) -> void:
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			return
		var pts := PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
		draw_polygon(pts, PackedColorArray([top_col, top_col, bot_col, bot_col]))

	func _draw_spear_cap(origin: Vector2, length: float, half_h: float, col: Color) -> void:
		var pts := PackedVector2Array([
			origin + Vector2(-2.0, -half_h),
			origin + Vector2(length, 0.0),
			origin + Vector2(-2.0, half_h),
			origin + Vector2(0.5, 0.0),
		])
		draw_colored_polygon(pts, col.lightened(0.12))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(1.0, 0.94, 0.78, 0.55), 0.9, true)

	func _draw_boss_filigree_cap(origin: Vector2, dir_x: float, col: Color) -> void:
		var bright := col.lightened(0.22)
		# Flanking scroll wing brackets wrapping bar corners
		draw_line(origin + Vector2(-dir_x * 16.0, -9.0), origin + Vector2(dir_x * 3.0, -9.0), col, 1.4, true)
		draw_line(origin + Vector2(-dir_x * 16.0, 9.0), origin + Vector2(dir_x * 3.0, 9.0), col, 1.4, true)
		draw_line(origin + Vector2(dir_x * 3.0, -9.0), origin + Vector2(dir_x * 8.0, 0.0), bright, 1.4, true)
		draw_line(origin + Vector2(dir_x * 3.0, 9.0), origin + Vector2(dir_x * 8.0, 0.0), bright, 1.4, true)
		# Main spearpoint finial diamond
		var pts := PackedVector2Array([
			origin + Vector2(0.0, -6.5),
			origin + Vector2(dir_x * 14.0, 0.0),
			origin + Vector2(0.0, 6.5),
			origin + Vector2(-dir_x * 4.5, 0.0),
		])
		draw_colored_polygon(pts, col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), bright, 1.0, true)
		# Inner bright pin dot
		_draw_diamond(origin + Vector2(dir_x * 2.5, 0.0), 2.2, Color(1.0, 0.95, 0.80, 0.92))

	func _draw_diamond(center: Vector2, rad: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0, -rad),
			center + Vector2(rad, 0),
			center + Vector2(0, rad),
			center + Vector2(-rad, 0),
		])
		draw_colored_polygon(pts, col)


class _PostureGauge extends Control:
	var _ratio: float = 0.0
	var _staggered: bool = false
	var _clock: float = 0.0

	func set_state(ratio: float, staggered: bool, clock: float) -> void:
		_ratio = clampf(ratio, 0.0, 1.0)
		_staggered = staggered
		_clock = clock
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cy := h * 0.5
		var half_w := (w - 24.0) * 0.5
		var cx := w * 0.5
		var bar_h := 7.0
		var y0 := cy - bar_h * 0.5

		# Drop shadow & obsidian recessed trough
		draw_rect(Rect2(12.0, y0 + 1.5, w - 24.0, bar_h), Color(0.0, 0.0, 0.0, 0.45), true)
		draw_rect(Rect2(12.0, y0, w - 24.0, bar_h), Color(0.04, 0.04, 0.055, 0.88), true)
		draw_rect(Rect2(12.0, y0, w - 24.0, bar_h), Color(0.74, 0.61, 0.36, 0.72), false, 1.0)

		# Symmetrical outward fill from center with vertical metallic sheen
		var draw_ratio := 1.0 if _staggered else _ratio
		if draw_ratio > 0.005:
			var fill_col := Color(0.92, 0.72, 0.25, 0.95).lerp(Color(0.98, 0.20, 0.14, 1.0), clampf((draw_ratio - 0.35) / 0.65, 0.0, 1.0))
			if _staggered:
				var p := 0.5 + 0.5 * sin(_clock * 11.0)
				fill_col = Color(1.0, 0.22, 0.16, 1.0).lerp(Color(1.0, 0.88, 0.38, 1.0), p)
			var span := half_w * draw_ratio
			var f_rect := Rect2(cx - span, y0 + 1.0, span * 2.0, bar_h - 2.0)
			var c_top := fill_col.lightened(0.32)
			var c_bot := fill_col.darkened(0.34)
			draw_polygon(
				PackedVector2Array([f_rect.position, Vector2(f_rect.end.x, f_rect.position.y), f_rect.end, Vector2(f_rect.position.x, f_rect.end.y)]),
				PackedColorArray([c_top, c_top, c_bot, c_bot])
			)
			draw_line(f_rect.position + Vector2(0.0, 0.7), Vector2(f_rect.end.x, f_rect.position.y + 0.7), Color(1.0, 1.0, 1.0, 0.42), 1.0)

		# Center wrought-gold diamond emblem & sleek flanking filigree wings
		var center_col := Color(1.0, 0.92, 0.48, 1.0) if (_staggered or _ratio > 0.75) else Color(0.86, 0.73, 0.44, 0.96)
		var pts := PackedVector2Array([
			Vector2(cx, cy - 6.5),
			Vector2(cx + 5.5, cy),
			Vector2(cx, cy + 6.5),
			Vector2(cx - 5.5, cy),
		])
		draw_colored_polygon(pts, center_col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.96, 0.84, 0.70), 0.9, true)
		draw_line(Vector2(2.0, cy), Vector2(12.0, cy), Color(0.76, 0.62, 0.36, 0.85), 1.4, true)
		draw_line(Vector2(w - 12.0, cy), Vector2(w - 2.0, cy), Color(0.76, 0.62, 0.36, 0.85), 1.4, true)
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, cy), Vector2(4.0, cy - 2.5), Vector2(4.0, cy + 2.5)]), Color(0.76, 0.62, 0.36, 0.88))
		draw_colored_polygon(PackedVector2Array([Vector2(w, cy), Vector2(w - 4.0, cy - 2.5), Vector2(w - 4.0, cy + 2.5)]), Color(0.76, 0.62, 0.36, 0.88))


class _PhasePips extends Control:
	var _phase: int = 1

	func set_phase(phase: int) -> void:
		if _phase != phase:
			_phase = phase
			queue_redraw()

	func _draw() -> void:
		var cy := size.y * 0.5
		var cols: Array[Color] = [
			Color(0.48, 0.90, 1.0, 1.0),  # Frost Cyan
			Color(1.0, 0.50, 0.16, 1.0),  # Blazing Coal Orange
			Color(0.95, 0.16, 0.24, 1.0), # Eclipse Crimson
		]
		for i in range(3):
			var cx := 12.0 + float(i) * 21.0
			var rad := 6.0
			var pts := PackedVector2Array([
				Vector2(cx, cy - rad),
				Vector2(cx + rad, cy),
				Vector2(cx, cy + rad),
				Vector2(cx - rad, cy),
			])
			if (i + 1) <= _phase:
				var c: Color = cols[i]
				# Soft glow halo
				var gpts := PackedVector2Array([
					Vector2(cx, cy - (rad + 2.5)),
					Vector2(cx + (rad + 2.5), cy),
					Vector2(cx, cy + (rad + 2.5)),
					Vector2(cx - (rad + 2.5), cy),
				])
				draw_colored_polygon(gpts, Color(c.r, c.g, c.b, 0.28))
				draw_colored_polygon(pts, c)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 1.0, 1.0, 0.65), 1.0)
			else:
				draw_colored_polygon(pts, Color(0.08, 0.08, 0.10, 0.85))
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.55, 0.52, 0.48, 0.65), 1.2)


class _FlaskIcon extends Control:
	var _flasks: int = 5
	var _max_flasks: int = 5
	var _clock: float = 0.0

	func set_state(flasks: int, max_flasks: int, clock: float) -> void:
		_flasks = flasks
		_max_flasks = maxi(max_flasks, 1)
		_clock = clock
		queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var ratio := clampf(float(_flasks) / float(_max_flasks), 0.0, 1.0)
		var glow := 0.8 + 0.2 * sin(_clock * 3.8)

		# Cork stopper
		draw_rect(Rect2(cx - 3.0, 1.0, 6.0, 4.0), Color(0.52, 0.36, 0.22, 1.0), true)
		# Neck
		draw_rect(Rect2(cx - 4.0, 4.5, 8.0, 6.0), Color(0.32, 0.34, 0.40, 0.85), true)
		draw_rect(Rect2(cx - 4.0, 4.5, 8.0, 6.0), Color(0.75, 0.62, 0.36, 0.85), false, 1.0)

		# Bulb background
		var bulb_center := Vector2(cx, 17.5)
		var bulb_r := 8.8
		draw_circle(bulb_center, bulb_r, Color(0.08, 0.07, 0.09, 0.94))

		# Glowing Hearth-Ember liquid
		if _flasks > 0:
			draw_circle(bulb_center, bulb_r + 2.5, Color(1.0, 0.62, 0.16, 0.20 * glow))
			var fill_r := bulb_r * lerpf(0.55, 0.82, ratio)
			draw_circle(bulb_center + Vector2(0.0, 1.2), fill_r, Color(0.95, 0.52, 0.12, 0.94))
			draw_circle(bulb_center + Vector2(-1.4, -0.4), fill_r * 0.55, Color(1.0, 0.84, 0.38, 0.90 * glow))
		else:
			draw_line(bulb_center + Vector2(-4, -4), bulb_center + Vector2(4, 4), Color(0.45, 0.42, 0.40, 0.7), 1.4)

		# Glass rim highlight & brass outline
		draw_arc(bulb_center, bulb_r, 0.0, TAU, 24, Color(0.80, 0.66, 0.38, 0.92), 1.3)
		draw_arc(bulb_center + Vector2(-2.2, -2.2), bulb_r * 0.45, PI * 1.1, PI * 1.65, 10, Color(1.0, 1.0, 1.0, 0.45), 1.2)


class _LockReticleOverlay extends Control:
	var _active: bool = false
	var _pos: Vector2 = Vector2.ZERO
	var _staggered: bool = false
	var _clock: float = 0.0

	func set_reticle(active: bool, pos: Vector2, staggered: bool, clock: float) -> void:
		_active = active
		_pos = pos
		_staggered = staggered
		_clock = clock
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var p := _pos
		var pulse := 0.5 + 0.5 * sin(_clock * 8.0)
		var col := Color(1.0, 0.22, 0.18, 0.96) if _staggered else Color(0.96, 0.94, 0.86, 0.94)
		var outer_r := lerpf(18.0, 24.0, pulse) if _staggered else 14.0
		var inner_r := 5.5 if _staggered else 3.8

		# Soft halo
		draw_circle(p, outer_r + 3.0, Color(col.r, col.g, col.b, 0.16 if not _staggered else 0.28))

		# Outer diamond
		var pts := PackedVector2Array([
			p + Vector2(0, -outer_r),
			p + Vector2(outer_r, 0),
			p + Vector2(0, outer_r),
			p + Vector2(-outer_r, 0),
			p + Vector2(0, -outer_r),
		])
		draw_polyline(pts, col, 2.2 if _staggered else 1.5, true)

		# Inner glowing dot
		var dpts := PackedVector2Array([
			p + Vector2(0, -inner_r),
			p + Vector2(inner_r, 0),
			p + Vector2(0, inner_r),
			p + Vector2(-inner_r, 0),
		])
		draw_colored_polygon(dpts, Color(1.0, 0.92, 0.45, 1.0) if _staggered else col)

		# Cardinal hair ticks
		var t0 := outer_r + 3.0
		var t1 := outer_r + 8.0
		draw_line(p + Vector2(0, -t0), p + Vector2(0, -t1), col, 1.4)
		draw_line(p + Vector2(0, t0), p + Vector2(0, t1), col, 1.4)
		draw_line(p + Vector2(-t0, 0), p + Vector2(-t1, 0), col, 1.4)
		draw_line(p + Vector2(t0, 0), p + Vector2(t1, 0), col, 1.4)


class _EdgeFlashOverlay extends Control:
	var _color: Color = Color(0.8, 0.1, 0.1, 1.0)
	var _alpha: float = 0.0

	func set_flash(color: Color, alpha: float) -> void:
		_color = color
		_alpha = clampf(alpha, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		if _alpha <= 0.005:
			return
		var w := size.x
		var h := size.y
		var edge_x := w * 0.16
		var edge_y := h * 0.14
		var c := Color(_color.r, _color.g, _color.b, _alpha * 0.42)
		var cz := Color(_color.r, _color.g, _color.b, 0.0)

		# Left / Right / Top / Bottom soft gradient quads
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(edge_x, 0), Vector2(edge_x, h), Vector2(0, h)]), PackedColorArray([c, cz, cz, c]))
		draw_polygon(PackedVector2Array([Vector2(w - edge_x, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - edge_x, h)]), PackedColorArray([cz, c, c, cz]))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, edge_y), Vector2(0, edge_y)]), PackedColorArray([c, c, cz, cz]))
		draw_polygon(PackedVector2Array([Vector2(0, h - edge_y), Vector2(w, h - edge_y), Vector2(w, h), Vector2(0, h)]), PackedColorArray([cz, cz, c, c]))


class _BannerBandOverlay extends Control:
	var _banner_type: String = ""
	var _accent: Color = Color(0.722, 0.596, 0.353, 1.0)
	var _alpha: float = 0.0

	func set_band(banner_type: String, accent: Color, alpha: float) -> void:
		_banner_type = banner_type
		_accent = accent
		_alpha = alpha
		queue_redraw()

	func _draw() -> void:
		if _alpha <= 0.005:
			return
		var w := size.x
		var h := size.y
		var cy := h * 0.5
		var half_band := 112.0 if _banner_type == "death" else 98.0
		var fade_h := 56.0

		var dark := Color(0.02, 0.02, 0.03, 0.86)
		var dark_zero := Color(0.02, 0.02, 0.03, 0.0)
		var y_top := cy - half_band
		var y_bot := cy + half_band

		# Soft vertical vignette fade into horizontal dark band
		draw_polygon(PackedVector2Array([Vector2(0, y_top - fade_h), Vector2(w, y_top - fade_h), Vector2(w, y_top), Vector2(0, y_top)]), PackedColorArray([dark_zero, dark_zero, dark, dark]))
		draw_rect(Rect2(0, y_top, w, half_band * 2.0), dark, true)
		draw_polygon(PackedVector2Array([Vector2(0, y_bot), Vector2(w, y_bot), Vector2(w, y_bot + fade_h), Vector2(0, y_bot + fade_h)]), PackedColorArray([dark, dark, dark_zero, dark_zero]))

		# Subtle colored accent glow inside center
		var glow := Color(_accent.r, _accent.g, _accent.b, 0.14 if _banner_type != "boss_intro" else 0.10)
		var glow_zero := Color(_accent.r, _accent.g, _accent.b, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, y_top), Vector2(w, y_top), Vector2(w, cy), Vector2(0, cy)]), PackedColorArray([glow_zero, glow_zero, glow, glow]))
		draw_polygon(PackedVector2Array([Vector2(0, cy), Vector2(w, cy), Vector2(w, y_bot), Vector2(0, y_bot)]), PackedColorArray([glow, glow, glow_zero, glow_zero]))

		# Hairline beveled rules top & bottom
		var rule_col := Color(_accent.r, _accent.g, _accent.b, 0.72)
		var margin := w * 0.12
		draw_line(Vector2(margin, y_top + 12.0), Vector2(w - margin, y_top + 12.0), rule_col, 1.2)
		draw_line(Vector2(margin, y_bot - 12.0), Vector2(w - margin, y_bot - 12.0), rule_col, 1.2)

		# Monumental crest diamond behind boss_intro or victory
		if _banner_type == "boss_intro" or _banner_type == "victory" or _banner_type == "bonfire":
			var r := 68.0
			var c := Vector2(w * 0.5, cy)
			var pts := PackedVector2Array([
				c + Vector2(0, -r),
				c + Vector2(r, 0),
				c + Vector2(0, r),
				c + Vector2(-r, 0),
				c + Vector2(0, -r),
			])
			draw_polyline(pts, Color(_accent.r, _accent.g, _accent.b, 0.34), 1.5, true)
			var r2 := 48.0
			var pts2 := PackedVector2Array([
				c + Vector2(0, -r2),
				c + Vector2(r2, 0),
				c + Vector2(0, r2),
				c + Vector2(-r2, 0),
				c + Vector2(0, -r2),
			])
			draw_polyline(pts2, Color(_accent.r, _accent.g, _accent.b, 0.20), 1.0, true)
