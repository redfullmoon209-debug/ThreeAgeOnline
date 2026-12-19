extends RefCounted
# Quality affects rendering only. Keep text/UI at native resolution and leave
# the server tick, input, collision, attack timings and save data untouched.
const FILE="user://graphics.cfg"
const LABELS=["อัตโนมัติ","ต่ำ","กลาง","สูง"]
const CAPS=[30,60,120,0]
const SCALES=[.62,.80,1.0]
const RADIUS=[32.,48.,72.]
var mode=0
var cap=60
var compact_tracker=false
var bindings={}
var tier=1
var elapsed=0.
var frames=0
var slow=0
var fast=0
var hold=0.
var scale_3d=1.

func load_choices():
	var cfg=ConfigFile.new()
	if cfg.load(FILE)!=OK:return
	compact_tracker=cfg.get_value("ui","tracker",false)
	bindings=cfg.get_value("ui","keys",{})
	var m=cfg.get_value("display","quality",0)
	var fps=cfg.get_value("display","cap",60)
	if m in [0,1,2,3]:mode=int(m)
	if fps in CAPS:cap=int(fps)
	tier=1 if not mode else mode-1

func choose(value,limit):
	if value not in [0,1,2,3] or limit not in CAPS:return false
	if value!=mode:tier=1 if not value else value-1
	mode=value
	cap=limit
	reset()
	return save_choices()

func save_choices():
	var cfg=ConfigFile.new()
	cfg.set_value("ui","tracker",compact_tracker)
	cfg.set_value("ui","keys",bindings)
	cfg.set_value("display","quality",mode)
	cfg.set_value("display","cap",cap)
	return cfg.save(FILE)==OK

func reset():
	frames=0
	elapsed=0.
	slow=0
	fast=0
	hold=1.

func apply(view,terrain):
	Engine.max_fps=cap
	scale_3d=SCALES[tier]
	if view.scaling_3d_scale!=scale_3d:view.scaling_3d_scale=scale_3d
	terrain.detail_radius=RADIUS[tier]
	terrain.budget_usec=[1000,1600,2300][tier]
	var flakes=[90,175,280][tier]
	if terrain.snow.amount!=flakes:terrain.snow.amount=flakes

# Require sustained load to change tier. Recovery is slower than dropping
# resolution so alternating expensive/cheap frames won't cause constant resizes.
func sample(dt):
	if mode or dt<=0.:return false
	if dt>.5:
		reset()
		return false
	if hold>0:
		hold-=dt
		return false
	elapsed+=dt
	frames+=1
	if elapsed<1.:return false
	var fps=frames/elapsed
	frames=0
	elapsed=0.
	var goal=30. if cap==30 else 60.
	slow=slow+1 if fps<goal*.78 else 0
	fast=fast+1 if fps>goal*.94 else 0
	if slow>=2 and tier>0:
		tier-=1
	elif fast>=9 and tier<2:
		tier+=1
	else:return false
	reset()
	hold=4.
	return true
