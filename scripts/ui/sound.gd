extends Node
const FILE="user://sound.cfg"
var levels=[65,25,70]
var players=[]

# Short original, locally generated sounds. Reuse the two streams across scenes.
func _ready():
	var cfg=ConfigFile.new()
	if cfg.load(FILE)==OK:levels=cfg.get_value("audio","levels",levels)
	for music in [true,false]:
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=12000
		var data=PackedByteArray()
		var count=144000 if music else 960
		data.resize(count*2)
		var melody=[220.,329.63,440.,0.,293.66,246.94,220.,0.]
		for i in count:
			var f=melody[floori(i/18000.)] if music else 720.
			var t=(i%18000)/12000.
			var envelope=sin(PI*t/1.5)*exp(-2*t) if music else sin(PI*t/.08)*exp(-48*t)
			data.encode_s16(i*2,int(5600*envelope*(sin(TAU*t*f)+.32*sin(TAU*t*f*2))))
		stream.data=data
		if music:
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_end=count
		var player=AudioStreamPlayer.new()
		player.stream=stream
		add_child(player)
		players.append(player)
	update_volume()

func cue():
	if levels[0] and levels[1] and not players[0].playing:players[0].play()
	if levels[0] and levels[2]:players[1].play()

func update_volume():
	for i in 2:
		players[i].volume_db=linear_to_db(maxf(.00001,levels[0]*levels[1+i]/10000.))

func change(index,v):
	levels[index]=v
	update_volume()
	var cfg=ConfigFile.new()
	cfg.set_value("audio","levels",levels)
	cfg.save(FILE)
