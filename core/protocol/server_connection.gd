class_name ServerConnection
extends RefCounted
## Verbindung des Clients zum Server. Der Client kennt nur diese Schnittstelle.
##
## Hin: `join()` und `send_input()`. Zurück: Snapshots über `snapshot_received`.
## Alle Nachrichten sind Dictionaries, damit sie später auch über ein Netzwerk
## gehen können (ADR-004). Unterklassen: LocalConnection (server/).

## Neuer Zustand vom Server. Felder siehe PlayerSnapshot.to_dict().
signal snapshot_received(snapshot: Dictionary)


## Meldet den Spieler an. Antwort u. a.: {"player_id": int, "world_seed": int,
## "notice": String (z. B. Spielstand beschädigt, sonst leer),
## "snapshot": Dictionary}.
func join() -> Dictionary:
	push_error("ServerConnection.join() muss in einer Unterklasse umgesetzt werden")
	return {}


## Schickt eine Eingabe (PlayerInput.to_dict()) an den Server.
func send_input(_input: Dictionary) -> void:
	push_error("ServerConnection.send_input() muss in einer Unterklasse umgesetzt werden")


## Bittet den Server, jetzt zu speichern (ADR-010). Gibt true zurück, wenn es
## geklappt hat. Der Client schreibt nie selbst.
func request_save() -> bool:
	push_error("ServerConnection.request_save() muss in einer Unterklasse umgesetzt werden")
	return false


## Bittet den Server, den Spielstand für ein neues Spiel beiseitezulegen
## (nie löschen). Danach startet der Client die Szene neu.
func request_new_game() -> void:
	push_error("ServerConnection.request_new_game() muss in einer Unterklasse umgesetzt werden")
