extends RefCounted
## Texts in two languages (data/texts.json) and number formats.

static var _all := {}
static var lang := 0   # 0 English, 1 German


static func setup(code: String) -> void:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/texts.json"))
	lang = 1 if (code if code != "" else OS.get_locale_language()) == "de" else 0


static func t(key: String, args: Array = []) -> String:
	if not _all.has(key):
		return key
	var s: String = _all[key][lang]
	return s if args.is_empty() else s % args.map(func(a): return str(a))


static func num(n: float) -> String:
	n = floorf(n + 0.000001)
	if n < 10000:
		var s := str(int(n))
		return s if s.length() < 4 else s.left(-3) + (",.")[lang] + s.right(3)
	var units: Array = [["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp"], [" Tsd.", " Mio.", " Mrd.", " Bio.", " Brd.", " Trill.", " Trd.", " Quad."]][lang]
	var i := -1
	while n >= 1000 and i < units.size() - 1:
		n /= 1000.0
		i += 1
	return (point("%.1f" % (floorf(n * 10) / 10)) if n < 100 else str(int(n))) + units[i]


static func small(n: float) -> String:
	return point("%.2f" % n) if n < 1 else point("%.1f" % n) if n < 10 else num(n)


static func point(s: String) -> String:
	return s.replace(".", ",") if lang == 1 else s


static func clock(x: float) -> String:
	var s := maxi(0, ceili(x))
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]


static func span(x: float) -> String:
	return "%d h" % int(x / 3600) if x >= 3600 else "%d min" % maxi(1, int(x / 60))


static func goods_list(d: Dictionary) -> String:
	return ", ".join(d.keys().map(func(g): return num(ceilf(d[g])) + " " + t(g)))
