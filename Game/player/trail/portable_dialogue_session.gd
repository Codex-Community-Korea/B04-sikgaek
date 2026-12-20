extends RefCounted
## Optional fixed-origin hosted hiker chatter; never takes URLs or API keys from players.
## Set only to the reviewed team's exact HTTPS /dialogue route at packaging.
const ENDPOINT := "https://hasan-hiker-dialogue-b04-7k3.astraljam4096.chatgpt.site/dialogue"
const TIMEOUT := 1.9
const REQUEST_BYTES := 512
const ATTEMPT_LIMIT := 12
const MIN_INTERVAL_MS := 1400
static var _invite := ""
static var _attempts := 0
static var _last_attempt_ms := -MIN_INTERVAL_MS

static func available() -> bool:
	return ENDPOINT.begins_with("https://") and ENDPOINT.ends_with("/dialogue")

static func is_allowed_code(code: String) -> bool:
	if code.length()<32 or code.length()>96:
		return false
	const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
	for i in code.length():
		if not ALPHABET.contains(code.substr(i,1)):
			return false
	return true

static func accept_code(code: String) -> bool:
	if not available() or not is_allowed_code(code):
		return false
	_invite = code
	return true

static func enabled() -> bool:
	return available() and not _invite.is_empty()

static func clear_code() -> void:
	_invite = ""

static func request_headers_if_ready() -> PackedStringArray:
	if not enabled() or _attempts >= ATTEMPT_LIMIT:
		return PackedStringArray()
	var now := Time.get_ticks_msec()
	if now-_last_attempt_ms<MIN_INTERVAL_MS:
		return PackedStringArray()
	_attempts+=1
	_last_attempt_ms=now
	return PackedStringArray(["Content-Type: application/json", "Authorization: Bearer "+_invite])

static func report_response(status: int) -> void:
	if status in [401,403,410,429]:
		clear_code()
