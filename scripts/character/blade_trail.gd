extends MeshInstance3D
# A short ribbon from actual post-IK blade positions. In rig space it
# cannot leave streaks across the map when the actor warps or changes LOD.
const LIFE=.072
const MAX_POINTS=12
var samples=[]
var elapsed=0.
var tip
var side=""
var last_age=-1.

func setup(item,key):
	name="Cut"+key
	side=key
	var end=item.mesh.get_aabb().end
	tip=Vector3(0,0,end.z) if item.name=="sword" else Vector3(0,end.y,0)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=15.
	mesh=ImmediateMesh.new()
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	material_override=mat
	hide()

func reset():
	if samples.size()>0:
		mesh.clear_surfaces()
		samples.clear()
	hide()

func follow(stroke,tool,dt):
	if not stroke or not stroke.active or dt>=LIFE or (side=="L" and stroke.hits<2):
		reset()
		return
	if stroke.age<last_age:reset()
	last_age=stroke.age
	var gap=stroke.age-stroke.impact-(.1 if side=="L" else 0.)
	if stroke.hits>2 and gap>.10:gap-=.20
	elapsed+=dt
	while samples and (samples[0][0]<elapsed-LIFE or samples.size()>=MAX_POINTS):
		samples.pop_front()
	if gap>-.113 and gap<.105:
		var strength=1.-smoothstep(.036,.115,absf(gap))
		samples.append([elapsed,tool.origin,tool*tip,strength])
	mesh.clear_surfaces()
	if samples.size()<2:
		hide()
		return
	show()
	# Two thin strips, brightest at the cutting edge and fading in time.
	for strip in 2:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for row in samples:
			var strength=row[3]*pow(1.-(elapsed-row[0])/LIFE,1.55)
			var edge=row[1].lerp(row[2],.966)
			mesh.surface_set_color(Color(.47,.81,1.,0.))
			mesh.surface_add_vertex(row[1].lerp(row[2],.43 if strip==0 else 1.))
			mesh.surface_set_color(Color(.76,.93,1.,.38*strength))
			mesh.surface_add_vertex(edge)
		mesh.surface_end()
