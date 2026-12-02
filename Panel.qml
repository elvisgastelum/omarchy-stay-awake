import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Two tabs in one dropdown, so stay-awake and clean mode share a single bar
// icon: Stay Awake (on/off and timed presets) and Clean Mode (duration and
// start). All state lives on the host widget; this only draws it.
Panel {
  id: root
  moduleName: "elvisgastelum.stay-awake"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var strings: null
  readonly property var barIdentity: hostWidget || root

  readonly property color fg: bar ? bar.foreground : Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  property string tab: "awake"
  property int cleanChoice: hostWidget ? hostWidget.cleanSeconds : 60
  readonly property var cleanOptions: [30, 60, 120, 300]

  function t(key) { return root.strings ? root.strings.t(key) : key }

  function secondsLabel(seconds) {
    if (!root.strings) return String(seconds)
    if (seconds < 60) return root.strings.tn("duration.seconds", seconds).arg(Commons.I18n.formatNumber(seconds))
    var m = Math.round(seconds / 60)
    return root.strings.tn("duration.minutes", m).arg(Commons.I18n.formatNumber(m))
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  readonly property var w: hostWidget

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        ButtonGroup {
          anchors.horizontalCenter: parent.horizontalCenter
          focusable: false
          foreground: root.fg
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          value: root.tab
          options: [
            { value: "awake", label: root.t("tab.awake"), icon: "" },
            { value: "clean", label: root.t("tab.clean"), icon: "\udb80\udce2" }
          ]
          onChanged: function(value) { root.tab = value }
        }

        PanelSeparator { foreground: root.fg }

        // ---- Stay Awake ----
        Column {
          visible: root.tab === "awake"
          width: parent.width
          spacing: Style.space(12)

          PanelHero {
            title: root.t("name")
            foreground: root.fg
            fontFamily: root.fontFamily
            meta: !root.w ? ""
              : root.w.timed ? root.t("panel.awake.timed").arg(root.w.durationText(root.w.remaining.total))
              : root.t(root.w.stayAwake ? "panel.awake.on" : "panel.awake.off")
            iconComponent: Text {
              textFormat: Text.PlainText
              text: ""
              color: root.fg
              opacity: root.w && root.w.stayAwake ? 1 : 0.5
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
            }
          }

          Button {
            width: parent.width
            text: root.t(root.w && root.w.stayAwake ? "panel.awake.turnOff" : "panel.awake.turnOn")
            active: !!(root.w && root.w.stayAwake && !root.w.timed)
            foreground: root.fg
            fontFamily: root.fontFamily
            bordered: true
            onClicked: if (root.w) root.w.toggle()
          }

          Text {
            textFormat: Text.PlainText
            text: root.t("panel.awake.for")
            color: root.fg
            opacity: 0.6
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Flow {
            width: parent.width
            spacing: Style.space(8)

            Repeater {
              model: root.w ? root.w.presets : []

              Button {
                required property var modelData
                text: root.w.durationText(modelData)
                active: root.w.timed && root.w.timer.minutes === modelData
                foreground: root.fg
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                bordered: true
                onClicked: root.w.stayAwakeFor(modelData)
              }
            }
          }
        }

        // ---- Clean Mode ----
        Column {
          visible: root.tab === "clean"
          width: parent.width
          spacing: Style.space(12)

          PanelHero {
            title: root.t("tab.clean")
            foreground: root.fg
            fontFamily: root.fontFamily
            meta: root.t("panel.clean.meta")
            iconComponent: Text {
              textFormat: Text.PlainText
              text: "\udb80\udce2"
              color: root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
            }
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.t("panel.clean.help")
            color: root.fg
            opacity: 0.6
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Flow {
            width: parent.width
            spacing: Style.space(8)

            Repeater {
              model: root.cleanOptions

              Button {
                required property var modelData
                text: root.secondsLabel(modelData)
                active: root.cleanChoice === modelData
                foreground: root.fg
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                bordered: true
                onClicked: root.cleanChoice = modelData
              }
            }
          }

          Button {
            width: parent.width
            text: root.w && root.w.cleanActive
              ? root.t("panel.clean.stop")
              : root.t("panel.clean.start").arg(root.secondsLabel(root.cleanChoice))
            foreground: root.fg
            fontFamily: root.fontFamily
            bordered: true
            onClicked: {
              if (!root.w) return
              if (root.w.cleanActive) {
                root.w.stopCleanMode()
              } else {
                root.close()
                root.w.startCleanMode(root.cleanChoice)
              }
            }
          }
        }
      }
    }
  }
}
