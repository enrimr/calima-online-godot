extends SceneTree

## Tests headless de MapSync (sincronización de mapas con el servidor).
## Ejecutar: godot --headless --path . --script res://tests/test_map_sync.gd
## Con MAPS_API_URL=http://host:puerto/api además prueba contra un servidor real.

var failures := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ✓ ", label)
	else:
		failures += 1
		printerr("  ✗ ", label)

func _cleanup() -> void:
	var dir := DirAccess.open(WorldMaps.SERVER_MAPS_DIR)
	if dir:
		for f in dir.get_files():
			dir.remove(f)
	WorldMaps.clear_cache()

func _initialize() -> void:
	await process_frame
	_cleanup()
	print("MapSync")
	_check(MapSync.is_valid_map_id("newbie_city"), "id válido")
	_check(not MapSync.is_valid_map_id("../evil"), "rechaza ids con rutas")
	_check(not MapSync.is_valid_map_id("index"), "rechaza id reservado index")

	var index := {"version": "v1", "maps": {"a": "1", "b": "2", "z": "9"}}
	var diff := MapSync.diff_manifest({"maps": [{"id": "a", "hash": "1"}, {"id": "b", "hash": "X"}, {"id": "c", "hash": "3"}]}, index)
	_check(diff.to_download == ["b", "c"], "diff: descarga cambiados y nuevos")
	_check(diff.to_remove == ["z"], "diff: elimina los que ya no existen")

	# Un mapa actualizado por el servidor sustituye al empaquetado
	var original := WorldMaps.get_map("training_fields")
	var updated: Dictionary = original.duplicate(true)
	updated["name"] = "Campos (versión servidor)"
	var manifest := {"version": "v2", "maps": [{"id": "training_fields", "hash": "newhash"}, {"id": "brand_new", "hash": "h"}]}
	index = MapSync.load_index()
	diff = MapSync.diff_manifest(manifest, index)
	var res := MapSync.apply_bundle(manifest, {"maps": {
		"training_fields": {"hash": "newhash", "data": updated},
		"brand_new": {"hash": "h", "data": updated}}}, index, diff)
	_check(res.complete and res.version == "v2", "bundle aplicado completo")
	_check(WorldMaps.get_map("training_fields").name == "Campos (versión servidor)", "WorldMaps prioriza el mapa del servidor")
	_check(WorldMaps.list_maps().has("brand_new"), "mapa nuevo del servidor listado")
	_check(not WorldMaps.list_maps().has("index"), "index.json no se lista como mapa")
	_check(MapSync.load_index().maps.get("training_fields") == "newhash", "índice persistido")

	# Descarga incompleta: no se marca la versión
	index = MapSync.load_index()
	manifest = {"version": "v3", "maps": [{"id": "training_fields", "hash": "newhash"}, {"id": "brand_new", "hash": "h2"}]}
	diff = MapSync.diff_manifest(manifest, index)
	res = MapSync.apply_bundle(manifest, {"maps": {}}, index, diff)
	_check(not res.complete and MapSync.load_index().version == "", "versión no se da por buena si falta algún mapa")

	# Mapa eliminado en el servidor
	index = MapSync.load_index()
	manifest = {"version": "v4", "maps": [{"id": "training_fields", "hash": "newhash"}]}
	diff = MapSync.diff_manifest(manifest, index)
	MapSync.apply_bundle(manifest, {}, index, diff)
	_check(not WorldMaps.list_maps().has("brand_new"), "mapa eliminado en el servidor se borra")

	_cleanup()
	_check(WorldMaps.get_map("training_fields").name == original.name, "sin caché vuelve al mapa empaquetado")

	var api_url := OS.get_environment("MAPS_API_URL")
	if not api_url.is_empty():
		print("MapSync contra servidor real: ", api_url)
		var ms := MapSync.new()
		root.add_child(ms)
		var r: Dictionary = await ms.sync_maps(api_url)
		_check(not r.has("error") and r.downloaded.size() >= 17, "descarga los mapas del servidor (%d)" % r.get("downloaded", []).size())
		var r2: Dictionary = await ms.sync_maps(api_url)
		_check(r2.downloaded.is_empty() and r2.version == r.version, "segunda sincronización no descarga nada")
		var r3: Dictionary = await ms.sync_maps(api_url, r.version)
		_check(r3.from_cache, "versión de game_joined coincide: sin peticiones")
		_check(WorldMaps.has_map("newbie_city"), "newbie_city disponible tras sincronizar")
		_cleanup()

	print("\n%s (%d fallos)" % ["OK" if failures == 0 else "FALLOS", failures])
	quit(1 if failures > 0 else 0)
