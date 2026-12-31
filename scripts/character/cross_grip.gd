extends RefCounted
# Positions are fractions of body height, in a frame following the hips.
# Filter the handle frame once, then solve the wrists. The props themselves
# remain rigid children of the hands, including during recovery.
var targets={}
var height
var reach
var root
var rig
var ids
var alpha
var weight
var channel_lift=0.
var cut
var power
var sway
var bounce
var breath
var gait
var turn
var lean
var string_pull=0.
var release=0.
var poles={}
var pole_alpha
var shared
var swing
var lag

func update(m,wear,fx,dt):
	rig=m.rig
	ids=m.index
	height=wear.height
	reach=wear.reach
	root=rig.get_bone_global_pose(ids.hips)
	root.origin-=root.basis.y*rig.get_bone_rest(ids.hips).origin.y
	gait=m.stride*(1.-m.ride)
	sway=cos(TAU*m.phase-.42)*gait
	bounce=sin(2.*TAU*m.phase-.8)*gait
	breath=sin(m.breath-.35)*(1.-gait)
	turn=m.heading
	lean=.036*gait*m.sprint-.048*m.recoil+.032*m.entering
	var impact=maxf(.08,fx.impact) if fx else .2
	var t=fx.time if fx else 0.
	var last=impact+(.1*(fx.hits-1) if fx else 0.)
	# The attack passes through the target before easing into follow-through.
	weight=smoothstep(0.,impact*.60,t)*(1.-smoothstep(last+.038,last+.225,t))
	cut=smoothstep(impact*.43,impact+.078,t)
	power=1.-smoothstep(0.,minf(.17,impact*.79),absf(t-impact))
	alpha=1.-exp(-dt*(21.+11.*weight))
	pole_alpha=1.-exp(-dt*23.)
	shared=wear.heavy
	channel_lift=0.
	swing=m.stroke if m.stroke and m.stroke.active else null
	if swing:
		# Compensate for the handle filter so the edge crosses the centre
		# on the hit, not several frames later.
		var rate=34.+19.*swing.reach
		alpha=1.-exp(-dt*rate)
		lag=dt*(1.-alpha)/maxf(alpha,.0001)
		weight=swing.weight
	elif fx and m.family(fx.name,"") in ["buff","heal"]:
		# Keep a support cast out of the attack arc, but raise both grips
		# together. The same target filter and reach limits apply during recovery.
		channel_lift=weight
		weight=0.
	if wear.heavy:
		greatsword()
	elif wear.bow:
		archery(wear,fx,t,impact)
	elif wear.grips.has("R"):
		match wear.grips.R.name:
			"twin","sword":blades(wear,fx,t,impact)
			"staff":staff(fx)
	rig=null

func frame(key,centre,pitch,yaw,roll):
	var b=Basis.from_euler(Vector3(-pitch,yaw,roll))
	if key in ["hilt","staff","R","L","shield"]:
		centre+=Vector3(0.,.078,.037)*channel_lift
	var goal=Transform3D(b,centre*height)
	if targets.has(key):
		goal=targets[key].interpolate_with(goal,alpha)
	targets[key]=goal
	return root*goal

func wrist(k):
	return Vector3(.99*k,-.435,0.)*reach

func limit(side,point,soft=0.):
	var start=rig.get_bone_global_pose(ids["arm"+side]).origin
	var radius=rig.get_bone_rest(ids["elbow"+side]).origin.length()+rig.get_bone_rest(ids["hand"+side]).origin.length()
	var edge=radius-.006*height
	var size=start.distance_to(point)
	if size>edge-soft and soft>0.:
		edge-=soft*exp(-(size-edge+soft)/soft)
	return start+(point-start).limit_length(edge)

func greatsword():
	var guard=Vector3(-.033+.012*sway,.654+.008*breath+.009*bounce,.188+lean+.011*sway)
	var arc=Vector3(lerpf(-.064,.045,cut),lerpf(.83,.66,cut),.171+.073*power+lean)
	var pitch=lerpf(.91-.19*gait+.054*sway+.026*breath,lerpf(1.41,-.26,cut),weight)
	var yaw=lerpf(-.74+.09*sway-.19*turn,lerpf(-.84,.44,cut),weight)
	var roll=.08-.18*cut*weight
	if swing:
		var t=swing.age+lag-swing.impact
		var span=clampf(swing.impact*.68,.139,.216)
		var v=smoothstep(-span,span,t)
		var lift=1.-smoothstep(.012,.168,absf(t))
		var clear=smoothstep(.103,.307,t)
		# High right chamber, extended centre, low left finish. Fold the
		# grip in before raising it back into guard, clear of the target.
		arc=Vector3(lerpf(-.145,.137,v),lerpf(.847,.59,v),.138+.119*lift+lean)
		arc.y-=.027*lift
		arc.z+=.055*clear
		pitch=lerpf(.91-.19*gait+.054*sway+.026*breath,lerpf(.884,-.677,v)-.183*lift+.99*clear,weight)
		yaw=lerpf(-.74+.09*sway-.19*turn,lerpf(-1.444,1.34,v)-root.basis.get_euler().y,weight)
		roll=lerpf(.08,lerpf(.46,-.29,v),weight)
	var line=frame("hilt",guard.lerp(arc,weight),pitch,yaw,roll)
	var right=line.basis*Basis(Vector3.BACK,PI/2+.9)
	var left=line.basis*Basis(Vector3.BACK,-PI/2-.56)
	var r=right*wrist(-1)
	var l=left*wrist(1)+line.basis.z*(.055*height)
	# Project the common handle into BOTH reach spheres, not each hand
	# separately. This preserves the gap between fists on a moving hilt.
	var p=line.origin
	for i in 4:
		p=limit("R",p-r,.063 if i==0 else 0.)+r
		p=limit("L",p-l,.063 if i==0 else 0.)+l
	solve("R",p-r,right)
	solve("L",p-l,left)

func blades(wear,fx,t,impact):
	for side in ["R","L"]:
		if not wear.grips.has(side):continue
		var k=-1 if side=="R" else 1
		if wear.grips[side].name=="shield":
			var shield=frame("shield",Vector3(.17+.059*weight,.657+.012*bounce+.051*weight,.15+lean-.079*weight),.05,-.34-.76*weight,.04)
			var palm=shield.basis*Basis(Vector3.BACK,-PI/2)
			solve("L",shield.origin-palm*wrist(1),palm)
			continue
		if wear.grips[side].name not in ["sword","twin"]:continue
		# Stagger the blades instead of inverting the torso on every hit.
		var delay=.10 if k>0 else 0.
		var finish=impact+delay
		var slash=smoothstep(impact*.35+delay,finish+.081,t)
		var hit=1.-smoothstep(0.,.17,absf(t-finish))
		var action=weight*(.42 if k>0 and fx and fx.hits==1 else 1.)
		var pump=k*sway
		var idle=Vector3(k*(.177+.014*gait),.612+.014*pump+.009*breath+.012*bounce,.141+lean+.057*pump)
		var arc=Vector3(k*lerpf(.197,.057,slash),lerpf(.767,.651,slash)+.026*hit,.166+.1*hit+lean)
		var pitch=lerpf(.83-.28*gait+.16*pump+.03*breath,lerpf(1.08,-.22,slash),action)
		var yaw=lerpf(k*(.37+.12*pump)-.14*turn,k*lerpf(1.03,-.48,slash),action)
		if swing:
			var stroke_time=swing.age+lag-swing.impact-delay
			var span=clampf(swing.impact*.70,.128,.164)
			var v=smoothstep(-span,span,stroke_time)
			var clear=smoothstep(.104,.257,stroke_time)
			var cross=1.-smoothstep(.01,.138,absf(stroke_time))
			# The trailing hand stays high to clear the first cut. Single
			# attacks keep it guarding. Two hits drive opposite diagonals.
			action=swing.weight
			if k>0:
				action*=smoothstep(.015,swing.impact*.56+.102,swing.age)
				if swing.hits==1:action*=.31
			if swing.hits>2:
				var reverse=smoothstep(.107,.293,stroke_time)
				v-=reverse
				clear*=1.-reverse
				cross+=1.-smoothstep(.0,.084,absf(stroke_time-.2))
			arc=Vector3(k*lerpf(.225,-.037,v),lerpf(.783,.55,v)+.066*float(k>0),.185+.117*cross+lean)
			arc.x-=k*.069*cross
			if k<0 and swing.twin and swing.hits>1:
				var tuck=smoothstep(.011,.112,stroke_time)
				arc+=Vector3(-.062,-.025,-.046)*tuck
			arc.z+=.041*clear
			pitch=lerpf(.83-.28*gait+.16*pump+.03*breath,lerpf(.66,-.62,v)-.12*cross+1.04*clear,action)
			yaw=lerpf(k*(.37+.12*pump)-.14*turn,k*lerpf(1.508,-1.24,v)-root.basis.get_euler().y,action)
			# The second diagonal starts across the lead shoulder. Turn the
			# edge in so it intersects the same centre despite the step.
			if k>0:yaw-=.243*action
		var line=frame(side,idle.lerp(arc,action),pitch,yaw,k*(.04+.2*action))
		var palm=line.basis*Basis(Vector3.BACK,-k*(PI/2+.83))
		solve(side,line.origin-palm*wrist(k),palm)

func staff(fx):
	var blessing=fx and fx.name in ["heal","groupheal","revive","cleanse","aura","barrier","guard"]
	var idle=Vector3(-.19-.012*sway,.609+.007*breath+.014*bounce,.092+lean+.04*sway)
	var raise=Vector3(-.20,.835,.148) if blessing else Vector3(-.184,.76-.067*cut,.146+.069*power+lean)
	var pitch=lerpf(1.39+.058*sway+.031*breath-.14*gait,1.49 if blessing else 1.48-.96*cut,weight)
	var line=frame("staff",idle.lerp(raise,weight),pitch,-.18-.13*turn+.094*sway,.19-.12*weight)
	var palm=line.basis*Basis(Vector3.BACK,PI/2+.45)
	solve("R",line.origin-palm*wrist(-1),palm)

func archery(wear,fx,t,impact):
	var aim=smoothstep(0.,impact*.74,t)*(1.-smoothstep(impact+.037,impact+.218,t))
	var up=.26*aim if fx and fx.name=="rain" else 0.
	var idle=Vector3(.176,.604+.008*breath+.012*bounce,.126+lean+.041*sway)
	var goal=Vector3(.025,.791+.17*up,.31+lean)
	var line=frame("bow",idle.lerp(goal,aim),up,PI/2+.09*sway*(1.-aim),(.22+.079*sway)*(1.-aim))
	var palm=line.basis*wear.grips.L.basis.inverse()
	solve("L",line.origin-palm*wrist(1),palm)
	if wear.grips.has("R"):return
	var bow=rig.get_bone_global_pose(ids.handL)*wear.grips.L.transform
	var nock=bow*Vector3(.124*height,0,0)
	release=lerpf(release,smoothstep(impact-.026,impact+.096,t),alpha)
	var draw=aim*(1.-.30*release)
	string_pull=lerpf(string_pull,draw,alpha)
	var free=Vector3(-.155,.595+.014*bounce,.083+lean-.053*sway)
	var pulling=frame("draw",free,lerpf(.62,1.38,draw),.63*draw,.2*draw)
	var fingers=pulling.basis*Basis(Vector3.BACK,PI/2)
	var contact=nock-fingers*Vector3(-1.78*reach,0,0)
	contact+=root.basis*Vector3(-.065,.012,-.047)*height*release
	var target=pulling.origin.lerp(contact,string_pull)
	# Lift clear of the chest before drawing in towards the string.
	target+=root.basis.z*(height*.059*sin(PI*string_pull))
	solve("R",target,fingers)

# Analytic two-bone IK. A consistent outward/back elbow plane controls roll
# on both segments, including when the wrist crosses the body's centre.
func solve(side,target,hand_basis):
	var k=-1 if side=="R" else 1
	var upper=ids["arm"+side]
	var lower=ids["elbow"+side]
	var hand=ids["hand"+side]
	var start=rig.get_bone_global_pose(upper).origin
	var u=rig.get_bone_rest(lower).origin.length()
	var v=rig.get_bone_rest(hand).origin.length()
	var dir=(target-start).normalized()
	if dir.is_zero_approx():dir=-root.basis.y
	var dist=clampf(start.distance_to(target),absf(u-v)+.005,u+v-.006*height)
	if not shared:
		# Ease into full extension instead of hitting the reach limit.
		var soft=.033*height
		var edge=u+v-.006*height-soft
		if dist>edge:dist=edge+soft*(1.-exp(-(start.distance_to(target)-edge)/soft))
	var mid=(dist*dist+u*u-v*v)/(2.*dist)
	var guide=Vector3(.72*k,-1.,-.85)
	if side=="R":guide=guide.lerp(Vector3(-1.,.24,-.68),string_pull)
	var pole=root.basis*guide
	var bend=pole.slide(dir)
	if poles.has(side):
		var prev=(root.basis*poles[side]).slide(dir)
		bend=prev.lerp(bend.normalized(),pole_alpha)
	if bend.length_squared()<.000001:
		bend=dir.cross(root.basis.x if absf(dir.dot(root.basis.x))<.9 else root.basis.y)
	bend=bend.normalized()
	poles[side]=root.basis.transposed()*bend
	var elbow=dir*mid+bend*sqrt(maxf(0.,u*u-mid*mid))
	var y=-k*bend.cross(dir).normalized()
	var x=k*elbow.normalized()
	var arm=Basis(x,y,x.cross(y)).orthonormalized()
	x=k*(dir*dist-elbow).normalized()
	var forearm=Basis(x,y,x.cross(y)).orthonormalized()
	var parent=rig.get_bone_global_pose(ids.spine).basis
	rig.set_bone_pose_rotation(upper,(parent.transposed()*arm).get_rotation_quaternion())
	rig.set_bone_pose_rotation(lower,(arm.transposed()*forearm).get_rotation_quaternion())
	rig.set_bone_pose_rotation(hand,(forearm.transposed()*hand_basis).get_rotation_quaternion())
