extends "res://scripts/character/loom.gd"
# Model families follow the generator's stable IDs, including copies on ticket maps.
const FIELD=["hare","boar","fox","wolf","mantis","cap","viper","tiger","bear","spider","eagle","root","deer","oracle","panther","frostwolf","snowfox","polar","scorpion","giant","hound","magma","ember","golem","dragon"]
const LORDS=[1,3,7,9,11,14,25,19,22,23,24]
const RARE=["queen","eclipse","naga","ape","lotus","mirror","crane","skyhound","kirin","thunder","mountain","moth","moon","fish","sand","termite","raven","tusker","seven","star","void","ancestor"]
const FURS=["fff2d8","986052","f58d43","648da1","67b648","ed4a46","39ae76","f9af47","986342","7257b7","b08660","97614a","57a389","775ac3","413752","92cff5","dfedff","dee2f6","63a0e1","509ec7","6f3c44","853345","ea623d","504052","66314a","a3e4f6","553e79","44beba","a69084","ec5596","9fb9dd","373d68","f4d899","d35e34","5144aa","81726a","bb2854","6588b8","73ccdd","d09354","7d5447","312c56","6aa89c","8a336d","615584","453266","c9ad66"]
const SMALL={"pet0":0,"pet1":2,"mount0":12,"mount1":3,"mount2":7,"world":46}
var type
var fur
var light
var ink
var accent
var rank
var boss
var seat

static func species(key):
	if key in SMALL: return SMALL[key]
	var number=int(key.substr(1,2))
	match key.left(1):
		"m":return number
		"b":return LORDS[number]
		"x":return 26+number
	return -1

func model(key,tier,lod):
	far=lod
	var id=species(key)
	if id<0:
		joint("body","",Vector3.UP*.62)
		joint("chest","body",Vector3.UP*.8)
		if key=="loot":
			jewel(Vector3.UP*.62,.62,.62,gold)
			jewel(Vector3(0,.62,.28),.38,.38,gem)
		else:
			line(Vector3.ZERO,Vector3.UP*1.36,.112,Color("905a3b"))
			line(Vector3(-.59,1,0),Vector3(.59,1,0),.092,Color("75462a"))
			for i in 4:
				var radius=.43-i*.107
				oval(Vector3(0,1,.1+i*.043),Vector3(radius,radius,.041),cream if i%2 else Color("d85f43"),14)
		return bake()
	type=FIELD[id] if id<25 else RARE[id-25]
	rank=tier
	boss=rank>=3
	seat=key.begins_with("mount")
	fur=Color(FURS[id])
	light=fur.lightened(.48)
	ink=fur.darkened(.48).lerp(dark,.34)
	accent=Color("ff8b34") if id in [20,21,22,23,24,33] else Color("67ebff") if id in [15,16,17,18,19,25] else gem
	if key=="pet1": fur=Color("aef4fc")
	if seat: fur=fur.lerp(Color("76bfda"),.46)
	match type:
		"cap","lotus": sprout()
		"viper","naga","sand","fish": serpent()
		"mantis","oracle","spider","star","scorpion","magma","termite","moth": insect()
		"giant","golem","root","queen","mirror","mountain","ape","seven","eclipse": titan()
		"eagle","thunder","crane","raven": bird()
		_: mammal()
	return bake()

func core(o,s):
	joint("body","",o)
	oval(o,s,fur,12)
	joint("chest","body",o+Vector3(0,.04,s.z*.37))

func head(o,s,snout=.12):
	joint("head","chest",o)
	var young=type in ["hare","fox","snowfox","cap","deer","fish"]
	var w=s.x
	var h=s.y
	var f=s.z
	loft(o,[[-h,.01,.01],[-h*.81,w*.66,f*.74,0,light],[-h*.28,w,f*.96],[h*.26,w,f],[h*.81,w*.71,f*.75],[h,.001,.001]],fur,12)
	for k in [-1,1]:
		var x=Vector3.RIGHT*k
		var eye=o+x*w*.49+Vector3(0,.012,f*.86)
		var ey=Vector3(.056,.082 if young else .057,.039)*w*3.56
		oval(eye,ey,dark,8)
		oval(eye+Vector3(0,-.006,ey.z*.54),ey*.77,accent if not young else Color("804361"),8)
		if not far:
			oval(eye+Vector3(0,.006,ey.z*.76),ey*.58,dark,7)
			oval(eye+Vector3(.012,.023,ey.z*1.17),Vector3.ONE*.014,Color.WHITE,6)
		if not young:
			curl([eye-x*.074+Vector3(0,.025,.046),eye+Vector3(0,.065,.034),eye+x*.113+Vector3(0,.102,-.034)],[.01,.03,.003],ink,6)
		if rank>=2 or boss:
			curl([o+x*w*.55,o+x*w*.85+Vector3.UP*h,o+x*w*.99+Vector3(0,h*(1.46 if boss else 1.16),-.19)],[.08,.071,.002],gold if boss else accent,6)
	if snout>0:
		var muzzle=o+Vector3(0,-h*.35,f*.85)
		oval(muzzle,Vector3(w*.51,h*.357,snout),light,10)
		oval(muzzle+Vector3(0,.028,snout*.94),Vector3(.072 if type=="boar" else .039,.031,.03),ink,8)
	if boss or rank>0:
		jewel(o+Vector3(0,h*.56,f*.94),.061 if boss else .037,.084 if boss else .058,gold if boss else accent)
	if boss:
		for i in range(-2,3):
			var p=o+Vector3(i*w*.31,h*.73,.044)
			curl([p,p+Vector3(i*.035,.126,0),p+Vector3(i*.05,.336-.059*abs(i),-.055)],[.067,.053,.001],gold,6,.48)
	if type=="seven":
		for i in range(-2,3): oval(o+Vector3(i*.065,.138,.218-.019*abs(i)),Vector3(.026,.044,.026),gold)
	joint("jaw","head",o+Vector3(0,-h*.44,f*.54))
	if snout>0:
		oval(o+Vector3(0,-h*.63,f*.73),Vector3(w*.44,h*.204,snout*.94),light,8)
	if type in ["boar","tusker","tiger","ember","polar","dragon","void","ancestor","viper","naga","moon","hound"]:
		for k in [-1,1]:
			var p=o+Vector3(k*w*.43,-h*.36,f*.96)
			var length=.45 if type=="tusker" else .174 if type=="boar" else -.124
			curl([p,p+Vector3(k*.033,length*.5,.085),p+Vector3(k*.04,length,.154)],[.043,.037,.001],cream,7)

func legs(o,width,depth,radius,sets=2):
	for k in [-1,1]:
		for i in sets:
			var side=("R" if k<0 else "L")+str(i)
			var hip=o+Vector3(width*k,0,depth*(1-2*i))
			var knee=Vector3(hip.x,hip.y*.49,hip.z+(.1 if i==0 else -.115))
			var toe=Vector3(hip.x,radius*.56,hip.z)
			joint("leg"+side,"chest" if i==0 else "body",hip)
			curl([hip+Vector3.UP*.079,hip,knee],[radius*.86,radius*1.32,radius*.76],fur,8)
			joint("shin"+side,"leg"+side,knee)
			curl([knee+Vector3.UP*.05,knee,toe],[radius*.73,radius*.86,radius*.66],ink,8)
			oval(toe+Vector3.BACK*.043,Vector3(1.089,.59,1.32)*radius,light if type!="deer" else dark,8)

func wings(o,span,feathers=true):
	for k in [-1,1]:
		var h=Vector3.RIGHT*k*span
		var v=Vector3.UP*span
		var p=o+h*.14
		joint("wing"+("R" if k<0 else "L"),"chest",p)
		if type=="moth":
			for i in [-1,1]:
				oval(p+h*.39+v*i*.275,Vector3(.44,.34,.061)*span,fur,12)
				jewel(p+h*.49+v*i*.275+Vector3.BACK*.065,.153,.196,cream)
		else:
			var elbow=p+h*.35+v*.41
			var tip=p+h*.91+v*.6
			curl([p,elbow,tip],[.093,.068,.001],gold if boss else ink)
			for i in 6:
				var a=elbow+(tip-elbow)*i*.161
				var end=p+h*(.151+i*.149)+v*(i*.085-.355)+Vector3.FORWARD*.264
				panel([p,a,end],fur if feathers else ink)
				curl([a,(a+end)*.5,end],[.054,.104 if feathers else .028,.001],light if i%2 else accent,6,.38)

func mammal():
	var small=type=="hare"
	var big=type in ["bear","polar","boar","tusker"]
	var dragon=type in ["dragon","void","ancestor"]
	var cat=type in ["tiger","ember","panther"]
	var stag=type in ["deer","kirin","ancestor"]
	var fox=type in ["fox","snowfox"]
	var y=.438 if small else .74 if stag else .638
	var w=.263 if small else .436 if big else .314
	var z=.317 if small else .585 if big or dragon else .489
	var o=Vector3.UP*y
	core(o,Vector3(w,w*.953,z))
	oval(o+Vector3(0,.068,z*.604),Vector3(w*1.04,w*1.04,w),light)
	var skull=o+Vector3(0,.57 if stag else .25,z+.08)
	curl([o+Vector3.BACK*z*.55,skull],[w*.74,w*.51],fur,9)
	legs(o-Vector3.UP*.046,w*.64,z*.58,.14 if big else .079 if stag else .103)
	head(skull,Vector3(.296,.267,.28) if small or cat else Vector3(.28,.254,.294),.063 if small else .114 if cat else .176)
	for k in [-1,1]:
		var x=Vector3.RIGHT*k
		var ear=skull+x*.151+Vector3.UP*.143
		joint("ear"+("R" if k<0 else "L"),"head",ear)
		if big and type!="boar":
			oval(ear+x*.068,Vector3(.226,.24,.071) if type=="tusker" else Vector3(.109,.112,.084),fur)
			oval(ear+x*.075+Vector3.BACK*.04,Vector3(.066,.067,.057),ink,8)
		else:
			var tip=ear+x*(.104 if small else .182)+Vector3(0,.548 if small else .31 if fox else .186,-.112)
			var mid=ear.lerp(tip,.49)
			curl([ear,mid,tip],[.071,.101,.006],fur,9,.58)
			curl([ear+Vector3.BACK*.041,mid+Vector3.BACK*.047,tip+Vector3(0,-.057,.03)],[.031,.059,.001],Color("ffaaa0") if small else light,7,.36)
		if stag:
			var stem=ear+x*.106+Vector3.UP*.257
			curl([ear,stem,stem+x*.148+Vector3.UP*.289],[.045,.043,.003],gold)
			line(stem,stem-x*.102+Vector3.UP*.19,.033,gold,.001)
		if cat or type in ["hound","wolf","frostwolf","skyhound","moon"]:
			use("chest")
			for i in 3:
				var p=o+x*w*.65+Vector3(0,.238,z*.34-i*.166)
				curl([p,p+x*w*.33+Vector3(0,-.109,-.018),p+x*w*.38+Vector3(0,-.329,.107)],[.061,.056,.002],ink if cat else light,5)
	if dragon or type in ["frostwolf","hound","polar","kirin","moon","skyhound"]:
		use("body")
		for i in 5:
			var stem=o+Vector3(0,w*.66,z*(.75-i*.34))
			var crest=Vector3(0,(.47-i*.052) if dragon else (.317-i*.029),-.221)
			curl([stem,stem+crest*.41,stem+crest],[.104,.078,.002],accent if i%2 else light,6,.7)
	if type in ["snowfox","moon","void"]:
		use("head")
		for k in [-1,1]:
			var p=skull+Vector3(k*.199,.024,.087)
			curl([p,p+Vector3(.125*k,.045,.029),p+Vector3(.211*k,.237,-.084)],[.075,.064,.002],accent)
	if type=="tusker":
		use("jaw")
		curl([skull+Vector3.BACK*.332,skull+Vector3(0,-.462,.513),skull+Vector3(0,-.528,.76)],[.108,.071,.046],fur,9)
	var base=o-Vector3.BACK*z*.76
	joint("tail","body",base)
	if small: oval(base+Vector3(0,.115,-.168),Vector3.ONE*.149,cream)
	else:
		var mid=base+Vector3(0,.118,-.43)
		var end=mid+Vector3(.135,.46,-.215)
		if dragon: end=mid+Vector3(.17,-.282,-.496)
		curl([base,mid],[.143 if dragon else .061,.172 if fox else .066],fur,9)
		joint("tip","tail",mid)
		curl([mid,mid.lerp(end,.593),end],[.172 if fox else .069,.137 if fox else .057,.002],light if fox else ink,8)
	if type in ["snowfox","kirin"] or (boss and cat):
		for k in [-1,1]:
			curl([base,base+Vector3(.267*k,.157,-.336),base+Vector3(.39*k,.577,-.413)],[.066,.124,.002],light,8)
	if dragon or type=="skyhound": wings(o+Vector3.UP*.184,1.12,not dragon)
	if seat:
		use("body")
		oval(o+Vector3.UP*.278,Vector3(.379,.103,.31),Color("964a33"))
		for k in [-1,1]: line(o+Vector3(k*.303,.249,0),o+Vector3(k*.32,-.133,0),.027,gold)

func bird():
	var o=Vector3.UP*.722
	core(o,Vector3(.31,.369,.349))
	legs(o-Vector3.UP*.132,.133,0,.064,1)
	var skull=o+Vector3(0,.619 if type=="crane" else .337,.198)
	use("chest")
	line(o,skull,.162,light,.12)
	head(skull,Vector3(.223,.222,.209),0)
	curl([skull+Vector3.BACK*.157,skull+Vector3.BACK*.304,skull+Vector3(0,-.083,.601 if type=="crane" else .388)],[.088,.064,.001],gold,6)
	wings(o,1.012)
	joint("tail","body",o+Vector3.FORWARD*.246)
	for i in range(-2,3):
		curl([o,o+Vector3(i*.056,-.034,-.428),o+Vector3(i*.136,-.118,-.731)],[.054,.092,.002],ink if i%2 else light,6,.36)

func sprout():
	var o=Vector3.UP*.512
	core(o,Vector3(.283,.32,.24))
	legs(o,.129,0,.096,1)
	fur=cream
	head(o+Vector3.UP*.205,Vector3(.343,.283,.308),.0)
	use("head")
	loft(o,[[.355,.183,.15],[.413,.538,.512],[.484,.572,.534,0,ink],[.62,.508,.472,0,Color("e8504d")],[.758,.341,.329,0,Color("ff8050")],[.811,.001,.001]],cream,16)
	for i in 8:
		var dir=Vector3(sin(i*PI/4),0,cos(i*PI/4))
		oval(o+dir*.462+Vector3.UP*.625,Vector3(.069,.059,.072),cream,7)
		if type=="lotus": curl([o,o+dir*.539+Vector3.UP*.606,o+dir*.656+Vector3.UP*.928],[.02,.14,.002],Color("f270ab"))
	for k in [-1,1]:
		var hand=o+Vector3(.253*k,.016,0)
		joint("leg"+("R" if k<0 else "L")+"1","chest",hand)
		curl([hand,hand+Vector3(k*.159,.039,.079),hand+Vector3(k*.203,.16,.12)],[.052,.084,.006],accent)

func serpent():
	var o=Vector3.UP*(.62 if type=="fish" else .19)
	core(o,Vector3(.324,.156,.459))
	var mid=o+Vector3(-.253,.0,-.363)
	joint("tail","body",o)
	curl([o,mid,mid+Vector3(.134,.081,-.385)],[.163,.13,.047],ink,10)
	joint("tip","tail",mid)
	if type=="fish":
		wings(o,.53)
		for i in [-1,1]: line(mid,mid+Vector3(0,.333*i,-.354),.128,light,.008)
	else:
		curl([mid,mid+Vector3(.671,-.032,.167),mid+Vector3(.93,.097,.535)],[.141,.127,.001],fur,10)
	var skull=o+Vector3(0,.124 if type=="fish" else .832,.421)
	use("chest")
	curl([o,skull+Vector3(0,-.411,-.236) if type!="fish" else o+Vector3.BACK*.215,skull],[.194,.211,.146],fur,10)
	if type in ["naga","sand"]:
		for k in [-1,1]: oval(skull+Vector3(.209*k,-.159,-.114),Vector3(.24,.371,.085),accent)
	head(skull,Vector3(.286,.199,.242),.13)
	use("jaw")
	for k in [-1,1]: line(skull+Vector3(0,-.141,.256),skull+Vector3(k*.078,-.196,.541),.014,Color("e75e6b"),.001)

func insect():
	var mantis=type in ["mantis","oracle"]
	var sting=type in ["scorpion","magma"]
	var o=Vector3.UP*(.64 if mantis else .42)
	core(o,Vector3(.27,.239,.453))
	var skull=o+Vector3(0,.384 if mantis else .055,.441)
	line(o,skull,.171,ink,.128)
	head(skull,Vector3(.244,.162,.176),0)
	for k in [-1,1]:
		var side="R" if k<0 else "L"
		use("head")
		var x=Vector3.RIGHT*k
		curl([skull+x*.122,skull+x*.227+Vector3.UP*.209,skull+x*.366+Vector3.UP*.272],[.031,.019,.002],ink)
		use("jaw")
		curl([skull+x*.081,skull+x*.107+Vector3(0,-.124,.186),skull+x*.04+Vector3(0,-.213,.202)],[.05,.044,.001],gold)
		for i in 3 if mantis or sting else 4:
			var base=o+Vector3(k*.169,0,.302-i*.184)
			var knee=base+x*(.402+.074*sin(i))+Vector3(0,.145,.253-i*.146)
			var toe=knee+x*.193-Vector3.UP*(knee.y-.012)+Vector3.BACK*(.15-i*.1)
			if i==0 and (sting or mantis):
				knee=base+x*.297+Vector3(0,.391 if mantis else .03,.312)
				toe=knee+Vector3(-.143*k,-.467 if mantis else .105,.34)
			joint("leg"+side+str(i),"chest",base)
			line(base,knee,.052,ink,.071)
			joint("shin"+side+str(i),"leg"+side+str(i),knee)
			if i==0 and sting:
				oval(knee,Vector3(.138,.124,.188),fur)
				line(knee+x*.104,toe+x*.09,.076,accent,.001)
			curl([knee,knee.lerp(toe,.35),toe],[.071,.11 if i==0 and mantis else .055,.003],light if mantis else fur,6)
	if type in ["magma","star","termite"]:
		use("body")
		for k in [-1,0,1]:
			var p=o+Vector3(.152*k,.121,-.201)
			line(p,p+Vector3(k*.119,.394,-.293),.116,accent,.001)
	if sting:
		var tail=o+Vector3.FORWARD*.286
		var hook=tail+Vector3(0,.706,-.351)
		joint("tail","body",tail)
		curl([tail,tail+Vector3(0,.273,-.434),hook],[.134,.102,.087],ink,8)
		joint("tip","tail",hook)
		curl([hook,hook+Vector3(0,.11,.304),hook+Vector3(0,-.192,.499)],[.083,.129,.002],accent)
	elif type in ["moth","oracle"]: wings(o,1.07)

func titan():
	var o=Vector3.UP*.633
	var slim=type in ["queen","lotus","mirror","eclipse"]
	var width=.279 if slim else .429
	core(o,Vector3(width,.331,.296))
	loft(o,[[-.182,width*.68,.192],[.189,width,.322],[.478,width*1.182,.324],[.539,.144,.15]],fur,7)
	jewel(o+Vector3(0,.261,.329),.136,.186,accent)
	if type in ["mirror","eclipse","seven"]:
		for k in [-1,1]:
			jewel(o+Vector3(k*.455,.509,.126),.101,.286,gold if type=="seven" else accent)
	if type=="root":
		for i in 6:
			var p=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6)
			curl([o,o+p*.323-Vector3.UP*.329,o+p*.621-Vector3.UP*.613],[.081,.055,.003],ink)
	if slim: loft(o,[[-.557,.459,.371],[-.524,.448,.369,0,gold],[.038,.229,.186]],ink,12)
	var skull=o+Vector3(0,.635,.032)
	head(skull,Vector3(.24,.239,.232),.093 if type=="ape" else 0.0)
	legs(o,width*.48,0,.135,1)
	for k in [-1,1]:
		var x=Vector3.RIGHT*k
		var side="R" if k<0 else "L"
		var base=o+x*width+Vector3.UP*.39
		var elbow=base+x*.176-Vector3.UP*.338
		var fist=elbow+Vector3(0,-.24,.226)
		joint("leg"+side+"1","chest",base)
		line(base,elbow,.129,ink,.114)
		oval(base,Vector3(.211,.215,.211) if not slim else Vector3.ONE*.139,light,7)
		for i in 3:
			var p=base+Vector3(0,.094,-.164+i*.147)
			curl([p,p+x*.118+Vector3.UP*.138,p+x*.17+Vector3.UP*(.51 if type=="root" else .327-i*.06)],[.094,.062,.002],accent if type!="root" else Color("639948"),5)
		joint("shin"+side+"1","leg"+side+"1",elbow)
		line(elbow,fist,.121,fur,.157)
		oval(fist,Vector3.ONE*(.124 if slim else .193),ink,7)
