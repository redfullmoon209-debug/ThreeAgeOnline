extends RefCounted
# Local, opt-in Cross Form 2 character packs. These are visual resources only.
# The existing export preset already includes assets/heroes/*.bin.
const DEFAULT_HAIR=["swept","ponytail"]
const SLOTS=["body","swept","ponytail","greatsword","twin","staff","bow"]
const BONES=["hips","spine","head","armR","elbowR","handR","armL","elbowL","handL","legR","kneeR","footR","legL","kneeL","footL","mantle","gripR","hairTip"]
const PARTS=["Body","Chest","Bottom","Boots","Shoulder_R","Shoulder_L","Glove_R","Glove_L","Collar","Arm_R","Arm_L","Knee_R","Knee_L"]
const MAX_FILE=48*1024*1024
static var packs={}

static var variants={}
static var absent={}

static func read_kit(key,shape):
	var path="res://assets/heroes/cross_"+key+".bin"
	if not FileAccess.file_exists(path):return {}
	var f=FileAccess.open(path,FileAccess.READ)
	if f and f.get_length()<=MAX_FILE:
		var pack=decode(f.get_buffer(f.get_length()),shape)
		if not pack.is_empty():return pack
	push_warning("Cross Form pack rejected. Reverting to fallback for "+shape)
	return {}

static func for_actor(kind,age,distant,sex,suit=""):
	if kind!="hero" or age!=2 or distant or not sex in [0,1]:return {}
	var shape="female" if sex==1 else "male"
	if suit is String and not suit.is_empty() and suit.length()<=64 and suit.replace("-","_").is_valid_ascii_identifier():
		var key=shape+"_"+suit
		if variants.has(key):
			var hit=variants[key]
			variants.erase(key)
			variants[key]=hit
			return hit
		if not absent.has(key):
			var alt=read_kit(key,shape)
			if not alt.is_empty():
				if variants.size()>=4:variants.erase(variants.keys()[0])
				variants[key]=alt
				return alt
			if absent.size()>=1024:absent.clear()
			absent[key]=true
	if not packs.has(shape):packs[shape]=read_kit(shape,shape)
	return packs[shape]

static func is_custom_hair(slot):
	return slot is String and slot.begins_with("hair-") and slot.length()<=32 and slot.trim_prefix("hair-").replace("-","_").is_valid_ascii_identifier()

static func is_hair(slot):
	return slot in DEFAULT_HAIR or is_custom_hair(slot)

static func decode(buf,shape):
	if buf.size()<16 or buf.size()>MAX_FILE or buf.slice(0,4).get_string_from_ascii()!="CFK1":return {}
	var at=8+buf.decode_u32(4)
	if at<10 or at>8192 or at>=buf.size():return {}
	var info=JSON.parse_string(buf.slice(8,at).get_string_from_utf8())
	if not info is Dictionary or info.get("format")!="CFK1" or info.get("shape")!=shape or info.get("age")!=2:return {}
	if not info.get("entries") is Array or not info.entries.size() in [SLOTS.size(),SLOTS.size()+1] or not is_hair(info.get("firstHair")):return {}
	var pieces={}
	for entry in info.entries:
		if not entry is Dictionary:return {}
		var slot=entry.get("slot")
		if pieces.has(slot) or (not slot in SLOTS and not (is_custom_hair(slot) and slot==info.firstHair)):return {}
		if typeof(entry.get("size")) not in [TYPE_INT,TYPE_FLOAT] or entry.size<48 or entry.size>32*1024*1024 or entry.size!=floor(entry.size):return {}
		var end=at+int(entry.size)
		if end>buf.size():return {}
		var raw=buf.slice(at,end)
		at=end
		var digest=HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(raw)
		if digest.finish().hex_encode()!=entry.get("sha256"):return {}
		pieces[entry.slot]=raw
	if at!=buf.size() or info.entries[0].slot!="body" or not pieces.has(info.firstHair):return {}
	for slot in SLOTS:
		if not pieces.has(slot):return {}
	var master=info.entries[0].sha256
	# Two kits can share a body and still select different hair or weapons.
	var identity=HashingContext.new()
	identity.start(HashingContext.HASH_SHA256)
	identity.update(buf)
	var pack={"id":"cross-form-v2/"+shape+"/"+master.left(12)+"/"+identity.finish().hex_encode(),"first":info.firstHair,"shapes":{}}
	for slot in pieces:
		var raw=pieces[slot]
		if raw.decode_u32(0)!=0x46546c67 or raw.decode_u32(4)!=2 or raw.decode_u32(8)!=raw.size() or raw.decode_u32(16)!=0x4e4f534a:return {}
		var stop=20+raw.decode_u32(12)
		if stop>=raw.size()-8 or stop>2097152:return {}
		var data=JSON.parse_string(raw.slice(20,stop).get_string_from_utf8())
		if not data is Dictionary or not data.get("extras") is Dictionary or not data.extras.get("crossReference") is Dictionary:return {}
		var meta=data.extras.crossReference
		if meta.get("provider")!="cross-form-v2" or meta.get("low")!=info.get("low"):return {}
		if slot=="body":
			if meta.get("role")!="main" or meta.get("shape")!=shape:return {}
		else:
			var style=slot.trim_prefix("hair-") if is_custom_hair(slot) else slot
			if meta.get("master")!=master or meta.get("style")!=style or meta.get("role")!=("hair" if is_hair(slot) else "weapon"):return {}
		if not data.get("buffers") is Array or data.buffers.size()!=1 or not data.get("images") is Array or not data.images.size() in [2,3,4]:return {}
		for src in data.buffers+data.images:
			if not src is Dictionary or src.has("uri"):return {}
		if data.has("extensionsUsed") or data.has("extensionsRequired"):return {}
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if doc.append_from_buffer(raw,"",state)!=OK:return {}
		var scene=doc.generate_scene(state)
		if not scene:return {}
		var valid=extract(scene,slot,pack)
		scene.free()
		if not valid:return {}
	return pack

# Godot sorts glTF bones depth-first. Keep its bind indices and verify every
# hair rest transform against the imported body before sharing the skeleton.
static func extract(scene,slot,pack):
	var skins=scene.find_children("*","Skeleton3D",true,false)
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	var skinned=slot=="body" or is_hair(slot)
	if meshes.is_empty() or (slot!="body" and meshes.size()!=1):return false
	if skinned:
		if skins.size()!=1 or skins[0].get_bone_count()!=BONES.size():return false
		var sk=skins[0]
		var names=[]
		var parents=[]
		var rest=[]
		for i in sk.get_bone_count():
			var key=String(sk.get_bone_name(i))
			var t=sk.get_bone_global_rest(i)
			if not key in BONES or not t.basis.is_equal_approx(Basis.IDENTITY) or not t.origin.is_finite():return false
			names.append(key)
			parents.append(sk.get_bone_parent(i))
			rest.append(t.origin)
		if names[0]!="hips" or rest[0].y<.3:return false
		if slot=="body":
			pack.names=names
			pack.parents=parents
			pack.rest=rest
		else:
			if names!=pack.names or parents!=pack.parents:return false
			for i in names.size():
				if not rest[i].is_equal_approx(pack.rest[i]):return false
	elif not skins.is_empty():return false
	for m in meshes:
		if not m.mesh or m.mesh.get_surface_count()!=1 or not m.transform.is_equal_approx(Transform3D.IDENTITY):return false
		if skinned and (not m.skin or m.skin.get_bind_count()!=BONES.size()):return false
		var key=String(m.name) if slot=="body" else slot
		if slot=="body" and not key in PARTS:return false
		if slot!="body" and String(m.name)!=("hair" if skinned else "weapon"):return false
		if pack.shapes.has(key):return false
		if key=="Body":
			pack.mesh=m.mesh
			pack.skin=m.skin
			pack.source_model=pack.id
		pack.shapes[key]={"mesh":m.mesh,"skin":m.skin}
	return pack.has("mesh")
