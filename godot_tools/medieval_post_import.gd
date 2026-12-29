@tool
extends EditorScenePostImport
# Rebuilds the Blender noise/bump detail, which glTF cannot carry.
# Materials are saved once in res://materials/ and shared by every asset.

const DIR := "res://materials/"

func _post_import(scene: Node) -> Object:
	DirAccess.make_dir_recursive_absolute(DIR)
	_walk(scene)
	return scene

func _walk(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh: ArrayMesh = node.mesh
		for i in mesh.get_surface_count():
			_replace(mesh, i)
	for child in node.get_children():
		_walk(child)

func _replace(mesh: ArrayMesh, i: int) -> void:
	var source := mesh.surface_get_material(i) as StandardMaterial3D
	if source == null:
		return
	var path := DIR + source.resource_name.validate_filename() + ".tres"
	if not ResourceLoader.exists(path):
		var material := source.duplicate() as StandardMaterial3D
		var extras: Dictionary = source.get_meta("extras", {})
		if extras.has("surface_bump"):
			var noise := FastNoiseLite.new()
			noise.frequency = 0.03
			var texture := NoiseTexture2D.new()
			texture.noise = noise
			texture.seamless = true
			texture.as_normal_map = true
			texture.width = 256
			texture.height = 256
			material.normal_enabled = true
			material.normal_texture = texture
			material.normal_scale = extras["surface_bump"]
			material.uv1_triplanar = true    # no UV unwrap needed
			material.uv1_scale = Vector3.ONE * (extras["surface_scale"] / 8.0)
		ResourceSaver.save(material, path)
	mesh.surface_set_material(i, load(path))
