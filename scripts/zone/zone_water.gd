class_name ZoneWater
extends Node3D

# The zone's still water: one surface per entry of ZoneLayout.WATERS (a lake
# the terrain author dug, data/terrain_features.toml [[lake]]). The surface is
# laid over every grid cell near the water that has a corner below its level,
# so it follows the shore the ground makes (cliffs, the outline's lobes) with
# no outline of its own to keep in step; where a cell is only partly under,
# the rest of its square lies hidden under the ground.
#
# Drawn only, and never a physics body (invariant L2): the server knows the
# bed and nothing of the water, so a body walks the bed until swimming is
# built.

const SHADER := preload("res://assets/materials/water.gdshader")

@export var terrain_path := NodePath("../TerrainMesh")

# The surface of each water, by name, for the tools.
var surfaces: Dictionary = {}


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	surfaces.clear()
	var terrain := get_node_or_null(terrain_path) as TerrainMesh
	if terrain == null:
		push_warning("ZoneWater: no TerrainMesh at %s; no water drawn." % terrain_path)
		return
	for water in ZoneLayout.WATERS:
		var mesh := _surface(terrain, water)
		if mesh == null:
			push_warning("ZoneWater: %s has no ground below its level; nothing drawn." % water["name"])
			continue
		var instance := MeshInstance3D.new()
		instance.name = (water["name"] as String).replace(" ", "")
		instance.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = SHADER
		instance.material_override = material
		add_child(instance)
		surfaces[water["name"]] = instance


# One flat mesh at the water's level: the square of every terrain cell within
# reach of the water's centre that has a corner under the level. World space
# (this node sits at the origin, as the terrain does).
func _surface(terrain: TerrainMesh, water: Dictionary) -> ArrayMesh:
	var level: float = water["level"]
	var centre := ZoneLayout.to_world_xz(water["center"])
	var reach: float = float(water["radius"]) * ZoneLayout.WATER_REACH
	var cell := terrain.cell_size
	var gs := terrain.grid_size
	var half := gs * cell * 0.5
	var origin := terrain.global_position
	var row := gs + 1
	var x0 := clampi(int(floor((centre.x - reach - origin.x + half) / cell)), 0, gs - 1)
	var x1 := clampi(int(floor((centre.x + reach - origin.x + half) / cell)), 0, gs - 1)
	var z0 := clampi(int(floor((centre.y - reach - origin.z + half) / cell)), 0, gs - 1)
	var z1 := clampi(int(floor((centre.y + reach - origin.z + half) / cell)), 0, gs - 1)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := origin.x - half + cx * cell
			var wz := origin.z - half + cz * cell
			if Vector2(wx + cell * 0.5, wz + cell * 0.5).distance_to(centre) > reach:
				continue
			var i := cz * row + cx
			var lowest := minf(minf(terrain.heights[i], terrain.heights[i + 1]),
				minf(terrain.heights[i + row], terrain.heights[i + row + 1]))
			if lowest >= level:
				continue
			var a := Vector3(wx, level, wz)
			var b := Vector3(wx + cell, level, wz)
			var c := Vector3(wx, level, wz + cell)
			var d := Vector3(wx + cell, level, wz + cell)
			# Front faces up (clockwise seen from above, Godot's front).
			for v in [a, b, c, b, d, c]:
				verts.append(v)
				uvs.append(Vector2(v.x, v.z))
	if verts.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
