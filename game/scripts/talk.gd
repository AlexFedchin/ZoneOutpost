extends RefCounted
## Builds the prompts that make the stalkers react to what the player does.

const SETTING := """Setting: an abandoned Soviet city inside the Exclusion Zone, years after the disaster. Five stalkers hold a small fenced outpost in the old city square, around a campfire. Mutants come out every night and attack the outpost. Some days an emission (a deadly psychic-radiation storm) sweeps the city and everyone must hide inside a building or die. Money is credits, written K (say "credits"). Mutant kills pay a bounty.
The player is a newcomer stalker the others call "Newbie". They cut parts off dead mutants, loot the empty buildings around the square, and barter it all with Kuzmich for guns and ammunition."""

## Everything above stays English (the model follows it best); only the answer is in the player's language.
const LANGUAGE_RU := "Answer ONLY in Russian: gritty, natural spoken Russian, the way stalkers talk in the Zone (informal «ты», slang, a little dark humour). Names in Russian: Белов, Кузьмич, Гриша, Вера, Толик, Новичок. Write numbers in words."

static func system_for(npc) -> String:
	var g = Game
	var situation := "night, mutants are out" if g.is_night() else "daytime, it's quiet"
	if g.emission == 1:
		situation = "an emission is coming, the sirens are howling, everyone runs for cover"
	elif g.emission == 2:
		situation = "an emission is raging outside right now"
	var p = g.player
	var hp := int(p.health) if p else 100
	return """You are %s. %s
%s

Right now: day %d, %s (%s), %s.
Newbie: health %d/100, carries %d credits, %d rounds of ammo, loot: %s. Mutants killed by Newbie: %d in total, %d tonight.
Bunker door: %d%%. Stalkers still alive: %s.
The story so far: %s
Newbie's open tasks: %s.
What happened recently (latest last):
%s

How to answer: you speak out loud, in character. 1-2 short sentences, at most 25 words. %s Mention concrete recent events or Newbie's actions when it fits; don't invent big events that didn't happen. You may mention the story or a task when it fits, but only what is written above. No narration, no actions, no asterisks, no quotes, no name prefix. You may occasionally put one sound tag in the line where it fits: [sigh], [chuckle], [laugh], [cough] or [groan].""" % [
		npc.npc_name, npc.persona, SETTING,
		g.day, g.clock_text(), g.part_of_day(), situation,
		hp, g.money, int(g.rounds.values().reduce(func(a, b): return a + b, 0)), g.loot_text(), g.total_kills, g.kills_tonight,
		int(100.0 * g.base_hp / g.base_hp_max()), g.alive_npc_names(),
		str(g.story.get("so_far", "nothing yet")), str(g.story.get("tasks", "")) if str(g.story.get("tasks", "")) != "" else "none",
		g.recent_events(12),
		LANGUAGE_RU if Loc.ru() else "Gritty, natural spoken English with a little dark humour.",
	]

## A one-off remark about a moment in the game.
static func bark(npc, moment: String, fallback: String, radio := false) -> void:
	if npc == null or not npc.alive or npc.talking_cd > 0.0:
		return
	npc.talking_cd = 12.0
	var msgs := [{"role": "user", "content": "(Say one quick line to Newbie about this moment: %s)" % moment}]
	var cb := func(t: String) -> void:
		if is_instance_valid(npc) and npc.alive:
			npc.speak(t, radio)
	Brain.ask(system_for(npc), msgs, cb, fallback)
