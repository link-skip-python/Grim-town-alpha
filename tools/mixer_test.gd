extends Node
# Test: every sound bus is there and sends where it should, and the sliders move them.
func _ready() -> void:
	for i in AudioServer.bus_count:
		print(i, " ", AudioServer.get_bus_name(i), " -> ", AudioServer.get_bus_send(i), " ", snappedf(AudioServer.get_bus_volume_db(i), 0.1), " dB")
	Settings.guns = 0.5
	Settings.steps = 0.25
	Settings.song_volume = 0.0
	Settings.apply()
	for b in ["Guns", "Steps", "Song"]:
		print(b, " now ", snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b)), 0.1), " dB")
	get_tree().quit()
