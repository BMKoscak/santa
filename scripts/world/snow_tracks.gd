class_name SnowTracks
extends Node

## Presses footprints and drag furrows into the arena snow. A CPU height image is
## stamped only when someone moves and uploaded at most UPLOAD_HZ times a second.

const SIZE := 1024
const EXTENT := 25.8 # world metres from centre to image edge
const UPLOAD_HZ := 14.0
const NEUTRAL := 128

var texture: ImageTexture

var _image: Image
var _dirty := false
var _cooldown := 0.0
var _last: Dictionary = {} # instance id -> [position, left foot?]


func _init() -> void:
	_image = Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	_image.fill(Color8(NEUTRAL, NEUTRAL, NEUTRAL))
	texture = ImageTexture.create_from_image(_image)


func clear() -> void:
	_image.fill(Color8(NEUTRAL, NEUTRAL, NEUTRAL))
	_last.clear()
	_dirty = true


func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group("player"):
		_track(node as Node3D, false)
	for node in get_tree().get_nodes_in_group("boss"):
		_track(node as Node3D, true)
	_cooldown -= delta
	if _dirty and _cooldown <= 0.0:
		texture.update(_image)
		_dirty = false
		_cooldown = 1.0 / UPLOAD_HZ


func _track(who: Node3D, heavy: bool) -> void:
	if who == null:
		return
	var p := who.global_position
	var id := who.get_instance_id()
	if absf(p.y) > 0.4 or Vector2(p.x, p.z).length() > EXTENT - 1.0:
		_last.erase(id)
		return
	if not _last.has(id):
		_last[id] = [p, false]
		return
	var from: Vector3 = _last[id][0]
	var step := Vector3(p.x - from.x, 0.0, p.z - from.z)
	var dist := step.length()
	if dist > 6.0:
		_last[id] = [p, false]
		return
	if dist < (0.35 if heavy else 0.62):
		return
	var dir := step / dist
	var left: bool = not _last[id][1]
	if heavy:
		_stamp(p, dir, 0.95, 0.80, 46)
	else:
		var side := Vector3(-dir.z, 0.0, dir.x) * (0.15 if left else -0.15)
		_stamp(p + side, dir, 0.21, 0.11, 92)
	_last[id] = [p, left]


## The bowl a slam punches through the snow.
func crater(at: Vector3, radius: float) -> void:
	if Vector2(at.x, at.z).length() < EXTENT - radius * 1.5:
		_stamp(at, Vector3.FORWARD, radius, radius * randf_range(0.8, 1.0), 100)


## Elliptical dent with a raised rim. `depth` is in image levels.
func _stamp(at: Vector3, dir: Vector3, half_len: float, half_wid: float, depth: int) -> void:
	var texel := EXTENT * 2.0 / float(SIZE)
	var reach := int(ceilf(maxf(half_len, half_wid) * 1.5 / texel))
	var cx := int((at.x + EXTENT) / texel)
	var cy := int((at.z + EXTENT) / texel)
	for y in range(maxi(0, cy - reach), mini(SIZE, cy + reach + 1)):
		for x in range(maxi(0, cx - reach), mini(SIZE, cx + reach + 1)):
			var ox := (float(x) + 0.5) * texel - EXTENT - at.x
			var oz := (float(y) + 0.5) * texel - EXTENT - at.z
			var u := (ox * dir.x + oz * dir.z) / half_len
			var v := (ox * -dir.z + oz * dir.x) / half_wid
			var d := sqrt(u * u + v * v)
			if d > 1.5:
				continue
			var now := _image.get_pixel(x, y).r8
			var target := now
			if d < 1.0:
				target = mini(now, NEUTRAL - int(float(depth) * smoothstep(1.0, 0.65, d)))
			elif now >= NEUTRAL:
				target = maxi(now, NEUTRAL + int(float(depth) * 0.45 * (1.0 - absf(d - 1.2) / 0.3)))
			if target != now:
				_image.set_pixel(x, y, Color8(target, target, target))
	_dirty = true
