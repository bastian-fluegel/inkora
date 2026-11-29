class_name LocalConnection
extends ServerConnection
## Verbindung zum LocalServer im selben Prozess.
##
## Reicht nur Dictionaries weiter und kopiert sie in beide Richtungen, damit
## Client und Server nie dieselben Daten in der Hand halten.

var _server: LocalServer
var _player_id: int = 0


func _init(server: LocalServer) -> void:
	_server = server


func join() -> Dictionary:
	var welcome: Dictionary = _server.add_player(self)
	_player_id = welcome["player_id"]
	return welcome.duplicate(true)


func send_input(input: Dictionary) -> void:
	if _player_id == 0:
		push_error("send_input() vor join()")
		return
	_server.receive_input(_player_id, input.duplicate(true))


## Vom Server aufgerufen: gibt einen Snapshot an den Client weiter.
func deliver(snapshot: Dictionary) -> void:
	snapshot_received.emit(snapshot.duplicate(true))


func request_save() -> bool:
	return _server.save_game() == OK


func request_new_game() -> void:
	_server.start_new_game()
