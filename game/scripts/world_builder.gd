class_name WorldBuilder
extends RefCounted
## Tiny construction helpers shared by the world builder in main.gd.
##
## The prototype street is built in code (boxes, spheres, capsules with
## Godot collision) instead of hundreds of hand placed editor nodes.
## That keeps layouts readable top to bottom for a beginner, and lets
## the art pass swap builders for dressed scenes area by area without
## touching gameplay systems. Palette values live in ART_GUIDE.md.

const CREAM := Color(1.0, 0.953, 0.878, 1.0)
const HONEY := Color(1.0, 0.851, 0.627, 1.0)
const TERRA := Color(0.878, 0.471, 0.337, 1.0)
const SAGE := Color(0.616, 0.745, 0.612, 1.0)
const SKY := Color(0.659, 0.847, 0.918, 1.0)
const BUTTER := Color(0.969, 0.863, 0.435, 1.0)
const WOOD := Color(0.784, 0.608, 0.427, 1.0)
const WOOD_DARK := Color(0.545, 0.396, 0.263, 1.0)
const ROSE := Color(0.910, 0.706, 0.722, 1.0)
const INK := Color(0.365, 0.251, 0.216, 1.0)
const WHITE_SOFT := Color(0.98, 0.97, 0.94, 1.0)


static func material(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var c := color
	c.a = alpha
	mat.albedo_color = c
	mat.roughness = 0.9
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func unshaded(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := material(color, alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


static func capsule_shape(radius: float, height: float) -> CapsuleShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	return shape


static func add_collision(body: Node3D, shape: Shape3D, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	body.add_child(cs)
	return cs


static func add_static_box(parent: Node, box_name: String, size: Vector3, pos: Vector3, color: Color, rot_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)
	add_collision(body, box_shape(size))
	add_box_mesh(body, size, Vector3.ZERO, color)
	return body


static func add_box_mesh(parent: Node, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func add_sphere_mesh(parent: Node, pos: Vector3, radius: float, color: Color, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh.material = material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func add_cylinder_mesh(parent: Node, pos: Vector3, radius: float, height: float, color: Color, rot: Vector3 = Vector3.ZERO, top_radius: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 20
	mesh.material = material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func add_capsule_mesh(parent: Node, pos: Vector3, radius: float, height: float, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.material = material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func add_label(parent: Node, text: String, pos: Vector3, pixel_size: float, font_size: int, color: Color, rot_y: float = 0.0, billboard: bool = false) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = rot_y
	label.pixel_size = pixel_size
	label.font_size = font_size
	label.modulate = color
	label.outline_size = maxi(4, font_size / 8)
	label.outline_modulate = INK
	label.shaded = false
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label


static func make_particles(parent: Node, pos: Vector3, amount: int, lifetime: float, color: Color, one_shot: bool) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = one_shot
	particles.explosiveness = 0.9 if one_shot else 0.0
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.3
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 180.0
	particles.gravity = Vector3(0, -1.6, 0)
	particles.initial_velocity_min = 0.6
	particles.initial_velocity_max = 1.7
	particles.damping_min = 0.6
	particles.damping_max = 1.4
	particles.scale_amount_min = 0.05
	particles.scale_amount_max = 0.11
	particles.color = color
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = unshaded(Color(1, 1, 1, 0.9))
	particles.mesh = mesh
	particles.emitting = not one_shot
	parent.add_child(particles)
	return particles
