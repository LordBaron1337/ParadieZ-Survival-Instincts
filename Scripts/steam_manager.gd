extends Node
## Steam transport for multiplayer, using GodotSteam and SteamMultiplayerPeer.
## Autoload registered in project.godot as "SteamManager".
##
## Works with Steam's test app Spacewar (app id 480). Requires Steam to run and
## a signed-in Steam user. The rest of the game still works when Steam is not
## available: `available` and `initialized` stay false and the ENet host/join
## buttons keep working.
##
## Flow:
##   host: host_lobby() -> Steam.createLobby() -> lobby_created -> host peer
##         -> NetworkManager.start_session(peer, true) -> steam_host_ready
##   join: join_first_lobby() -> requestLobbyList() -> lobby_match_list ->
##         joinLobby() -> lobby_joined -> client peer -> NetworkManager.start_session
##         -> steam_join_ready (the client then connects and the normal
##         MultiplayerAPI connected_to_server signal fires)

signal steam_host_ready(lobby_id: int)
signal steam_join_ready(host_steam_id: int)
signal steam_error(reason: String)

const APP_ID: int = 480
## Tag put on our lobbies so test-app lobbies from other games are ignored.
const GAME_TAG: String = "paradiez_survival_instinct"
const MAX_PLAYERS: int = 8
const LOBBY_TYPE_PUBLIC: int = 2
const RESULT_OK: int = 1
const LOBBY_JOIN_SUCCESS: int = 1

var available: bool = false
var initialized: bool = false
var lobby_id: int = 0
var join_state: String = "idle"  # idle | creating | joining | ready
var _auto_join_lobby: int = 0
var _steam: Object = null


func _ready() -> void:
	if not Engine.has_singleton("Steam"):
		return
	if not ClassDB.class_exists("SteamMultiplayerPeer"):
		return
	var steam = Engine.get_singleton("Steam")
	if steam == null:
		return
	_steam = steam
	available = true

	var result = _steam.call("steamInitEx", APP_ID, false)
	if result is Dictionary and int(result.get("status", 1)) == 0:
		initialized = true
		_steam.connect("lobby_created", _on_lobby_created)
		_steam.connect("lobby_joined", _on_lobby_joined)
		_steam.connect("lobby_match_list", _on_lobby_match_list)
		_steam.connect("join_requested", _on_join_requested)
		_parse_command_line()


func _process(_delta: float) -> void:
	if _steam != null and initialized:
		_steam.call("run_callbacks")


# =============================================================
# HOST / JOIN
# =============================================================

func host_lobby() -> bool:
	if not _require_steam():
		return false
	if lobby_id != 0:
		leave_lobby()
	lobby_id = 0
	join_state = "creating"
	_steam.call("createLobby", LOBBY_TYPE_PUBLIC, MAX_PLAYERS)
	return true


func join_first_lobby() -> bool:
	if not _require_steam():
		return false
	if lobby_id != 0:
		leave_lobby()
	join_state = "joining"
	_steam.call("requestLobbyList")
	return true


func join_lobby(target_id: int) -> void:
	if not _require_steam():
		return
	if target_id <= 0:
		steam_error.emit("Invalid Steam lobby id.")
		return
	if lobby_id != 0 and lobby_id != target_id:
		leave_lobby()
	join_state = "joining"
	_steam.call("joinLobby", target_id)


func leave_lobby() -> void:
	if _steam != null and initialized and lobby_id != 0:
		_steam.call("leaveLobby", lobby_id)
	lobby_id = 0
	if join_state != "creating":
		join_state = "idle"


func get_my_steam_id() -> int:
	if _steam == null or not initialized:
		return 0
	return int(_steam.call("getSteamID"))


func _require_steam() -> bool:
	if not initialized:
		steam_error.emit("Steam is not ready. Start Steam and try again.")
		return false
	if get_my_steam_id() == 0:
		steam_error.emit("Sign in to Steam first, then try again.")
		return false
	return true


# =============================================================
# STEAM CALLBACKS
# =============================================================

func _on_lobby_created(result: int, new_lobby_id: int) -> void:
	if join_state != "creating":
		return
	if result != RESULT_OK:
		join_state = "idle"
		steam_error.emit("Could not create a Steam lobby (error %d)." % result)
		return

	lobby_id = new_lobby_id
	_steam.call("setLobbyData", lobby_id, "game", GAME_TAG)
	_steam.call("setLobbyData", lobby_id, "name", "%s's world" % str(GameSettings.player_name))

	var peer = _make_host_peer()
	if peer == null:
		join_state = "idle"
		steam_error.emit("Steam multiplayer is not available on this peer.")
		return

	NetworkManager.call("start_session", peer, true)
	join_state = "ready"
	steam_host_ready.emit(lobby_id)


func _on_lobby_match_list(lobby_ids: Array) -> void:
	if join_state != "joining":
		return
	var found := 0
	for raw_id in lobby_ids:
		var id := int(raw_id)
		if id <= 0:
			continue
		var tag = _steam.call("getLobbyData", id, "game")
		if str(tag) == GAME_TAG:
			found = id
			break
	if found == 0:
		join_state = "idle"
		steam_error.emit("No Steam lobby found. Ask the host to create one first.")
		return
	join_lobby(found)


func _on_lobby_joined(joined_id: int, _permissions: int, _locked: bool, response: int) -> void:
	var owner_id := int(_steam.call("getLobbyOwner", joined_id))
	if owner_id == get_my_steam_id():
		# Our own lobby: _on_lobby_created builds the host peer.
		return
	if response != LOBBY_JOIN_SUCCESS:
		join_state = "idle"
		steam_error.emit("Could not join the Steam lobby (response %d)." % response)
		return

	lobby_id = joined_id
	var peer = _make_client_peer(owner_id)
	if peer == null:
		join_state = "idle"
		steam_error.emit("Could not connect to the Steam host.")
		return

	NetworkManager.call("start_session", peer, false)
	join_state = "ready"
	steam_join_ready.emit(owner_id)


func _on_join_requested(requested_lobby_id: int, _friend_id: int) -> void:
	# Steam friend invite / "Join game" from the friends list.
	join_lobby(requested_lobby_id)


# =============================================================
# PEER CREATION
# =============================================================

func _make_host_peer() -> MultiplayerPeer:
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer == null:
		return null
	var err: int = peer.call("create_host", 0)
	if err != OK:
		push_error("SteamManager: create_host failed (%s)." % err)
		return null
	peer.set("server_relay", true)
	return peer as MultiplayerPeer


func _make_client_peer(host_steam_id: int) -> MultiplayerPeer:
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer == null:
		return null
	var err: int = peer.call("create_client", host_steam_id, 0)
	if err != OK:
		push_error("SteamManager: create_client failed (%s)." % err)
		return null
	peer.set("server_relay", true)
	return peer as MultiplayerPeer


# =============================================================
# LAUNCH FROM STEAM INVITE (+connect_lobby <id>)
# =============================================================

func _parse_command_line() -> void:
	var args := OS.get_cmdline_args()
	for i in range(args.size() - 1):
		if args[i] == "+connect_lobby":
			_auto_join_lobby = int(args[i + 1])
			_auto_join.call_deferred()
			break


func _auto_join() -> void:
	if _auto_join_lobby > 0:
		join_lobby(_auto_join_lobby)
		_auto_join_lobby = 0
