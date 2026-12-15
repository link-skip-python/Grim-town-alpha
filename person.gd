class_name Person
## Shared by the player and the townspeople.


static func prepare_animations(body: Node) -> AnimationPlayer:
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	for anim in player.get_animation_list():
		if anim != "wave" and not anim.begins_with("getup"):
			player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
	return player
