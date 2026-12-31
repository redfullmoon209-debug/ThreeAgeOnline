extends SceneTree
const Wear=preload("res://scripts/character/cross_wear.gd")

func _initialize():
	var trace=[]
	for fps in [30,60,120]:
		var driver=Wear.new()
		var sample=[]
		for i in 4*fps:
			driver.secondary(1./fps,1. if i<fps else 0.,.7 if i<fps/2 else 0.,0.)
			if (i+1)%(fps/10)==0:sample.append(driver.deflection)
			if not driver.deflection.is_finite() or driver.deflection.length()>.44:
				quit(1);return
		if sample[10].length()<.05 or sample.back().length()>.0001:
			quit(1);return
		if trace:
			for i in sample.size():
				if sample[i].distance_to(trace[i])>.001:
					quit(1);return
		trace=sample
		print("PASS hair and sleeve inertia ",fps,"Hz after stop ",sample[10]," still ",sample.back())
	quit(0)
