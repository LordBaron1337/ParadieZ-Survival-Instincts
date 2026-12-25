extends Node
## LAN / online co-op networking for ParadieZ: Survival Instinct.
## Autoload registered in project.godot as "NetworkManager".
##
## Topology: one host (peer id 1) and up to MAX_PLAYERS - 1 clients.
## Every peer keeps its own local player at "Main/Player". Remote players are
## spawned as proxies under "Main/Players/Player_<peer_id>".
## All RPCs live on this autoload because its node path is the same on every
## peer, which keeps scene paths independent from the game scene layout.

signal connection_failed
signal connected_to_server
signal server_disconnected
signal player_list_changed

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 8
const GAME_SCENE: String = "res://main.tscn"
const MENU_SCENE: String = "res://Scenes/main_menu.tscn"
const PLAYER_SCENE := preload("res://Entities/Player/player.tscn")

var is_host: bool = false
var online: bool = false

## peer_id -> profile dictionary { name, skin, body_color, accent_color, visor_color }
var roster: Dictionary = {}
## peer_id -> last state dictionary (host keeps this to hand to late joiners)
var _last_states: Dictionary = {}
## peer_id -> remote player proxy node
var _proxies: Dictionary = {}
var _game_ready: bool = false

var _peer: MultiplayerPeer = null


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	get_tree().scene_changed.connect(_on_scene_changed)


# =============================================================
# START / STOP
# =============================================================

## Start hosting on the given port. Returns OK or an error code.
func host(port: int = DEFAULT_PORT) -> int:
	leave_game()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err

	_peer = peer
	multiplayer.multiplayer_peer = peer
	is_host = true
	online = true
	roster.clear()
	_last_states.clear()
	roster[1] = _collect_local_profile()
	return OK


## Connect to a host. Returns OK or an error code. The game scene is loaded
## by the caller when the "connected_to_server" signal fires.
func join(address: String, port: int = DEFAULT_PORT) -> int:
	leave_game()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err

	_peer = peer
	multiplayer.multiplayer_peer = peer
	is_host = false
	online = true
	roster.clear()
	_last_states.clear()
	return OK


## Start a session with a peer created elsewhere (for example SteamManager's
## SteamMultiplayerPeer). The rest of the network code is transport-agnostic.
func start_session(peer: MultiplayerPeer, as_host: bool) -> void:
	_reset_session_state()
	_peer = peer
	multiplayer.multiplayer_peer = peer
	is_host = as_host
	online = true
	roster.clear()
	_last_states.clear()
	if as_host:
		roster[1] = _collect_local_profile()


func leave_game() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	var steam := get_node_or_null("/root/SteamManager")
	if steam != null:
		steam.call("leave_lobby")
	_reset_session_state()


func _reset_session_state() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_host = false
	online = false
	_game_ready = false
	roster.clear()
	_last_states.clear()
	_proxies.clear()


func get_player_count() -> int:
	return roster.size()


# =============================================================
# CONNECTION EVENTS
# =============================================================

func _on_peer_connected(id: int) -> void:
	# Server side: the peer will announce itself with client_register once its
	# game scene is ready.
	if not is_host:
		return
	print("NetworkManager: peer %d connected." % id)


func _on_peer_disconnected(id: int) -> void:
	# Server side: drop the peer from the roster and update everyone.
	if not is_host:
		return
	if roster.has(id):
		roster.erase(id)
	_last_states.erase(id)
	_remove_proxy(id)
	_broadcast_roster()


func _on_connected_to_server() -> void:
	connected_to_server.emit()


func _on_connection_failed() -> void:
	connection_failed.emit()
	leave_game()


func _on_server_disconnected() -> void:
	if not online:
		return
	server_disconnected.emit()
	leave_game()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


# =============================================================
# SCENE HANDLING
# =============================================================

func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == GAME_SCENE:
		_game_ready = true
		_enter_game_scene.call_deferred()
	else:
		_game_ready = false
		_proxies.clear()


func _enter_game_scene() -> void:
	if not online:
		return

	var my_id := multiplayer.get_unique_id()
	var profile := _collect_local_profile()

	if is_host:
		roster[my_id] = profile
		_broadcast_roster()
		# Send cached state of every known peer to all clients (late joiners).
		for id in _last_states.keys():
			recv_state.rpc(int(id), _last_states[id])
	else:
		client_register.rpc_id(1, profile)
		_apply_roster()


# =============================================================
# ROSTER / PROFILES
# =============================================================

func _collect_local_profile() -> Dictionary:
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null:
		return {
			"name": "Survivor",
			"skin": Color(0.86, 0.72, 0.62, 1.0),
			"body_color": Color(0.2, 0.36, 0.52, 1.0),
			"accent_color": Color(0.18, 0.2, 0.24, 1.0),
			"visor_color": Color(0.08, 0.1, 0.14, 1.0),
		}

	var skin_index := clampi(int(gs.skin_tone_index), 0, gs.SKIN_TONES.size() - 1)
	return {
		"name": str(gs.player_name),
		"skin": gs.SKIN_TONES[skin_index],
		"body_color": gs.body_color,
		"accent_color": gs.accent_color,
		"visor_color": gs.visor_color,
	}


## Client -> server: announce presence once the client is in the game scene.
@rpc("any_peer", "call_remote", "reliable")
func client_register(profile: Dictionary) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		return
	roster[id] = profile
	_broadcast_roster()


func _broadcast_roster() -> void:
	_apply_roster()
	for id in multiplayer.get_peers():
		sync_roster.rpc_id(id, roster)


## Server -> clients: replace the roster and reconcile proxies.
@rpc("authority", "call_remote", "reliable")
func sync_roster(new_roster: Dictionary) -> void:
	roster = new_roster
	_apply_roster()


func _apply_roster() -> void:
	player_list_changed.emit()
	if not _game_ready:
		return

	var my_id := multiplayer.get_unique_id()

	for id_value in roster.keys():
		var id := int(id_value)
		if id == my_id:
			continue
		_ensure_proxy(id, roster[id_value])

	var stale: Array = []
	for existing_id in _proxies.keys():
		if not roster.has(int(existing_id)):
			stale.append(existing_id)
	for id in stale:
		_remove_proxy(int(id))


func _ensure_proxy(id: int, profile: Dictionary) -> void:
	var existing = _proxies.get(id, null)
	if existing != null and is_instance_valid(existing):
		if existing.has_method("set_network_profile"):
			existing.call("set_network_profile", profile)
		return

	var scene := get_tree().current_scene
	if scene == null:
		return

	var container := scene.get_node_or_null("Players")
	if container == null:
		container = Node3D.new()
		container.name = "Players"
		scene.add_child(container)

	var proxy := PLAYER_SCENE.instantiate()
	proxy.name = "Player_%d" % id
	proxy.set("is_remote", true)
	proxy.set("remote_profile", profile)
	container.add_child(proxy)
	_proxies[id] = proxy


func _remove_proxy(id: int) -> void:
	var proxy = _proxies.get(id, null)
	_proxies.erase(id)
	if proxy != null and is_instance_valid(proxy):
		proxy.queue_free()


# =============================================================
# PLAYER STATE SYNC
# =============================================================

## Called by the local player at a fixed interval.
func send_local_state(state: Dictionary) -> void:
	if not online:
		return
	if is_host:
		var my_id := multiplayer.get_unique_id()
		_last_states[my_id] = state
		recv_state.rpc(my_id, state)
	else:
		send_state.rpc_id(1, state)


## Client -> server: forward the client's state to every other peer.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func send_state(state: Dictionary) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		return
	_last_states[sender] = state
	recv_state.rpc(sender, state)


## Server -> clients: apply the state of another peer.
@rpc("authority", "call_remote", "unreliable_ordered")
func recv_state(id: int, state: Dictionary) -> void:
	if id == multiplayer.get_unique_id():
		return
	var proxy = _proxies.get(id, null)
	if proxy != null and is_instance_valid(proxy) and proxy.has_method("apply_network_state"):
		proxy.call("apply_network_state", state)
