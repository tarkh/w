pragma Singleton

// W Linux — voice input for the shell: one listening session at a time, run by
// `w-voice session --json` (the recogniser, segmenter and engines all live there).
// This singleton only starts/stops that process and re-emits its event stream; the
// session's `owner` decides what the text does: "palette" (the Super+W prompt) or
// "dictate" (Super+Shift+W, typed into the focused window — modules/dictation/).
// Each consumer listens only while it owns the session. Control goes over the
// process's stdin — `stop` finishes the phrase being spoken, `cancel` drops it — so
// the last phrase still arrives after a stop. See pack-ai-voice.md.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ── Probe (`w-voice status --porcelain`) ──────────────────────────────────
    // Cheap enough to run on every palette open, so a settings change in the Hub or
    // a freshly installed pack shows up without a shell restart.
    property bool installed: false      // the ai-voice pack is installed
    property bool available: false      // ... and an engine resolves
    property bool autolisten: false
    property int paletteAutosend: 0     // seconds of silence before sending; 0 = off
    property string dictateMode: "toggle"       // toggle | hold
    property int dictateAutosend: 0             // seconds before Enter after dictation; 0 = off
    property string dictatePosition: "bottom"   // bottom | top
    signal probed()

    // The dictate chord while the palette is open: toggle the palette's microphone.
    signal paletteToggle()
    // Finish a running dictation from outside its controller (the bar's microphone).
    signal dictateStop()

    function probe() {
        if (!session.running) root.errorCode = "";   // a new open starts clean
        probeProc.running = false;
        probeProc.running = true;
    }

    Process {
        id: probeProc
        command: ["w-voice", "status", "--porcelain"]
        property var rows: ({})
        stdout: SplitParser {
            onRead: (line) => {
                const i = line.indexOf("\t");
                if (i > 0) probeProc.rows[line.slice(0, i)] = line.slice(i + 1);
            }
        }
        onStarted: rows = {}
        onExited: (code) => {
            root.installed = code === 0 && rows.installed === "yes";
            root.available = root.installed && (rows.engine || "none") !== "none";
            root.autolisten = rows.autolisten === "on";
            const n = parseInt(rows.palette_autosend);
            root.paletteAutosend = isNaN(n) ? 0 : n;
            root.dictateMode = rows.dictate_mode === "hold" ? "hold" : "toggle";
            const d = parseInt(rows.dictate_autosend);
            root.dictateAutosend = isNaN(d) ? 0 : d;
            root.dictatePosition = rows.dictate_position === "top" ? "top" : "bottom";
            root.probed();
        }
    }

    // ── Session ───────────────────────────────────────────────────────────────
    readonly property bool active: session.running
    // palette | dictate — who receives this session. Kept after the session ends:
    // its last events may be parsed after the process has already exited.
    property string owner: ""
    property bool ended: true
    property string state: "idle"       // idle | listening | speech | recognizing
    property real level: 0              // 0..1, microphone loudness for the meter
    property string errorCode: ""       // last session's error, "" = none

    signal partial(int id, string text)    // the phrase being spoken, revised
    signal phrase(int id, string text)     // final text of a closed phrase ("" = noise)
    signal finished()

    // hold: push-to-talk — only stop() ends the session (no silence timeouts).
    function start(owner, hold) {
        if (session.running) return;
        root.owner = owner;
        root.ended = false;
        root.errorCode = "";
        root.level = 0;
        root.state = "listening";
        session.command = ["w-voice", "session", "--json"].concat(hold ? ["--hold"] : []);
        session.running = true;
    }
    function stop()   { if (session.running) session.write("stop\n"); }
    function cancel() { if (session.running) session.write("cancel\n"); }

    Process {
        id: session
        command: ["w-voice", "session", "--json"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: (line) => {
                let e;
                try { e = JSON.parse(line); } catch (err) { return; }
                switch (e.ev) {
                case "level":   root.level = e.v; break;
                case "partial": root.partial(e.id, e.text); break;
                case "final":   root.phrase(e.id, e.text); break;
                case "error":   root.errorCode = e.code || "error"; break;
                case "state":
                    if (e.state === "listening" || e.state === "speech" || e.state === "recognizing")
                        root.state = e.state;
                    else if (e.state === "done" || e.state === "cancelled")
                        root.end();             // the stream's last line: every phrase is in
                    break;
                }
            }
        }
        // Fallback for a session that died without its closing `state` line.
        // Quickshell may run this before the last stdout lines are parsed, which is
        // why the normal end is the `done` event above.
        onExited: root.end()
    }
    function end() {
        if (root.ended) return;
        root.ended = true;
        root.state = "idle";
        root.level = 0;
        root.finished();
    }
}
