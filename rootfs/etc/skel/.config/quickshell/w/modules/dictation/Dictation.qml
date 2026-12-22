// W Linux — system dictation (ai-voice pack): Super+Shift+W types what you say into
// the window that had focus when you pressed it — a terminal with a CLI agent, a
// browser field, a chat. The `dictate` hotkey fires the Hyprland global this listens
// on; recognition is core/VoiceService (`w-voice session`), typing is `w-voice type`,
// which re-checks the window and the lock screen right before each phrase goes out.
//
// Only FINAL phrases are typed, never the live preview: revising text already typed
// into a foreign field means Backspaces, and those go wrong the moment the field
// reacts on its own (autocomplete, an agent's prompt). The preview lives on the pill.
//
// While dictation is engaged the compositor sits in the `dictate` submap (see
// hotkeys-catalog.lua): Escape cancels instead of reaching the window, the chord
// itself stays live, every other key passes through. Typing pauses whenever the
// window is not the one dictation started in, or a W popup / the auth prompt holds
// the keyboard, and resumes once it is back. The palette (Super+W) has its own
// microphone: with the palette open the chord toggles that one instead.
// See pack-ai-voice.md.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core

Scope {
    id: root

    // ── State ─────────────────────────────────────────────────────────────────
    property bool engaged: false        // the submap is ours; the pill is up
    property bool starting: false       // chord pressed, waiting for the probe
    property bool held: false           // the chord is physically down
    property bool hold: false           // this dictation's mode (read at start)
    property string target: ""          // address of the window dictation types into
    property var screen: null           // the pill's monitor, fixed at start
    property var queue: []              // final phrases not typed yet
    property bool typedAny: false       // a space goes before every later phrase
    property bool sessionDone: false
    property string preview: ""         // the phrase being spoken, else the last one typed
    property int autosendLeft: 0
    property string error: ""           // i18n key of the error the pill shows
    property bool paused: false         // `w-voice type` said "not now" (focus moved, locked)

    readonly property bool listening: VoiceService.active && VoiceService.owner === "dictate"
    function mine() { return root.engaged && VoiceService.owner === "dictate"; }
    readonly property bool waiting: root.queue.length > 0 && (root.paused || !root.canType())
    readonly property bool flashing: flash.running
    readonly property bool counting: autosend.running
    // Text is ready but the chord is still down (in hold mode only once listening ended).
    readonly property bool awaitingRelease: root.held && root.queue.length > 0 && !(root.hold && root.listening)

    // Nothing of W's own holds the keyboard (a popup, the password prompt). Whether
    // the window dictation started in is still the focused one, and whether the
    // screen is locked, `w-voice type` checks itself right before typing — through
    // hyprctl, because Hyprland.activeToplevel stays null after a shell (re)start
    // until the focus next moves, and under a session lock it does not change at all.
    function canType() { return Overlays.current === "" && !Overlays.authActive; }

    function submap(name) {
        Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.submap("' + name + '")']);
    }

    // A shell restart in the middle of dictation would leave the compositor in the
    // submap with nobody behind Escape's global. Reset only OUR submap: a restart
    // must not throw the user out of `resize`.
    Component.onCompleted: Quickshell.execDetached(["sh", "-c",
        '[ "$(hyprctl submap)" = dictate ] && hyprctl dispatch \'hl.dsp.submap("reset")\''])

    // ── Hotkeys ───────────────────────────────────────────────────────────────
    GlobalShortcut {
        appid: "quickshell"
        name: "dictate"
        onPressed: root.press()
        onReleased: root.release()
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "dictate_cancel"
        onPressed: root.cancel()
    }

    function press() {
        if (Overlays.current === "assistant") { VoiceService.paletteToggle(); return; }
        if (root.engaged) {
            if (autosend.running) { autosend.stop(); root.end(); }   // talk again instead of Enter
            else if (root.listening && !root.hold) VoiceService.stop();
            if (root.engaged) return;
        }
        if (root.starting) return;
        root.held = true;
        root.starting = true;
        focused.running = true;             // then a fresh probe (settings + engine), then begin()
    }
    function release() {
        root.held = false;
        if (root.hold && root.listening) VoiceService.stop();
        root.flush();
    }
    function cancel() {
        if (!root.engaged) return;
        autosend.stop();
        root.queue = [];
        if (root.listening) VoiceService.cancel();
        root.end();
    }

    function fail(key) {
        root.error = key;
        errorTimer.restart();
    }

    function begin() {
        root.starting = false;
        root.screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || null;
        if (!VoiceService.installed) return root.fail("dictate.error.noPack");
        if (!VoiceService.available) return root.fail("assistant.voice.error.noEngine");
        if (Overlays.authActive) return root.fail("dictate.error.blocked");
        if (!focused.address || Overlays.current !== "") return root.fail("dictate.error.noWindow");
        if (VoiceService.active) return;    // the palette still owns the microphone
        root.hold = VoiceService.dictateMode === "hold";
        if (root.hold && !root.held) return;    // let go before it could start
        root.error = "";
        errorTimer.stop();
        root.target = focused.address;
        root.paused = false;
        typer.afterLock = false;
        root.queue = [];
        root.typedAny = false;
        root.sessionDone = false;
        root.preview = "";
        root.engaged = true;
        root.submap("dictate");
        VoiceService.start("dictate", root.hold);
    }

    // Everything typed, nothing more coming: Enter after DICTATE_AUTOSEND seconds,
    // else leave the submap.
    function settle() {
        if (!root.engaged || !root.sessionDone || root.queue.length > 0 || typer.running || autosend.running) return;
        if (root.typedAny && VoiceService.dictateAutosend > 0 && !root.error) {
            root.autosendLeft = VoiceService.dictateAutosend;
            autosend.restart();
            return;
        }
        root.end();
    }
    function end() {
        root.engaged = false;
        lost.stop();
        root.submap("reset");
    }

    // The window that has focus as the chord goes down (`hyprctl -j activewindow`).
    Process {
        id: focused
        command: ["hyprctl", "-j", "activewindow"]
        property string address: ""
        stdout: StdioCollector { id: focusedOut }
        onExited: {
            let w = {};
            try { w = JSON.parse(focusedOut.text); } catch (e) {}
            focused.address = String(w.address || "").replace(/^0x/, "");
            VoiceService.probe();
        }
    }

    Connections {
        target: VoiceService
        function onDictateStop() { if (root.listening) VoiceService.stop(); }
        function onProbed() { if (root.starting) root.begin(); }
        function onPartial(id, text) {
            if (!root.mine()) return;
            root.preview = text;
        }
        function onPhrase(id, text) {
            if (!root.mine() || !text) return;
            root.preview = text;
            root.queue = root.queue.concat([text]);
            root.flush();
        }
        function onFinished() {
            if (!root.engaged || root.sessionDone) return;
            root.sessionDone = true;
            if (VoiceService.errorCode !== "") {
                const known = { "no-engine": "noEngine", "no-model": "noModel", "no-key": "noKey", "mic": "mic" };
                root.fail("assistant.voice.error." + (known[VoiceService.errorCode] || "generic"));
            }
            if (root.queue.length > 0) lost.restart();
            root.settle();
        }
    }

    // ── Typing ────────────────────────────────────────────────────────────────
    // One phrase at a time, in order, and only once the chord is up — in BOTH modes:
    // Super/Shift still held would turn every typed letter into a shortcut the app
    // swallows (toggle: a phrase that ends while the keys are still down waits).
    function flush() {
        if (!root.engaged || typer.running || root.queue.length === 0) return;
        if (root.held) return;
        if (!root.canType()) return;        // `retry` comes back while paused
        const text = (root.typedAny ? " " : "") + root.queue[0];
        typer.command = root.typeArgv(["--", text]);
        typer.running = true;
    }
    function typeArgv(tail) {
        return ["w-voice", "type", "--window", root.target].concat(typer.afterLock ? ["--after-lock"] : [], tail);
    }
    Process {
        id: typer
        property bool enter: false
        property bool afterLock: false      // the last try met the lock screen
        // 0 = typed; 3 = the window lost focus, 4 = the screen is locked: not now,
        // `retry` tries again in a second; anything else = typing itself failed.
        onExited: (code) => {
            const notNow = code === 3 || code === 4;
            typer.afterLock = code === 4 || (typer.afterLock && code !== 0);
            if (typer.enter) {
                typer.enter = false;
                if (code !== 0 && !notNow) root.fail("dictate.error.type");
                root.end();
                return;
            }
            root.paused = notNow;
            if (notNow) return;
            if (code === 0) {
                root.queue = root.queue.slice(1);
                root.typedAny = true;
                flash.restart();
                if (root.queue.length === 0) lost.stop();
            } else {
                root.queue = [];
                root.fail("dictate.error.type");
                if (root.listening) VoiceService.cancel();
            }
            root.flush();
            root.settle();
        }
    }
    function pressEnter() {
        typer.enter = true;
        typer.command = root.typeArgv(["--enter"]);
        typer.running = true;
    }

    // While paused (focus elsewhere, a popup, the lock screen) try again each second.
    Timer {
        id: retry
        interval: 1000
        repeat: true
        running: root.engaged && root.queue.length > 0 && !typer.running
        onTriggered: root.flush()
    }
    // Dictation is over but the window never came back: drop the text, say so.
    Timer {
        id: lost
        interval: 15000
        onTriggered: {
            root.queue = [];
            typer.afterLock = false;
            root.fail("dictate.error.lost");
            root.end();
        }
    }
    // DICTATE_AUTOSEND countdown; Escape (the submap is still ours) cancels it.
    Timer {
        id: autosend
        interval: 1000
        repeat: true
        onTriggered: {
            root.autosendLeft -= 1;
            if (root.autosendLeft > 0) return;
            autosend.stop();
            if (root.canType()) root.pressEnter();
            else root.end();
        }
    }
    Timer { id: flash; interval: 800 }
    Timer { id: errorTimer; interval: 2200; onTriggered: root.error = "" }

    VoicePill {
        ctl: root
        shown: root.engaged || root.flashing || root.error !== ""
    }
}
