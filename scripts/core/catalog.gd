extends RefCounted
static var db = {}
const TABLES = "services balance growth classes skills items stat_scaling exp_curve enhancement equipment_sets elements cards tickets maps shops monsters bosses drop_tables spawn_points landscape quests pets mounts"

static func normalize(v):
	if v is Dictionary:
		for k in v: v[k] = normalize(v[k])
	elif v is Array:
		for i in v.size(): v[i] = normalize(v[i])
	elif v is float and v == floor(v): return int(v)
	return v

static func load_all():
	if db.is_empty():
		var source="res://data/"
		if DisplayServer.get_name()=="headless" and OS.has_environment("CROSS_VERIFIED_DATA"):
			source=OS.get_environment("CROSS_VERIFIED_DATA").path_join("")
		for name in TABLES.split(" "):
			db[name] = normalize(JSON.parse_string(FileAccess.get_file_as_string(source.path_join(name+".json"))))
		services()
		db.balance.merge({"autoHP":0,"autoMP":0})
	return db

# Extend the static catalog in one place for the web client and the realm.
# Keep legacy stone IDs readable in old saves. Only fragments enter new loot.
static func services():
	# Share dimensions and collision layout, never boss spawns or boss timers.
	var arena=db.maps[6].duplicate(true)
	arena.merge({"id":8,"name":"ลานศึกสามธง","low":1,"ground":"423853"},true)
	db.maps.append(arena)
	db.landscape["8"]=db.landscape["6"].duplicate(true)
	var cfg=db.services
	var items=db.items
	db.recipes={}
	for item in items.values():
		if item.has("craft_from") and item.craft_from:db.recipes[item.craft_from]=item.id
	for k in ["sun","moon"]:
		items[k].shop=-1
		items[k].source="ของเดิม • ใช้กับอุปกรณ์ Lv.1–20"
	for i in range(1,6):
		items["e"+str(i)].name="การ์ดธาตุ"+db.elements.names[i]
		items["e"+str(i)].icon_path="res://assets/icons/card.svg"
		for step in 4:
			var key="stone%d_%d"%[i,step]
			var title=("เศษขั้น %d"%step if step else "หินสมบูรณ์")+" • Lv.%d–%d"%[i*20-19,i*20]
			add_item(key,title,"หินตีบวก",20*i if step else 400*i,-1,"gem")
			items[key].merge({"tier":i,"step":step,"rarity":i})
	add_item("hunt","ใบภารกิจล่าพิเศษ","ตั๋ว",cfg.hunt.price,5,"ticket")
	add_item("auto_atk","ใบโจมตีออโต้ 1 ชม.","ตั๋ว",cfg.attack_price,5,"ticket")
	add_item("auto_loot","ใบเก็บของ 1 ชม.","ตั๋ว",cfg.loot_price,5,"ticket")
	add_item("bag_plus","ขยายกระเป๋า +8 ช่อง","ของทั่วไป",cfg.bag_price,5,"ticket")
	add_item("luck","ใบเสริมดวง","ของทั่วไป",950,-1,"star")
	for shop in db.shops.values():
		for k in ["sun","moon"]:shop.stock.erase(k)
		if shop.role==5:shop.stock.append_array(["return","hunt","auto_atk","auto_loot","bag_plus"])
		if shop.role==7:shop.stock.erase("return")
	items["return"].shop=5
	for key in db.drop_tables:
		var unit=db.monsters.get(key,db.bosses.get(key))
		var rows=db.drop_tables[key]
		for row in rows.duplicate():
			if row.group=="หิน":rows.erase(row)
		var tier=clampi(ceili(unit.level/20.0),1,5)
		for id in ["stone%d_3"%tier,"luck"]:
			var chance=cfg.luck_percent if id=="luck" else cfg.fragment_percent
			rows.append({"items":[id],"group":"วัสดุช่าง","condition":"owner","factor":1,"chance":chance[unit.rank],"low":1,"high":1})

static func add_item(id,title,kind,price,shop,icon):
	var item=db.items["seed"].duplicate()
	item.merge({"id":id,"name":title,"kind":kind,"price":price,"sell":maxi(1,int(price/4.0)),"shop":shop,"level":1,"icon_path":"res://assets/icons/"+icon+".svg","source":"ร้านยา" if shop>=0 else "ล่าและคราฟต์"},true)
	db.items[id]=item

# A preview update replaces the entire set of numeric overrides. Restore
# defaults first, including fields omitted when a draft reverts a change.
static var originals=[]
static func tune(rows):
	for row in originals:
		var node=db
		for key in row[0].slice(0,-1):node=node[key]
		node[row[0].back()]=row[1]
	originals.clear()
	for row in rows:
		var node=db
		for key in row[0].slice(0,-1):node=node[key]
		var field=row[0].back()
		originals.append([row[0],node[field]])
		node[field]=row[1]
