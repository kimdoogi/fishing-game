extends Node
## Steam: init, friends-only lobbies, "Join game" from the friends list, and the
## SteamMultiplayerPeer that carries the game's RPCs over Steam's relay.
##
## Needs the GodotSteam GDExtension in addons/ (see docs/wiki/multiplayer.md).
## Everything is looked up by name, so without the addon this script still loads
## and `available` stays false; the game then falls back to local ENet (dev only).
##
## API per GodotSteam 4.24 docs: steamInitEx(app_id, embed_callbacks) -> {status, verbal};
## createLobby(type, max) -> lobby_created(result, lobby); joinLobby(id) -> lobby_joined(
## lobby, permissions, locked, response); join_requested(lobby, steam_id);
## SteamMultiplayerPeer.host_with_lobby(lobby) / connect_to_lobby(lobby).

signal hosted(peer: MultiplayerPeer)
signal joining(peer: MultiplayerPeer)
signal failed(reason: String)
signal invite(lobby_id: int)

const APP_ID := 480            # Spacewar for development; the real id goes in steam_appid.txt too
const LOBBY_FRIENDS_ONLY := 1
const MAX_MEMBERS := 4

var available := false
var steam: Object
var lobby_id := 0
var my_id := 0
var my_name := ""
var _want_host := false


## Bring Steam up. Main calls this only for real play (no test flags, or --steam),
## so self-tests and screenshots never show us as "playing" on Steam.
func start() -> bool:
	if available:
		return true
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return false
	steam = Engine.get_singleton("Steam")
	var r: Dictionary = steam.steamInitEx(APP_ID, true)
	var ok_status := _const("STEAM_API_INIT_RESULT_OK", 0)
	if int(r.get("status", -1)) != ok_status:
		push_warning("Steam init failed: %s" % r.get("verbal", "?"))
		return false
	available = true
	my_id = int(steam.getSteamID())
	my_name = String(steam.getPersonaName())
	steam.lobby_created.connect(_on_lobby_created)
	steam.lobby_joined.connect(_on_lobby_joined)
	steam.join_requested.connect(func(lobby: int, _who: int) -> void: invite.emit(lobby))
	return true


func _const(name: String, fallback: int) -> int:
	if ClassDB.class_has_integer_constant("Steam", name):
		return ClassDB.class_get_integer_constant("Steam", name)
	return fallback


## Open a friends-only lobby; `hosted` fires with the peer once it exists.
func host() -> void:
	_want_host = true
	steam.createLobby(LOBBY_FRIENDS_ONLY, MAX_MEMBERS)


func _on_lobby_created(result: int, lobby: int) -> void:
	if result != _const("RESULT_OK", 1) or lobby == 0:
		failed.emit("스팀 방을 만들지 못했다 (%d)" % result)
		return
	lobby_id = lobby
	steam.setLobbyJoinable(lobby, true)
	steam.setLobbyData(lobby, "name", "%s의 배" % my_name)
	steam.setRichPresence("status", "%s의 배에서 낚시 중" % my_name)
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.host_with_lobby(lobby)
	if err != OK:
		failed.emit("스팀 연결을 열지 못했다 (%s)" % error_string(err))
		return
	hosted.emit(peer)


## Join a friend's lobby (from the list, an invite, or "Join game").
func join(lobby: int) -> void:
	_want_host = false
	steam.joinLobby(lobby)


func _on_lobby_joined(lobby: int, _perm: int, _locked: bool, response: int) -> void:
	if _want_host:
		return    # our own lobby: handled in _on_lobby_created
	if response != _const("CHAT_ROOM_ENTER_RESPONSE_SUCCESS", 1):
		failed.emit("친구 배에 타지 못했다 (%d)" % response)
		return
	lobby_id = lobby
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.connect_to_lobby(lobby)
	if err != OK:
		failed.emit("방장에게 연결하지 못했다 (%s)" % error_string(err))
		return
	joining.emit(peer)


func leave() -> void:
	if available and lobby_id != 0:
		steam.leaveLobby(lobby_id)
	lobby_id = 0


## Friends who are in this game with an open lobby: [{"name", "lobby"}].
func friend_lobbies() -> Array:
	var out: Array = []
	if not available:
		return out
	var flags := _const("FRIEND_FLAG_IMMEDIATE", 4)
	for i in int(steam.getFriendCount(flags)):
		var fid: int = int(steam.getFriendByIndex(i, flags))
		var g: Dictionary = steam.getFriendGamePlayed(fid)
		if int(g.get("id", 0)) == APP_ID and int(g.get("lobby", 0)) != 0:
			out.append({"name": String(steam.getFriendPersonaName(fid)), "lobby": int(g["lobby"])})
	return out


## Steam's own invite dialog (Shift+Tab overlay).
func invite_dialog() -> void:
	if available and lobby_id != 0:
		steam.activateGameOverlayInviteDialog(lobby_id)
