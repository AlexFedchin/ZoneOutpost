class_name Guns
extends RefCounted
## Every gun there is: what it fires and how it behaves. How each one looks and
## sits in the hands is in viewmodel.gd.
##   cal: the ammunition   mag: how much fits   dmg: per bullet (or pellet)   pellets   cd: seconds between shots   auto
##   shove: how hard a shot throws the body it kills, newton-seconds (all pellets together)
##   hip: how far off a shot from the hip goes, radians   spread: of pellets, even when aimed   bloom: added by every shot
##   kick: how hard it climbs   side: how much it wanders   fov: through the sights   zoom: through a scope
##   time: to reload; shells: one at a time, `time` each   cycle: the sound of working the action after a shot
##   snd: the shot, db   price   big: needs both hands (a rifle), or goes in one

const ALL := {
	"pm": {"name": "PM (Makarov)", "cal": "9x18", "mag": 8, "dmg": 26.0, "shove": 14.0, "cd": 0.14, "hip": 0.010, "bloom": 0.008, "kick": 0.031, "side": 1.0, "time": 1.7, "fov": 48.0, "snd": ["pm", -6.0], "price": 250,
		"about": "The officer's pistol. Everyone in the Zone began with one."},
	"nagant": {"name": "Nagant revolver", "cal": "7.62x38", "mag": 7, "dmg": 62.0, "shove": 24.0, "cd": 0.46, "hip": 0.011, "bloom": 0.014, "kick": 0.062, "side": 1.4, "time": 0.5, "shells": true, "fov": 46.0, "snd": ["g_nagant", -4.0], "boom": 0.2, "cycle": ["rev_cock", 0.16, -16.0], "price": 550,
		"about": "Older than anyone here. Hits hard, fires slowly, and loads one round at a time."},
	"tt": {"name": "TT pistol", "cal": "7.62x25", "mag": 8, "dmg": 40.0, "shove": 18.0, "cd": 0.16, "hip": 0.009, "bloom": 0.009, "kick": 0.036, "side": 0.8, "time": 1.6, "fov": 46.0, "snd": ["g_tt", -5.0], "boom": 0.15, "price": 700,
		"about": "Flat, fast and loud. Goes through what a Makarov only annoys."},
	"aps": {"name": "Stechkin APS", "cal": "9x18", "mag": 20, "dmg": 24.0, "shove": 13.0, "cd": 0.083, "auto": true, "hip": 0.012, "bloom": 0.007, "kick": 0.024, "side": 1.6, "time": 1.9, "fov": 48.0, "snd": ["g_aps", -5.0], "price": 1400,
		"about": "A pistol that fires bursts, with a kick to match. Eats Makarov rounds."},
	"obrez": {"name": "Sawn-off shotgun", "cal": "12 gauge", "mag": 2, "dmg": 17.0, "shove": 190.0, "pellets": 9, "cd": 0.22, "hip": 0.016, "spread": 0.075, "bloom": 0.01, "kick": 0.085, "side": 2.0, "time": 2.3, "fov": 62.0, "snd": ["g_obrez", -2.0], "boom": 1.1, "reload": "break", "long": true, "price": 600,
		"about": "Two barrels cut down to fit under a coat. Murder at arm's length, noise beyond it."},
	"smg": {"name": "PPSh-41", "cal": "7.62x25", "mag": 35, "dmg": 25.0, "shove": 14.0, "cd": 0.064, "auto": true, "hip": 0.013, "bloom": 0.0026, "kick": 0.0075, "side": 1.0, "time": 2.3, "fov": 54.0, "snd": ["g_smg", -6.0], "boom": 0.1, "long": true, "price": 1600,
		"about": "Thirty-five rounds, gone in two seconds and a bit. Shares its rounds with the TT."},
	"ak": {"name": "AK-74M", "cal": "5.45x39", "mag": 30, "dmg": 34.0, "shove": 22.0, "cd": 0.1, "auto": true, "hip": 0.012, "bloom": 0.0045, "kick": 0.013, "side": 1.0, "time": 2.4, "fov": 48.0, "snd": ["ak", -5.0], "boom": 0.25, "long": true, "price": 900,
		"about": "The one you came with. It does everything well enough."},
	"aksu": {"name": "AKS-74U", "cal": "5.45x39", "mag": 30, "dmg": 29.0, "shove": 19.0, "cd": 0.082, "auto": true, "hip": 0.015, "bloom": 0.0055, "kick": 0.0155, "side": 1.5, "time": 2.2, "fov": 54.0, "snd": ["g_aksu", -4.0], "boom": 0.25, "long": true, "price": 700,
		"about": "Short, loud and wild. Fires faster than a full AK and jumps about more."},
	"akm": {"name": "AKM", "cal": "7.62x39", "mag": 30, "dmg": 50.0, "shove": 32.0, "cd": 0.108, "auto": true, "hip": 0.014, "bloom": 0.0068, "kick": 0.022, "side": 1.3, "time": 2.5, "fov": 48.0, "snd": ["g_akm", -4.0], "boom": 0.4, "long": true, "price": 2200,
		"about": "The heavy old Kalashnikov. Big holes, big kick."},
	"lr": {"name": "LR-300", "cal": "5.56x45", "mag": 30, "dmg": 38.0, "shove": 22.0, "cd": 0.083, "auto": true, "hip": 0.009, "bloom": 0.003, "kick": 0.0085, "side": 0.5, "time": 2.3, "fov": 42.0, "snd": ["g_lr", -5.0], "boom": 0.2, "long": true, "price": 3800,
		"about": "Somebody's mercenary carried it here. Accurate, steady, and the rounds aren't cheap."},
	"val": {"name": "AS Val", "cal": "9x39", "mag": 20, "dmg": 64.0, "shove": 30.0, "cd": 0.075, "auto": true, "hip": 0.010, "bloom": 0.0042, "kick": 0.0105, "side": 0.8, "time": 2.4, "fov": 44.0, "snd": ["g_val", -6.0], "quiet": true, "long": true, "price": 6500,
		"about": "Silent and terrible. Twenty rounds are gone in a second and a half, and so is your money."},
	"toz": {"name": "Double-barrelled TOZ", "cal": "12 gauge", "mag": 2, "dmg": 20.0, "shove": 180.0, "pellets": 9, "cd": 0.26, "hip": 0.012, "spread": 0.034, "bloom": 0.01, "kick": 0.07, "side": 1.2, "time": 2.4, "fov": 56.0, "snd": ["g_toz", -2.0], "boom": 1.1, "reload": "break", "long": true, "price": 500,
		"about": "A hunter's gun. Two shots; make them count."},
	"pump": {"name": "Pump shotgun", "cal": "12 gauge", "mag": 6, "dmg": 18.0, "shove": 170.0, "pellets": 9, "cd": 0.86, "hip": 0.012, "spread": 0.038, "bloom": 0.008, "kick": 0.055, "side": 1.0, "time": 0.62, "shells": true, "fov": 56.0, "snd": ["g_pump", -3.0], "boom": 0.9, "cycle": ["pump", 0.36, -6.0], "long": true, "price": 1500,
		"about": "Six shells. You can stop loading and fire whenever you like."},
	"saiga": {"name": "Saiga-12", "cal": "12 gauge", "mag": 8, "dmg": 22.0, "shove": 480.0, "pellets": 9, "cd": 0.27, "hip": 0.014, "spread": 0.036, "bloom": 0.012, "kick": 0.045, "side": 1.2, "time": 2.6, "fov": 54.0, "snd": ["g_saiga", -3.0], "boom": 1.0, "long": true, "price": 4500,
		"about": "A Kalashnikov that fires shotgun shells. Clears a gate by itself."},
	"mosin": {"name": "Mosin rifle", "cal": "7.62x54R", "mag": 5, "dmg": 190.0, "shove": 110.0, "cd": 1.45, "hip": 0.022, "bloom": 0.0, "kick": 0.075, "side": 0.8, "time": 3.0, "fov": 34.0, "pierce": 1, "snd": ["g_mosin", -3.0], "boom": 1.3, "cycle": ["boltact", 0.34, -5.0], "long": true, "price": 1700,
		"about": "Your great-grandfather's rifle. One shot, one mutant, then work the bolt."},
	"svd": {"name": "SVD", "cal": "7.62x54R", "mag": 10, "dmg": 140.0, "shove": 90.0, "cd": 0.34, "hip": 0.024, "bloom": 0.012, "kick": 0.042, "side": 0.9, "time": 2.8, "fov": 17.0, "zoom": true, "pierce": 1, "snd": ["g_svd", -3.0], "boom": 1.05, "long": true, "price": 7000,
		"about": "Four-power scope, ten rounds, and they go through one mutant into the next."},
}
const KNIFE := {"name": "Knife", "about": "It never runs out. Left button: a slash. Right button: a stab, slower and deeper."}

static func of(id: String) -> Dictionary:
	return ALL.get(id, {})

static func title(id: String) -> String:
	return TranslationServer.translate(ALL[id]["name"] if ALL.has(id) else ("Knife" if id == "knife" else "Nothing"))

## How far off a shot is heard, metres: a pistol less than a rifle, a silent gun hardly at all.
static func loud(id: String) -> float:
	var g := of(id)
	if g.get("quiet", false):
		return 9.0
	return clampf(34.0 + float(g.get("dmg", 30.0)) * int(g.get("pellets", 1)) * 0.22, 36.0, 75.0)

## How much fits into it, with the long magazine.
static func mag(id: String) -> int:
	var g: Dictionary = ALL[id]
	var m: int = g["mag"]
	if id in ["ak", "aksu", "akm"]:
		m += 10 * int(Game.upg["mag"])
	return m
