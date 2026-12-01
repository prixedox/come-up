class_name Beacon
extends Node3D
## A tall pillar of light over the tracked objective (Objective), seen across the city: an unshaded,
## additive cylinder coloured by the objective's kind. It thins out as the player walks into it, so it
## never hides what's there.

const RADIUS := 0.6
const HEIGHT := 60.0
## Closer than this (m) it fades towards NEAR_ALPHA.
const FADE := 30.0
const ALPHA := 0.45
const NEAR_ALPHA := 0.08
const COLOURS := {
	"job": Color(1.0, 0.85, 0.2), "hit": Color(1.0, 0.2, 0.15), "heist": Color(0.3, 0.55, 1.0),
	"story": Color(0.3, 1.0, 0.45), "pin": Color(1.0, 1.0, 1.0),
}

var _mat: StandardMaterial3D
var _colour := Color.WHITE


func _init() -> void:
	name = "Beacon"
	var mesh := CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = HEIGHT
	mesh.cap_top = false
	mesh.cap_bottom = false
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = _mat
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.position.y = HEIGHT / 2.0
	add_child(body)
	visible = false


## Stands the beacon at `pos` in the colour of `kind`; `from` is where the player is (for the fade).
func show_at(pos: Vector3, kind: String, from: Vector3) -> void:
	global_position = pos
	_colour = COLOURS.get(kind, Color.WHITE)
	var near := clampf(Main._flat(from, pos) / FADE, 0.0, 1.0)
	_mat.albedo_color = Color(_colour, lerpf(NEAR_ALPHA, ALPHA, near))
	visible = true


func clear() -> void:
	visible = false
