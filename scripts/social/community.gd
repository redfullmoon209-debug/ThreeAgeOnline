extends "res://scripts/streaming/world.gd"

func close_trade(id):
	if not id in trades: return
	var deal=trades[id]
	for uid in deal.users: trades.erase(uid)

func other(p,u):
	return u and u.id in active and u.id!=p.id and u.map==p.map and p.pos.distance_to(u.pos)<8 and u.hp>0

func transferable(p,it):
	return it and not it.lock and not it.id in [p.pet,p.mount]

func by_uid(arr,uid):
	for it in arr:
		if it.uid==uid: return it
	return {}

func exchange(p,op,a,b,revision):
	var deal=trades[p.id]
	var pair=deal.users
	var u=chars[pair[1] if pair[0]==p.id else pair[0]]
	if op=="cancel" or p.hp<=0 or not other(p,u) or not safe(u) or not safe(p):
		close_trade(p.id)
		return "ยกเลิกแล้ว"
	var offer=deal.offers[p.id]
	if revision!=deal.revision:return "รายการเปลี่ยนแล้ว กรุณาตรวจสอบอีกครั้ง"
	if op=="unlock":
		deal.stage=1
		deal.ready.clear()
		deal.review.clear()
		deal.revision=new_id()
		return OK
	if op=="review":
		if deal.stage!=2 or p.id in deal.review:return BAD
		deal.review.append(p.id)
		return OK
	if op in ["offer","money"]:
		if deal.stage!=1:return BAD
		if op=="money":
			if b<0 or b>p.gold: return BAD
			offer.gold=b
		elif a in offer.items: offer.items.erase(a)
		elif transferable(p,by_uid(p.bag,a)) and offer.items.size()<28: offer.items.append(a)
		else: return BAD
		deal.stage=1
		deal.ready.clear()
		deal.revision=new_id()
		return OK
	if deal.stage==2 and not p.id in deal.review:return BAD
	if op!="confirm" or b!=deal.stage or p.id in deal.ready: return "รอยืนยันการค้า"
	deal.ready.append(p.id)
	if deal.ready.size()<2: return OK
	if deal.stage==1: deal.stage=2;deal.ready.clear();return "ตรวจสอบอีกครั้ง"
	var transfer={}
	for id in pair:
		var owner=chars[id]
		var mine=deal.offers[id]
		if owner.gold<mine.gold or owner.bag.size()-mine.items.size()+deal.offers[pair[1-pair.find(id)]].items.size()>capacity(owner):
			close_trade(p.id)
			return BAD
		transfer[id]=[]
		for uid in mine.items:
			var item=by_uid(owner.bag,uid)
			if not transferable(owner,item): close_trade(p.id);return BAD
			transfer[id].append(item)
	for id in pair:
		var buyer=chars[pair[1-pair.find(id)]]
		chars[id].gold-=deal.offers[id].gold
		buyer.gold+=deal.offers[id].gold
		for it in transfer[id]:
			chars[id].bag.erase(it)
			buyer.bag.append(it)
	for id in pair:
		var owner=chars[id]
		var other_id=pair[1-pair.find(id)]
		if not "history" in owner:owner.history=[]
		owner.history.push_front({"time":int(now),"partner":chars[other_id].name,"ref":deal.revision,"sent":deal.offers[id].gold,"received":deal.offers[other_id].gold,"out":transfer[id].duplicate(true),"in":transfer[other_id].duplicate(true)})
		if owner.history.size()>20:owner.history.pop_back()
	close_trade(p.id)
	return "แลกเปลี่ยนแล้ว"

func leave(p,kind):
	var pool=guilds if kind=="guild" else groups
	if not p[kind] in pool: return BAD
	var team=pool[p[kind]]
	if team.members.size()==1 and kind=="guild" and team.bank: return "ถอนของก่อนยุบกิล"
	team.members.erase(p.id)
	if team.members.is_empty(): pool.erase(p[kind])
	elif team.leader==p.id:
		team.leader=team.members[0]
		if kind=="guild": team.rank[team.leader]=4
	if kind=="guild": team.rank.erase(p.id)
	p[kind]=""
	return OK

func guild_level_required():
	return d.quests.side.level+1

func guild_creation_problem(p):
	if p.guild:return "อยู่ในกิลแล้ว"
	if not p.side in [1,2]:return "เลือกเทพหรือมารก่อนสร้างกิล"
	if p.level<guild_level_required():return "สร้างกิลได้เมื่อถึงเวล %d"%guild_level_required()
	if not nearby(p,13):return "ไปหานายทะเบียนกิลที่เมืองหลักก่อน"
	return ""

func social(p,op,a,b,c):
	var u=chars.get(a,{})
	var group=groups.get(p.party,{})
	var guild=guilds.get(p.guild,{})
	if u and u.get("bot",false) and op in ["invite","friend"]:return BAD
	if u and op in ["friend","invite"] and (a in p.get("blocked",[]) or p.id in u.get("blocked",[])):return BAD
	match op:
		"chat":
			a=a.strip_edges().left(160)
			if not a or p.cd.get("chat",0)>now: return BAD
			p.cd.chat=now+.7
			var recipients=[]
			for id in active:
				var q=chars[id]
				if p.id in q.get("blocked",[]) or id in p.get("blocked",[]):continue
				if (b==0 and q.map==p.map) or (b==1 and id in [p.id,c]) or (b==2 and group and q.party==p.party) or (b==3 and guild and q.guild==p.guild) or (b==4 and q.side==p.side and p.side): recipients.append(id)
			chat.append([str(b),p.name,a,recipients])
		"block":
			if not u or u==p:return BAD
			if not "blocked" in p:p.blocked=[]
			if a in p.blocked:p.blocked.erase(a)
			else:p.blocked.append(a)
		"report":
			if not other(p,u) or p.cd.get("report",0)>now:return BAD
			p.cd.report=now+30
			return "บันทึกรายงานผู้เล่น "+u.id+" แล้ว"
		"friend":
			if not other(p,u):return BAD
			if a in p.friends:
				p.friends.erase(a)
				u.friends.erase(p.id)
			else:u.invites.friend=p.id
		"invite":
			if not other(p,u) or not c in ["party","guild","trade","duel"]: return BAD
			if c in ["trade","duel"] and (p.battle>now or u.battle>now):return "กำลังต่อสู้"
			if c=="guild" and (not guild or guild.rank[p.id]<3 or p.side!=u.side): return BAD
			if c=="party" and group and group.leader!=p.id: return BAD
			u.invites[c]=p.id
		"decline": p.invites.erase(a)
		"accept":
			u=chars.get(p.invites.get(a,""),{})
			p.invites.erase(a)
			if not other(p,u) or u.id in p.get("blocked",[]) or p.id in u.get("blocked",[]):return BAD
			if a in ["trade","duel"] and (p.battle>now or u.battle>now):return BAD
			match a:
				"friend":
					if u.id not in p.friends:p.friends.append(u.id)
					if p.id not in u.friends:u.friends.append(p.id)
				"party":
					if group: return BAD
					if not u.party:
						u.party=new_id()
						groups[u.party]={"members":[u.id],"leader":u.id,"mode":0,"turn":0,"xp":0,"level":1}
					group=groups[u.party]
					if group.leader!=u.id or group.members.size()>=8: return BAD
					group.members.append(p.id)
					p.party=u.party
				"guild":
					if guild or not u.guild or u.side!=p.side or guilds[u.guild].rank[u.id]<3: return BAD
					p.guild=u.guild
					guilds[u.guild].members.append(p.id)
					guilds[u.guild].rank[p.id]=1
				"trade":
					if not safe(p) or not safe(u) or u.id in trades or u.id in stalls or p.id in stalls: return BAD
					var deal={"users":[u.id,p.id],"offers":{},"stage":1,"ready":[],"review":[],"revision":new_id()}
					for id in deal.users:
						deal.offers[id]={"items":[],"gold":0}
						trades[id]=deal
						chars[id].move=Vector2.ZERO
				"duel":
					if safe(p) or safe(u) or p.side==u.side: return BAD
					p.duel=u.id
					u.duel=p.id
				_: return BAD
		"leave":
			if a in ["party","guild"]: return leave(p,a)
			return BAD
		"guild":
			var issue=guild_creation_problem(p)
			if issue:return issue
			if a in guilds:return "ชื่อกิลนี้มีผู้ใช้แล้ว"
			if a.strip_edges().length()<2 or a.length()>18:return "กรอกชื่อกิล 2–18 ตัวอักษร"
			p.guild=a
			guilds[a]={"leader":p.id,"members":[p.id],"level":1,"xp":0,"rank":{},"bank":[]}
			guilds[a].rank[p.id]=4
		"donate":
			if not guild or not take(p,find_item(p.bag,"guild"),b): return BAD
			guild.xp+=b
			guild.level=1+int(guild.xp/20.0)
		"store":
			if not guild or not nearby(p,13): return BAD
			if b:
				var it=by_uid(guild.bank,a)
				if guild.rank[p.id]<2 or not it or p.bag.size()>=capacity(p): return BAD
				guild.bank.erase(it)
				p.bag.append(it)
			else:
				var it=by_uid(p.bag,a)
				if not transferable(p,it) or guild.bank.size()>=400: return BAD
				p.bag.erase(it)
				guild.bank.append(it)
		"rank","kick","leader":
			var team=group if c=="party" else guild
			if not team or team.leader!=p.id or a==p.id or not a in team.members or not c in ["party","guild"]: return BAD
			if op=="kick": return leave(u,c)
			if op=="rank" and c=="guild": team.rank[a]=clampi(b,1,3)
			if op=="leader":
				team.leader=a
				if c=="guild": team.rank[a]=4;team.rank[p.id]=3
		"share":
			if not group or group.leader!=p.id: return BAD
			group.mode=clampi(b,0,2)
		"stall":
			if not safe(p) or b<=0 or b>100000000 or not transferable(p,by_uid(p.bag,a)): return BAD
			stalls[p.id]={"uid":a,"price":b}
		"close": stalls.erase(p.id)
		"purchase":
			if not other(p,u) or not safe(p) or not safe(u) or not a in stalls: return BAD
			var sale=stalls[a]
			var it=by_uid(u.bag,c)
			if sale.uid!=c or sale.price!=b or b>p.gold or p.bag.size()>=capacity(p) or not transferable(u,it): return BAD
			p.gold-=b
			u.gold+=b
			u.bag.erase(it)
			p.bag.append(it)
			stalls.erase(a)
		_: return BAD
	return OK
