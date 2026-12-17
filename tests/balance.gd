extends SceneTree
var g=preload("res://scripts/core/game.gd").new()
var d=g.d
var failures=[]
func check(condition,reason):
	if not condition:failures.append(reason)
func _init():
	seed(6888)
	g.populate()
	var p=g.chars[g.create("test","ยอดยุทธ์",[1,0,1,0,1])]
	var u=g.chars[g.create("rival","คู่ต่อสู้",[0,0,1,0,1])]
	g.active={p.id:true,u.id:true}
	var csv=FileAccess.open("res://docs/balance.csv",FileAccess.WRITE)
	csv.store_csv_line(["level","job","setup","hp","atk_min","atk_max","def_min","def_max","hit_precrit","peak_300","dps","ttk","survive_s","minutes_per_level","gross_hour","potions_hour_cost","pvp_hit","pvp_hits_to_kill"])
	var rows=0
	for lv in [1,15,30,45,60,75,90,100]:
		var t
		for a in d.monsters.values():
			if a.rank==1 and (not t or abs(a.level-lv)<abs(t.level-lv)):t=a
		for job in ([0] if lv<15 else range(1,5) if lv<60 else range(5,13)):
			for mode in ["bare","shop","shop3","shop6","rare","rare7","rare9","pve","pvp"]:
				var plus={"shop3":3,"shop6":6,"rare7":7,"rare9":9,"pve":10,"pvp":10}.get(mode,0)
				for player in [p,u]:
					player.level=lv
					player.job=job
					player.stats.fill(0)
					player.stats[3 if d.classes[job].magic else 0]=g.points(player)
					player.growth=1500 if plus==10 else 0
					if mode=="bare":player.gear.clear()
					else:g.outfit(player,not mode.begins_with("shop"),plus,1 if mode=="pve" else 2 if mode=="pvp" else 0)
					g.refill(player)
				var opponent=g.mobs[t.id+"_0"]
				var skill=g.normal(p)
				var stat=g.stats(p)
				var score=g.calculate(p,opponent,skill,false)
				var total=0
				var peak=0
				for i in 300:
					var value=g.calculate(p,opponent,skill).amount
					total+=value
					peak=max(peak,value)
				var dps=total*stat.speed/300.0
				var ttk=t.hp/max(1,dps)
				var incoming=t.atk*stat.reduce/(1+(stat.dlo+stat.dhi)*.5/(140*t.level*t.level))
				var survive=stat.hp*t.interval/incoming
				var rate=3600.0/(ttk+2.5)
				var income=rate*(t.gold[0]+t.gold[1])*.5
				var cost=rate*ttk/survive/.38*d.items.hp.price
				var xp=t.exp*clampf(1-(lv-t.level-4)*.13,.05,1)
				var minutes=d.exp_curve[lv]*60/(rate*xp)
				var duel=g.calculate(p,u,skill,false).amount
				csv.store_csv_line(PackedStringArray([lv,d.classes[job].name,mode,stat.hp,stat.lo,stat.hi,stat.dlo,stat.dhi,score.amount,peak,roundi(dps),snapped(ttk,.01),snapped(survive,.01),snapped(minutes,.01),int(income),int(cost),duel,ceili(u.hp/float(duel))]))
				if plus==10: check(duel*3<u.hp,"duel %d"%job)
				if lv==100 and mode=="pve": print(job," damage ",score.amount," pvp ",duel," HP ",u.hp)
				rows+=1
	csv.close()
	var trials=FileAccess.open("res://docs/drop_sample.csv",FileAccess.WRITE)
	trials.store_csv_line(["id","rolls","item_stacks","rare_stacks"])
	for k in d.drop_tables:
		var n=0
		var rare=0
		for i in 1000:
			for pair in g.roll_drop(k,d.spawn_points[k].map):
				n+=1
				if d.items[pair[0]].get("rare",false):rare+=1
		trials.store_csv_line(PackedStringArray([k,1000,n,rare]))
	trials.close()
	for t in d.monsters.values():
		if t.level<=14:check(t.aggro==0,"starter aggro")
	for rank in range(3):
		var prev=0
		for t in d.monsters.values():
			if t.rank!=rank:continue
			var pressure=t.atk/(t.interval*t.level*t.level)
			check(pressure>=prev-.1,"pressure "+t.id)
			prev=pressure
	print(rows," builds, 107000 drop rolls. Errors ",failures)
	quit(0 if not failures else 1)
