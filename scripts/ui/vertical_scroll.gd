extends Node
# A list owns a gesture from its starting point, even if the finger leaves
# the panel. Listen before GUI dispatch so a button cannot swallow the drag.
const SLOP=10.0
const PAGE_SWIPE=36.0
const HOLD_TO_MOVE_MS=560
signal swipe_started
var box:ScrollContainer
var region:Control
var page_index=0
var page_count=0
var change_page:Callable
var draggable=false
var tracking=false
var scrolling=false
var origin:Vector2
var last:Vector2
var started=0

func watch(list:ScrollContainer):
	box=list
	region=list
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.add_child(self)

func pages(area:Control,index:int,count:int,change:Callable,drag_items=false):
	region=area
	region.mouse_filter=Control.MOUSE_FILTER_IGNORE
	page_index=index
	page_count=count
	change_page=change
	draggable=drag_items
	region.add_child(self)

func move_page(direction:int):
	var next=clampi(page_index+direction,0,page_count-1)
	if next!=page_index and change_page.is_valid():change_page.call(next)

func inside(point:Vector2):
	return region.is_visible_in_tree() and Rect2(Vector2.ZERO,region.size).has_point(point)

func _input(event):
	if not (event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventPanGesture):return
	if event is InputEventMouseMotion and not tracking:return
	var pos=region.get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventPanGesture or (event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]):
		if not inside(pos):return
		var step=0.0
		if event is InputEventPanGesture:
			step=event.delta.y*36.0
		elif event.pressed:
			step=(72.0 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -72.0)*event.factor
		get_viewport().set_input_as_handled()
		if box:box.scroll_vertical+=roundi(step)
		elif step:move_page(signi(roundi(step)))
		return
	# Godot sends a mouse event first for the primary touch. Leave real mouse
	# drag, secondary touches and the scrollbar thumb to their usual handlers.
	if event.device!=InputEvent.DEVICE_ID_EMULATION:return
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		if event.pressed:
			tracking=false
			scrolling=false
			if not inside(pos):return
			if box:
				var bar=box.get_v_scroll_bar()
				if not bar.visible or bar.get_global_rect().has_point(event.position):return
			tracking=true
			origin=pos
			last=pos
			started=Time.get_ticks_msec()
			return
	if not tracking:return
	var delta=origin-pos
	if not scrolling and delta.length()>=SLOP:
		# A held item may still be dragged vertically. A full swipe in the
		# first frame is a page gesture, even on a slow phone.
		var held=draggable and Time.get_ticks_msec()-started>=HOLD_TO_MOVE_MS and delta.length()<PAGE_SWIPE
		if absf(delta.x)>absf(delta.y) or held:
			tracking=false
			return
		scrolling=true
		swipe_started.emit()
		# Cancel all pending button clicks, including a swipe that returns
		# to its starting row or runs into the end of the list.
		var content=region if box else region.get_parent()
		content.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
	if scrolling and box:
		box.scroll_vertical+=roundi(last.y-pos.y)
		last=pos
	if event is InputEventMouseMotion:
		if scrolling or draggable:get_viewport().set_input_as_handled()
		return
	# Leave the release to Godot to clear mouse capture and normal tap state.
	tracking=false
	if scrolling:
		scrolling=false
		var content=region if box else region.get_parent()
		content.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		if not box and absf(delta.y)>=PAGE_SWIPE:move_page.call_deferred(signi(roundi(delta.y)))

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		tracking=false
		scrolling=false
