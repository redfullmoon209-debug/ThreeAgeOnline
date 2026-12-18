extends RefCounted
# Local X rotates down-hanging limbs forward for negative angles. Model forward is +Z.
var rig
var index={}
var clock=0.0
var ride=0.0
var fall=0.0
var stride=0.0
var entering=0.0

func bind(skeleton,spawn):
	rig=skeleton
	index.clear()
	for i in rig.get_bone_count(): index[rig.get_bone_name(i)]=i
	if spawn:
		entering=1.0
		fall=0.0
		ride=0.0

func pose(key,x,y=0.0,z=0.0):
	if index.has(key): rig.set_bone_pose_rotation(index[key],Quaternion.from_euler(Vector3(x,y,z)))

static func family(effect,wp):
	match effect:
		"heal","groupheal","revive","cleanse": return "heal"
		"armor","taunt","aura","agility","sight","evade","str","dex","sta","int","haste","focus","frenzy","guard","reflect","hawk","mark","barrier","spirit","tiger","mind","absorb": return "buff"
		"blink","dash","ambush","thrust": return "dash"
		"spin","cross":return "spin"
		"quake","smash","power","finish","burst":return "heavy"
		"arrow","rain","pierce","fan","poison":return "shot"
		"fire","ice","bolt","wind","earth","storm","inferno","chaos","frost","root","weaken":return "cast"
		"flurry","twin","double","throw":return "combo"
		"punch","stun":return "punch"
	if wp in ["ธนู","หน้าไม้","อาวุธขว้าง"]: return "shot"
	if wp in ["คทา","ไม้เท้า","ลูกแก้ว"]: return "cast"
	if wp in ["กรงเล็บ","สนับมือ"]: return "punch"
	return "swing"

static func beat(fx):
	var gap=fx.time-fx.impact
	var strike=clampi(roundi(gap/.1),0,fx.hits-1)
	var distance=absf(gap-strike*.1)
	var wind=clampf(fx.time/maxf(.01,fx.impact),0,1)
	var follow=1.0-smoothstep(.0,.21,maxf(0,gap-(fx.hits-1)*.1))
	return [smoothstep(.0,.37,wind)*follow,1.0-smoothstep(.0,.094 if fx.hits>1 else .16,distance),strike]

func step(dt,move,fx,hit,dead,stun,walk,turn,mounted,beast,wp):
	ride=move_toward(ride,float(mounted),dt*4.3)
	fall=move_toward(fall,float(dead),dt*2.9)
	entering=maxf(0,entering-4*dt)
	stride=move_toward(stride,float(move and not stun and not dead),dt*8)
	clock+=dt*(2.4+stride*(4.1 if walk else 8.1))
	var wave=sin(clock)
	var cycle=wave*stride*(.39 if walk else .76)
	var bounce=absf(cycle)*.096+.011*wave
	var flinch=float(hit)*.24
	var dizzy=sin(clock*4)*.18 if stun else 0.0
	var down=smoothstep(0,1,fall)
	var root="body" if beast else "hips"
	var height=rig.get_bone_rest(0).origin.y
	rig.set_bone_pose_position(0,Vector3.UP*lerpf(height+bounce,.19,down))
	pose(root,down*1.48+entering*.22,0,dizzy)
	if beast:
		critter(cycle,wave,fx,flinch,down)
		return
	cycle*=1-ride
	pose("spine",.116*stride-flinch+.21*float(stun),cycle*.14+turn*.21,-dizzy)
	pose("head",.023*wave-.085*stride+.34*float(stun),turn*.44+.054*sin(clock*.6),dizzy)
	for k in [-1,1]:
		var e="R" if k<0 else "L"
		var bend=maxf(0,-cos(clock)*stride*k)
		pose("leg"+e,k*cycle-.25*stride-.38*ride-.32*down,0,k*(.05+.95*ride))
		pose("knee"+e,.045+bend*.82+ride*.8+down*.46)
		pose("foot"+e,-bend*.45-.25*ride)
		pose("arm"+e,-k*cycle*.77+.12-.51*ride,0,k*(.17+.038*wave+.25*down))
		pose("elbow"+e,-.29-.35*stride-.42*ride)
		pose("hand"+e,0,0)
		pose("grip"+e,-.53,-.16 if k<0 else .16)
	if not fx or dead or stun: return
	var b=beat(fx)
	var a=b[0]
	var t=b[1]
	var alt=1 if b[2]%2==0 else -1
	var mode=family(fx.name,wp)
	var lift=-.67-1.01*t
	var lean=.22*t
	var twist=-.62+t*1.03
	var reach=-.54
	var other=.32
	var angle=-.72+t*.49
	var wrist=.52+t*1.35
	var spread=.31
	match mode:
		"buff","heal":
			lift=-1.18-(1.35 if mode=="buff" else .52)*t
			other=lift
			reach=-.33
			angle=-.39
			twist=0
			lean=-.21*t
			wrist=.73
			spread=.57
		"shot":
			lift=-1.51-(.36 if fx.name=="rain" else 0.0)
			reach=-.09
			wrist=1.60
			lean=0
			twist=.35*(1.0-t)
			angle=.24
			other=-.42-.98*t
			spread=.06
		"cast":
			lift=-2.25+.82*t
			reach=-.25
			other=-1.33
			wrist=1.4*t
			twist=-.38+.39*t
			spread=.49
		"spin","combo":
			angle=alt*(t*1.44-1.57)
			twist=alt*(t*1.47-.83)
			other=-1.54+.51*t
			spread=.94
			if mode=="spin": pose("hips",0,TAU*clampf(fx.time/(fx.impact+.11),0,1))
		"heavy":
			lift=-2.97+t*1.85
			other=lift+.14
			lean=-.31+.82*t
			angle=.09
			spread=.06
			wrist=.32+t*1.09
		"punch","dash":
			lift=-.24-t*1.28
			reach=-1.4+1.32*t
			wrist=1.55
			angle=.06
			lean=.44 if mode=="dash" else .19*t
			other=.95
			pose("legL",-.62*a)
			pose("kneeL",.84*a)
	pose("spine",lean*a,twist*a)
	pose("head",-lean*.47*a,-twist*.77*a)
	pose("armR",lift*a,angle*a,-spread*a)
	pose("elbowR",reach*a)
	pose("gripR",wrist*a)
	pose("armL",other*a,-angle*a,spread*a)
	pose("elbowL",(-1.31+t*1.18 if mode=="shot" else -.33)*a)
	pose("gripL",wrist*a)

func critter(cycle,wave,fx,flinch,down):
	var attack=0.0
	if fx: attack=beat(fx)[1] if fx.name!="warn" else -.57
	pose("chest",.055*wave+attack*.51-flinch,cycle*.17)
	pose("head",-.044*wave+attack*.35-flinch,.096*wave)
	pose("jaw",.09+attack*.63)
	pose("tail",.12*wave-attack*.74,.44*wave)
	pose("tip",.32*wave,.43*wave)
	for k in [-1,1]:
		var side="R" if k<0 else "L"
		pose("ear"+side,.12*wave-attack*.42,0,k*.073*wave)
		pose("wing"+side,.33*attack,0,k*(.31*wave+cycle*.62))
		for i in 4:
			var leg=side+str(i)
			var swing=cycle*k*(1 if i%2 else -1)
			pose("leg"+leg,swing-(1.31*attack if i==0 or (i==1 and not index.has("legR2")) else 0.0)+down*.67,0,.13*k*attack)
			pose("shin"+leg,maxf(0,-swing)*.7+attack*.31)
