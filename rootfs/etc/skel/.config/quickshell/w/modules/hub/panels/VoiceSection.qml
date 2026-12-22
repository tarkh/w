// W Linux — Hub → AI → Voice: the GUI mirror of `w-voice config` / `w-voice status`
// (ai-voice pack, pack-ai-voice.md). A section of AIProfilesPanel, not a panel: it
// lives inside the panel's Flickable and joins its roving-focus list — the panel asks
// `navKeys` for this section's rows (they vary with install state and engine) and
// `itemFor(key)` for the row behind a key; dropdowns open on the panel's own
// HubDropdown (`dropdown`). Every write goes through `w-voice config set`, which
// validates and writes ~/.config/w/voice.conf — this file holds no settings logic.
import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.modules.hub

Column {
    id: sec

    property string focusedKey: ""      // the panel's roving cursor
    property var dropdown: null         // the panel's HubDropdown
    property Item keyReturnFocus: null  // where Tab/Escape in the key field go back to

    spacing: 10

    // ── Data: status (install, models, key) + settings ────────────────────────
    property var st: ({})
    property var cf: ({})
    property bool loaded: false
    function reload() { statusProc.running = false; statusProc.running = true; }
    Component.onCompleted: reload()

    function porcelain(text) {
        const m = {};
        for (const line of (text || "").split("\n")) {
            const i = line.indexOf("\t");
            if (i > 0) m[line.slice(0, i)] = line.slice(i + 1).split("\t")[0];
        }
        return m;
    }
    Process {
        id: statusProc
        command: ["w-voice", "status", "--porcelain"]
        stdout: StdioCollector { onStreamFinished: sec.st = sec.porcelain(this.text) }
        onExited: configProc.running = true
    }
    Process {
        id: configProc
        command: ["w-voice", "config", "--porcelain"]
        stdout: StdioCollector { onStreamFinished: { sec.cf = sec.porcelain(this.text); sec.loaded = true; } }
    }
    Process { id: setProc; onExited: sec.reload() }
    function set(key, value) {
        setProc.command = ["w-voice", "config", "set", key, value];
        setProc.running = true;
    }

    readonly property bool installed: sec.st.installed === "yes"
    readonly property string engine: sec.cf.ENGINE || "auto"
    readonly property string provider: sec.cf.CLOUD_PROVIDER || "openrouter"
    // The model a local choice needs (auto resolves to whatever is present).
    readonly property string missingModel:
        (sec.engine === "lite" || sec.engine === "standard") && sec.st["model_" + sec.engine] !== "present"
        ? sec.engine : ""

    // ── Roving-focus contract with the panel ──────────────────────────────────
    readonly property var navKeys: {
        if (!sec.loaded) return [];
        if (!sec.installed) return ["voice:install"];
        const k = ["voice:engine"];
        if (sec.missingModel) k.push("voice:pull");
        if (sec.engine === "cloud") k.push("voice:provider", "voice:key");
        k.push("voice:lang", "voice:autolisten", "voice:autosend", "voice:silence", "voice:preview",
               "voice:dictmode", "voice:dictsend", "voice:dictpos", "voice:typemethod");
        return k;
    }
    function itemFor(key) {
        return ({
            "voice:install": installRow, "voice:engine": engineRow, "voice:pull": pullRow,
            "voice:provider": providerRow, "voice:key": keyField, "voice:lang": langRow,
            "voice:autolisten": listenRow, "voice:autosend": sendRow,
            "voice:silence": silenceRow, "voice:preview": previewRow,
            "voice:dictmode": dictModeRow, "voice:dictsend": dictSendRow,
            "voice:dictpos": dictPosRow, "voice:typemethod": typeMethodRow,
        })[key] || null;
    }

    // ── Options ───────────────────────────────────────────────────────────────
    function opt(id, key) { return { id: id, label: Strings.t(key) }; }
    function secs(n) { return Strings.t("hub.voiceSeconds").replace("%n%", n); }
    function modelNote(name) {
        return sec.st["model_" + name] === "present" ? "" : " · " + Strings.t("hub.voiceNotDownloaded");
    }
    readonly property var engineOptions: [
        { id: "auto",     label: Strings.t("hub.voiceEngine.auto") },
        { id: "lite",     label: Strings.t("hub.voiceEngine.lite") + sec.modelNote("lite") },
        { id: "standard", label: Strings.t("hub.voiceEngine.standard") + sec.modelNote("standard") },
        { id: "cloud",    label: Strings.t("hub.voiceEngine.cloud") },
    ]
    readonly property var providerOptions: [
        { id: "openrouter", label: "OpenRouter" }, { id: "openai", label: "OpenAI" }, { id: "groq", label: "Groq" },
    ]
    readonly property var langOptions: [
        sec.opt("auto", "hub.voiceLang.auto"), { id: "ru", label: "Русский" }, { id: "en", label: "English" },
    ]
    readonly property var onOff: [ sec.opt("on", "bar.on"), sec.opt("off", "bar.off") ]
    readonly property var autosendOptions: [ sec.opt("off", "hub.voiceAutosend.off") ]
        .concat([1, 2, 3, 4, 5].map(n => ({ id: String(n), label: Strings.t("hub.voiceAutosendAfter").replace("%n%", n) })))
    readonly property var silenceOptions: [ sec.opt("off", "hub.voiceSilence.off") ]
        .concat([1, 2, 3, 5, 10].map(n => ({ id: String(n), label: sec.secs(n) })))
    readonly property var previewOptions: [
        sec.opt("auto", "hub.voicePreview.auto"), sec.opt("on", "bar.on"), sec.opt("off", "bar.off"),
    ]
    readonly property var dictModeOptions: [
        sec.opt("toggle", "hub.voiceDictateMode.toggle"), sec.opt("hold", "hub.voiceDictateMode.hold"),
    ]
    readonly property var dictSendOptions: [ sec.opt("off", "hub.voiceDictateAutosend.off") ]
        .concat([1, 2, 3, 4, 5].map(n => ({ id: String(n), label: Strings.t("hub.voiceDictateAutosendAfter").replace("%n%", n) })))
    readonly property var dictPosOptions: [
        sec.opt("bottom", "hub.voiceDictatePosition.bottom"), sec.opt("top", "hub.voiceDictatePosition.top"),
    ]
    readonly property var typeMethodOptions: [
        sec.opt("type", "hub.voiceTypeMethod.type"), sec.opt("paste", "hub.voiceTypeMethod.paste"),
    ]
    function labelOf(opts, id) { for (const o of opts) if (o.id === id) return o.label; return id || "—"; }

    // ── UI ────────────────────────────────────────────────────────────────────
    HubSection { width: parent.width; text: Strings.t("hub.voiceTitle"); visible: sec.loaded }

    HubRow {
        id: installRow
        visible: sec.loaded && !sec.installed
        width: parent.width
        icon: "audio-input-microphone"; glyph: String.fromCodePoint(0xf036c)
        label: Strings.t("hub.voiceInput")
        sublabel: Strings.t("hub.voiceRequiresPack")
        actionText: Strings.t("hub.install")
        focused: sec.focusedKey === "voice:install"
        onActivated: {
            Quickshell.execDetached(Term.execHold(["sudo", "w-pack", "install", "ai-voice"]));
            Overlays.close("hub");
        }
    }

    Column {
        visible: sec.loaded && sec.installed
        width: parent.width
        spacing: 10

        SelectRow {
            id: engineRow
            width: parent.width
            icon: "audio-input-microphone"; glyph: String.fromCodePoint(0xf036c)
            label: Strings.t("hub.voiceEngine")
            options: sec.engineOptions
            currentId: sec.cf.ENGINE || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:engine"
            onActivated: sec.dropdown.openMenu(engineRow, options, currentId, (id) => sec.set("ENGINE", id))
        }
        HubRow {
            id: pullRow
            visible: sec.missingModel !== ""
            width: parent.width
            icon: "download"; glyph: String.fromCodePoint(0xf01da)
            label: Strings.t("hub.voiceModelMissing")
            actionText: Strings.t("hub.voiceDownload")
            focused: sec.focusedKey === "voice:pull"
            onActivated: {
                Quickshell.execDetached(Term.execHold(["w-voice", "model", "pull", sec.missingModel]));
                Overlays.close("hub");
            }
        }

        // Cloud: provider + its key. The key is the same keyring entry the assistant's
        // profiles use (`w-ai key set <provider>`), so one stored for OpenRouter here
        // or in a profile serves both — the hint under the field says so.
        Column {
            visible: sec.engine === "cloud"
            width: parent.width
            spacing: 10

            SelectRow {
                id: providerRow
                width: parent.width
                icon: "network-server"; glyph: String.fromCodePoint(0xf015f)
                label: Strings.t("hub.voiceProvider")
                options: sec.providerOptions
                currentId: sec.cf.CLOUD_PROVIDER || ""
                value: sec.labelOf(options, currentId)
                focused: sec.focusedKey === "voice:provider"
                onActivated: sec.dropdown.openMenu(providerRow, options, currentId, (id) => sec.set("CLOUD_PROVIDER", id))
            }
            Column {
                id: keyCol
                width: parent.width
                spacing: 6
                leftPadding: 32
                readonly property bool hasKey: sec.st.cloud_key === "present"

                Row {
                    spacing: 6
                    Text { text: Strings.t("hub.aiKey"); color: Colors.muted; font.family: Fonts.family; font.pixelSize: 11 }
                    Text {
                        text: keyCol.hasKey ? ("✓ " + Strings.t("hub.aiKeySet")) : Strings.t("hub.aiKeyMissing")
                        color: keyCol.hasKey ? Colors.accentInk : Colors.muted
                        font.family: Fonts.family; font.pixelSize: 11
                    }
                }
                Item {
                    width: parent.width - 32
                    implicitHeight: keyField.implicitHeight
                    Rectangle {
                        anchors { fill: parent; leftMargin: -8; rightMargin: -8; topMargin: -4; bottomMargin: -4 }
                        radius: Geometry.radiusSm
                        visible: sec.focusedKey === "voice:key" && !keyField.input.activeFocus
                        color: Colors.hover
                    }
                    WSecretField {
                        id: keyField
                        width: parent.width
                        placeholder: Strings.t("hub.aiKeyPlaceholder")
                        hasKey: keyCol.hasKey
                        busy: saveKeyProc.running
                        onSave: (text) => sec.saveKey(text)
                        onRemove: { rmKeyProc.command = ["w-ai", "key", "rm", sec.provider]; rmKeyProc.running = true; }
                        input.Keys.onTabPressed: if (sec.keyReturnFocus) sec.keyReturnFocus.forceActiveFocus()
                        input.Keys.onEscapePressed: if (sec.keyReturnFocus) sec.keyReturnFocus.forceActiveFocus()
                    }
                }
                Text {
                    width: parent.width - 32
                    text: Strings.t("hub.voiceKeyShared")
                    color: Colors.muted
                    font.family: Fonts.family; font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }
        }

        SelectRow {
            id: langRow
            width: parent.width
            icon: "preferences-desktop-locale"; glyph: String.fromCodePoint(0xf05ca)
            label: Strings.t("hub.voiceLang")
            options: sec.langOptions
            currentId: sec.cf.LANG || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:lang"
            onActivated: sec.dropdown.openMenu(langRow, options, currentId, (id) => sec.set("LANG", id))
        }
        SelectRow {
            id: listenRow
            width: parent.width
            icon: "audio-input-microphone"; glyph: String.fromCodePoint(0xf036c)
            label: Strings.t("hub.voiceAutolisten")
            options: sec.onOff
            currentId: sec.cf.AUTOLISTEN || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:autolisten"
            onActivated: sec.dropdown.openMenu(listenRow, options, currentId, (id) => sec.set("AUTOLISTEN", id))
        }
        SelectRow {
            id: sendRow
            width: parent.width
            icon: "mail-send"; glyph: String.fromCodePoint(0xf048a)
            label: Strings.t("hub.voiceAutosend")
            options: sec.autosendOptions
            currentId: sec.cf.PALETTE_AUTOSEND || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:autosend"
            onActivated: sec.dropdown.openMenu(sendRow, options, currentId, (id) => sec.set("PALETTE_AUTOSEND", id))
        }
        SelectRow {
            id: silenceRow
            width: parent.width
            icon: "media-playback-stop"; glyph: String.fromCodePoint(0xf04db)
            label: Strings.t("hub.voiceSilence")
            options: sec.silenceOptions
            currentId: sec.cf.SILENCE_STOP || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:silence"
            onActivated: sec.dropdown.openMenu(silenceRow, options, currentId, (id) => sec.set("SILENCE_STOP", id))
        }
        SelectRow {
            id: previewRow
            width: parent.width
            icon: "view-preview"; glyph: String.fromCodePoint(0xf0208)
            label: Strings.t("hub.voicePreview")
            options: sec.previewOptions
            currentId: sec.cf.PREVIEW || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:preview"
            onActivated: sec.dropdown.openMenu(previewRow, options, currentId, (id) => sec.set("PREVIEW", id))
        }

        // ── Dictation (Super+Shift+W into the focused window) ──────────────────
        HubSection { width: parent.width; text: Strings.t("hub.voiceDictateTitle") }
        SelectRow {
            id: dictModeRow
            width: parent.width
            icon: "input-keyboard"; glyph: String.fromCodePoint(0xf030c)
            label: Strings.t("hub.voiceDictateMode")
            options: sec.dictModeOptions
            currentId: sec.cf.DICTATE_MODE || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:dictmode"
            onActivated: sec.dropdown.openMenu(dictModeRow, options, currentId, (id) => sec.set("DICTATE_MODE", id))
        }
        SelectRow {
            id: dictSendRow
            width: parent.width
            icon: "mail-send"; glyph: String.fromCodePoint(0xf048a)
            label: Strings.t("hub.voiceDictateAutosend")
            options: sec.dictSendOptions
            currentId: sec.cf.DICTATE_AUTOSEND || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:dictsend"
            onActivated: sec.dropdown.openMenu(dictSendRow, options, currentId, (id) => sec.set("DICTATE_AUTOSEND", id))
        }
        SelectRow {
            id: dictPosRow
            width: parent.width
            icon: "view-restore"; glyph: String.fromCodePoint(0xf0379)
            label: Strings.t("hub.voiceDictatePosition")
            options: sec.dictPosOptions
            currentId: sec.cf.DICTATE_POSITION || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:dictpos"
            onActivated: sec.dropdown.openMenu(dictPosRow, options, currentId, (id) => sec.set("DICTATE_POSITION", id))
        }
        SelectRow {
            id: typeMethodRow
            width: parent.width
            icon: "edit-paste"; glyph: String.fromCodePoint(0xf0192)
            label: Strings.t("hub.voiceTypeMethod")
            options: sec.typeMethodOptions
            currentId: sec.cf.TYPE_METHOD || ""
            value: sec.labelOf(options, currentId)
            focused: sec.focusedKey === "voice:typemethod"
            onActivated: sec.dropdown.openMenu(typeMethodRow, options, currentId, (id) => sec.set("TYPE_METHOD", id))
        }
    }

    // Save by piping to `w-ai key set <provider>` over stdin — the key never rides an
    // argv, a log or the disk (same idiom as the profile editor's key block).
    Process {
        id: saveKeyProc
        property string pending: ""
        onStarted: { write(saveKeyProc.pending); saveKeyProc.pending = ""; stdinEnabled = false; }
        onExited: sec.reload()
    }
    function saveKey(key) {
        const k = key.trim();
        if (k === "") return;
        saveKeyProc.pending = k;
        saveKeyProc.stdinEnabled = true;
        saveKeyProc.command = ["w-ai", "key", "set", sec.provider];
        saveKeyProc.running = true;
    }
    Process { id: rmKeyProc; onExited: sec.reload() }
}
