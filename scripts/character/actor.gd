extends Node3D
const People=preload("res://scripts/character/people.gd")
const Hero=preload("res://scripts/character/hero.gd")
const Fauna=preload("res://scripts/character/fauna.gd")
const Motion=preload("res://scripts/character/motion.gd")
const CrossHand=preload("res://scripts/character/cross_hand.gd")
const CrossKit=preload("res://scripts/character/cross_kit.gd")
const CrossWear=preload("res://scripts/character/cross_wear.gd")
var wear
static var resources={}
static var cache={}
var rig=Skeleton3D.new()
var model=MeshInstance3D.new()
var motion=Motion.new()
var title
var ring
var marker
var size_factor=1.0
var weapon=""
var source_model=""
var beast=false
var last_signature=""
var elapsed=0.0
var step_hold=0.0
var sample_time=-INF
var sample_from=Vector3.ZERO
var sample_to=Vector3.ZERO
var idle_interval=.08
var style_tag=[]
var owner_id=""
var lod=false
var projectile
var last_cast=-1.0

static func part(root,kind,col,at,dimensions):
	var mesh
	var key=kind+str(col)
	if not resources.has(key):
		match kind:
			"ball": mesh=SphereMesh.new();mesh.radial_segments=10;mesh.rings=5;mesh.height=1
			"cone","drum": mesh=CylinderMesh.new();mesh.radial_segments=10;mesh.height=1;mesh.top_radius=0 if kind=="cone" else .5
			_: mesh=BoxMesh.new()
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(col)
		mat.roughness=.88
		mesh.material=mat
		resources[key]=mesh
	var obj=MeshInstance3D.new()
	obj.mesh=resources[key]
	if dimensions.length()<.35: obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position=at
	obj.scale=dimensions
	root.add_child(obj)
	return obj

func _init():
	add_child(rig)
	title=Label3D.new()
	title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	title.font_size=30
	title.outline_size=8
	title.pixel_size=.006
	title.no_depth_test=true
	title.outline_modulate=Color("142933")
	add_child(title)
	marker=part(self,"drum","ffc853",Vector3(0,.025,0),Vector3(1.6,.04,1.6))
	marker.hide()
	var shadow=part(self,"drum","354944",Vector3(0,.018,0),Vector3(.85,.016,.69))
	shadow.transparency=.53
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	rig.add_child(model)
	model.skeleton=NodePath("..")
	model.custom_aabb=AABB(Vector3(-2,-1,-2),Vector3(4,5,4))
	model.visibility_range_end=57

func dress(id,kind,look,dye,wp,factor,font,age=0,job=0,gear=[0,0,0,0],off="",plus=0,npc=-1,distant=false,suit=""):
	var sig=str([kind,look,dye,wp,age,job,gear,off,plus,npc,distant,suit])
	if sig==last_signature and id==owner_id and size_factor==factor: return
	var spawn=id!=owner_id
	owner_id=id
	last_signature=sig
	lod=distant
	size_factor=factor
	if spawn:
		elapsed=0.
		step_hold=0.0
		sample_time=-INF
		last_cast=-1.0
		if is_instance_valid(projectile): projectile.queue_free()
		motion.clock=float(abs(hash(id))%211)/36
	weapon=wp
	beast=kind=="beast"
	if wear:
		wear.clear()
		wear=null
	var cross=CrossKit.for_actor(kind,age,lod,look[0],suit) if kind=="hero" else {}
	if cross.is_empty() and not cache.has(sig):
		if cache.size()>=96: cache.erase(cache.keys()[0])
		if beast: cache[sig]=Fauna.new().model(look[0],look[1],lod)
		elif kind in ["hero","sculpt"]: cache[sig]=Hero.new().outfit(look,age,job,dye,gear,wp,off,plus,lod,kind=="sculpt")
		else: cache[sig]=People.new().model(look,age,job,dye,gear,wp,off,plus,npc,lod)
	var built=cross if not cross.is_empty() else cache[sig]
	source_model=built.get("source_model","")
	model.skin=null
	model.mesh=null
	rig.clear_bones()
	for i in built.names.size():
		rig.add_bone(built.names[i])
		var parent=built.parents[i]
		if parent>=0: rig.set_bone_parent(i,parent)
		var origin=built.rest[i]-(built.rest[parent] if parent>=0 else Vector3.ZERO)
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,origin))
	rig.reset_bone_poses()
	model.mesh=built.mesh
	model.skin=built.skin
	rig.scale=Vector3.ONE*factor
	title.font=font
	title.position.y=built.mesh.get_aabb().end.y*factor+.26
	motion.bind(rig,spawn)
	if not cross.is_empty():
		wear=CrossWear.new()
		wear.equip(rig,cross,look,gear,wp,off,plus,job,dye)
		model.mesh=CrossHand.posed_mesh(cross,wear.grips.has("R"),wear.grips.has("L") or wear.heavy)
		motion.step(0.,false,{},false,false,false,false,0.,false,false,weapon)
		wear.follow(motion,{},false,false)

func projectile_origin():
	var side="L" if wear and wear.bow else "R"
	var hand=rig.get_bone_global_pose(rig.find_bone("hand"+side))
	if wear and wear.grips.has(side):
		var prop=wear.grips[side]
		var point=Vector3.ZERO
		if prop.name=="staff":point.y=prop.mesh.get_aabb().end.y*.88
		return rig.to_global(hand*(prop.transform*point))
	return rig.to_global(hand.origin)

# Locally simulated characters use the two latest physics samples. No
# prediction past walls or through teleports. Network updates are irregular.
func place(point,stamp,fraction,dt):
	if fraction==-1.:
		sample_time=-INF
		position=point if position.distance_to(point)>4. else position.lerp(point,1.-exp(-dt*22.))
		return
	if stamp!=sample_time or point!=sample_to:
		var reset=stamp<sample_time or stamp-sample_time>.101 or sample_to.distance_to(point)>4.
		sample_from=point if reset else sample_to
		if not reset and stamp-sample_time>.051:
			sample_from=sample_to.lerp(point,1.-.05/(stamp-sample_time))
		sample_to=point
		sample_time=stamp
	position=sample_from.lerp(sample_to,clampf(fraction,0.,1.))

func animate(dt,moving,fx,hit,dead=false,stun=false,walk=false,turn=0.0,mounted=false):
	# Bridge the gaps between the 20 Hz world ticks and network position updates.
	step_hold=.066 if moving and not dead and not stun else maxf(0,step_hold-dt)
	elapsed+=dt
	if lod and elapsed<idle_interval and not (fx or hit or stun or dead):return fx
	if not beast:fx=motion.visual_fx(fx,elapsed)
	motion.step(elapsed,moving or step_hold>0,fx,hit,dead,stun,walk,turn,mounted,beast,weapon)
	if not beast and not lod and motion.index.has("mantle"):motion.soften(elapsed)
	if wear:wear.follow(motion,fx,dead,stun,elapsed)
	elapsed=0.0
	return fx

var aura
var aura_grade=-1
func set_aura(grade,palette):
	if grade==aura_grade:return
	aura_grade=grade
	if grade<0:
		if aura:aura.hide()
		return
	if not aura:
		aura=MeshInstance3D.new()
		aura.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh_aura=CylinderMesh.new()
		mesh_aura.radial_segments=32
		mesh_aura.height=1.1
		mesh_aura.top_radius=1.02
		mesh_aura.bottom_radius=.86
		aura.mesh=mesh_aura
		var shader=Shader.new()
		shader.code="""
shader_type spatial;
render_mode blend_add,unshaded,cull_disabled,depth_draw_never;
uniform vec4 shade: source_color;
uniform float strength;
void fragment() {
	float y = UV.y;
	float beam = pow(max(0.,cos(UV.x*75.398 + TIME*1.7 + y*2.)), 6.);
	float flow = 0.65 + 0.35*sin(TIME*3. + y*8.);
	float foot = smoothstep(0.9,0.99,y);
	ALBEDO = shade.rgb;
	ALPHA = strength*pow(y,2.)*(0.13 + 0.28*beam*flow + foot*0.8);
}
"""
		var mat=ShaderMaterial.new()
		mat.shader=shader
		aura.material_override=mat
		add_child(aura)
	aura.scale=Vector3.ONE*size_factor
	aura.position.y=.55*size_factor
	aura.material_override.set_shader_parameter("shade",Color(palette[grade]))
	aura.material_override.set_shader_parameter("strength",.75+grade*.18)
	aura.show()
