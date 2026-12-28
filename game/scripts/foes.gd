class_name Foes
## Noonday's eight kinds, by name. Each is a Clockman with its own body, numbers and tricks (scripts/foe_<kind>.gd).
const ALL := ["clockman", "glazier", "bulwark", "lineman", "fuseman", "ticker", "stoker", "foreman"]

static func make(kind: String) -> Clockman:
	return Clockman.new() if kind == "clockman" else load("res://scripts/foe_%s.gd" % kind).new()
