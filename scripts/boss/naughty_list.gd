class_name NaughtyList
extends Node

## Watches how the player fights and writes it down. 24 habits, naughty or nice.
## Reset with the boss; deaths carry over between attempts until the boss falls.

const HIDE_DISTANCE := 17.0

## [id, counter, threshold, nice, text]
const HABITS: Array[Array] = [
	["flask", "flasks", 1, false, "Drank before supper"],
	["flask_all", "flasks", 5, false, "Drained every last flask"],
	["roller", "rolls", 15, false, "Rolled away from trouble"],
	["masher", "lights", 40, false, "Could not stop swinging"],
	["breaker", "heavies", 12, false, "Broke what was not yours"],
	["fire", "arts", 4, false, "Played with fire"],
	["hit", "hits", 1, false, "Did not listen the first time"],
	["hit_many", "hits", 8, false, "Never did learn"],
	["greedy", "greedy_hits", 1, false, "Got greedy"],
	["drank_front", "heal_hits", 1, false, "Drank right in front of him"],
	["guard_broken", "guard_breaks", 1, false, "Dropped your guard"],
	["hid", "hide_seconds", 20, false, "Hid at the edge of the yard"],
	["beard", "beard", 1, false, "Cut an old man's beard"],
	["beard_most", "beard", 90, false, "Kept cutting"],
	["kneeling", "ripostes", 1, false, "Struck someone who was kneeling"],
	["death", "deaths", 1, false, "Stayed out past midnight"],
	["death_many", "deaths", 5, false, "Would not stay down"],
	["parry", "parries", 1, true, "Said no, politely"],
	["parry_many", "parries", 10, true, "Stood your ground"],
	["block", "blocks", 5, true, "Carried the weight"],
	["stagger", "breaks", 1, true, "Made him stop and think"],
	["brave", "brave", 1, true, "Was brave in the dark"],
	["untouched", "untouched", 1, true, "Walked between the snowflakes"],
	["sober", "sober", 1, true, "Went without"],
]

const GIFTS: Dictionary = {
	"NAUGHTY": ["A Lump of Coal", "Still warm. He kept it in his glove so it would not go out."],
	"FORGIVEN": ["A Music Box", "It plays the carol the bells forgot. Slowly, and a little out of tune."],
	"NICE": ["A Red Scarf", "Knitted small. It was meant for you, years ago."],
}

var _c: Dictionary = {}
var _order: Array[String] = []
var _deaths: int = 0
var _last_state: String = ""
var _fighting: bool = false


func _ready() -> void:
	reset()
	GameBus.player_flask_started.connect(func(_p: Vector3) -> void: _add("flasks"))
	GameBus.player_parried.connect(func(_p: Vector3, _perfect: bool) -> void: _add("parries"))
	GameBus.boss_riposted.connect(func(_p: Vector3) -> void: _add("ripostes"))
	GameBus.boss_posture_broken.connect(func(_p: Vector3) -> void: _add("breaks"))
	GameBus.player_damaged.connect(_on_player_damaged)
	GameBus.player_died.connect(_on_player_died)
	GameBus.boss_phase_changed.connect(_on_phase_changed)
	GameBus.boss_defeated.connect(_on_boss_defeated)
	GameBus.encounter_state_changed.connect(func(s: String) -> void: _fighting = s == "FIGHTING")


func reset() -> void:
	_c.clear()
	_order.clear()
	_last_state = ""
	if _deaths > 0:
		_add("deaths", _deaths)


func note_beard_cut(locks: int) -> void:
	_add("beard", locks)


func _add(counter: String, amount: float = 1.0) -> void:
	var before := float(_c.get(counter, 0.0))
	_c[counter] = before + amount
	for h in HABITS:
		if h[1] == counter and before < float(h[2]) and before + amount >= float(h[2]):
			_order.append(h[0])


func _on_player_damaged(amount: float, _pos: Vector3, _dir: Vector3, blocked: bool) -> void:
	if amount <= 0.0:
		return
	if blocked:
		_add("blocks")
		return
	_add("hits")
	if _last_state in ["LIGHT_COMBO", "HEAVY_ATTACK", "WEAPON_ART"]:
		_add("greedy_hits")
	elif _last_state == "HEAL_FLASK":
		_add("heal_hits")


func _on_player_died() -> void:
	_deaths += 1


func _on_phase_changed(new_phase: int) -> void:
	if new_phase > 1 and float(_c.get("hits", 0.0)) == 0.0:
		_add("untouched")
	var p := get_tree().get_first_node_in_group("player")
	if new_phase == 3 and p != null and float(p.get("hp")) <= float(p.get("max_hp")) * 0.3:
		_add("brave")


func _on_boss_defeated(_pos: Vector3) -> void:
	if float(_c.get("flasks", 0.0)) == 0.0:
		_add("sober")
	_deaths = 0


func _physics_process(delta: float) -> void:
	if not _fighting:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.has_method("get_state_name"):
		return
	var state: String = p.call("get_state_name")
	if state != _last_state:
		_last_state = state
		match state:
			"DODGE_ROLL": _add("rolls")
			"LIGHT_COMBO": _add("lights")
			"HEAVY_ATTACK": _add("heavies")
			"WEAPON_ART": _add("arts")
			"GUARD_BREAK": _add("guard_breaks")
	var boss := get_parent() as Node3D
	if boss != null and p.global_position.distance_to(boss.global_position) > HIDE_DISTANCE:
		_add("hide_seconds", delta)


## Habits noticed so far in the order he wrote them, plus the verdict and gift.
func get_report() -> Dictionary:
	var entries: Array[Dictionary] = []
	var nice := 0
	for id in _order:
		for h in HABITS:
			if h[0] == id:
				entries.append({"id": id, "text": h[4], "nice": h[3]})
				nice += 1 if h[3] else 0
	var naughty := entries.size() - nice
	var verdict := "FORGIVEN"
	if nice >= 3 and nice >= naughty:
		verdict = "NICE"
	elif naughty >= nice + 5:
		verdict = "NAUGHTY"
	return {
		"entries": entries,
		"habit_count": HABITS.size(),
		"beard_locks_cut": int(_c.get("beard", 0.0)),
		"verdict": verdict,
		"gift_name": GIFTS[verdict][0],
		"gift_desc": GIFTS[verdict][1],
	}
