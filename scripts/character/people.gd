extends "res://scripts/character/loom.gd"
const SKIN=["ffd2b1","f1ac7f","bf7353","824935"]
const HAIR=["2c2946","944633","f4bc5d","c4e5e3","683c80"]
const IRIS=["1aa890","4694da","cc7432","ad5fce","ae344a"]
const NPC_TOOLS={0:"ดาบใหญ่",1:"คทา",5:"ลูกแก้ว",7:"ถุง",8:"ค้อน",9:"กุญแจ",10:"ไม้เท้า",11:"ม้วน",12:"ลูกแก้ว",13:"ธง",14:"คทา"}
var skin
var hair
var iris
var female
var style
var cut
var role
var job
var cloth
var shade
var sash
var scale_body
var gear
var leather=Color("713e36")

func model(look,age,school,dye,equipment,wp,left,plus,npc,lod):
	palette(look,school,dye,equipment,npc,lod)
	var hip=[.705,.915,1.065][age]
	var shoulder=[1.13,1.472,1.72][age]
	var head_y=shoulder+.259
	var width=[.181,.213,.247][age]*(.90 if female else 1.0)
	var arm=[.223,.298,.344][age]
	scale_body=[.81,.94,1.02][age]
	var s=scale_body
	joint("hips","",Vector3.UP*hip)
	joint("spine","hips",Vector3.UP*(hip+.102*s))
	joint("head","spine",Vector3.UP*head_y)
	face(rest[2],age)
	costume(hip,shoulder,width)
	for side in [-1,1]:
		var end="R" if side<0 else "L"
		var root=Vector3(side*width,shoulder-.043*s,0)
		var elbow=root+Vector3(0,-arm,-.018)
		var hand=root+Vector3(0,-2*arm,.015)
		joint("arm"+end,"spine",root)
		joint("elbow"+end,"arm"+end,elbow)
		joint("hand"+end,"elbow"+end,hand)
		var thigh=Vector3(side*width*.48,hip,0)
		var knee=Vector3(thigh.x,hip*.55,.025)
		var foot=Vector3(thigh.x,.105*s,-.01)
		joint("leg"+end,"hips",thigh)
		joint("knee"+end,"leg"+end,knee)
		joint("foot"+end,"knee"+end,foot)
		limbs(end,side,root,elbow,hand,thigh,knee,foot)
		var weapon=NPC_TOOLS[role] if role>=0 else wp
		var held=weapon if side<0 or weapon in ["ดาบคู่","กรงเล็บ","สนับมือ"] else left
		if held:
			joint("grip"+end,"hand"+end,hand)
			tool(hand,held,side,plus)
	return bake()

func palette(look,school,dye,equipment,npc,lod):
	far=lod
	role=npc
	job=school if school<5 else int((school-3)/2)
	if role>=0: job={0:1,1:3,5:4,7:0,8:1,9:2,10:4,11:3,12:2,13:1,14:4}[role]
	gear=equipment
	female=look[0]==1
	cut=look[1]
	hair=Color(HAIR[look[2]])
	skin=Color(SKIN[look[3]])
	iris=Color(IRIS[look[5] if look.size()>5 else 0])
	style=look[4]
	cloth=Color(dye)
	shade=cloth.darkened(.43).lerp(dark,.34)
	sash=Color(["e95a37","fbac4b","64d9bf","d25b69","e5ba56"][job])
	if role==11: hair=Color("f1eee4")

func face(o,age):
	var w=.18+(.008 if age==0 else 0.0)
	var chin=[.091,.079,.101][style]-(.008 if female else 0.0)
	loft(o,[[-.185,.015,.04,.086],[-.163,chin,.106,.036],[-.106,w*.83,.155,.012],[-.035,w,.18],[.045,w,.174],[.134,w*.8,.136],[.19,.04,.046]],skin,24)
	for side in [-1,1]:
		oval(o+Vector3(side*w,-.058,-.003),Vector3(.031,.045,.026),skin,8)
		if female or job in [3,4]:
			jewel(o+Vector3(side*(w+.014),-.114,.025),.015,.038,gold)
		# Eyes follow the convex face. The dark ring doubles as an upper lash.
		var x=side*.078
		var y=-.044+style*.003
		var eye=o+Vector3(x,y,.166)
		var h=(.036 if female else .028)+(.003 if age==0 else 0.0)
		var tangent=Vector3(1,.06*side,-side*.48)
		var normal=Vector3(side*.45,0,1).normalized()
		var up=Vector3(0,1,.12)
		for layer in 2 if far else 6:
			var points=[]
			var center=eye+normal*layer*.0017
			var rw=[.051,.047,.030,.025,.016,.009][layer]
			var rh=[h*1.20,h,h,h*.88,h*.76,.009][layer]
			center+=up*[.003,0,.002,-.003,.008,.019][layer]
			if layer==5: center+=tangent*.01
			for k in 16:
				var t=TAU*k/16
				points.append(center+tangent*rw*sin(t)+up*rh*cos(t)*(1.0-(.3 if layer<2 else 0.0)*pow(sin(t),2)))
			panel(points,[dark,Color.WHITE,dark,iris,dark,Color.WHITE][layer],normal)
		if far: continue
		panel([eye+tangent*side*.032+up*h,eye+tangent*side*(.071 if female else .058)+up*h,eye+tangent*side*.047],dark)
		var brow=eye+Vector3(0,h+.029,-.003)
		curl([brow-tangent*side*.042,brow+up*(.01 if female else .005),brow+tangent*side*.043],[.003,.006,.001],hair.darkened(.32),5,1,Vector3.UP)
		oval(eye+Vector3(side*.009,-h-.018,-.021),Vector3(.024,.008,.012),skin.lerp(Color("fd7566"),.47),8)
	if not far:
		var mouth=o+Vector3(0,-.127,.162)
		curl([mouth+Vector3(-.035,.008,-.005),mouth,mouth+Vector3(.033,.006,-.005)],[.001,.003,.001],Color("893f40"),5,1,Vector3.UP)
		panel([o+Vector3(-.008,-.089,.177),o+Vector3(.009,-.092,.18),o+Vector3(0,-.076,.184)],skin.darkened(.18))
	locks(o,w)

func locks(o,w):
	var hi=hair.lightened(.19)
	loft(o,[[.055,w+.008,.18,-.008],[.109,w+.018,.186,-.013],[.177,.155,.153,-.01,hi],[.216,.099,.096],[.237,.001,.001]],hair,20)
	oval(o+Vector3(0,.015,-.077),Vector3(w+.016,.199,.155),hair,16)
	# Swept leaf-shaped fringe, alternating tips and a split part.
	for i in range(-4,5):
		var a=i*.31
		var m=sin(a)
		var t=cos(a)
		var drift=.051 if cut in [0,2] else -.04
		var tip=.018+.022*sin(4*i+cut)-.115*pow(absf(m),6)
		if abs(i)==4: tip-=.112 if female else .023
		if i==0: tip-=.045
		curl([o+Vector3(m*.076-drift,.2,t*.057),o+Vector3(m*.149-drift*.55,.159,t*.151),o+Vector3(m*.18,.09,t*.193),o+Vector3(m*.186+drift*.46,tip,t*.193+.004)],[.036,.07,.054,.002],hair.lerp(hi,.45 if i%3==0 else .12),8,.54,Vector3(t,0,-m))
		if not far and abs(i)<3:
			curl([o+Vector3(m*.149-drift*.55,.157,t*.19),o+Vector3(m*.175,.113,t*.219),o+Vector3(m*.18+.006,.09,t*.221)],[.002,.014,.001],hi,5,.28)
	for i in range(-4,5):
		var m=sin(i*.42)
		var t=cos(i*.42)
		var length=(.33 if female else .18)+(.09 if cut==1 else 0.0)
		if cut==2: length=.14
		curl([o+Vector3(m*.12,.16,-t*.118),o+Vector3(m*.175,.02,-t*.16),o+Vector3(m*.178,-length*.64,-t*.154),o+Vector3(m*.214,-length+.035*cos(i*4),-t*.187)],[.055,.074,.06,.002],hair.darkened(.05*(i%2)),7,.77,Vector3(t,0,m))
	if cut==2:
		curl([o+Vector3(0,.197,-.131),o+Vector3(.018,.274,-.245),o+Vector3(.06,.175,-.339),o+Vector3(.039,-.276 if female else -.062,-.369)],[.058,.107,.095,.002],hair,10)
		oval(o+Vector3(0,.211,-.158),Vector3(.08,.062,.066),sash)
	elif cut==3:
		for a in [-1,1]:
			oval(o+Vector3(a*.169,.135,-.095),Vector3(.09,.098,.09),hair)
			jewel(o+Vector3(a*.19,.138,.002),.042,.059,gold)
	else:
		curl([o+Vector3(.045,.204,.016),o+Vector3(-.015,.275,.008),o+Vector3(-.119,.274,.024)],[.021,.023,.001],hair)
	if gear[0] or role in [0,1,10,11,13] or female:
		for i in [-1,0,1]:
			var pin=o+Vector3(.153,.072,.143)
			jewel(pin+Vector3(i*.028,abs(i)*.018,0),.022,.047,gold if i else sash)
		jewel(o+Vector3(.153,.072,.159),.014,.022,gem)
	if gear[0]==2 or (gear[0] and job!=0) or role in [1,10,13]:
		loft(o,[[.071,.218,.228],[.085,.218,.228],[.1,.215,.223]],gold,20)
		jewel(o+Vector3(0,.089,.232),.045,.064,gem)
	if role in [7,12] or (job==4 and gear[0]):
		loft(o,[[.126,.32,.313],[.145,.34,.336,0,gold],[.154,.21,.2],[.21,.2,.19,0,sash],[.263,.178,.17],[.48 if job==4 else .294,.008,.008,-.052]],cloth,18)

func costume(hip,shoulder,w):
	var s=scale_body
	var a=Vector3.UP*hip
	var neck=Vector3.UP*shoulder
	var h=shoulder-hip
	var waist=w*(.68 if female else .76)
	var belt=a+Vector3.UP*.107*s
	var top=cloth if not gear[1] else cloth.lightened(.12)
	use("spine")
	line(neck-Vector3.UP*.07,neck+Vector3.UP*.134,.077*s,skin,.075*s,12)
	loft(a,[[.047*s,waist,.11*s],[.16*s,waist,.104*s],[h*.69,w*.91,.136*s],[h-.065*s,w,.141*s],[h,w*.91,.112*s],[h+.037*s,.072*s,.08*s]],top,16)
	# Two embroidered lapels frame the sunstone.
	for side in [-1,1]:
		var rim=neck+Vector3(side*w*.78,-.014,.088*s)
		var clasp=neck+Vector3(0,-.156*s,.16*s)
		var edge=belt+Vector3(side*waist*.8,.008,.08*s)
		var bend=neck+Vector3(w*.53*side,-.117*s,.129*s)
		panel([rim,bend,edge,belt+Vector3(0,0,.12*s),clasp],shade)
		curl([rim,bend,clasp],[.018*s,.022*s,.006*s],gold,5)
		line(clasp,edge,.007*s,gold,.004*s,5)
		if job in [0,2,3,4]:
			var tail=belt+Vector3(w*side,-(.18 if job==0 else .39)*s,-.19*s)
			var mid=neck+Vector3(side*w*1.16,-.118*s,-.117*s)
			var peak=neck+Vector3(0,0,-.14*s)
			panel([peak,mid,tail,belt+Vector3(0,-.11,-.238*s)],shade,Vector3.FORWARD)
			line(mid,tail,.016*s,gold,.003)
	loft(neck,[[-.109*s,.127*s,.137*s,.008],[-.056*s,w*1.07,.158*s],[.01,w*1.12,.157*s],[.055*s,.137*s,.129*s],[.065*s,.103*s,.105*s],[.055*s,.068*s,.069*s]],sash,16)
	loft(neck,[[-.06*s,w*1.09,.16*s],[-.048*s,w*1.1,.162*s]],gold,16)
	jewel(neck+Vector3(0,-.087*s,.163*s),.049*s,.075*s,gold)
	jewel(neck+Vector3(0,-.087*s,.184*s),.031*s,.049*s,gem)
	if job==2 or role==7:
		for i in 2:
			curl([neck+Vector3(.09,0,-.09),neck+Vector3(.23,-.09,-.22),neck+Vector3(.35+i*.1,-.32-i*.19,-.317)],[.063,.072,.009],sash,6,.26)
	use("hips","spine",.25)
	var hem=-[.128,.16,.116,.285,.326][job]*s
	var wide=w*(1.27 if job>=3 or female else 1.09)
	loft(a,[[hem,wide,.18*s],[hem+.02,wide,.184*s,0,gold],[hem+.035,wide*.992,.177*s],[0,w*.935,.146*s],[.13*s,waist,.113*s]],shade,16)
	for side in [-1,1]:
		var p=belt+Vector3(side*.012,0,.126*s)
		var q=belt+Vector3(waist*.94*side,0,.058*s)
		var r=a+Vector3(wide*.82*side,hem,.126*s)
		var t=a+Vector3(.079*side,hem-.054,.194*s)
		panel([p,q,r,t],top)
		line(r,t,.012*s,gold,.008*s)
		line(p,t,.009*s,gold,.004*s)
		if not far: jewel(t+Vector3(.022*side,.06,.001),.016,.033,gold)
	loft(belt,[[-.056*s,waist+.034,.144*s],[-.041*s,waist+.033,.14*s,0,leather],[.024*s,waist+.021,.131*s],[.033*s,waist+.02,.131*s,0,gold]],leather,14)
	jewel(belt+Vector3(0,-.011,.147*s),.055*s,.055*s,gold)
	oval(belt+Vector3(w*.84,-.078,.059),Vector3(.061,.085,.055)*s,leather)
	jewel(belt+Vector3(w*.84,-.061,.118),.017,.022,gold)
	if role in [7,8,9]:
		panel([belt+Vector3(-.106,0,.147),belt+Vector3(.106,0,.147),a+Vector3(.155,-.261,.211),a+Vector3(-.155,-.261,.211)],leather if role==8 else cream)
	if job==0 or role in [7,9]:
		var back=neck+Vector3(0,-.215*s,-.183*s)
		loft(back,[[-.153*s,.123*s,.074*s],[.077*s,.152*s,.09*s],[.125*s,.128*s,.083*s]],leather)
		line(back+Vector3(-.19,.096,0)*s,back+Vector3(.19,.096,0)*s,.067*s,cream)
		for side in [-1,1]:
			line(back+Vector3(side*.085,.109,-.06)*s,back+Vector3(side*.085,-.151,-.077)*s,.019*s,gold)

func limbs(end,side,root,elbow,hand,thigh,knee,foot):
	var s=scale_body
	var boot=Color("b44972") if gear[3]==2 else cloth if gear[3] else leather
	var glove=Color("b44972") if gear[2]==2 else shade if gear[2] else leather
	var trim=gold if job==1 or gear[1] else cream
	use("arm"+end)
	var pauldron=(.132 if job==1 else .103)*s
	loft(root,[[elbow.y-root.y-.03,.072*s,.073*s],[-.141*s,.083*s,.085*s],[-.106*s,pauldron,pauldron,0,trim],[-.075*s,pauldron,pauldron],[.019*s,pauldron*.91,pauldron*.95],[.066*s,.064*s,.062*s],[.078*s,.01,.01]],cloth,10)
	jewel(root+Vector3(side*.036,-.041,pauldron),.032*s,.048*s,trim)
	if job==1 or (gear[1] and job!=0):
		curl([root+Vector3(0,.035,0),root+Vector3(side*.068,.055,0),root+Vector3(side*.146,.125,0)],[.061,.065,.002],trim,6,.55)
	use("elbow"+end)
	var reach=elbow.y-hand.y
	loft(elbow,[[-reach+.014,.052*s,.052*s,.033],[-reach+.074,.062*s,.063*s,.026,gold],[-reach+.089,.067*s,.065*s,.026],[-.062,.086*s,.08*s],[-.041,.087*s,.082*s,0,trim],[.032,.072*s,.071*s]],glove if job<3 else cloth,10)
	use("hand"+end)
	oval(hand,Vector3(.055,.076,.056)*s,skin if not gear[2] else glove)
	oval(hand+Vector3(-side*.036,.013,.034)*s,Vector3(.027,.041,.025)*s,skin if not gear[2] else glove,7)
	use("leg"+end)
	curl([thigh,knee+Vector3.UP*.094*s,knee-Vector3.UP*.039*s],[.091*s,.086*s,.071*s],dark,10)
	use("knee"+end)
	var shin=knee.y-foot.y
	loft(foot,[[-.01,.069*s,.081*s],[shin*.49,.072*s,.074*s,.015],[shin*.79,.09*s,.096*s,.025],[shin*.82,.1*s,.105*s,.025,gold],[shin*.91,.098*s,.101*s,.03],[shin*.93,.073*s,.077*s,.03],[shin+.044,.069*s,.07*s,.035]],boot,10)
	jewel(foot+Vector3(0,shin*.64,.122*s),.034*s,.067*s,trim)
	use("foot"+end)
	loft(foot,[[-.103*s,.08*s,.136*s,.044*s,dark],[-.074*s,.084*s,.146*s,.044*s],[-.02*s,.084*s,.137*s,.04*s],[.022*s,.068*s,.087*s,.012*s],[.055*s,.036*s,.051*s]],boot,12)

# All weapons start at the hand joint. Long axes point forward in bind pose.
func tool(o,kind,side,plus):
	var f=Vector3.BACK*scale_body
	var u=Vector3.UP*scale_body
	var r=Vector3.RIGHT*scale_body
	var metal=Color("bfe7f6") if plus<6 else gem if plus<10 else Color("ff9259")
	var edge=Color("647da6")
	var tip=o+f*.83
	if kind in ["โล่","เครื่องพิธี"]:
		var hub=o+r*side*.06
		oval(hub,Vector3(.067,.325,.28)*scale_body,shade)
		jewel(hub+f*.274,.077,.211,gold)
		for i in 8:
			var dir=(f*cos(i*PI/4)+u*sin(i*PI/4))
			line(hub+dir*.234,hub+dir*.328,.051,gold,.004)
		return
	if kind in ["ธนู","หน้าไม้"]:
		var dir=u if kind=="ธนู" else r
		var nock=o if kind=="ธนู" else o+f*.4
		for k in [-1,1]:
			var end=nock+dir*k*.687-f*.21
			curl([nock,nock+dir*k*.226+f*.06,nock+dir*k*.52-f*.119,end],[.035,.054,.036,.007],gold,7)
			line(end,nock-f*.239,.005,cream)
			jewel(nock+dir*k*.225+f*.101,.033,.077,gem)
		line(o-f*.23,o+f*.7,.019,leather)
		line(o+f*.685,o+f*.814,.044,metal,.001)
		return
	if kind in ["สนับมือ","กรงเล็บ","ถุง","ลูกแก้ว"]:
		oval(o+f*.056,Vector3(.102,.11,.106)*scale_body,gem if kind=="ลูกแก้ว" else leather)
		for j in [-1,0,1]:
			var h=o+u*j*.064+f*.081
			line(h,h+f*(.29 if kind=="กรงเล็บ" else .072),.034,gold,.001)
		return
	if kind in ["คทา","ไม้เท้า","ไม้","ค้อน","กุญแจ","ธง","ม้วน"]:
		var short=kind in ["ไม้","ค้อน","ม้วน","กุญแจ"]
		if short: tip=o+f*(.44 if kind!="ม้วน" else .23)
		line(o-f*(.186 if short else .74),tip,.026,leather,.046)
		line(tip-f*.087,tip,.054,gold)
		if kind=="ไม้":
			curl([tip-f*.202,tip+f*.027,tip+f*.128],[.036,.071,.003],Color("b66c3c"),8)
			curl([tip-f*.084,tip+u*.105,tip+u*.145+f*.122],[.008,.053,.001],Color("62bf68"),6,.29,Vector3.RIGHT)
		elif kind=="ค้อน": curl([tip-u*.21,tip-u*.19,tip+u*.19,tip+u*.21],[.002,.126,.126,.002],edge,8)
		elif kind=="ม้วน": line(o-f*.144,tip,.068,cream)
		elif kind=="ธง": panel([tip,tip-f*.39,tip-f*.491-u*.45,tip-u*.365],sash)
		else:
			for k in [-1,1]:
				curl([tip-f*.045,tip+u*k*.136+f*.136,tip+f*.342+u*k*.04],[.041,.041,.002],gold,7)
			oval(tip+f*.141,Vector3(.071,.089,.091)*scale_body,gem)
		return
	line(o-f*.21,o+f*.19,.036,leather)
	line(o-u*.142+f*.142,o+u*.142+f*.142,.04,gold)
	oval(o-f*.152,Vector3.ONE*.055,gold,7)
	u=(u+r*side*.95).normalized()*scale_body
	r=u.cross(f).normalized()*scale_body
	var wide=.119 if kind in ["ดาบใหญ่","ขวาน"] else .061
	if kind in ["มีดพก","มีดสั้น","อาวุธขว้าง"]: tip=o+f*.468
	elif kind=="ดาบใหญ่": tip+=f*.29
	for k in [-1,1]:
		var base=o+f*.163
		var outer=tip-f*.158+u*k*wide
		if kind=="ขวาน": outer+=u*k*.175
		for j in [-1,1]:
			panel([base+r*j*.029,base+u*k*wide*.73,outer,tip+r*j*.001],metal if k==j else edge)
