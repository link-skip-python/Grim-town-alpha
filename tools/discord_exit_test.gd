extends Node
# Test: with Discord open the game closes at once (GRIM_DISCORD=1: other tests leave Discord alone).
func _ready() -> void:
	await get_tree().create_timer(5.0).timeout
	print("RESULT signed in: ", Discord.call != null and Discord.call.me != "", ", given up: ", Discord.call.get("_given_up") if Discord.call else "-", ", told: ", not Discord.call.get("_untold") if Discord.call else "-", ", in the call: ", Discord.call.get("_members").size() if Discord.call else 0)
	get_tree().quit()
