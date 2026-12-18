extends "res://scripts/character/loom.gd"
const Motion=preload("res://scripts/character/motion.gd")
static var shapes={}

static func tint(effect):
	match effect:
		"hurt","fire","inferno","power","str","frenzy","tiger","taunt":return "ff6046"
		"ice","frost","storm","bolt","dex","wind","blink","evade","agility":return "83edff"
		"heal","groupheal","revive","cleanse","root","earth","sta","haste","spirit":return "55efa6"
		"poison","chaos","mind","weaken","mark","absorb","int","tick":return "c494ff"
		"barrier","guard","focus","armor","reflect","aura","sight":return "91a9ff"
	return "ffcd59"

static func shape(effect,shot=false):
	var key=effect+str(shot)
	if not shapes.has(key): shapes[key]=new().build(effect,shot)
	return shapes[key]

func build(effect,shot):
	joint("fx","",Vector3.ZERO)
	var c=Color(tint(effect))
	var family=Motion.family(effect,"")
	if shot:
		var ray=family=="shot" or effect=="basic"
		curl([Vector3.FORWARD*.45,Vector3.ZERO,Vector3.BACK*.18],[.002,.049 if ray else .115,.002],c,6)
		if ray: line(Vector3.ZERO,Vector3.BACK*.227,.079,cream,.001)
		else: jewel(Vector3.ZERO,.16,.205,cream)
	elif family in ["buff","heal","spin"] or effect in ["quake","burst","rain","storm","root","fan"]:
		for i in 16:
			var v=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16)
			var w=v.rotated(Vector3.UP,TAU/16)
			panel([v*.48,w*.48,w*.55,v*.55],c,Vector3.UP)
			if i%4==0:
				var o=v*.48
				if family=="heal":
					line(o-Vector3.UP*.137,o+Vector3.UP*.137,.034,c)
					line(o-Vector3.RIGHT*.115,o+Vector3.RIGHT*.115,.036,c)
				else: jewel(o,.066,.192 if family=="buff" else .364,c)
	elif effect in ["bolt","chaos","mind"]:
		for i in 3:
			var o=Vector3(i*.23-.23,0,0)
			curl([o+Vector3.UP*.86,o+Vector3(-.11,.31,.07),o+Vector3(.083,.17,.12),o-Vector3.UP*.43],[.001,.075,.035,.001],c,5)
	elif family=="cast" or family=="heavy":
		for i in 7:
			var dir=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7)
			var end=dir*(.193 if effect in ["fire","inferno"] else .426)+Vector3.UP*((.65 if i%2 else .35) if effect in ["inferno","frost"] else (.38 if i%2 else .16))
			curl([dir*.167-Vector3.UP*.45,dir*.34,end],[.002,.097,.002],c,5)
	else:
		for j in 2 if family in ["combo","punch"] else 1:
			var path=[]
			var widths=[]
			for i in 11:
				var t=i*.281-1.411
				path.append(Vector3(.52*sin(t),.34*sin(t)*(1 if j else -1),.57*cos(t)))
				widths.append(.003+.066*cos(t))
			curl(path,widths,c,5,.33,Vector3.UP)
		jewel(Vector3(0,0,.49),.081,.322,cream)
	return bake().mesh
