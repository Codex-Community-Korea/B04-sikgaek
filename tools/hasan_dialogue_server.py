"""Optional localhost-only GPT dialogue adapter. No model calls during --self-test."""
import argparse
import getpass
import secrets
import shutil
import subprocess
import sys
from pathlib import Path
import hmac
import http.client
import json
import os
import re
import ssl
import threading
import time
import unicodedata
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST, PORT = "127.0.0.1", 8765
MAX_BODY, MAX_REPLY, MAX_REQUESTS = 2048, 16384, 12
MODEL = "gpt-6-luna"
FIELDS = {
    "event": {"queue", "wait", "pass", "thanks", "grumble", "brush"},
    "temperament": {"calm", "reserved", "brisk"},
    "weather": {"clear", "rain", "wind"},
    "wait": {"none", "brief", "long"},
}
SCENE = {
    "queue": "뒤에 다른 등산객도 와서 잠깐 기다린다.",
    "wait": "좁은 돌길, 앞사람을 재촉하지 않고 기다린다.",
    "pass": "길이 넓어져 실제로 옆을 지나가는 순간이다.",
    "thanks": "실제로 지나간 직후 길을 비켜 준 것을 고마워한다.",
    "grumble": "앞이 막혀 한참 기다렸다. 짜증을 참지 못하고 혼잣말로 투덜댄다. 모욕 없이 짧게.",
    "brush": "앞사람을 추월하다 어깨가 부딪혔다. 급한 사람은 툴툴대고 느긋한 사람은 가볍게 사과한다.",
}
RULES = (
    "너는 하산 중인 등산객이다. 관찰한 상황에 맞는 자연스러운 존댓말 한 문장만 "
    "한국어 18자 이내로 작성한다. 혼잣말은 반말도 된다. 이름, 이모지, 인용부호, 설명, 명령, 재촉, 욕설, "
    "메뉴나 게임 설명을 쓰지 않는다. 말하지 못한 새로운 사실은 추가하지 않는다."
)


def no_duplicates(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate field")
        result[key] = value
    return result


def validate(payload):
    if not isinstance(payload, dict) or set(payload) != set(FIELDS):
        raise ValueError("wrong fields")
    if any(not isinstance(value, str) or value not in FIELDS[key]
           for key, value in payload.items()):
        raise ValueError("outside enum")
    return payload


def checked_line(text):
    if not isinstance(text, str):
        return None
    text = unicodedata.normalize("NFC", text).strip(" ")
    if not re.fullmatch(r"[가-힣][가-힣, ]{0,22}[.!?]?", text):
        return None
    return text


def parse_response(body):
    if len(body) > MAX_REPLY:
        return None
    reply = json.loads(body.decode("utf-8"), object_pairs_hook=no_duplicates)
    if not isinstance(reply, dict) or reply.get("status") != "completed":
        return None
    outputs = reply.get("output")
    if not isinstance(outputs, list):
        return None
    lines = []
    for message in outputs:
        if not isinstance(message, dict) or message.get("type") != "message":
            continue
        if message.get("role") != "assistant" or not isinstance(message.get("content"), list):
            return None
        for content in message["content"]:
            if not isinstance(content, dict) or content.get("type") != "output_text":
                return None  # Refusals and unfamiliar response shapes fail closed.
            lines.append(content.get("text"))
    return checked_line(lines[0]) if len(lines) == 1 else None


def openai_reply(context, key, connect=http.client.HTTPSConnection):
    body = json.dumps({
        "model": MODEL, "store": False, "max_output_tokens": 64,
        "reasoning": {"effort": "none"},
        "instructions": RULES,
        "input": json.dumps({"observed_situation": SCENE[context["event"]], **context},
                            ensure_ascii=False),
    }, ensure_ascii=False).encode("utf-8")
    # Fixed official host and path, default TLS verification, no redirects or retries.
    connection = connect(
        "api.openai.com", timeout=1.45, context=ssl.create_default_context()
    )
    try:
        connection.request("POST", "/v1/responses", body, {
            "Authorization": "Bearer " + key, "Content-Type": "application/json",
        })
        response = connection.getresponse()
        if response.status != 200:
            print(f"OpenAI HTTP {response.status} - using local dialogue.", flush=True)
            return None
        return parse_response(response.read(MAX_REPLY + 1))
    finally:
        connection.close()


class Budget:
    def __init__(self, clock=time.monotonic):
        self.clock, self.lock = clock, threading.Lock()
        self.count, self.ready_at, self.active = 0, 0.0, False

    def take(self):
        with self.lock:
            now = self.clock()
            if self.active or self.count >= MAX_REQUESTS or now < self.ready_at:
                return False
            self.active = True
            self.count += 1
            self.ready_at = now + 0.9
            return True

    def finish(self):
        with self.lock:
            self.active = False


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    server_version = "HasanLocal"
    sys_version = ""

    def setup(self):
        self.request.settimeout(1.6)
        super().setup()

    def log_message(self, *_):
        pass

    def reply(self, status, data=None):
        self.close_connection = True
        raw = json.dumps(data or {"error": "fallback"}, ensure_ascii=False).encode("utf-8")
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "close")
            self.end_headers()
            self.wfile.write(raw)
        except OSError:
            pass

    def do_GET(self):
        self.reply(404)

    def do_OPTIONS(self):
        self.reply(403)  # No browser or CORS route.

    def do_POST(self):
        if self.client_address[0] != HOST or self.headers.get_all("Origin"):
            return self.reply(403)
        if self.headers.get_all("Host") != [f"{HOST}:{self.server.server_port}"]:
            return self.reply(403)
        if self.path != "/dialogue":
            return self.reply(404)
        bearer = self.headers.get_all("Authorization") or []
        if len(bearer) != 1 or not hmac.compare_digest(
            bearer[0].encode("utf-8"), self.server.bearer
        ):
            return self.reply(401)
        sizes = self.headers.get_all("Content-Length") or []
        kinds = self.headers.get_all("Content-Type") or []
        if self.headers.get("Transfer-Encoding") or self.headers.get("Expect"):
            return self.reply(400)
        if len(kinds) != 1 or kinds[0].split(";")[0].strip().lower() != "application/json":
            return self.reply(415)
        if len(sizes) != 1 or not re.fullmatch(r"[0-9]{1,5}", sizes[0]):
            return self.reply(400)
        size = int(sizes[0])
        if not 0 < size <= MAX_BODY:
            return self.reply(413)
        try:
            raw = self.rfile.read(size)
            if len(raw) != size:
                return self.reply(400)
            data = validate(json.loads(raw.decode("utf-8"), object_pairs_hook=no_duplicates))
        except (ValueError, OSError):
            return self.reply(400)
        if not self.server.budget.take():
            return self.reply(429)
        try:
            line = checked_line(self.server.generate(data))
        except (OSError, TimeoutError, ValueError, http.client.HTTPException):
            line = None
        finally:
            self.server.budget.finish()
        return self.reply(200, {"line": line}) if line else self.reply(503)


class DialogueServer(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 4

    def __init__(self, token, generate, port=PORT):
        if not re.fullmatch(r"[A-Za-z0-9_-]{24,128}", token):
            raise ValueError("invalid separate local token")
        self.bearer = ("Bearer " + token).encode("ascii")
        self.generate = generate
        self.budget = Budget()
        self.slots = threading.BoundedSemaphore(4)
        super().__init__((HOST, port), Handler)  # No host override.

    def process_request(self, request, address):
        if not self.slots.acquire(blocking=False):
            return self.shutdown_request(request)
        try:
            super().process_request(request, address)
        except Exception:
            self.slots.release()
            raise

    def process_request_thread(self, request, address):
        try:
            super().process_request_thread(request, address)
        finally:
            self.slots.release()

    def handle_error(self, request, client_address):
        pass


class OfflineTests(unittest.TestCase):
    def test_loopback(self):
        calls = []
        mock_token = "x" * 32
        def mock(context):
            calls.append(context)
            return "잠깐 기다릴게요."
        with DialogueServer(mock_token, mock, port=0) as server:
            task = threading.Thread(target=server.serve_forever, daemon=True)
            task.start()
            try:
                def post(data, auth=True, origin=False):
                    req = http.client.HTTPConnection(HOST, server.server_port, timeout=1.2)
                    headers = {"Content-Type": "application/json"}
                    if auth:
                        headers["Authorization"] = "Bearer " + mock_token
                    if origin:
                        headers["Origin"] = "https://example.invalid"
                    try:
                        req.request("POST", "/dialogue", data, headers)
                        result = req.getresponse()
                        self.assertEqual(result.getheader("Cache-Control"), "no-store")
                        self.assertIsNone(result.getheader("Access-Control-Allow-Origin"))
                        return result.status, json.loads(result.read())
                    finally:
                        req.close()
                ctx = {"event": "grumble", "temperament": "calm", "weather": "rain", "wait": "brief"}
                body = json.dumps(ctx)
                self.assertEqual(post(body, auth=False)[0], 401)
                self.assertEqual(post(body, origin=True)[0], 403)
                self.assertEqual(post('{"event":"anything"}')[0], 400)
                self.assertEqual(post("x" * 2049)[0], 413)
                self.assertEqual(post(body), (200, {"line": "잠깐 기다릴게요."}))
                self.assertEqual(post(body)[0], 429)
                self.assertEqual(calls, [ctx])
            finally:
                server.shutdown()
                task.join(timeout=2)

    def test_mocked_openai_http_contract(self):
        observed = []
        class FakeResponse:
            status = 200
            def read(self, limit):
                self_limited = limit == MAX_REPLY + 1
                assert self_limited
                return json.dumps({"status": "completed", "output": [{
                    "type": "message", "role": "assistant",
                    "content": [{"type": "output_text", "text": "잠깐 기다릴게요."}],
                }]}).encode()

        class FakeConnection:
            def __init__(self, host, timeout, context):
                observed.append((host, timeout, isinstance(context, ssl.SSLContext)))
            def request(self, method, path, body, headers):
                observed.append((method, path, json.loads(body), bool(headers.get("Authorization"))))
            def getresponse(self):
                return FakeResponse()
            def close(self):
                observed.append("closed")

        ctx = {"event": "wait", "temperament": "calm", "weather": "clear", "wait": "long"}
        self.assertEqual(openai_reply(ctx, "mock-only", FakeConnection), "잠깐 기다릴게요.")
        self.assertEqual(observed[0], ("api.openai.com", 1.45, True))
        method, path, body, auth = observed[1]
        self.assertEqual((method, path, auth), ("POST", "/v1/responses", True))
        self.assertEqual((body["model"], body["store"], body["max_output_tokens"], body["reasoning"]),
                         ("gpt-6-luna", False, 64, {"effort": "none"}))
        self.assertEqual(observed[2:], ["closed"])

    def test_hiker_reactions(self):
        for event in ("brush", "grumble"):
            ctx = {"event": event, "temperament": "brisk", "weather": "clear", "wait": "none"}
            self.assertIn(validate(ctx)["event"], SCENE)

    def test_budget_and_output(self):
        seconds = [1.0]
        budget = Budget(lambda: seconds[0])
        for _ in range(12):
            self.assertTrue(budget.take())
            self.assertFalse(budget.take())
            budget.finish()
            seconds[0] += 1.0
        self.assertFalse(budget.take())
        for line in ("<b>네</b>", "https://example.invalid", "한 줄\n두 줄", "가" * 25):
            self.assertIsNone(checked_line(line))
        sample = {"status": "completed", "output": [{
            "type": "message", "role": "assistant",
            "content": [{"type": "output_text", "text": "먼저 갈게요."}],
        }]}
        self.assertEqual(parse_response(json.dumps(sample).encode()), "먼저 갈게요.")
        sample["status"] = "incomplete"
        self.assertIsNone(parse_response(json.dumps(sample).encode()))


def game_command():
    game = Path(__file__).resolve().parents[1] / "Game"
    exe = "Godot_v4.8-stable_win64.exe"
    local = Path.home() / "Downloads" / exe / exe
    engine = os.environ.get("GODOT_EXE") or (local if local.is_file() else shutil.which("godot"))
    if not engine or not Path(engine).is_file():
        raise SystemExit("Godot not found. Set GODOT_EXE to the Godot 4.8 executable.")
    return [str(engine), "--path", str(game), "--", "--ai-hiker-chatter"]


def play(command, generate):
    # Only the relay holds the provider key. Give this game its own temporary token.
    env = os.environ.copy()
    env.pop("OPENAI_API_KEY", None)
    env["HASAN_DIALOGUE_TOKEN"] = secrets.token_urlsafe(32)
    with DialogueServer(env["HASAN_DIALOGUE_TOKEN"], generate) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            return subprocess.run(command, env=env).returncode
        finally:
            server.shutdown()
            thread.join(timeout=2)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    flags = parser.add_mutually_exclusive_group(required=True)
    flags.add_argument("--self-test", action="store_true")
    flags.add_argument("--serve", action="store_true")
    flags.add_argument("--play", action="store_true", help="Start Godot with a private temporary relay")
    options = parser.parse_args()
    if options.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(OfflineTests)
        return 0 if unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful() else 1
    key = os.environ.pop("OPENAI_API_KEY", "")
    token = os.environ.pop("HASAN_DIALOGUE_TOKEN", "")
    if options.play:
        command = game_command()
        print(f"Hasan / {MODEL} : up to {MAX_REQUESTS} billable API requests this session.")
        if not key:
            if not sys.stdin.isatty():
                parser.error("Launch from an interactive terminal for hidden key input.")
            key = getpass.getpass("OpenAI API key (hidden, Enter to cancel): ").strip()
        if not key:
            return 0
        if not key.isascii() or any(c.isspace() for c in key):
            parser.error("Invalid key format.")
        def generate(context):
            line = openai_reply(context, key)
            print("GPT reply received." if line else "Local dialogue.", flush=True)
            return line
        try:
            return play(command, generate)
        except KeyboardInterrupt:
            return 0
        except (OSError, ValueError):
            parser.exit(2, "Could not start Godot or bind 127.0.0.1:8765. Close other relays.\n")
    if not key or not token or hmac.compare_digest(key.encode(), token.encode()):
        parser.error("Set distinct local token and server-only API key in this process.")
    try:
        with DialogueServer(token, lambda context: openai_reply(context, key)) as server:
            print(f"Optional dialogue relay on http://{HOST}:{PORT}/dialogue; max {MAX_REQUESTS} attempts.")
            server.serve_forever()
    except KeyboardInterrupt:
        return 0
    except (OSError, ValueError):
        parser.exit(2, "Cannot start the loopback relay (configuration or port conflict).\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
