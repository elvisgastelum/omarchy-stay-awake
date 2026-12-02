import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// Black layer over every screen while clean mode runs. It takes keyboard
// focus and swallows every key and click, as a second guard behind the
// keyboard being turned off in Hyprland.
//   armed:  "Clean mode in 3" - Esc or a click-and-hold cancels.
//   active: dark; hold the trackpad still for 3 s to end early.
Scope {
  id: root

  property var cleanState: null
  property var strings: null
  property string fontFamily: Style.font.family
  signal stopRequested()

  readonly property bool armed: cleanState !== null && cleanState.phase === "armed"
  property real now: Date.now()
  readonly property int engageIn: cleanState ? Model.secondsLeft(cleanState.engageAt, now) : 0
  readonly property int remainingSeconds: cleanState ? Model.secondsLeft(cleanState.deadline, now) : 0

  readonly property int holdMs: 3000
  readonly property real holdSlop: 24

  function t(key) { return root.strings ? root.strings.t(key) : key }

  function clockText(seconds) {
    var m = Math.floor(seconds / 60)
    var s = seconds % 60
    return Commons.I18n.formatNumber(m) + ":" + (s < 10 ? "0" : "") + Commons.I18n.formatNumber(s)
  }

  Timer {
    interval: 250
    running: root.cleanState !== null
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = Date.now()
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      color: "black"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "elvisgastelum-clean-mode"

      property real holdProgress: 0

      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) {
          if (root.armed && event.key === Qt.Key_Escape) root.stopRequested()
          event.accepted = true
        }
        Keys.onReleased: function(event) { event.accepted = true }

        MouseArea {
          id: hold
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          hoverEnabled: true
          property real startX: 0
          property real startY: 0

          function cancel() {
            holdTimer.stop()
            holdAnim.stop()
            win.holdProgress = 0
          }

          onPressed: function(mouse) {
            startX = mouse.x
            startY = mouse.y
            holdTimer.restart()
            holdAnim.restart()
          }
          onPositionChanged: function(mouse) {
            if (!holdTimer.running) return
            if (Math.abs(mouse.x - startX) > root.holdSlop || Math.abs(mouse.y - startY) > root.holdSlop)
              cancel()
          }
          onReleased: cancel()
          onCanceled: cancel()
          onWheel: function(wheel) { wheel.accepted = true }

          Timer {
            id: holdTimer
            interval: root.holdMs
            onTriggered: {
              hold.cancel()
              root.stopRequested()
            }
          }

          NumberAnimation {
            id: holdAnim
            target: win
            property: "holdProgress"
            from: 0
            to: 1
            duration: root.holdMs
          }
        }

        Column {
          anchors.centerIn: parent
          spacing: Style.space(14)
          width: Math.min(parent.width - Style.space(64), Style.space(520))

          Text {
            textFormat: Text.PlainText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.armed
              ? root.t("clean.overlay.armed").arg(Commons.I18n.formatNumber(Math.max(1, root.engageIn)))
              : root.t("clean.overlay.active").arg(root.clockText(root.remainingSeconds))
            color: root.armed ? "#d8d8d8" : "#3a3a3a"
            font.family: root.fontFamily
            font.pixelSize: Style.font.display
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: root.t(root.armed ? "clean.overlay.armedHint" : "clean.overlay.activeHint")
            color: root.armed ? "#9a9a9a" : "#2a2a2a"
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Style.space(240)
            height: Style.space(4)
            radius: height / 2
            color: "#1a1a1a"
            opacity: win.holdProgress > 0 ? 1 : 0

            Rectangle {
              width: parent.width * win.holdProgress
              height: parent.height
              radius: parent.radius
              color: "#5a5a5a"
            }
          }
        }
      }
    }
  }
}
