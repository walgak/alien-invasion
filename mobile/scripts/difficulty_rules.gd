extends RefCounted
## Normal preserves the existing tuning. Values scale independent pressure axes.
const ORDER := ["extreme_easy","easy","normal","hard","extreme"]
const PROFILES := {
	"extreme_easy":{"name":"Easy with Hints","aliens":0.78,"shots":0.70,"rocks":0.75,"boss":0.72,"drops":1.35,"shield":1.60},
	"easy":{"name":"Easy","aliens":0.78,"shots":0.70,"rocks":0.75,"boss":0.72,"drops":1.35,"shield":1.60},
	"normal":{"name":"Normal","aliens":1.0,"shots":1.0,"rocks":1.0,"boss":1.0,"drops":1.0,"shield":1.0},
	"hard":{"name":"Hard","aliens":1.22,"shots":1.30,"rocks":1.20,"boss":1.30,"drops":0.82,"shield":0.65},
	"extreme":{"name":"Extreme","aliens":1.48,"shots":1.70,"rocks":1.45,"boss":1.65,"drops":0.65,"shield":0.40}
}
const LOSS_LINES := [
	"A bold route. Space had other plans.",
	"Space remains undefeated. Rematch?",
	"That looked almost intentional. One more flight?",
	"Your next attempt has a very low bar to clear.",
	"The aliens would like to thank you for the opening."
]
static func profile(key: String) -> Dictionary:
	return PROFILES.get(key,PROFILES.normal)
static func label(key: String) -> String:
	return str(profile(key).name)
static func rank(key: String) -> int:
	return maxi(0,ORDER.find(key)-1)
static func response(old: String, next: String) -> String:
	if old != next and rank(old)==rank(next): return "Same gentle skies. "+("Your co-pilot has a few pointers." if next=="extreme_easy" else "Flying without the commentary. Bold.")
	if rank(next)>rank(old): return "Turning it up? Confidence has entered the cockpit."
	if rank(next)<rank(old): return "A tactical adjustment. We shall tell the aliens nothing."
	return "Same challenge. Fresh excuse."
