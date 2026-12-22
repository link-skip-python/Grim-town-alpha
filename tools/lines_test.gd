extends Node
## Every voice has something to say for every kind, the lines it picks fit the moment, and answers fit the question.
## Give it a voices.json with: -- <file> (one made without sound is enough).

func _ready() -> void:
	var file := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "res://voices/voices.json"
	if not file.ends_with(".json"):
		file = "res://voices/voices.json"
	Voice.learn()
	Voice._all = JSON.parse_string(FileAccess.get_file_as_string(file))
	var bad := 0
	var empty := []
	var w := Voice.new()
	var kinds: Array = Voice.lines.keys()
	var fits := 0
	var plain := 0
	for n in Voice.COUNT:
		w.number = n
		var sex: String = Voice._all[n].sex
		for kind: String in kinds:
			if kind == "names" or kind == "chat_answer":
				continue
			for night in [true, false]:
				var now := {sex: true, ("night" if night else "day"): true, "timid": true, "kind": true, "gun": true, "mate": true}
				var which := w.pick(kind, now)
				if which < 0:
					empty.append("%d %s" % [n, kind])
					continue
				var tags: Array = Voice.tags[kind][which]
				if tags.size():
					fits += 1
				else:
					plain += 1
				for t: String in tags:
					if not t.begins_with("@") and not now.has(t):
						bad += 1
						print("BAD ", n, " ", kind, " ", tags, " ", Voice.lines[kind][which])
		for topic: String in ["@work", "@food", "@pets", "@none"]:
			for i in 5:
				var a := w.pick("chat_answer", {sex: true, "day": true, "@": topic})
				if a < 0:
					empty.append("%d answer %s" % [n, topic])
					continue
				for t: String in Voice.tags.chat_answer[a]:
					if t.begins_with("@") and t != topic:
						bad += 1
						print("BAD answer ", topic, " ", Voice.lines.chat_answer[a])
	print("kinds ", kinds.size(), " lines ", kinds.reduce(func(s: int, k: String) -> int: return s + Voice.lines[k].size(), 0))
	print("fitting ", fits, " plain ", plain, " wrong ", bad, " nothing to say ", empty.size(), " ", empty.slice(0, 12))
	for kind: String in ["panic", "beg", "hello"]:
		w.number = 3
		var said := []
		for i in 4:
			said.append(Voice.lines[kind][w.pick(kind, {"f": true, "night": true, "rude": true, "blade": true})])
		print(kind, ": ", said)
	get_tree().quit(1 if bad else 0)
