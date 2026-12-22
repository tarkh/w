pragma Singleton

// W Linux — who is recording from a real microphone right now, system-wide.
// Read from the PipeWire graph itself, so it covers every application, not only W's
// own voice input. A recording is an ACTIVE link group from a source device into a
// capture stream; that one rule already leaves out:
//   · output capture (a screen recorder's system sound, cava): a sink's `.monitor` is
//     not a node of its own — the link's source is the sink;
//   · a paused stream, or an idle effects chain: its links exist but are not active.
// Level meters (pavucontrol, wiremix) do open the microphone, but only to draw a bar
// while their own window is up; they mark their streams and are skipped.
//
// A lazy singleton: nothing is tracked until the bar's `microphone` block (or another
// reader) first touches it. See quickshell-bar.md.
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    readonly property var captures: Pipewire.linkGroups.values.filter(g => g && g.source && g.target
        && g.target.isStream && !g.source.isStream && !g.source.isSink
        && (g.source.type & PwNodeType.Audio))

    // Names of the recording applications, each once.
    readonly property var apps: {
        const names = [];
        for (const g of root.captures) {
            if (g.state !== PwLinkState.Active || root.isMeter(g.target)) continue;
            const n = g.target;
            const name = n.properties["application.name"] || n.description || n.name;
            if (names.indexOf(name) < 0) names.push(name);
        }
        return names;
    }
    readonly property bool active: root.apps.length > 0

    function isMeter(node) {
        const p = node.properties;
        return p["stream.monitor"] === "true"
            || p["media.category"] === "Monitor" || p["media.category"] === "Manager";
    }

    // Link state and node properties are only live on bound objects.
    PwObjectTracker { objects: root.captures.concat(root.captures.map(g => g.target)) }
}
