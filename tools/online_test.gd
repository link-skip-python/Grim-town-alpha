extends Node
# Test: hosting and joining over the internet through Cloudflare, and the old way (tools/online_test.py runs it).
#   host web|lan   or   join <address or code> <password>
var _got := 0

@rpc("any_peer", "reliable")
func ping(sent: int, big: PackedByteArray) -> void:
	pong.rpc_id(multiplayer.get_remote_sender_id(), sent, big.size())

@rpc("any_peer", "reliable")
func pong(sent: int, size: int) -> void:
	_got += 1
	print("RESULT there and back %d ms (%d bytes)" % [Time.get_ticks_msec() - sent, size])

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var looks := {"name": args[0], "head": "Male_Adult_05", "clothes": "Male_Adult_05"}
	Net.refused.connect(func(why: String) -> void:
		print("RESULT refused: ", why)
		get_tree().quit())
	if args[0] == "host":
		print("RESULT hosting ", Net.host(looks, "abc", args[1] == "web"))
		Net.lobby_changed.connect(func() -> void:
			if Net.tunnel:
				print("CODE ", Net.tunnel.code, " ", Net.tunnel.trouble))
		await get_tree().create_timer(45.0 if args[1] == "web" else 14.0).timeout
		Net.leave()
		await get_tree().create_timer(0.5).timeout
	else:
		for t: Array in [["some-words-like-these", "wss://some-words-like-these.trycloudflare.com"], [" https://A-b.trycloudflare.com/ ", "wss://a-b.trycloudflare.com"], ["192.168.1.5", ""], ["a-b.ply.gg:12", ""], ["", ""]]:
			if Net.web_link(t[0]) != t[1]:
				print("RESULT WRONG ", t, " ", Net.web_link(t[0]))
		if Net.where("a.ply.gg:123") != ["a.ply.gg", 123] or Net.where("192.168.1.5") != ["192.168.1.5", Net.PORT]:
			print("RESULT WRONG where")
		var address := args[1]
		if address == "find":
			Net.find_games(true)
			while Net.games.is_empty():
				await get_tree().process_frame
			await get_tree().create_timer(2.2).timeout              # found again: the address has to stay right
			address = Net.games.values()[0].address
			print("RESULT found ", address)
			Net.find_games(false)
		Net.join(address, looks, args[2])
		for i in 130:
			await get_tree().create_timer(0.1).timeout
			if Net.players.size() >= 2 and Net.connected:
				print("RESULT joined")
				for n in [10, 1000, 1000, 1000, 200000]:
					ping.rpc_id(1, Time.get_ticks_msec(), Crypto.new().generate_random_bytes(n))
					await get_tree().create_timer(0.5).timeout
				await get_tree().create_timer(1.0).timeout
				break
		print("RESULT answers ", _got)
	get_tree().quit()
