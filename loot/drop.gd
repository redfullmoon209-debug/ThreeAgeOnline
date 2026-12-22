extends Node3D
# All three PNGs have transparent, 57 px square cells in row-major order.
const CELL=57
const POTIONS=preload("res://loot/atlas.png")
const TICKETS=preload("res://loot/Tickets.png")
const SUPPLIES=preload("res://loot/Items.png")
const SHEETS=[
	[POTIONS,5,[
		"hp","mp","fp","sun","moon",
		"stone1_0","stone2_0","stone3_0","stone4_0","stone5_0",
		"stone1_1","stone2_1","stone3_1","stone4_1","stone5_1",
		"stone1_2","stone2_2","stone3_2","stone4_2","stone5_2",
		"stone1_3","stone2_3","stone3_3","stone4_3","stone5_3"]],
	[TICKETS,4,[
		"auto_atk","auto_loot","bag_plus","hunt",
		"reset","reskill","safe","luck",
		"return","t4_1","t4_7","t4_30",
		"guild","t5_1","t5_7","t5_30"]],
	[SUPPLIES,5,[
		"food0","food1","food2","food3","food4",
		"e1","e2","e3","e4","e5",
		"card0","card1","card2","card3","hole",
		"seed","silk","pet0","pet1","mount0",
		"mount1","mount2","ring","neck","ear"]]
]
const JEWELRY={"j0":"neck","j1":"ring","j2":"ear"}
static var cache={}

static func texture_for(key:String, fallback:String="") -> Texture2D:
	if cache.is_empty():
		for sheet in SHEETS:
			var columns=int(sheet[1])
			for i in sheet[2].size():
				var tex=AtlasTexture.new()
				tex.atlas=sheet[0]
				tex.region=Rect2((i%columns)*CELL,floori(float(i)/columns)*CELL,CELL,CELL)
				tex.filter_clip=true
				cache[sheet[2][i]]=tex
	var tile=JEWELRY.get(key.get_slice("_",0),key)
	if cache.has(tile):return cache[tile]
	if fallback.is_empty():return null
	if not cache.has(fallback):cache[fallback]=load(fallback)
	return cache[fallback]

var icon=Sprite3D.new()
var label=Label3D.new()
var stack_index=-1

func setup(item,amount,font):
	icon.texture=texture_for(item.id,item.icon_path)
	icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	icon.pixel_size=0.55/maxf(icon.texture.get_width(),icon.texture.get_height())
	icon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(icon)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.text=item.name+(" ×"+str(amount) if amount>1 else "")
	label.font=font
	label.font_size=42
	label.outline_size=9
	label.outline_modulate=Color("100d16")
	label.pixel_size=0.0048
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)

# Offsets are in camera-facing pixels, so stacks stay separated at steep camera angles.
func set_stack(index):
	if stack_index==index:return
	stack_index=index
	var offset_y=0.93*index
	icon.offset=Vector2(0,offset_y/icon.pixel_size)
	label.offset=Vector2(0,(offset_y+0.42)/label.pixel_size)
