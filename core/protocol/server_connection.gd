class_name ServerConnection
extends RefCounted
## Verbindung des Clients zum Server. Der Client kennt nur diese Schnittstelle.
##
## Hin: `join()` und `send_input()`. Zurück: Snapshots über `snapshot_received`.
## Alle Nachrichten sind Dictionaries, damit sie später auch über ein Netzwerk
## gehen können (ADR-004). Unterklassen: LocalConnection (server/).

## Neuer Zustand vom Server. Felder siehe PlayerSnapshot.to_dict().
signal snapshot_received(snapshot: Dictionary)


## Meldet den Spieler an. Antwort: {"player_id": int, "world_seed": int,
## "snapshot": Dictionary}.
func join() -> Dictionary:
	push_error("ServerConnection.join() muss in einer Unterklasse umgesetzt werden")
	return {}


## Schickt eine Eingabe (PlayerInput.to_dict()) an den Server.
func send_input(_input: Dictionary) -> void:
	push_error("ServerConnection.send_input() muss in einer Unterklasse umgesetzt werden")
