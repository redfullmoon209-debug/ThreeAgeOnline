extends RefCounted
const KEY="cross.threeage.sandbox.v2"
const LIMIT=8388608

static func encode(state):
	var data=var_to_bytes(state)
	if data.size()>LIMIT:return ""
	return Marshalls.raw_to_base64(data.compress(FileAccess.COMPRESSION_DEFLATE))

static func decode(value):
	if not value is String or not value or value.length()>LIMIT:return {}
	var compressed=Marshalls.base64_to_raw(value)
	if compressed.is_empty():return {}
	var raw=compressed.decompress_dynamic(LIMIT,FileAccess.COMPRESSION_DEFLATE)
	if not raw:return {}
	var result=bytes_to_var(raw)
	if not result is Dictionary:return {}
	for key in ["chars","mobs","loot","groups","guilds","fort"]:
		if not result.get(key) is Dictionary:return {}
	return result

static func write(state):
	var value=encode(state)
	if not value:return false
	# Only base64 bytes are interpolated. No user-entered strings or account credentials.
	var js="(()=>{try {localStorage.setItem('%s','%s');return localStorage.getItem('%s')} catch(e){return null}})()"%[KEY,value,KEY]
	return JavaScriptBridge.eval(js,true)==value

static func read():
	var js="(()=>{try{return localStorage.getItem('%s')}catch(e){return null}})()"%KEY
	return decode(JavaScriptBridge.eval(js,true))
