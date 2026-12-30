extends RefCounted
# One clock for footwork, the turn of the shoulders and the blade.
# All times are visual offsets from the combat event, in seconds.
var active=false
var age=0.
var impact=0.
var hits=1
var heavy=false
var twin=false
var drive=0.
var wind=0.
var weight=0.
var reach=0.
var through=0.
var coil=0.
var last=0.
var return_time=0.
var weapon=""
var stamp=-INF

func advance(dt,fx,wp,cancel):
	if cancel or weapon!=wp:
		active=false
	weapon=wp
	if cancel:return
	if fx:
		age=fx.time
		# Network timing corrections must not play the cut backwards.
		if not active or not fx.has("stamp") or stamp!=fx.stamp:
			impact=maxf(.075,fx.get("cut_at",fx.impact))
			stamp=fx.get("stamp",-INF)
		hits=fx.hits
		heavy=wp=="ดาบใหญ่"
		twin=wp=="ดาบคู่"
		last=impact+.10*(hits-1)
		return_time=.375 if heavy else .31
		active=true
	elif active:
		# A visual recovery can outlast anim_end. Any new cast takes
		# priority immediately, without changing cooldowns or combat state.
		age+=dt
	if not active:return
	if age>=last+return_time:
		active=false
		return
	wind=smoothstep(0.,clampf(impact*.56,.108,.21),age)
	weight=wind*(1.-smoothstep(last+.109,last+return_time,age))
	drive=smoothstep(-minf(.182,impact*.68),.042,age-impact)
	through=smoothstep(-minf(.15,impact*.56),.104,age-impact)
	reach=1.-smoothstep(.014,.155,absf(age-impact))
	coil=lerpf(-1.,1.,through)
	if twin and hits>1:
		coil-=1.46*smoothstep(-.018,.14,age-impact)
		if hits>2:coil+=.9*smoothstep(.135,.254,age-impact)

func body(m):
	var sk=m.rig
	var ids=m.index
	var standing=(1.-m.stride)*(1.-m.ride)
	var hip_turn=lerpf(-.31,.39,drive)
	if twin and hits>1:hip_turn-=.43*smoothstep(-.025,.112,age-impact)
	var twist=hip_turn*weight
	var lean=lerpf(-.105,.34 if heavy else .257,drive)
	var shoulder=coil*(.57 if heavy else .66)
	m.blend_pose("hips",weight,0.,hip_turn,0.)
	m.blend_pose("spine",weight,lean,shoulder,.147*coil)
	m.blend_pose("head",weight,-lean*.67,-.73*(shoulder+hip_turn),-.106*coil)
	m.blend_pose("mantle",weight,.35+.29*drive,-.35*shoulder)
	if standing<.001:return
	var height=sk.get_bone_rest(ids.hips).origin.y
	var scale=height/.8575
	var plant=smoothstep(.08*impact,impact*.91,age)
	var back=smoothstep(last+.10,last+return_time,age)
	var step=plant*(1.-back)
	var lift=sin(PI*plant)+sin(PI*back)
	var offset=Vector3(lerpf(-.048,.047,drive),-.078-.043*drive,lerpf(-.051,.171,drive))*scale
	var centre=Vector3.UP*height+offset*weight
	var pivot=Basis(Vector3.UP,twist)
	sk.set_bone_pose_position(ids.hips,sk.get_bone_pose_position(ids.hips).lerp(centre,standing))
	# Keep the rear boot planted. Only the lead foot steps into the cut.
	for side in ["R","L"]:
		var k=-1 if side=="R" else 1
		var hip=ids["leg"+side]
		var knee=ids["knee"+side]
		var ankle=ids["foot"+side]
		var root=centre+pivot*sk.get_bone_rest(hip).origin
		var goal=sk.get_bone_global_rest(ankle).origin
		goal.x+=k*(.026+.051*step if k>0 else .026)*scale
		if k>0:goal+=Vector3(0,.059*lift,.334*step)*scale
		var delta=goal-root
		var a=sk.get_bone_rest(knee).origin
		var b=sk.get_bone_rest(ankle).origin
		var u=a.length()
		var v=b.length()
		var bend=acos(clampf((delta.length_squared()-u*u-v*v)/(2.*u*v),-1.,1.))
		var angle=-atan2(delta.z,Vector2(delta.x,delta.y).length())-atan2(v*sin(bend),u+v*cos(bend))
		var spread=atan2(delta.x,-delta.y)
		var thigh=Basis(Vector3.BACK,spread)*Basis(Vector3.RIGHT,angle)
		var shin=thigh*Basis(Vector3.RIGHT,bend)
		var boot=Basis(Vector3.UP,k*(.077+.13*step))
		var upper_fix=Basis(Quaternion(a.normalized(),Vector3.DOWN))
		var lower_fix=Basis(Quaternion(b.normalized(),Vector3.DOWN))
		var block=standing*smoothstep(0.,.33,weight)
		blend(sk,hip,pivot.transposed()*thigh*upper_fix,block)
		blend(sk,knee,upper_fix.transposed()*thigh.transposed()*shin*lower_fix,block)
		blend(sk,ankle,lower_fix.transposed()*shin.transposed()*boot,block)

func blend(sk,i,basis,amount):
	var q=sk.get_bone_pose_rotation(i)
	sk.set_bone_pose_rotation(i,q.slerp(basis.get_rotation_quaternion(),amount))
