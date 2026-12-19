extends "res://scripts/character/people.gd"
# Bind order shared with tools/bake_heroes.py. Grips are appended after the body.
const JOINTS=["hips","spine","head","armR","elbowR","handR","legR","kneeR","footR","armL","elbowL","handL","legL","kneeL","footL"]
const PARENTS=[-1,0,1,1,3,4,0,6,7,1,9,10,0,12,13]
static var geometry={}
const MATERIAL=preload("res://scripts/character/hero.gdshader")
const STARTER=3
const STARTER_LOOK=[STARTER,STARTER,STARTER,STARTER]
var outfit_parts
var crown
var half_width
var face_height
var depth
var front

static func vectors(data,offset,count):
	var a=data.slice(offset,offset+12*count).to_float32_array()
	var out=PackedVector3Array()
	out.resize(count)
	for i in count: out[i]=Vector3(a[3*i],a[3*i+1],a[3*i+2])
	return out

static func read_body(path):
	var src=FileAccess.get_file_as_bytes(path)
	assert(src.slice(0,4).get_string_from_ascii()=="TA01")
	var raw=src.slice(8).decompress(src.decode_u32(4),FileAccess.COMPRESSION_DEFLATE)
	var n=raw.decode_u32(0)
	var count=raw.decode_u32(4)
	var start=28+12*JOINTS.size()
	var offset=start+56*n
	var tags=offset+4*count
	assert(raw.size()==tags+n+41*41*4)
	var points=vectors(raw,start,n)
	var joints=raw.slice(start+24*n,start+40*n).to_int32_array()
	var influence=raw.slice(start+40*n,offset).to_float32_array()
	var pattern=[PackedVector2Array(),PackedVector2Array()]
	for i in n:
		var arm=0.0
		for k in range(i*4,i*4+4):
			if joints[k] in [3,4,5,9,10,11]: arm+=influence[k]
		pattern[0].append(Vector2(points[i].x,points[i].y))
		pattern[1].append(Vector2(points[i].z,1.0+arm))
	return {
		"pattern":pattern,"rest":vectors(raw,28,JOINTS.size()),"head":raw.slice(8,28).to_float32_array(),
		"points":points,"normals":vectors(raw,start+12*n,n),
		"joints":joints,
		"weights":influence,
		"faces":raw.slice(offset,tags).to_int32_array(),
		"depth":raw.slice(tags+n).to_float32_array()
	}

func outfit(look,age,school,dye,equipment,wp,left,plus,lod,sculpt=false):
	# Distinguish starter accessories from an empty slot. A full mantle is for upgraded gear.
	outfit_parts=equipment
	var overlays=equipment.duplicate()
	for slot in overlays.size():
		if overlays[slot]==STARTER: overlays[slot]=0
	palette(look,school,dye,overlays,-1,lod)
	var path="res://assets/heroes/"+["Child","Preteen","Adult"][age]+("_F" if female else "_M")+("_far" if far else "")+".bin"
	if not geometry.has(path): geometry[path]=read_body(path)
	var body=geometry[path]
	names=JOINTS.duplicate()
	parents=PARENTS.duplicate()
	rest=Array(body.rest)
	verts=body.points.duplicate()
	norms=body.normals.duplicate()
	indices=body.faces.duplicate()
	bones=body.joints.duplicate()
	weights=body.weights.duplicate()
	scale_body=[.81,.94,1.02][age]
	var boot=Color("b44972") if gear[3]==2 else shade if gear[3] else leather
	var cuff=Color("b44972") if gear[2]==2 else shade if gear[2] else leather
	colors.resize(verts.size())
	colors.fill(skin)
	crown=body.head[0]
	half_width=body.head[1]
	face_height=crown-rest[2].y
	depth=body.depth
	front=body.head[3]
	joint("mantle","spine",Vector3(0,rest[3].y+.021,.021-[.153,.138,.161][age]))
	if not sculpt:
		use("head")
		features(age,body.head)
		dress_body(age,boot,cuff)
	for side in [-1,1]:
		var end="R" if side<0 else "L"
		var held=wp if side<0 or wp in ["ดาบคู่","กรงเล็บ","สนับมือ"] else left
		if held and not sculpt:
			var palm=rest[names.find("hand"+end)]
			joint("grip"+end,"hand"+end,palm)
			tool(palm,held,side,plus)
	var result=bake(body.pattern)
	var finish=ShaderMaterial.new()
	finish.shader=MATERIAL
	var waist=rest[1].y-[.070,.061,.035][age]
	var sleeve=lerpf(rest[3].y,rest[4].y,[.64 if female else .72,.30,.55][age])
	var hem=lerpf(rest[6].y,rest[7].y,[.51 if female else .59,.52,.56][age])
	finish.set_shader_parameter("seams",Vector4(rest[3].y,waist,sleeve,hem))
	finish.set_shader_parameter("lengths",Vector4(rest[8].y,rest[5].y+.128,age,rest[2].y))
	finish.set_shader_parameter("layers",Vector3(gear[1],equipment[2],gear[3]) if not sculpt else Vector3.ZERO)
	finish.set_shader_parameter("trim",Vector3(cloth.r,cloth.g,cloth.b))
	finish.set_shader_parameter("glove",Vector3(cuff.r,cuff.g,cuff.b))
	finish.set_shader_parameter("plain",sculpt or not equipment[1])
	result.mesh.surface_set_material(0,finish)
	result.source_model=path.get_file().trim_suffix(".bin")
	return result

# Project curved layers of the eyes and mouth into the same skull bind space.
func surface(x,y,offset):
	var col=clampf(20+20*x,.01,39.99)
	var row=clampf(y*40,.01,39.99)
	var i=int(row)*41+int(col)
	var u=col-int(col)
	var z=lerpf(lerpf(depth[i],depth[i+1],u),lerpf(depth[i+41],depth[i+42],u),row-int(row))
	# A coarse triangle can miss the outermost sample at the cheek.
	if z<front-half_width*.63: z=front-half_width*.4
	return Vector3(x*half_width,crown-y*face_height,z+offset*half_width)

func lens(x,y,w,h,c,level,slope=0.0):
	var start=verts.size()
	var n=10 if far else 22
	var offset=.015+.014*level
	vertex(surface(x,y,offset+.013),Vector3.BACK,c)
	for i in n:
		var a=TAU*i/n
		vertex(surface(x+w*cos(a),y+h*sin(a)+slope*cos(a),offset),Vector3.BACK,c)
	for i in n: indices.append_array(PackedInt32Array([start,start+1+i,start+1+(i+1)%n]))

func features(age,head):
	var y=[.656,.602,.544][age]+[0,.012,-.015][style]
	var h=(.071 if female else .061)-age*.005
	var tilt=[-.009,.003,-.021][style]
	for k in [-1,1]:
		var x=.421*k
		var w=.248 if age==0 else .222
		lens(x,y-.008,w+.027,h+.016,dark,0,k*tilt)
		lens(x,y+.001,w,h,Color("fff9ed"),1,k*tilt)
		lens(x*.964,y,.145,h,dark,2)
		lens(x*.964,y+.004,.121,h*.87,iris,3)
		if far: continue
		lens(x*.964,y-.012,.083,h*.67,dark,4)
		lens(x*.964-.053,y-.029,.049,.018,Color.WHITE,5)
		lens(x*.964+.05,y+.035,.027,.009,cream,5)
		var brow=y-h-.052
		curl([surface(x-k*.188,brow+.018,.036),surface(x,brow-.006,.034),surface(x+k*.195,brow+tilt,.022)],[.027*half_width,.037*half_width,.004*half_width],hair.darkened(.3),5)
		lens(x*1.24,y+h+.032,.087,.015,skin.lerp(Color("f77158"),.37),1)
		var ear=Vector3(k*.882*half_width,crown-(y+.032)*face_height,lerpf(head[2],head[3],.57))
		oval(ear,Vector3(.149,.218,.098)*half_width,skin)
		if female or job in [3,4]: jewel(ear+Vector3(k*.11,-.21,.05)*half_width,half_width*.058,half_width*.154,gold)
	if not far:
		var mouth=[.849,.818,.774][age]
		curl([surface(-.15,mouth-.007,.02),surface(0,mouth+.006,.02),surface(.15,mouth-.009,.02)],[.009*half_width,.021*half_width,.008*half_width],Color("9e4b49"),6)
		var nose=mouth-.071
		panel([surface(-.049,nose,.02),surface(.037,nose+.005,.03),surface(0,nose-.025,.088)],skin.darkened(.17))
	# Fit the character creator's four hair styles to this head's width, height and depth.
	var start=verts.size()
	hair_style()
	if gear[0]:
		loft(Vector3.ZERO,[[.071,.218,.228],[.085,.218,.228],[.1,.215,.223]],gold,20)
		jewel(Vector3(0,.089,.232),.045,.064,gem)
		if job==4:
			loft(Vector3.ZERO,[[.126,.32,.313],[.145,.34,.336,0,gold],[.154,.21,.2],[.21,.2,.19,0,sash],[.263,.178,.17],[.48,.008,.008,-.052]],cloth,18)
	var base=Vector3(0,crown-.492*face_height,(head[2]+head[3])*.5)
	var fit=Vector3(half_width/.166,face_height/.39,(head[3]-head[2])/.342)
	for i in range(start,verts.size()):
		verts[i]=base+verts[i]*fit
		norms[i]=(norms[i]/fit).normalized()

# A swept part with the tips kept above the eyes of all three age forms.
func hair_style():
	var hi=hair.lightened(.16)
	var side=1. if cut in [0,2] else -1.
	loft(Vector3.ZERO,[[.062,.19,.18,-.009],[.108,.19,.184,-.012],[.171,.154,.15,-.01,hi],[.21,.10,.092],[.224,.001,.001]],hair,22)
	oval(Vector3(0,.017,-.075),Vector3(.193,.19,.142),hair,16)
	for i in range(-4,5):
		var a=i*.335
		var m=sin(a)*side
		var z=cos(a)
		var drift=side*(.05 if i>=-1 else -.036)
		var tip=.022+.016*cos(i*4.5)-.11*pow(absf(m),6)
		if i==-1:tip+=.026
		if i==0:tip-=.028
		if abs(i)==4:tip-=.119 if female else .022
		var p=Vector3(m*.081-side*.037,.195,z*.063)
		var q=Vector3(m*.135-side*.053,.17,z*.14)
		var r=Vector3(m*.18-side*.018,.102,z*.197)
		var end=Vector3(m*.18+drift*(.96-absf(m)*.8),tip,z*.191)
		curl([p,q,r,end],[.037,.063,.055,.001],hair.lerp(hi,.17*posmod(i,3)),8,.53,Vector3(z,0,-m))
		if not far and abs(i)<4:
			var light=Vector3(m,0,z)*.031
			curl([q+light,r+light,r.lerp(end,.28)+light*.8],[.001,.01,.001],hi,5,.18)
	for i in range(-4,5):
		var m=sin(i*.41)
		var t=cos(i*.41)
		var length=(.255 if female else .142)+(.103 if cut==1 else 0.)
		if cut in [2,3]: length=.129
		curl([Vector3(m*.124,.143,-t*.119),Vector3(m*.172,.018,-t*.162),Vector3(m*.155,-length*.65,-t*.166),Vector3(m*.188,-length+.029*cos(i*3),-t*.19)],[.053,.073,.061,.002],hair.darkened(.045*posmod(i,3)),8,.75,Vector3(t,0,m))
	if cut==2:
		curl([Vector3(0,.16,-.13),Vector3(.021,.235,-.242),Vector3(.041,.149,-.324),Vector3(.024,-.259 if female else -.084,-.345)],[.049,.098,.085,.002],hair,12)
		oval(Vector3(0,.19,-.18),Vector3(.079,.062,.066),cloth)
	elif cut==3:
		for k in [-1,1]:
			var bun=Vector3(k*.176,.162,-.082)
			oval(bun,Vector3(.097,.088,.09),hair,14)
			loft(bun,[[-.045,.084,.088],[-.031,.096,.094,0,gold],[-.015,.101,.097]],cloth,14)
			jewel(bun+Vector3(.02*k,-.026,.103),.021,.037,gold)
	if outfit_parts[0]==STARTER:
		var pin=Vector3(-side*.166,.047,.139)
		for k in [-1,1]:
			curl([pin,pin+Vector3(k*.028,.03,-.012),pin+Vector3(k*.048,.042,-.019)],[.008,.016,.001],gold,6,.46)
		jewel(pin,.016,.021,gem)

func dress_body(age,boot,cuff):
	var s=scale_body
	var w=[.168,.166,.202][age]*(.93 if female else 1.0)
	var d=[.153,.138,.161][age]
	var collar=Vector3(0,rest[3].y+.021,.021)
	var belt=Vector3(0,rest[1].y,.037)
	if gear[1]:
		use("spine")
		# Fitted traveller's jacket, crossed piping and the shoulder mantle.
		var top=cloth
		var cape_at=collar-Vector3.BACK*d
		use("spine")
		var h=collar.y-belt.y
		loft(belt,[[0,w*.92,d*.88],[h*.30,w*.91,d*.94],[h*.68,w*1.01,d*1.08],[h*.94,w*.96,d*.9],[h+.015,w*.52,d*.55]],top,18)
		for k in [-1,1]:
			var p=belt+Vector3(k*w*.72,.02,d*.72)
			var q=belt+Vector3(0,h*.48,d*1.113)
			var a=collar+Vector3(k*w*.69,-.086,d*.90)
			var b=collar+Vector3(0,-.063,d*1.26)
			panel([p,q,b,a],shade)
			curl([p,q,b],[.003,.011,.01],gold,6)
			curl([a,(a+q)*.5+Vector3.BACK*.008,q],[.006,.008,.006],cream,6)
			var end=belt+Vector3(k*w*.85,-.069,-d*1.32)
			var mid=collar+Vector3(k*w*1.06,-.046,-d*.91)
			var low=belt+Vector3(0,-.128,-d*1.39)
			use("mantle")
			panel([mid,end,low,cape_at],shade,Vector3.FORWARD)
			line(end,low,.01,gold,.007)
			line(mid,end,.009,cloth,.011)
			line(cape_at,end,.006,gold,.002)
			use("spine")
		use("mantle")
		var crest=cape_at+Vector3(0,-.218,-.035)
		for k in [-1,1]:
			var wing=crest+Vector3(.068*k,.048,-.011)
			var tip=crest+Vector3(.032*k,-.026,-.009)
			panel([crest,wing,tip],gold,Vector3.FORWARD)
			line(crest,crest+Vector3(k*.038,-.08,-.012),.008,sash,.002)
		oval(crest,Vector3(.022,.033,.014),gem)
		use("spine")
		loft(collar,[[-.109*s,w*.76,d*1.14],[-.053*s,w*1.22,d*1.28,0,gold],[-.04*s,w*1.22,d*1.29],[.025*s,w*1.05,d*1.07],[.068*s,w*.63,d*.78],[.085*s,w*.55,d*.73],[.085*s,w*.38,d*.38]],sash,18)
		jewel(collar+Vector3(0,-.082*s,d*1.31),.047*s,.067*s,gold)
		jewel(collar+Vector3(0,-.082*s,d*1.53),.028*s,.043*s,gem)
		use("hips","spine",.45)
		loft(belt,[[-.057*s,w*1.04,d],[-.044*s,w*1.043,d*1.03,0,gold],[-.037*s,w*1.04,d*1.03],[.024*s,w*1.018,d],[.034*s,w,d,0,gold]],leather,18)
		jewel(belt+Vector3(0,-.011,d*1.04),.053*s,.047*s,gold)
		jewel(belt+Vector3(0,-.011,d*1.27),.022*s,.026*s,sash)
	for k in [-1,1]:
		var e="R" if k<0 else "L"
		var shoulder=rest[names.find("arm"+e)]
		var palm=rest[names.find("hand"+e)]
		var elbow=rest[names.find("elbow"+e)]
		var foot=rest[names.find("foot"+e)]
		if gear[1]:
			use("arm"+e,"spine",.32)
			var cap=shoulder+Vector3(.018*k,-.016,.012)
			var r=.082*s+.012
			loft(cap,[[-.062*s,r,r*1.04,0,shade],[-.045*s,r*1.09,r*1.13,0,gold],[-.033*s,r*1.09,r*1.13],[.02,r,r],[.059,r*.78,r*.74],[.082,.014,.014]],cloth,12)
		if gear[2]:
			use("elbow"+e)
			var a=elbow.lerp(palm,.38)
			var b=elbow.lerp(palm,.66)
			line(a,b,.057*s,cuff,.051*s,12)
			line(a,a-Vector3.UP*.012,.058*s,gold,.059*s,12)
			line(b,b+Vector3.UP*.012,.052*s,gold,.053*s,12)
		use("foot"+e)
		var toe=Vector3(k*absf(foot.x),-.001,.071)
		var length=[.146,.15,.19][age]
		if not gear[3]:
			var shoes=outfit_parts[3]==STARTER
			loft(toe,[[0,.077,length],[.024,.084,length,0,cream if shoes else dark],[.043,.083,length],[.075,.077,length*.92],[.107,.064,.083,-.065],[.123,.058,.064,-.071]],Color("283548" if shoes else "6b625e"),16)
			if shoes: jewel(toe+Vector3(0,.089,.077),.017,.013,gold)
			continue
		loft(toe,[[0,.078,length],[.024,.083,length*1.012,0,dark],[.036,.083,length,0,leather],[.074,.077,length*.91],[.116,.065,.074,-.067],[.133,.059,.059,-.07]],boot,16)
		use("knee"+e)
		var cuff_at=rest[names.find("knee"+e)].lerp(foot,.57)
		line(cuff_at,foot,.068,boot,.057,12)
		loft(cuff_at,[[-.067,.061,.071],[0,.078,.084],[.017,.079,.084,0,gold],[.028,.068,.075],[.022,.052,.05]],boot,12)
		jewel(cuff_at+Vector3(0,-.011,.086),.027,.041,gold)
