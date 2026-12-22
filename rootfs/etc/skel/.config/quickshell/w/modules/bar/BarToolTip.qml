// W Linux — tooltip for a bar block.
// core/WToolTip draws inside its own window, and the bar's window is exactly as tall
// as the bar, so it would be clipped there. This one is a popup surface of its own,
// on the side of the bar that faces the screen. Same look and delay as WToolTip.
// Declare it in the block and bind `shown` to the hover state.
import Quickshell
import QtQuick
import qs.core
import qs.modules.bar

PopupWindow {
    id: root
    required property Item target
    property string text: ""
    property bool shown: false

    readonly property bool below: BarConfig.position === "top"
    readonly property int gap: 6

    anchor.item: root.target
    anchor.edges:   root.below ? Edges.Bottom : Edges.Top
    anchor.gravity: root.below ? Edges.Bottom : Edges.Top
    color: "transparent"
    implicitWidth:  box.implicitWidth
    implicitHeight: box.implicitHeight + root.gap
    mask: Region {}                     // never takes the pointer from the bar
    visible: false

    onShownChanged: if (root.shown) delay.restart(); else { delay.stop(); root.visible = false; }
    Timer { id: delay; interval: 300; onTriggered: root.visible = true }

    Rectangle {
        id: box
        y: root.below ? root.gap : 0
        implicitWidth:  label.implicitWidth + 16
        implicitHeight: label.implicitHeight + 16
        color: Colors.surface
        border.color: Colors.border
        border.width: Geometry.border
        radius: Geometry.radiusSm
        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            textFormat: Text.PlainText      // application names are foreign text
            color: Colors.text
            font.family: Fonts.family
            font.pixelSize: 12
        }
    }
}
