class_name CombatTypes
extends RefCounted

# Collision layer bitmasks (1-indexed layers 1..7)
const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_BOSS: int = 4
const LAYER_PLAYER_HURTBOX: int = 8
const LAYER_BOSS_HURTBOX: int = 16
const LAYER_DESTRUCTIBLE: int = 32
const LAYER_INTERACTABLE: int = 64

# Shared world positions
const BONFIRE_PLAYER_SPAWN: Vector3 = Vector3(0.0, 0.1, 55.0)
const ARENA_ENTRY_POS: Vector3 = Vector3(0.0, 0.1, 21.5)
const BOSS_SPAWN_POS: Vector3 = Vector3(0.0, 0.0, -14.0)
const FOG_GATE_POS: Vector3 = Vector3(0.0, 0.0, 25.0)


static func make_hit(
	damage: float,
	posture_damage: float,
	hit_pos: Vector3,
	hit_dir: Vector3,
	attacker: Node3D = null,
	can_be_parried: bool = true,
	is_heavy: bool = false,
	is_riposte: bool = false,
	element: String = "physical"
) -> Dictionary:
	return {
		"damage": damage,
		"posture_damage": posture_damage,
		"hit_pos": hit_pos,
		"hit_dir": hit_dir.normalized() if hit_dir.length_squared() > 0.0001 else Vector3.FORWARD,
		"attacker": attacker,
		"can_be_parried": can_be_parried,
		"is_heavy": is_heavy,
		"is_riposte": is_riposte,
		"element": element,
	}


static func make_result(result: String, damage_taken: float = 0.0) -> Dictionary:
	return {
		"result": result,
		"damage_taken": damage_taken,
	}
