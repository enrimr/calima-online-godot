extends Node
class_name MapSync

## Sincroniza los mapas con el servidor (el servidor es el maestro de los mapas).
## Mismo contrato que js/world/MapSync.js del front web:
##   GET {api}/maps/manifest         -> { version, maps: [{ id, hash, ... }] }
##   GET {api}/maps/bundle?ids=a,b   -> { maps: { id: { hash, data } }, missing: [] }
## Los mapas descargados se guardan en user://server_maps/<id>.json y WorldMaps
## los prioriza sobre los empaquetados en res://data/maps/.

signal sync_finished(result: Dictionary)

const INDEX_PATH := WorldMaps.SERVER_MAPS_DIR + "/index.json"
const REQUEST_TIMEOUT := 15.0

static var _id_regex: RegEx = null

static func is_valid_map_id(map_id: String) -> bool:
	if _id_regex == null:
		_id_regex = RegEx.new()
		_id_regex.compile("^[A-Za-z0-9_\\-]{1,64}$")
	return map_id != "index" and _id_regex.search(map_id) != null

## Índice local: { version: String, maps: { id: hash } }
static func load_index() -> Dictionary:
	if FileAccess.file_exists(INDEX_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
		if parsed is Dictionary and parsed.get("maps") is Dictionary:
			return {"version": str(parsed.get("version", "")), "maps": parsed.maps}
	return {"version": "", "maps": {}}

static func save_index(index: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(WorldMaps.SERVER_MAPS_DIR)
	var f := FileAccess.open(INDEX_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(index))

## Qué mapas descargar (nuevos o con hash distinto) y cuáles borrar (ya no están en el servidor)
static func diff_manifest(manifest: Dictionary, index: Dictionary) -> Dictionary:
	var to_download: Array = []
	var server_ids: Array = []
	var cached: Dictionary = index.get("maps", {})
	for m in manifest.get("maps", []):
		if not (m is Dictionary):
			continue
		var id := str(m.get("id", ""))
		if not is_valid_map_id(id):
			continue
		server_ids.append(id)
		if str(cached.get(id, "")) != str(m.get("hash", "")):
			to_download.append(id)
	var to_remove: Array = []
	for id in cached.keys():
		if not server_ids.has(id):
			to_remove.append(id)
	return {"to_download": to_download, "to_remove": to_remove}

## Guarda los mapas del bundle, borra los obsoletos y actualiza el índice
static func apply_bundle(manifest: Dictionary, bundle: Dictionary, index: Dictionary, diff: Dictionary) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(WorldMaps.SERVER_MAPS_DIR)
	var downloaded: Array = []
	var bundle_maps: Dictionary = bundle.get("maps", {}) if bundle.get("maps") is Dictionary else {}
	for id in diff.to_download:
		var entry = bundle_maps.get(id)
		if not (entry is Dictionary) or not (entry.get("data") is Dictionary):
			continue
		var f := FileAccess.open("%s/%s.json" % [WorldMaps.SERVER_MAPS_DIR, id], FileAccess.WRITE)
		if f == null:
			continue
		f.store_string(JSON.stringify(entry.data))
		f.close()
		index.maps[id] = str(entry.get("hash", ""))
		WorldMaps.clear_cache(id)
		downloaded.append(id)
	for id in diff.to_remove:
		DirAccess.remove_absolute("%s/%s.json" % [WorldMaps.SERVER_MAPS_DIR, id])
		index.maps.erase(id)
		WorldMaps.clear_cache(id)
	# Solo damos la versión por buena si se descargó todo lo pendiente
	var complete: bool = downloaded.size() == diff.to_download.size()
	index.version = str(manifest.get("version", "")) if complete else ""
	save_index(index)
	return {
		"version": index.version,
		"downloaded": downloaded,
		"removed": diff.to_remove,
		"from_cache": false,
		"complete": complete,
	}

## Sincroniza con el servidor. expected_version = mapsVersion recibido en game_joined.
func sync_maps(api_base_url: String, expected_version: String = "") -> Dictionary:
	var index := load_index()
	var result: Dictionary
	if not expected_version.is_empty() and index.version == expected_version and not index.maps.is_empty():
		result = {"version": index.version, "downloaded": [], "removed": [], "from_cache": true}
		sync_finished.emit(result)
		return result

	var manifest := await _get_json(api_base_url + "/maps/manifest")
	if not (manifest.get("maps") is Array):
		result = {"version": index.version, "downloaded": [], "removed": [], "from_cache": true,
			"error": "No se pudo obtener el manifiesto de mapas"}
		sync_finished.emit(result)
		return result

	var diff := diff_manifest(manifest, index)
	var bundle: Dictionary = {}
	if not diff.to_download.is_empty():
		var ids := ",".join(PackedStringArray(diff.to_download))
		bundle = await _get_json(api_base_url + "/maps/bundle?ids=" + ids.uri_encode())
	result = apply_bundle(manifest, bundle, index, diff)
	sync_finished.emit(result)
	return result

func _get_json(url: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	var err := http.request(url)
	if err != OK:
		http.queue_free()
		return {}
	var response = await http.request_completed
	http.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		push_warning("MapSync: %s -> HTTP %d" % [url, response[1]])
		return {}
	var parsed = JSON.parse_string(response[3].get_string_from_utf8())
	return parsed if parsed is Dictionary else {}
