class_name Rank
extends RefCounted
## What you have done in the Zone (Game.stats) and what it makes you: five ranks. Each one makes
## Kuzmich's prices a little better. Shown on the PDA, under RECORD (hands.gd fill_record).

#            name           points  how much cheaper Kuzmich sells to you
const ALL := [["Rookie", 0, 0.0], ["Experienced", 70, 0.04], ["Veteran", 200, 0.08], ["Master", 450, 0.12], ["Legend of the Zone", 900, 0.16]]
const WORTH := {"kills": 1.0, "kill_brute": 5.0, "kill_bloodsucker": 20.0, "sneaked": 1.0, "nights": 10.0, "emissions": 4.0, "jobs": 7.0, "arts": 8.0}

static func points() -> int:
	var p := 0.0
	for k in WORTH:
		p += float(Game.stats.get(k, 0.0)) * WORTH[k]
	return int(p)

## 0 to 4.
static func now() -> int:
	var p := points()
	var r := 0
	for i in ALL.size():
		if p >= int(ALL[i][1]):
			r = i
	return r

static func title(r := -1) -> String:
	return TranslationServer.translate(ALL[now() if r < 0 else r][0])

static func discount() -> float:
	return float(ALL[now()][2])

## How far to the next rank, 0 to 1 (1: there is none).
static func share() -> float:
	var r := now()
	if r >= ALL.size() - 1:
		return 1.0
	return clampf(float(points() - int(ALL[r][1])) / float(int(ALL[r + 1][1]) - int(ALL[r][1])), 0.0, 1.0)
