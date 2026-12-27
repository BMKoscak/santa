class_name BodyMotion
extends RefCounted
## Spring joints for procedural animation: poses gather speed, overshoot and
## settle, and loose parts (cloak, coat, beard, lantern) trail behind the body.

const MAX_STEP := 0.3 # largest omega * dt per substep that stays stable

var x := Vector3.ZERO
var v := Vector3.ZERO


func snap(to: Vector3) -> void:
	x = to
	v = Vector3.ZERO


func step(target: Vector3, omega: float, zeta: float, dt: float) -> Vector3:
	var n := clampi(ceili(omega * dt / MAX_STEP), 1, 12)
	var h := dt / float(n)
	for i in range(n):
		v += ((target - x) * omega * omega - v * 2.0 * zeta * omega) * h
		x += v * h
	return x


## Shifts whole turns off the angles so a finished spin does not unwind backwards.
func unwind(target: Vector3) -> void:
	for a in range(3):
		x[a] += roundf((target[a] - x[a]) / TAU) * TAU


## Moves the children whose names start with a prefix under a new pivot placed at `at`.
static func regroup(parent: Node3D, pivot_name: String, at: Vector3, prefixes: Array[String]) -> Node3D:
	if parent == null:
		return null
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = at
	for child in parent.get_children():
		if not child is Node3D:
			continue
		for prefix in prefixes:
			if str(child.name).begins_with(prefix):
				parent.remove_child(child)
				pivot.add_child(child)
				(child as Node3D).position -= at
				break
	parent.add_child(pivot)
	return pivot if pivot.get_child_count() > 0 else null


## Orientation of a weapon in a horizontal cut. `turn` is the angle off straight ahead
## (positive = right), `dip` its slope, `way` 1 when cutting right to left, -1 back again.
static func cut_basis(turn: float, dip: float, way: float) -> Basis:
	var shaft := Vector3(sin(turn), dip, -cos(turn)).normalized()
	var edge := Vector3(-cos(turn), 0.0, -sin(turn)) * way
	var z := -(edge - shaft * edge.dot(shaft)).normalized()
	return Basis(shaft.cross(z), shaft, z)
