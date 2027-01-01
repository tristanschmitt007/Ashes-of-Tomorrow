extends RefCounted
## The tide, worked out from the clock alone, so that a table can be printed for it and every test gets the same sea.
## Twice a day and a little later each day (745 minutes from high water to high water), higher and lower about new and full moon.
## Heights are metres over the lowest bank of the flats; the town lies at about 2.4.
const PERIOD := 745.0                   # minutes from one high water to the next
const MOON := 21263.0                   # 14.77 days: from spring tide to spring tide
const FIRST := 250.0                    # the first high water, minutes after the start of day 1
const MEAN := 0.82
const WIDE := 0.86                      # half the way between low and high, on average
const MORE := 0.20                      # and how much the moon makes of it
const WADE := 0.42                      # metres: deeper than this nobody walks

static func half(time: float) -> float: return WIDE + MORE * cos(TAU * (time - 2880.0) / MOON)

static func level(time: float) -> float:
	return MEAN + half(time) * cos(TAU * (time - FIRST) / PERIOD)

static func rising(time: float) -> bool: return fposmod(time - FIRST, PERIOD) > PERIOD * 0.5

static func next_high(time: float) -> int: return int(ceil(FIRST + PERIOD * ceil((time - FIRST) / PERIOD)))
static func next_low(time: float) -> int: return int(ceil(FIRST + PERIOD * 0.5 + PERIOD * ceil((time - FIRST - PERIOD * 0.5) / PERIOD)))

static func until(time: float, height: float, falling: bool) -> int:
	## Minutes until the water stands at that height on its way down (or up); -1 when it does not come that far this time.
	var h := half(time)
	if absf(height - MEAN) >= h: return -1
	var a := acos((height - MEAN) / h) / TAU * PERIOD
	var at := FIRST + (a if falling else -a)
	return int(ceil(fposmod(at - time, PERIOD)))

static func clock(time: float) -> String:
	return "%02d:%02d" % [int(time / 60.0) % 24, int(time) % 60]

static func table(day: int, days := 1) -> Array:
	## [{day, high: ["04:10", ...], low: [...], top: metres}] for the days from `day` on.
	var out: Array = []
	for i in days:
		var t0 := (day - 1 + i) * 1440.0
		var e := {"day": day + i, "high": [], "low": [], "top": 0.0}
		var t := float(next_high(t0))
		while t < t0 + 1440.0:
			e["high"].append(clock(t))
			e["top"] = maxf(e["top"], level(t))
			t += PERIOD
		t = float(next_low(t0))
		while t < t0 + 1440.0:
			e["low"].append(clock(t))
			t += PERIOD
		out.append(e)
	return out
