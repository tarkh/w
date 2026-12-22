// W Linux — the dictation pill: what Super+Shift+W is doing, on the monitor it was
// pressed on, at the bottom (or top, DICTATE_POSITION) centre. A layer surface that
// never takes the keyboard (the text goes to the window underneath) and never takes
// a click (empty mask), like the OSD. Not a notification: dictation is a STATE that
// lasts as long as you talk, and a toast would time out, stack, or vanish under DND.
//
// Shows: the microphone with a loudness halo, the state line (listening / waiting
// for the window / countdown to Enter / an error in red), up to two lines of the
// phrase being spoken, and a check mark for a moment each time a phrase went out.
import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.modules.bar
import qs.modules.notifications

PanelWindow {
    id: win

    required property var ctl           // the Dictation controller
    property bool shown: false

    readonly property bool failed: win.ctl.error !== ""
    readonly property bool top: VoiceService.dictatePosition === "top"

    screen: win.ctl.screen
    visible: win.shown || card.opacity > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "quickshell:dictation"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    readonly property string status:
          win.failed ? Strings.t(win.ctl.error)
        : !win.ctl.engaged ? ""            // the last phrase went out; the pill fades
        : win.ctl.awaitingRelease ? Strings.t("dictate.release")
        : win.ctl.waiting ? Strings.t("dictate.waiting")
        : win.ctl.counting ? Strings.t("dictate.autosend").replace("%n%", win.ctl.autosendLeft)
        : VoiceService.state === "recognizing" || !win.ctl.listening ? Strings.t("dictate.recognizing")
        : win.ctl.hold ? Strings.t("dictate.holding")
        : Strings.t("dictate.listening")

    Rectangle {
        id: card
        x: Math.round((parent.width - width) / 2)
        y: win.top ? BarConfig.contentTop + NotifConfig.osdMarginTopOffset
                   : parent.height - height - BarConfig.contentBottom - NotifConfig.osdMarginTopOffset
        width: 520
        height: Math.max(56, row.implicitHeight + 20)
        radius: NotifConfig.radius
        color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, NotifConfig.surfaceOpacity)
        border.color: win.failed ? Colors.dangerBorder : Colors.border
        border.width: NotifConfig.border

        opacity: win.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.bezierCurve }
        }
        transformOrigin: win.top ? Item.Top : Item.Bottom
        scale: win.shown ? 1 : 0.96
        Behavior on scale {
            NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.bezierCurve }
        }

        Row {
            id: row
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 16 }
            spacing: 12

            // Microphone: accent fill + loudness halo while listening; a check mark
            // for a moment after each phrase went out; the countdown digit.
            Rectangle {
                id: mic
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: width / 2
                readonly property bool live: win.ctl.listening && !win.failed
                color: win.failed ? Colors.dangerBorder : mic.live ? Colors.accent : Colors.hover

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.color: Colors.accent
                    border.width: 2
                    visible: mic.live
                    scale: 1 + VoiceService.level * 0.5
                    opacity: 0.25 + VoiceService.level * 0.6
                    Behavior on scale { NumberAnimation { duration: 80 } }
                }
                Text {
                    anchors.centerIn: parent
                    text: win.failed ? String.fromCodePoint(0xf0026)                  // nf-md-alert
                        : win.ctl.flashing ? String.fromCodePoint(0xf012c)            // nf-md-check
                        : win.ctl.counting ? String(win.ctl.autosendLeft)
                        : String.fromCodePoint(0xf036c)                               // nf-md-microphone
                    color: win.failed ? Colors.dangerFg : mic.live ? Colors.accentFg : Colors.accentInk
                    font.family: Fonts.family
                    font.pixelSize: 18
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - mic.width - parent.spacing
                spacing: 3

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: win.status
                    color: win.failed ? Colors.dangerBorder : Colors.muted
                    font.family: Fonts.family
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: text !== "" && !win.failed
                    // Two lines at most, and the END of a long phrase is the part
                    // being spoken: cut from the front (multi-line text only
                    // elides on the right).
                    text: win.ctl.preview.length > 140 ? "…" + win.ctl.preview.slice(-140) : win.ctl.preview
                    color: Colors.text
                    font.family: Fonts.family
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }
    }
}
