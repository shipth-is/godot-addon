extends RefCounted

## Minimal Socket.IO client for following ShipThis build jobs.
##
## Unlike the vendored godot-socketio library this does not rely on _process or
## HTTPRequest signals: every byte of I/O happens inside poll(), which the
## caller drives either from _process (editor) or a blocking loop (headless
## --export-release, where no frames are pumped). That makes the same client
## work in both modes.
##
## The client connects directly over the websocket transport (no HTTP polling
## handshake). The server sends an Engine.IO OPEN packet ("0{sid,...}"), we
## reply with the Socket.IO CONNECT packet ("40{\"token\":...}") and then read
## log/status events from "42<event>,<json payload>" packets.

const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")

const ENGINE_VERSION := 4
const CONNECT_TIMEOUT_MS := 15000

signal event_received(event: String, data: Variant)
signal connection_error(message: String)

var _peer := WebSocketPeer.new()
var _url := ""
var _connected := false
var _closed := false
var _connect_sent := false
var _connect_start := 0
var _auth: Dictionary = {}


func _init() -> void:
	_url = STAuth.get_ws_url()


## Starts connecting. The token is passed as Socket.IO auth so the server can
## authorize the subscription to project.<id>:job.<jobId>:log. The actual
## handshake happens in poll() once the websocket reaches STATE_OPEN.
func connect_socket(token: String) -> void:
	_auth = {"token": token}
	var ws_url := "%s/socket.io/?EIO=%d&transport=websocket" % [_url, ENGINE_VERSION]
	var peer_err := _peer.connect_to_url(ws_url, TLSOptions.client(null))
	if peer_err != OK:
		connection_error.emit("Could not open log websocket: %s" % error_string(peer_err))
		return
	_connect_start = Time.get_ticks_msec()


## Drives all I/O. Call repeatedly until is_socket_connected() is true, then
## keep calling while the job runs to receive events. Returns false once closed.
func poll() -> bool:
	if _closed:
		return false

	_peer.poll()
	match _peer.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while _peer.get_available_packet_count() > 0:
				var packet := _peer.get_packet().get_string_from_utf8()
				_handle_packet(packet)
		WebSocketPeer.STATE_CLOSED:
			if not _connected:
				connection_error.emit("Log websocket closed before connecting")
			close()
		_:
			pass

	if not _connected and Time.get_ticks_msec() - _connect_start > CONNECT_TIMEOUT_MS:
		connection_error.emit("Timed out connecting to the log socket")
		close()

	return not _closed


func is_socket_connected() -> bool:
	return _connected


func is_closed() -> bool:
	return _closed


func _handle_packet(packet: String) -> void:
	if packet.is_empty():
		return
	# Engine.IO packet types: 0 open, 1 close, 2 ping, 3 pong, 4 message.
	match packet[0]:
		"0":
			# Engine.IO OPEN: send the Socket.IO CONNECT packet with auth.
			if not _connect_sent:
				_peer.send_text("40%s" % JSON.stringify(_auth))
				_connect_sent = true
		"2":
			_peer.send_text("3")
		"4":
			_handle_message(packet.substr(1))
		"1":
			close()


func _handle_message(message: String) -> void:
	if message.is_empty():
		return
	# Socket.IO packet types: 0 connect, 2 event, 3 ack, 4 connect_error.
	match message[0]:
		"0":
			_connected = true
		"2":
			var payload := message.substr(1)
			# Default-namespace events may start with a comma: ",[\"event\",data]".
			if payload.begins_with(","):
				payload = payload.substr(1)
			var json := JSON.new()
			if json.parse(payload) != OK or not json.data is Array:
				return
			var parts := json.data as Array
			if parts.is_empty():
				return
			event_received.emit(str(parts[0]), parts[1] if parts.size() > 1 else null)
		"4":
			connection_error.emit("Log socket rejected the connection")
			close()


## Closes the websocket. Safe to call more than once.
func close() -> void:
	if _closed:
		return
	_closed = true
	_connected = false
	_peer.close()
