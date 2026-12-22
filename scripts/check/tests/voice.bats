#!/usr/bin/env bats
# voice.bats — rootfs/usr/bin/w-voice: the local server's GPU → CPU fallback and
# the fast failure when it cannot start at all (pack-ai-voice.md). whisper-server
# is a stub whose GPU misbehaves on demand; nothing here needs a GPU or the pack.

load helpers

setup() {
  export XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR/run" T="$BATS_TEST_TMPDIR"
  export W_VOICE="$REPO/rootfs/usr/bin/w-voice"
  mkdir -p "$T/bin" "$T/ggml" "$T/store" "$XDG_RUNTIME_DIR"
  : > "$T/ggml/libggml-vulkan.so"
  : > "$T/store/lite.bin"; : > "$T/store/standard.bin"
  cat > "$T/bin/whisper-server" <<'PY'
#!/usr/bin/env python3
# MODE: ok | gpu-crash (dies at start) | gpu-500 (healthy, requests fail) | dead
import http.server, os, sys
mode, gpu = os.environ["MODE"], os.environ.get("GGML_VK_VISIBLE_DEVICES") != ""
model = os.path.basename(sys.argv[sys.argv.index("-m") + 1])
with open(os.environ["T"] + "/starts", "a") as f:
    f.write(f"{'gpu' if gpu else 'cpu'} {model}\n")
if mode == "dead" or (mode == "gpu-crash" and gpu):
    sys.exit(3)
class H(http.server.BaseHTTPRequestHandler):
    def reply(self, code, body):
        self.send_response(code); self.end_headers(); self.wfile.write(body)
    def do_GET(self): self.reply(200, b"{}")
    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        bad = mode == "gpu-500" and gpu
        self.reply(500 if bad else 200, b"Unsupported device" if bad else b'{"text":"hello"}')
    def log_message(self, *a): pass
http.server.HTTPServer.allow_reuse_address = True
http.server.HTTPServer(("127.0.0.1", int(sys.argv[sys.argv.index("--port") + 1])), H).serve_forever()
PY
  chmod 755 "$T/bin/whisper-server"
  PATH="$T/bin:$PATH"
  # The script as a module, its machine-facing seams pointed at the sandbox.
  cat > "$T/drive.py" <<'PY'
import importlib.machinery, importlib.util, os, pathlib, socket, sys, threading, time
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("w_voice", os.environ["W_VOICE"])
v = importlib.util.module_from_spec(importlib.util.spec_from_loader("w_voice", loader))
loader.exec_module(v)
T = pathlib.Path(os.environ["T"])
with socket.socket() as s:
    s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
v.SERVER_PORT_BASE = port - os.getuid() % 1000
v.GGML_DIR, v.store_dir = T / "ggml", lambda: T / "store"
CONF = {"ENGINE": "auto", "MODEL_lite": "lite.bin", "MODEL_standard": "standard.bin"}
v.conf_load = lambda: CONF
v.unit_installed = lambda: False
rt = v.runtime_dir()
def recognise():
    _, rec = v.make_recogniser(CONF)
    try: return rec.transcribe(b"\0" * 3200)
    finally: rec.close()
PY
}

drive() { run timeout 30 python3 -c "exec(open('$T/drive.py').read()); $1"; echo "$output"; }

@test "voice: a working GPU is used and stays in use" {
  MODE=ok drive 'print(recognise(), v.gpu_backend())'
  [[ "$output" == "hello vulkan" ]]
  [[ "$(cat "$T/starts")" == "gpu standard.bin" ]]
}

@test "voice: a GPU that kills the server at start → the CPU, remembered" {
  MODE=gpu-crash drive 'print(recognise(), v.gpu_backend() or "cpu", v.resolve_engine(CONF)); print(recognise())'
  [[ "$output" == $'hello cpu lite\nhello' ]]
  [[ "$(cat "$T/starts")" == $'gpu standard.bin\ncpu standard.bin\ncpu lite.bin' ]]
}

@test "voice: a healthy server whose requests fail on the GPU → the CPU" {
  MODE=gpu-500 drive 'print(recognise())'
  [[ "$output" == *hello ]]
  [[ "$(cat "$T/starts")" == $'gpu standard.bin\ncpu lite.bin' ]]
}

@test "voice: a GPU that has worked is not written off by one failed start" {
  MODE=gpu-crash drive '(rt / "voice-server.gpu-ok").touch(); print(recognise(), v.gpu_backend())'
  [[ "$output" == "hello vulkan" ]]
}

@test "voice: serve falls back in place and stops cleanly" {
  MODE=gpu-crash drive '
def stop():
    while not v.server_healthy(port): time.sleep(.05)
    os.kill(os.getpid(), 15)
threading.Thread(target=stop).start()
print("rc", v.cmd_serve())'
  [[ "$output" == *"recognising on the CPU"*"rc 0" ]]
  [[ "$(cat "$T/starts")" == $'gpu standard.bin\ncpu lite.bin' ]]
}

@test "voice: serve exits with an error when the CPU fails too" {
  MODE=dead drive 'print("rc", v.cmd_serve())'
  [[ "$output" == *"rc 1" ]]
}

@test "voice: a failed unit is reported at once, and not waited for twice" {
  printf '#!/bin/sh\n[ "$2" = is-active ] && echo failed\nexit 0\n' > "$T/bin/systemctl"
  chmod 755 "$T/bin/systemctl"
  MODE=dead drive '
v.unit_installed = lambda: True
_, rec = v.make_recogniser(CONF)
t = time.monotonic()
for _ in range(2):
    try: rec.transcribe(b"\0" * 3200)
    except v.VoiceError as e: print(e.code)
print("fast" if time.monotonic() - t < 5 else "slow")'
  [[ "$output" == $'server\nserver\nfast' ]]
}
