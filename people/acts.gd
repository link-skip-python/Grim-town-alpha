class_name Acts
extends RefCounted
## Everything people do when nothing is wrong. Each: [name, move, shortest, longest (seconds), the need it helps,
## the kind of person who likes it (people/nature.gd), what they may say (voices/lines.json), where:
## "out" in the street, "in" at home, "any", "night" or "day" (out), "rain" (out, wet)].

const ALL := [
	# the phone
	["check the phone", "phone", 4, 12, "bored", "", "", "any"],
	["text a friend", "phone_b", 5, 14, "lonely", "social", "", "any"],
	["call somebody", "dial", 8, 20, "lonely", "social", "call", "any"],
	["argue on the phone", "dial", 6, 16, "", "temper", "call_angry", "any"],
	["scroll through videos", "scroll", 6, 18, "bored", "", "", "any"],
	["laugh at a video", "laugh", 3, 7, "bored", "lively", "", "any"],
	["take a selfie", "film", 3, 7, "bored", "lively", "selfie", "out"],
	["film the street", "film", 4, 10, "bored", "nosy", "", "out"],
	["film the sunset", "film", 5, 12, "bored", "calm", "", "day"],
	["film the rain", "film", 4, 9, "bored", "nosy", "", "rain"],
	["music on headphones", "headphones", 8, 20, "bored", "lively", "", "any"],
	["wait for a call", "wait_b", 6, 15, "", "calm", "", "out"],
	# fun
	["dance by themselves", "dance", 5, 14, "bored", "lively", "", "any"],
	["air drums", "drums", 4, 10, "bored", "lively", "", "any"],
	["air violin", "violin", 4, 9, "bored", "calm", "", "any"],
	["air piano", "piano", 4, 9, "bored", "calm", "", "in"],
	["cheer at the football on a phone", "cheer", 3, 7, "bored", "lively", "cheer", "out"],
	["cheer at the football on TV", "cheer", 3, 8, "bored", "lively", "cheer", "in"],
	["watch TV", "tv", 10, 30, "bored", "", "", "in"],
	["flip through channels", "tv", 6, 14, "bored", "temper", "", "in"],
	["tell a joke to nobody", "explain", 3, 6, "lonely", "social", "joke", "any"],
	["laugh at their own joke", "laugh", 2, 5, "lonely", "lively", "", "any"],
	["happy dance", "happy", 3, 7, "bored", "lively", "", "any"],
	["teach an imaginary class", "teach", 5, 12, "bored", "social", "", "in"],
	["rehearse a speech", "explain", 6, 14, "", "social", "speech", "in"],
	# smoking and drinking
	["smoke", "smoke", 8, 20, "smoke", "", "smoke", "out"],
	["smoke under a roof", "smoke", 8, 18, "smoke", "", "", "rain"],
	["smoke at the window", "smoke", 8, 18, "smoke", "", "", "in"],
	["nervous smoke", "smoke", 5, 12, "smoke", "", "", "night"],
	["chug a beer", "chug", 3, 7, "thirsty", "drinker", "drink", "any"],
	["sip a drink", "martini", 4, 10, "thirsty", "drinker", "", "any"],
	["drink a soda", "soda", 3, 8, "thirsty", "", "", "any"],
	["drink some water", "water", 3, 6, "thirsty", "", "", "any"],
	["sip coffee", "drink", 4, 12, "thirsty", "calm", "", "any"],
	["make coffee", "coffee", 6, 14, "thirsty", "", "", "in"],
	# food
	["eat a sandwich", "eat", 5, 14, "hungry", "", "", "any"],
	["eat soup", "soup", 6, 14, "hungry", "", "", "in"],
	["bake", "batter", 8, 20, "hungry", "kind", "", "in"],
	["slice bread", "bread", 4, 9, "hungry", "", "", "in"],
	["buy a snack", "buy", 3, 7, "hungry", "", "order", "out"],
	["pay for something", "buy", 3, 6, "", "", "", "out"],
	# fitness
	["stretch", "stretch", 4, 10, "fit", "", "", "any"],
	["jumping jacks", "exercise", 6, 16, "fit", "lively", "workout", "any"],
	["shadow box", "shadowbox", 5, 14, "fit", "temper", "workout", "any"],
	["tai chi", "taichi", 10, 25, "fit", "calm", "", "out"],
	["morning tai chi", "taichi", 10, 25, "fit", "calm", "", "day"],
	["lift weights", "weights", 6, 14, "fit", "lively", "workout", "in"],
	["flex at their reflection", "flex", 3, 7, "", "lively", "flex", "any"],
	["warm up for a run", "stretch", 4, 8, "fit", "lively", "", "day"],
	# looking after themselves
	["comb their hair", "comb", 3, 7, "tidy", "", "", "any"],
	["brush their teeth", "teeth", 4, 9, "tidy", "", "", "in"],
	["shave", "shave", 5, 12, "tidy", "", "", "in"],
	["deodorant", "deodorant", 2, 4, "tidy", "", "", "in"],
	["yawn and stretch", "stretch", 3, 6, "tired", "", "tired", "any"],
	["rub their arms in the cold", "cold", 4, 9, "", "", "cold", "night"],
	["shiver in the rain", "cold", 4, 9, "", "", "cold", "rain"],
	["swat a fly", "swat", 2, 5, "", "temper", "fly", "any"],
	["swat at midges", "swat", 2, 5, "", "", "", "night"],
	# chores and work
	["sweep", "sweep", 8, 20, "tidy", "", "", "any"],
	["vacuum", "vacuum", 8, 20, "tidy", "", "", "in"],
	["mop the floor", "mop", 8, 18, "tidy", "", "", "in"],
	["clean the window", "window", 6, 14, "tidy", "", "", "any"],
	["hang a picture", "picture", 6, 14, "tidy", "calm", "", "in"],
	["sew a button on", "sew", 6, 16, "", "calm", "", "in"],
	["carry a heavy box", "box_carry", 4, 9, "", "kind", "heavy", "any"],
	["type on a laptop", "type", 8, 22, "bored", "calm", "", "in"],
	["work on a laptop", "type", 8, 22, "", "calm", "work", "out"],
	["chop wood", "chop", 6, 14, "fit", "temper", "", "out"],
	["dig", "dig", 6, 16, "fit", "", "", "out"],
	["rake", "rake", 6, 16, "tidy", "", "", "out"],
	["plant something", "plant", 6, 14, "", "kind", "", "out"],
	["paint the wall", "paint", 8, 18, "", "calm", "", "out"],
	["write on a wall", "chalk", 5, 12, "bored", "temper", "", "night"],
	["chalk on the pavement", "chalk", 6, 14, "bored", "lively", "", "day"],
	["direct the traffic", "traffic", 4, 10, "bored", "social", "traffic", "out"],
	["show somebody the way", "point", 3, 7, "", "kind", "directions", "out"],
	["pick up litter", "pickup", 4, 10, "tidy", "kind", "litter", "out"],
	["pick something up", "pickup", 2, 5, "", "nosy", "", "any"],
	["fish off the edge", "fish", 15, 40, "bored", "calm", "", "day"],
	# curious
	["look for something lost", "search", 5, 12, "", "nosy", "lost", "out"],
	["poke at something on the ground", "poke", 3, 8, "", "nosy", "", "out"],
	["look at something on the ground", "inspect", 4, 9, "", "nosy", "", "out"],
	["look around", "look", 3, 8, "", "nosy", "", "any"],
	["look about with a torch", "torch", 5, 12, "", "nosy", "", "night"],
	["look into a window", "window", 4, 9, "", "nosy", "", "out"],
	["stand and think", "stand", 5, 14, "", "calm", "", "any"],
	["wait for the bus", "wait", 8, 25, "", "", "", "out"],
	["wait for somebody", "wait_b", 8, 20, "lonely", "", "late", "out"],
	["wait in the rain", "wait", 6, 16, "", "calm", "rain", "rain"],
	# feelings
	["cry a little", "cry", 4, 10, "lonely", "", "sad", "any"],
	["cry in private", "cry_b", 5, 12, "lonely", "", "", "in"],
	["feel sorry for themselves", "sad", 4, 10, "lonely", "", "sad", "any"],
	["be upset about something", "upset", 3, 8, "", "temper", "upset", "any"],
	["shout at nothing", "argue", 3, 7, "", "temper", "upset", "any"],
	["pace and fume", "quarrel", 3, 8, "", "temper", "", "any"],
	["practise a fight", "guard", 3, 7, "fit", "brave", "", "any"],
	["get ready to fight the world", "ready", 2, 5, "", "brave", "", "any"],
	["be happy for no reason", "happy", 3, 6, "", "lively", "happy", "any"],
	["freeze in the wind", "freeze", 4, 9, "", "", "cold", "night"],
	["show off a handshake", "handshake", 3, 6, "lonely", "social", "", "out"],
	["explain something to themselves", "explain", 4, 9, "", "calm", "", "any"],
	["kneel to tie a shoe", "kneel", 2, 4, "", "", "", "any"],
	["rest a moment", "stand", 4, 10, "tired", "", "tired", "any"],
	["look at the sky", "look", 4, 9, "", "calm", "", "night"],
	["count their money", "buy", 3, 6, "", "calm", "", "any"],
]


## What they feel like doing here and now, or [] for nothing.
static func pick(who: Npc, indoors: bool, night: bool, wet: bool) -> Array:
	var total := 0.0
	var fit := []
	for act: Array in ALL:
		var where: String = act[7]
		var ok := where == "any" or (where == "in" and indoors) or (not indoors and (where == "out" or where == "night" and night or where == "day" and not night or where == "rain" and wet))
		if not ok:
			continue
		var w := who.nature.wants(act)
		if act == who._last_act:
			w *= 0.1            # not the same thing twice in a row
		if w > 0.0:
			fit.append([act, w])
			total += w
	var roll := randf() * total
	for f: Array in fit:
		roll -= f[1]
		if roll <= 0.0:
			return f[0]
	return []
