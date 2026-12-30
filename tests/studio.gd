extends SceneTree
var ws=WebSocketPeer.new()
var sent=false
var phase=0
var clock=0
var catalog=preload("res://scripts/core/catalog.gd")
func _initialize():
	catalog.load_all()
	clock=Time.get_ticks_msec()
	ws.inbound_buffer_size=2097152
	ws.connect_to_url("ws://127.0.0.1:"+OS.get_environment("PORT")+"/realm")

func _process(_dt):
	ws.poll()
	if Time.get_ticks_msec()-clock>17000 or ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		printerr("control timeout at ",phase)
		quit(1)
		return false
	if not sent and ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({"op":"register","name":"client","password":OS.get_environment("TEST_PASS")}))
		sent=true
	while ws.get_available_packet_count():
		var packet=Marshalls.base64_to_variant(ws.get_packet().get_string_from_utf8(),false)
		if "lobby" in packet:
			ws.send_text(JSON.stringify({"op":"create","session":packet.session,"seq":1,"a":"สายลม","look":[0,1,2,0,0]}))
			ws.send_text(JSON.stringify({"op":"move","session":packet.session,"seq":2,"x":0,"z":0,"b":233}))
			continue
		if "tuning" in packet:catalog.tune(packet.tuning)
		var p=packet.chars[packet.id]
		if phase==0 and packet.get("echo",0)==233 and catalog.db.items.hp.price==15 and p.gold==2200:
			print("ENTERED")
			phase=1
		elif phase==1 and catalog.db.items.hp.price==23 and catalog.db.monsters.m00_0.hp==140 and p.gold==2219:
			print("UPDATED")
			phase=2
		elif phase==2 and catalog.db.items.hp.price==15 and catalog.db.monsters.m00_0.hp==100 and p.gold==2219:
			print("REVERTED")
			quit()
	return false
