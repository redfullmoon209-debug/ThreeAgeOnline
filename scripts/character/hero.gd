extends "res://scripts/character/people.gd"
# Bind order shared with tools/bake_heroes.py. Grips are appended after the body.
const JOINTS=["hips","spine","head","armR","elbowR","handR","legR","kneeR","footR","armL","elbowL","handL","legL","kneeL","footL"]
const PARENTS=[-1,0,1,1,3,4,0,6,7,1,9,10,0,12,13]
static var geometry={}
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
	return {
		"rest":vectors(raw,28,JOINTS.size()),"head":raw.slice(8,28).to_float32_array(),
		"points":vectors(raw,start,n),"normals":vectors(raw,start+12*n,n),
		"joints":raw.slice(start+24*n,start+40*n).to_int32_array(),
		"weights":raw.slice(start+40*n,offset).to_float32_array(),
		"faces":raw.slice(offset,tags).to_int32_array(),"tags":raw.slice(tags,tags+n),
		"depth":raw.slice(tags+n).to_float32_array()
	}

func outfit(look,age,school,dye,equipment,wp,left,plus,lod):
	palette(look,school,dye,equipment,-1,lod)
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
	var dye_map=[skin,cloth if gear[1] else cloth.lightened(.19),Color("313447").lerp(shade,.48),boot,cuff,cuff if gear[2] else skin,shade,gold]
	colors.resize(verts.size())
	for i in verts.size():
		var tag=body.tags[i]
		if tag==0 and verts[i].y<rest[2].y and absf(verts[i].x)>.066: tag=1
		colors[i]=dye_map[tag]
	crown=body.head[0]
	half_width=body.head[1]
	face_height=crown-rest[2].y
	depth=body.depth
	front=body.head[3]
	use("head")
	features(age,body.head)
	dress_body(age,boot,cuff)
	for side in [-1,1]:
		var end="R" if side<0 else "L"
		var held=wp if side<0 or wp in ["ดาบคู่","กรงเล็บ","สนับมือ"] else left
		if held:
			var palm=rest[names.find("hand"+end)]
			joint("grip"+end,"hand"+end,palm)
			tool(palm,held,side,plus)
	return bake()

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
	locks(Vector3.ZERO,.18)
	var base=Vector3(0,crown-.492*face_height,(head[2]+head[3])*.5)
	var fit=Vector3(half_width/.166,face_height/.39,(head[3]-head[2])/.342)
	for i in range(start,verts.size()):
		verts[i]=base+verts[i]*fit
		norms[i]=(norms[i]/fit).normalized()

func dress_body(age,boot,cuff):
	var s=scale_body
	var w=[.168,.166,.202][age]*(.93 if female else 1.0)
	var d=[.153,.138,.161][age]
	var collar=Vector3(0,rest[3].y+.021,.021)
	var belt=Vector3(0,rest[1].y,.037)
	use("spine")
	# Fitted traveller's jacket, crossed piping and the shoulder mantle.
	var top=cloth if gear[1] else cloth.lightened(.17)
	var cape_at=collar-Vector3.BACK*d
	joint("mantle","spine",cape_at)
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
		use("arm"+e,"spine",.32)
		var cap=shoulder+Vector3(.018*k,-.016,.012)
		var r=.082*s+.012
		loft(cap,[[-.062*s,r,r*1.04,0,shade],[-.045*s,r*1.09,r*1.13,0,gold],[-.033*s,r*1.09,r*1.13],[.02,r,r],[.059,r*.78,r*.74],[.082,.014,.014]],top,12)
		use("elbow"+e)
		var a=elbow.lerp(palm,.38)
		var b=elbow.lerp(palm,.66)
		line(a,b,.057*s,cuff,.051*s,12)
		line(a,a-Vector3.UP*.012,.058*s,gold,.059*s,12)
		line(b,b+Vector3.UP*.012,.052*s,gold,.053*s,12)
		use("foot"+e)
		var toe=Vector3(k*absf(foot.x),-.001,.071)
		var length=[.146,.15,.19][age]
		loft(toe,[[0,.078,length],[.024,.083,length*1.012,0,dark],[.036,.083,length,0,leather],[.074,.077,length*.91],[.116,.065,.074,-.067],[.133,.059,.059,-.07]],boot,16)
		use("knee"+e)
		var cuff_at=rest[names.find("knee"+e)].lerp(foot,.57)
		line(cuff_at,foot,.068,boot,.057,12)
		loft(cuff_at,[[-.067,.061,.071],[0,.078,.084],[.017,.079,.084,0,gold],[.028,.068,.075],[.022,.052,.05]],boot,12)
		jewel(cuff_at+Vector3(0,-.011,.086),.027,.041,gold)
