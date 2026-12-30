extends RefCounted
# Local X rotates down-hanging limbs forward for negative angles. Model forward is +Z.
var rig
var index={}
var clock=0.0
var ride=0.0
var fall=0.0
var stride=0.0
var entering=0.0
var phase=0.0
var sprint=0.0
var breath=0.0
var recoil=0.0
var pace=0.
var heading=0.
var cast_stamp=-INF
var cast_time=0.
var filtered=[]
var smoothing_groups=[]
var root_position=Vector3.ZERO
var stroke

func bind(skeleton,spawn):
	rig=skeleton
	index.clear()
	filtered.clear()
	smoothing_groups.clear()
	for i in rig.get_bone_count():
		var bone=rig.get_bone_name(i)
		index[bone]=i
		var group=0
		if bone.begins_with("leg") or bone.begins_with("knee") or bone.begins_with("foot"):
			group=1
		elif bone.begins_with("arm") or bone.begins_with("elbow") or bone.begins_with("grip"):
			group=2
		smoothing_groups.append(group)
	stroke=preload("res://scripts/character/sword_stroke.gd").new() if index.has("hairTip") else null
	if spawn:
		phase=0
		pace=0.
		heading=0.
		cast_stamp=-INF
		breath=clock
		stride=0
		sprint=0
		recoil=0
		entering=1.0
		fall=0.0
		ride=0.0

# Advance continuously between replicated samples. The simulation still
# owns impact times, damage, cooldowns and the start/end of each action.
func visual_fx(fx,dt):
	if not fx.has("stamp"):
		cast_stamp=-INF
		return fx
	if cast_stamp!=fx.stamp:
		cast_stamp=fx.stamp
		cast_time=maxf(0.,fx.time)
	else:
		var predicted=cast_time+dt
		cast_time=clampf(predicted,fx.time,fx.time+.05)
	var result=fx.duplicate()
	result.time=cast_time
	return result

# Filter local FK before retargeting, never lag the weapon mesh behind
# the hand. A small amount of leg damping preserves heel strikes.
func soften(dt):
	var count=rig.get_bone_count()
	var first=filtered.size()!=count
	if first:filtered.resize(count)
	var blend=[1.-exp(-dt*29.),1.-exp(-dt*47.),1.-exp(-dt*22.)]
	for i in count:
		var q=rig.get_bone_pose_rotation(i)
		if not first:
			var alpha=blend[smoothing_groups[i]]
			q=filtered[i].slerp(q,alpha).normalized()
			rig.set_bone_pose_rotation(i,q)
		filtered[i]=q
	var target=rig.get_bone_pose_position(0)
	root_position=target if first else root_position.lerp(target,blend[0])
	rig.set_bone_pose_position(0,root_position)

func pose(key,x,y=0.0,z=0.0):
	if index.has(key): rig.set_bone_pose_rotation(index[key],Quaternion.from_euler(Vector3(x,y,z)))

static func family(effect,wp):
	match effect:
		"heal","groupheal","revive","cleanse": return "heal"
		"armor","taunt","aura","agility","sight","evade","str","dex","sta","int","haste","focus","frenzy","guard","reflect","power","barrier","spirit","absorb": return "buff"
		"blink","dash","ambush","thrust": return "dash"
		"spin","cross":return "spin"
		"quake","smash","finish":return "heavy"
		"arrow","rain","pierce","fan","poison","hawk":return "shot"
		"root": return "shot" if wp in ["ธนู","หน้าไม้"] else "cast"
		"weaken": return "shield"
		"fire","ice","bolt","wind","earth","storm","inferno","chaos","frost","mind","burst":return "cast"
		"flurry","twin","double","throw","mark":return "combo"
		"punch","stun","tiger":return "punch"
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

# One cycle, starting at heel strike. X=thigh, Y=knee, Z=foot pitch in world space.
const WALK=[
	Vector3(-.42,.14,-.22),Vector3(-.30,.24,0),Vector3(-.07,.12,0),Vector3(.16,.09,.03),
	Vector3(.32,.22,.43),Vector3(.13,.73,.79),Vector3(-.34,.84,.34),Vector3(-.51,.46,-.07)]
const RUN=[
	Vector3(-.75,.38,-.14),Vector3(-.40,.63,.06),Vector3(.11,.38,.26),Vector3(.48,.26,.70),
	Vector3(.53,.85,1.12),Vector3(.07,1.56,1.18),Vector3(-.81,1.49,.66),Vector3(-1.01,.78,.08)]

func sample_cycle(track,phase):
	var i=int(phase)
	return track[i].cubic_interpolate(track[(i+1)%8],track[(i+7)%8],track[(i+2)%8],phase-i)

func locomotion(dt,hit,dead,stun,walk,turn,wp):
	var height=rig.get_bone_rest(0).origin.y
	var speed=clampf(1.02/height,.9,1.19)
	var weight=stride*(1-ride)
	sprint=lerpf(sprint,float(not walk),1.-exp(-dt*10.))
	phase=fposmod(phase+dt*speed*lerpf(.99,1.59,sprint)*maxf(.4,stride),1.0)
	breath+=dt*(2.3+weight*1.14)
	recoil=lerpf(recoil,float(hit),1.-exp(-dt*(30. if hit else 13.)))
	var wind=sin(breath)
	var swing=cos(TAU*phase)
	var down=smoothstep(0,1,fall)
	var recovering=sin(PI*down) if not dead else 0.0
	var dizzy=sin(breath*4)*.17 if stun else 0.0
	var lean=weight*lerpf(.052,.174,sprint)
	var twist=swing*weight*(.08+.09*sprint)
	var swivel=turn*.21
	var idle=(1-weight)*(1-ride)
	var guard=.22 if wp else 0.0
	var side=sin(phase*TAU)*.024*weight+idle*.013*sin(breath*.55)
	var origin=Vector3(side,lerpf(height,.17,down),0)
	rig.set_bone_pose_position(0,origin)
	pose("hips",down*1.56,twist*.56,dizzy-weight*.052*turn)
	pose("spine",lean-.26*recoil+.24*float(stun)+.21*entering+.036*wind*idle+.51*recovering,swivel-twist*1.52+.052*idle*sin(breath*.56),-dizzy-.074*turn+side*.73)
	pose("head",.042*wind*idle-lean*.69+.38*float(stun)-recoil*.18+.25*down,turn*.38+twist+.125*sin(breath*.48)*idle,dizzy-side)
	pose("mantle",.06+weight*(.21+.26*sprint)+.066*sin(breath*2.8)+.11*ride,twist*.24,.09*turn)
	var ground=INF
	for k in [-1,1]:
		var e="R" if k<0 else "L"
		var frame=fposmod(phase*8+(4 if k>0 else 0),8)
		var gait=sample_cycle(WALK,frame).lerp(sample_cycle(RUN,frame),sprint)
		var flex=.052+.055*(1+wind)*idle+.3*recoil+recovering*.65
		var thigh=lerpf(-flex*.48,gait.x,weight)-.58*ride-.19*down
		var knee=lerpf(flex,gait.y,weight)+.87*ride+.31*down
		var toe=gait.z*weight-thigh-knee+.14*ride+.46*down
		pose("leg"+e,thigh,0,k*(.035+.94*ride+.084*down))
		pose("knee"+e,knee)
		pose("foot"+e,toe)
		var swing_arm=-k*swing*weight*(.37+.38*sprint)
		var elbow=-.28-.66*weight*sprint-.27*ride-(guard if k<0 else 0.0)
		pose("arm"+e,.13+swing_arm-.46*ride+idle*.09*wind-.53*recoil,0,k*(.22+.048*wind*idle+.29*down))
		pose("elbow"+e,elbow+.12*swing_arm-.11*idle*wind-.4*recoil)
		pose("hand"+e,-.06*wind*idle,.08*k)
		pose("grip"+e,-.55+.27*weight-.42*swing_arm,.18*k)
		# Use this age's ankle transform, including shoe length and heel roll.
		var foot=index["foot"+e]
		var at=rig.get_bone_global_pose(foot)
		var sole=rig.get_bone_global_rest(foot).origin.y
		var heel=at*Vector3(0,-sole,-.072)
		var tip=at*Vector3(0,-sole,.187 if height<1 else .227)
		ground=minf(ground,minf(heel.y,tip.y))
	var lift=weight*sprint*.058*pow(maxf(0,-cos((phase-.16)*TAU*2)),2)
	origin.y+=(lift-ground)*(1-ride)*(1-down)
	rig.set_bone_pose_position(0,origin)

func step(dt,move,fx,hit,dead,stun,walk,turn,mounted,beast,wp):
	ride=move_toward(ride,float(mounted),dt*4.3)
	fall=move_toward(fall,float(dead),dt*2.9)
	entering=maxf(0,entering-4*dt)
	var moving=move and not stun and not dead
	pace=move_toward(pace,float(moving),dt*(5.8 if moving else 6.0))
	stride=smoothstep(0.,1.,pace)
	heading=lerpf(heading,turn,1.-exp(-dt*13.))
	turn=heading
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
	if index.has("mantle"):
		locomotion(dt,hit,dead,stun,walk,turn,wp)
	else:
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
	if stroke:
		var blade=wp in ["ดาบใหญ่","ดาบคู่","ดาบ"]
		var cancel=dead or stun or not blade or (fx and family(fx.name,wp) not in ["swing","heavy","combo","punch"])
		stroke.advance(dt,fx,wp,cancel)
		if stroke.active:
			stroke.body(self)
			return
	if not fx or dead or stun: return
	var b=beat(fx)
	var a=b[0]
	var t=b[1]
	var alt=cos(PI*clampf((fx.time-fx.impact)/.1,0.,fx.hits-1.))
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
			if mode=="spin": pose("hips",0,TAU*smoothstep(0.,maxf(.01,fx.impact),fx.time))
		"heavy":
			lift=-2.97+t*1.85
			other=lift+.14
			lean=-.31+.82*t
			angle=.09
			spread=.06
			wrist=.32+t*1.09
		"shield":
			twist=.35-t*.83
			lean=.23*t
			lift=.32
			angle=0
			other=-.52-.94*t
			spread=.08
		"punch","dash":
			lift=-.24-t*1.28
			reach=-1.4+1.32*t
			wrist=1.55
			angle=.06
			lean=.44 if mode=="dash" else .19*t
			other=.95
			pose("legL",-.62*a)
			pose("kneeL",.84*a)
	if wp=="ดาบใหญ่" and not index.has("gripL"):
		angle=.36
		spread=.018
		reach-=.39
		wrist+=.39
	if mode=="swing":
		var slash=smoothstep(.44,1.11,fx.time/maxf(.05,fx.impact))
		angle=lerpf(-1.34,.84,slash)
		twist=lerpf(-.71,.72,slash)
		lift=-1.15-.34*t
		other=.76-.98*slash
		reach=-.84+.74*t
		wrist=1.29+.38*t
	# Keep the shoulders within the reach of the two-handed and ranged
	# poses. Lead the blade with the chest and counter-rotate the head.
	if index.has("hairTip"):
		var pass_through=smoothstep(.33*fx.impact,fx.impact+.066,fx.time)
		if wp=="ดาบคู่":
			twist=lerpf(-.31,.33,pass_through)-.43*smoothstep(fx.impact,fx.impact+.15,fx.time)*float(fx.hits>1)
			lean=.14*t
		elif wp=="ดาบใหญ่":
			lean=lerpf(-.09,.17,pass_through)
			twist=lerpf(-.28,.27,pass_through)
		elif wp=="ธนู":
			lean=.03
			twist=-.43
		elif wp in ["คทา","ไม้เท้า","ดาบ"]:
			twist*=.55
			lean*=.74
	# Visual-only weight transfer; preserve skill impact timing.
	if mode in ["swing","heavy","combo","punch","cast","heal","buff","shot"] and not mounted and not move:
		var brace=clampf(a*(.55+.45*t),0.0,1.0)
		blend_pose("hips",brace,.06+.12*t,twist*.32)
		blend_pose("legL",brace,-.19-.12*t,0,.07)
		blend_pose("kneeL",brace,.28+.14*t)
		blend_pose("footL",brace,-.15-.02*t)
		blend_pose("legR",brace,-.09+.13*t,0,-.07)
		blend_pose("kneeR",brace,.19+.09*t)
		blend_pose("footR",brace,-.16-.18*t)
	blend_pose("spine",a,lean,twist)
	blend_pose("head",a,-lean*.47,-twist*.77)
	blend_pose("armR",a,lift,angle,-spread)
	blend_pose("elbowR",a,reach)
	blend_pose("gripR",a,wrist)
	blend_pose("armL",a,other,-angle,spread)
	blend_pose("elbowL",a,-1.31+t*1.18 if mode=="shot" else -.33)
	blend_pose("gripL",a,wrist)
	blend_pose("mantle",a,.28+.39*t,-twist*.42)
	if mode=="shield":
		pose("gripL",1.3*a,-1.11*a)
		pose("elbowL",(-1.24+t*1.12)*a)
	if wp in ["ธนู","หน้าไม้","ดาบใหญ่"] and not index.has("gripL") and not index.has("hairTip") and a>.01:
		var scale_body=.81 if height<.8 else .94 if height<1 else 1.02
		var offset=-.239 if wp=="ธนู" else -.109
		var anchor=rig.get_bone_global_pose(index.gripR)*Vector3(0,0,offset*scale_body)
		support_hand(anchor,a)

func blend_pose(key,amount,x,y=0.0,z=0.0):
	if not index.has(key):return
	var i=index[key]
	rig.set_bone_pose_rotation(i,rig.get_bone_pose_rotation(i).slerp(Quaternion.from_euler(Vector3(x,y,z)),amount))

# Two-link solution in skeleton space keeps the second hand on a moving grip.
func support_hand(anchor,blend,side="L"):
	var upper=index["arm"+side]
	var lower=index["elbow"+side]
	var palm=index["hand"+side]
	var start=rig.get_bone_global_pose(upper).origin
	var end=rig.get_bone_global_pose(palm).origin.lerp(anchor,blend)
	var dir=(end-start).normalized()
	var u=rig.get_bone_rest(lower).origin
	var v=rig.get_bone_rest(palm).origin
	var length=clampf(start.distance_to(end),absf(u.length()-v.length())+.001,u.length()+v.length()-.001)
	var mid=(length*length+u.length_squared()-v.length_squared())/(2*length)
	var bend=Vector3(1 if side=="L" else -1,-1,0).slide(dir).normalized()
	var elbow=start+dir*mid+bend*sqrt(maxf(0,u.length_squared()-mid*mid))
	var parent=rig.get_bone_global_pose(index.spine).basis
	var rot=Quaternion(u.normalized(),(parent.inverse()*(elbow-start)).normalized())
	rig.set_bone_pose_rotation(upper,rot)
	rig.set_bone_pose_rotation(lower,Quaternion(v.normalized(),((parent*Basis(rot)).inverse()*(end-elbow)).normalized()))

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
			pose("leg"+leg,swing-(1.31*attack if i==0 or (i==1 and not index.has("legR2") and not index.has("earR")) else 0.0)+down*.67,0,.13*k*attack)
			pose("shin"+leg,maxf(0,-swing)*.7+attack*.31)
