extends SceneTree
var peers=[]
var sessions=["",""]
var sequence=[0,0]
var last_packet=["",""]
var seen=[{},{}]
var until
var failure=false
var league_reply={}
func _initialize(): test.call_deferred()
func fail(reason):
	printerr("FAILED ",reason)
	failure=true
	quit(1)
func pump(delay=.35):
	var end=Time.get_ticks_msec()+delay*1000
	while Time.get_ticks_msec()<end:
		for i in peers.size():
			var ws=peers[i]
			ws.poll()
			if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
				fail("closed "+ws.get_close_reason())
				return
			while ws.get_available_packet_count():
				var state=Marshalls.base64_to_variant(ws.get_packet().get_string_from_utf8(),false)
				if "lobby" in state:sessions[i]=state.session
				if "error" in state:fail(state.error);return
				if state.get("board",{}):league_reply=state.board
				seen[i]=state
		await create_timer(.015).timeout
func send(i,data):
	if sessions[i]:
		sequence[i]+=1
		data.session=sessions[i]
		data.seq=sequence[i]
	last_packet[i]=JSON.stringify(data)
	peers[i].send_text(last_packet[i])
func me(i):return seen[i].chars[seen[i].id]
func expect_state(ready,reason):
	var limit=Time.get_ticks_msec()+3500
	while not ready.call():
		if failure:return false
		if Time.get_ticks_msec()>limit:
			fail(reason)
			return false
		await pump(.08)
	return true

func test():
	var restart=OS.get_environment("RECONNECT")=="1"
	for i in 2:
		var ws=WebSocketPeer.new()
		ws.inbound_buffer_size=2097152
		peers.append(ws)
		var port=OS.get_environment("PORT")
		var ca=OS.get_environment("DEX_TEST_CA")
		if ca:
			var cert=X509Certificate.new()
			if cert.load(ca)!=OK:return fail("test authority")
			ws.handshake_headers=PackedStringArray(["Origin: https://127.0.0.1:"+port])
			if ws.connect_to_url("wss://127.0.0.1:"+port+"/realm",TLSOptions.client(cert,"localhost"))!=OK:return fail("TLS connect")
		else:
			ws.connect_to_url("ws://127.0.0.1:"+port)
	if not await expect_state(func():return peers.all(func(ws):return ws.get_ready_state()==WebSocketPeer.STATE_OPEN),"connect"):return
	for i in 2:send(i,{"op":"login" if restart else "register","name":"tester"+str(i),"password":OS.get_environment("TEST_PASS")})
	if not await expect_state(func():return seen.all(func(v):return v.has("lobby")),"auth"):return
	for i in 2:
		if not seen[i].has("lobby"):return fail("auth")
		if restart: send(i,{"op":"enter","a":seen[i].lobby.keys()[0]})
		else: send(i,{"op":"create","a":["เทียน","หลง"][i],"look":[i,1,2,0,0,3] if i else [i,1,2,0,0]})
	# The first world tick may arrive later than the lobby on a busy CPU.
	# Require both complete views before inspecting either player's state.
	if not await expect_state(func():return seen.all(func(v):return v.get("active",{}).size()==2),"visibility"):return
	send(0,{"op":"league","a":"board","b":0})
	if not await expect_state(func():return not league_reply.is_empty(),"league reply"):return
	if league_reply.get("total",0)!=101 or league_reply.rows.size()!=100 or league_reply.bots!=99:return fail("online ranks")
	if restart:
		peers[0].send_text(JSON.stringify({"op":"chat","session":"stale","seq":sequence[0]+1,"a":"expired"}))
		await pump(.25)
		if me(0).gold!=2150 or me(1).gold!=2250 or not me(1).party:return fail("restore")
		print("PASS restart and persisted gold + party")
		quit()
		return
	send(0,{"op":"gm","a":"gold","b":50000})
	send(0,{"op":"move","x":50,"z":0})
	send(1,{"op":"warp","b":7})
	await pump()
	if me(0).gold!=2200 or me(0).pos!=Vector2(0,20) or me(1).map!=0:return fail("authority")
	send(0,{"op":"move","x":1,"z":0})
	await pump(.65)
	if me(0).pos.x<=0 or me(0).pos.x>3.3:return fail("speed")
	send(0,{"op":"move","x":0,"z":0})
	await pump(.2)
	for kind in ["party","trade"]:
		send(0,{"op":"invite","a":seen[1].id,"c":kind})
		if not await expect_state(func():return me(1).invites.get(kind)==seen[0].id,"invite "+kind):return
		send(1,{"op":"accept","a":kind})
		if kind=="party":
			if not await expect_state(func():return me(1).party!="" and me(0).party==me(1).party,"party acceptance"):return
		elif not await expect_state(func():return seen.all(func(v):return v.trades.has(v.id)),"trade acceptance"):return
	if not me(1).party or not seen[1].trades:return fail("invite")
	send(0,{"op":"money","b":50,"c":seen[0].trades[seen[0].id].revision})
	if not await expect_state(func():return seen.all(func(v):return v.trades.has(v.id) and v.trades[v.id].offers[seen[0].id].gold==50),"trade offer"):return
	var rev=seen[0].trades[seen[0].id].revision
	for stage in [1,2]:
		if stage==2:
			for i in 2:send(i,{"op":"review","c":rev})
			if not await expect_state(func():return seen.all(func(v):return v.trades.has(v.id) and v.trades[v.id].review.size()==2),"trade review"):return
			if me(0).gold!=2200:return fail("premature transfer")
		for i in 2:send(i,{"op":"confirm","b":stage,"c":rev})
		if stage==2:peers[1].send_text(last_packet[1])
		if stage==1:
			if not await expect_state(func():return seen.all(func(v):return v.trades.has(v.id) and v.trades[v.id].stage==2),"trade review stage"):return
		elif not await expect_state(func():return seen.all(func(v):return v.trades.is_empty()),"trade completion"):return
	if me(0).gold!=2150 or me(1).gold!=2250:return fail("transaction")
	send(1,{"op":"chat","a":"สวัสดี","b":2})
	for attempt in 12:
		await pump(.12)
		if seen[0].chat:break
	if not seen[0].chat:return fail("chat")
	print("PASS two WebSockets • sign-up, authority, movement, party, trade and chat")
	for ws in peers: ws.close()
	quit()
