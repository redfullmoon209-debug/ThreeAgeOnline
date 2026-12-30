extends SceneTree
var g=preload("res://scripts/core/game.gd").new()
var wire=StreamPeerTCP.new()
var sessions={}
const Catalog=preload("res://scripts/core/catalog.gd")
var profile=[]
var synced={}
func tune(rows):
	profile=Catalog.normalize(rows)
	Catalog.tune(profile)
	synced.clear()

func apply_control(cmd):
	if not cmd:return ""
	if "rows" in cmd:
		tune(cmd.rows)
		for t in g.mobs.values():
			if not t.has("base") or t.has("owner"):continue
			var model=g.d.monsters.get(t.base,g.d.bosses.get(t.base))
			if not model:continue
			t.defense=model.defense
			if model.hp!=t.maxhp:
				t.hp=clampi(ceili(float(t.hp)*model.hp/maxi(1,t.maxhp)),0,model.hp)
				t.maxhp=model.hp
		dirty=true
		return ""
	for acc in sessions:
		var p=g.chars[sessions[acc]]
		if p.name!=cmd.target:continue
		if p.id in g.trades or p.id in g.stalls or p.map==8 or p.hp<=0:return "ตัวละครยังไม่พร้อม กรุณาออกจากการค้า ลานวอ หรือเกิดใหม่ก่อน"
		if cmd.action=="heal":g.refill(p)
		elif cmd.action=="gold" and cmd.amount>=1 and cmd.amount<=1000000:p.gold+=int(cmd.amount)
		else:return "ปฏิเสธคำสั่ง"
		dirty=true
		messages[acc]="ได้รับการช่วยเหลือจากผู้ดูแล"
		return ""
	return "ไม่พบชื่อตัวละครออนไลน์"

var last_save=0.0
var last_tick=0
var sent_key=false
var buffer=""
var audit=[]
var packets={}
var dirty=false
var messages={}
var acks={}
var echoes={}
var last_move={}

func _init():
	wire.connect_to_host("127.0.0.1",int(OS.get_environment("BRIDGE_PORT")))
	last_tick=Time.get_ticks_msec()

func _process(_delta):
	wire.poll()
	if wire.get_status() in [StreamPeerTCP.STATUS_NONE,StreamPeerTCP.STATUS_ERROR]: return true
	if wire.get_status()!=StreamPeerTCP.STATUS_CONNECTED:return false
	if not sent_key:
		wire.set_no_delay(true)
		wire.put_data((OS.get_environment("BRIDGE_KEY")+"\n").to_utf8_buffer())
		sent_key=true
	var n=wire.get_available_bytes()
	if n:
		buffer+=wire.get_string(n)
		while buffer.contains("\n"):
			var split=buffer.find("\n")
			var msg=JSON.parse_string(buffer.left(split))
			buffer=buffer.substr(split+1)
			if "load" in msg:
				tune(msg.rows)
				if msg.load: g.restore(Marshalls.base64_to_variant(msg.load,false))
				else: g.populate()
				g.start_league()
			else: run_batch(msg.batch,msg.control)
	OS.delay_msec(2)
	return false

func packet(obj): return Marshalls.variant_to_base64(obj,false)

func input_command(acc,x):
	var op=x.op
	if op=="gm":return
	var a=x.get("a","")
	var uid=sessions.get(acc,"")
	if op=="disconnect":
		synced.erase(acc)
		if uid:
			g.close_trade(uid)
			g.stalls.erase(uid)
			g.active.erase(uid)
			last_move.erase(uid)
			g.chars[uid].move=Vector2.ZERO
			g.chars[uid].attack=false
			sessions.erase(acc)
			dirty=true
		return
	if op=="lobby":
		var lobby={}
		for p in g.chars.values():
			if p.account==acc:lobby[p.id]=p
		packets[acc]=packet({"lobby":lobby,"session":x.session})
		return
	if not uid:
		if op=="create":
			uid=g.create(acc,a,preload("res://scripts/core/catalog.gd").normalize(x.look))
			if not uid:
				packets[acc]=packet({"error":"ชื่อนี้ซ้ำหรือช่องเต็ม"})
				return
			g.chars[uid].auto={"hp":g.d.balance.autoHP,"mp":g.d.balance.autoMP}
			dirty=true
		elif op=="enter" and a in g.chars and g.chars[a].account==acc: uid=a
		else:return
		sessions[acc]=uid
		g.active[uid]=true
		last_move[uid]=g.now
		audit.append([acc,op,uid])
		return
	var p=g.chars[uid]
	if op=="move":
		if "b" in x:echoes[acc]=int(x.b)
		if uid in g.trades:return
		p.move=Vector2(x.x,x.z).limit_length()
		last_move[uid]=g.now
		return
	var msg=g.command(p,op,a,int(x.get("b",0)),x.get("c",""))
	if msg!=g.OK:messages[acc]=msg
	acks[acc]=true
	if op=="league" and a=="board":return
	if op not in ["target","walk","attack","skill","combo","dash"]:
		if msg=="แลกเปลี่ยนแล้ว":audit.append([acc,"trade",JSON.stringify(p.history[0])])
		audit.append([acc,op,msg])
		dirty=true

func view(p):
	var users={p.id:p}
	var on={p.id:true}
	var monsters={}
	var items={}
	var groups={}
	var guilds={}
	var trades={}
	var stalls={}
	if p.party: groups[p.party]=g.groups[p.party]
	if p.guild: guilds[p.guild]=g.guilds[p.guild]
	if p.id in g.trades: trades[p.id]=g.trades[p.id]
	for id in g.active:
		if id==p.id:continue
		var u=g.chars[id]
		if u.get("bot",false) and (u.map!=p.map or p.pos.distance_to(u.pos)>42):continue
		if (u.map!=p.map or p.pos.distance_to(u.pos)>48) and not g.allies(p,u):continue
		var public_data={}
		for k in ["practice","practice_at","bot","camp","shield_until","place","title_week","name","id","look","job","side","level","growth","hp","pos","map","party","guild","buff","walk","anim","anim_end","anim_start","anim_target","anim_hit","anim_hits","hit_at","mount","pet","target","gear"]:
			if k in u: public_data[k]=u[k]
		var stats=g.stats(u)
		public_data.maxhp=stats.hp
		public_data.maxmp=stats.mp
		public_data.mp=u.mp
		public_data.form=g.age(u)
		public_data.bag=[]
		if id in g.stalls:
			stalls[id]=g.stalls[id]
			public_data.bag.append(g.by_uid(u.bag,g.stalls[id].uid))
		if p.id in trades and id in trades[p.id].users:
			for key in trades[p.id].offers[id].items: public_data.bag.append(g.by_uid(u.bag,key))
		users[id]=public_data
		on[id]=true
	if p.id in g.stalls:stalls[p.id]=g.stalls[p.id]
	for t in g.around(p.map,p.pos,46 if p.map==0 else 43):monsters[t.id]=t
	for x in g.loot.values():
		if x.map==p.map and p.id in x.owners:items[x.id]=x
	var chat=g.chat.filter(func(x):return x[0]=="system" or p.id in x[3])
	var fx=g.events.filter(func(x):return x[1] in users or x[1] in monsters)
	var board=g.board_reply.get(p.id,{})
	g.board_reply.erase(p.id)
	var war={"results":g.league.results,"holder":g.league.get("holder",""),"day":g.league.day}
	var response={"board":board,"war":war,"chars":users,"id":p.id,"active":on,"mobs":monsters,"loot":items,"groups":groups,"guilds":guilds,"trades":trades,"stalls":stalls,"events":fx,"chat":chat,"now":g.now,"fort":g.fort,"msg":messages.get(p.account,""),"ack":p.account in acks}
	if not synced.has(p.account):
		response["tuning"]=profile
		synced[p.account]=true
	if p.account in echoes:response["echo"]=echoes[p.account]
	return packet(response)

func run_batch(batch,control):
	packets.clear()
	audit.clear()
	messages.clear()
	acks.clear()
	echoes.clear()
	for row in batch:input_command(row[0],row[1])
	var error=apply_control(control)
	for uid in g.active:
		if g.chars[uid].get("bot",false):continue
		if g.now-last_move.get(uid,0)>.4: g.chars[uid].move=Vector2.ZERO
	var delta=clampf((Time.get_ticks_msec()-last_tick)*.001,0,.3)
	last_tick=Time.get_ticks_msec()
	g.now=Time.get_unix_time_from_system()-delta
	while delta>.00001:
		g.tick(min(delta,.05))
		delta-=.05
	for acc in sessions:packets[acc]=view(g.chars[sessions[acc]])
	g.events.clear()
	var state=""
	if dirty or g.now-last_save>=(4 if sessions else 30):
		state=packet(g.save_state())
		dirty=false
		last_save=g.now
	wire.put_data((JSON.stringify({"error":error,"packets":packets,"audit":audit,"data":state})+"\n").to_utf8_buffer())
