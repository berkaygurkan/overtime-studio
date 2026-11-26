class_name Marka
extends RefCounted
## Overtime markası: kodla üretilmiş simgeler (tools/gen_simge.gd -> brand/). Tepsi, bildirim kartı köşesi, pencere.

const BOYUTLAR := [16, 24, 32, 48, 64, 128, 256]
static var _onb := {}

## brand/simge_<n>.png (yoksa null; çağıran çizmeden geçer).
static func simge(n: int) -> Texture2D:
	if _onb.has(n):
		return _onb[n]
	var yol := "res://brand/simge_%d.png" % n
	var t: Texture2D = null
	if ResourceLoader.exists(yol):
		t = load(yol)
	_onb[n] = t
	return t
