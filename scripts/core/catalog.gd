extends RefCounted
static var db = {}
const TABLES = "balance growth classes skills items stat_scaling exp_curve enhancement equipment_sets elements cards tickets maps shops monsters bosses drop_tables spawn_points landscape quests pets mounts"

static func normalize(v):
	if v is Dictionary:
		for k in v: v[k] = normalize(v[k])
	elif v is Array:
		for i in v.size(): v[i] = normalize(v[i])
	elif v is float and v == floor(v): return int(v)
	return v

static func load_all():
	if db.is_empty():
		for name in TABLES.split(" "):
			db[name] = normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/"+name+".json")))
	return db
