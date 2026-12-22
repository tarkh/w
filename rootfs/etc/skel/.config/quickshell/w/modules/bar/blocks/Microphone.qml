// W Linux bar block — microphone-in-use indicator.
// Present only while some application records from a real microphone (core/MicUse reads
// that from the PipeWire graph; capturing the system's output does not count). An app
// that merely holds the microphone open keeps it lit: that is what access means.
// Hover names the applications. The icon breathes while the one listening is W itself —
// dictation (Super+Shift+W) or the Super+W palette.
//
// LMB finishes a running dictation (the phrase being spoken is still typed), otherwise
// opens the audio panel. RMB always opens the audio panel, where the microphone is
// muted or switched — also mid-dictation, when LMB means stop.
import QtQuick
import qs.core
import qs.modules.bar

Item {
    id: block
    property var settings: ({})

    readonly property bool pulse:      settings.pulse      !== undefined ? settings.pulse      : true
    readonly property int  fontSize:   settings.fontSize   !== undefined ? settings.fontSize   : 12
    readonly property var  zoneRadius: settings.zoneRadius !== undefined ? settings.zoneRadius : BarConfig.radiusZone
    readonly property var  zonePad:    settings.zonePadding || ({})
    readonly property int padL: BarConfig.padOf(zonePad, "left",   BarConfig.padZoneH)
    readonly property int padR: BarConfig.padOf(zonePad, "right",  BarConfig.padZoneH)
    readonly property int padT: BarConfig.padOf(zonePad, "top",    BarConfig.padZoneV)
    readonly property int padB: BarConfig.padOf(zonePad, "bottom", BarConfig.padZoneV)

    readonly property bool barVisible: MicUse.active

    implicitWidth:  zone.implicitWidth
    implicitHeight: parent ? parent.height : zone.implicitHeight

    Rectangle {
        id: zone
        anchors.centerIn: parent
        height: parent.height - block.padT - block.padB
        implicitWidth: Math.max(glyph.implicitWidth + block.padL + block.padR, BarConfig.minSquare ? height : 0)
        radius: BarConfig.elemRadius(block.zoneRadius, height, 0)
        color:  BarConfig.col(block.settings.zoneColor, block.settings.zoneOpacity)
        border.width: BarConfig.zoneBorderWidth(block.settings)
        border.color: BarConfig.zoneBorderColor(block.settings)

        ClickFlash {
            id: flash
            anchors.fill: parent
            radius: zone.radius
            colorLeft:   block.settings.clickColorLeft
            colorRight:  block.settings.clickColorRight
            apexOpacity: block.settings.clickOpacity  !== undefined ? block.settings.clickOpacity  : 0.5
            duration:    block.settings.clickDuration !== undefined ? block.settings.clickDuration : Motion.base
        }

        Text {
            id: glyph
            anchors.left: parent.left
            anchors.leftMargin: BarConfig.minSquare ? (zone.width - glyph.implicitWidth) / 2 : block.padL
            anchors.verticalCenter: parent.verticalCenter
            text: BarConfig.glyph(block.settings.icon, "microphone", Glyphs.micOn)
            font.family: Fonts.mono
            font.pixelSize: block.fontSize
            color: BarConfig.col(
                block.settings.iconColor   !== undefined ? block.settings.iconColor   : "accentInk",
                block.settings.iconOpacity !== undefined ? block.settings.iconOpacity : 1.0)

            SequentialAnimation on opacity {
                running: block.pulse && block.barVisible && VoiceService.active
                loops: Animation.Infinite
                onStopped: glyph.opacity = 1
                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 900; easing.type: Easing.InOutSine }
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: BarConfig.cursor(block.settings.cursor, Qt.PointingHandCursor)
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (mouse) => flash.pulse(mouse.button)
            onClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton && VoiceService.active && VoiceService.owner === "dictate")
                    VoiceService.dictateStop();
                else Overlays.toggle("volumecontrol");
            }
        }
    }

    BarToolTip {
        target: zone
        text: Strings.t("bar.microphone.inUse") + "\n" + MicUse.apps.join("\n")
        shown: ma.containsMouse && block.barVisible
    }
}
