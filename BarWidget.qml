import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// A mug that keeps the system awake, plus clean mode (keyboard off, screen
// dark) in the same dropdown. The icon only shows while one of them is on;
// the Omarchy menu entries start them when it is hidden.
//
// Bar widgets do not get Omarchy's first-party services, so stay-awake goes
// through the public interface: `omarchy toggle idle` to change state, and the
// flag file the idle service itself watches to read it. A timed preset adds a
// deadline in a state file of its own so a shell reload does not lose it.
// Clean mode runs in bin/clean-mode, outside the shell, so its watchdog brings
// the keyboard back even if the shell dies; this widget only watches its state
// file and draws the overlay.
BarWidget {
  id: root
  moduleName: "elvisgastelum.stay-awake"

  readonly property string mugIcon: ""
  readonly property string broomIcon: "󰃢"
  readonly property string indicatorDir: Quickshell.env("HOME") + "/.local/state/omarchy/indicators"
  property bool serviceReady: false
  property bool stayAwake: false

  readonly property var presets: Model.parsePresets(setting("presets", "30,60,120"))
  readonly property bool showCountdown: {
    var v = setting("showCountdown", true)
    return v !== false && v !== "false"
  }
  readonly property int cleanSeconds: Model.cleanSeconds(setting("cleanSeconds", 60))

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/elvisgastelum.stay-awake"
  property var timer: null          // { deadline: epochMs, minutes: preset } or null
  property bool stateLoaded: false
  property real now: Date.now()

  readonly property bool timed: stayAwake && timer !== null
  readonly property var remaining: Model.splitRemaining(timed ? timer.deadline - now : 0)
  readonly property int nextMinutes: Model.nextPreset(presets, timed ? timer.minutes : 0)

  readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/elvisgastelum.stay-awake"
  readonly property string cleanHelper: String(Qt.resolvedUrl("bin/clean-mode")).replace(/^file:\/\//, "")
  property var cleanState: null     // { phase, engageAt, deadline } or null
  readonly property bool cleanActive: cleanState !== null

  // Shape contract for shell summon/hide/toggle routing.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  function open() { if (panelLoader.item) panelLoader.item.open() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function togglePanel() { if (panelLoader.item) panelLoader.item.toggle() }
  function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch() }

  // Peeks in, dimmed, while the pointer is on the bar, the same way the
  // built-in indicators (reminder, screen recording) reveal their inactive
  // icons, so it stays discoverable while off. A panel that asks the bar to
  // hold the peek closed (the clock's) hides it again.
  readonly property bool revealed: bar !== null && bar.centerSectionRevealHeld === true
    && bar.centerHoverRevealSuppressed !== true

  // Stays on the bar while the panel is open, so turning stay-awake off from
  // the panel does not pull the panel's anchor away.
  visible: stayAwake || cleanActive || opened || revealed
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function durationText(minutes) {
    if (minutes < 60) return strings.tn("duration.minutes", minutes).arg(Commons.I18n.formatNumber(minutes))
    var h = Math.floor(minutes / 60)
    var m = minutes % 60
    if (m === 0) return strings.tn("duration.hours", h).arg(Commons.I18n.formatNumber(h))
    return strings.t("duration.hoursMinutes").arg(Commons.I18n.formatNumber(h)).arg(Commons.I18n.formatNumber(m))
  }

  function countdownText() {
    if (remaining.hours > 0)
      return strings.t("countdown.hoursMinutes").arg(Commons.I18n.formatNumber(remaining.hours)).arg(Commons.I18n.formatNumber(remaining.minutes))
    return strings.t("countdown.minutes").arg(Commons.I18n.formatNumber(remaining.minutes))
  }

  function setStayAwake(enabled) {
    root.stayAwake = enabled   // optimistic; the watcher confirms it
    toggleProc.command = ["omarchy-toggle-idle", enabled ? "stay-awake" : "allow-idle"]
    toggleProc.running = true
  }

  function probe() {
    if (!probeProc.running) probeProc.running = true
  }

  function writeTimer(value) {
    root.timer = value
    timerFile.setText(value ? Model.formatState(value.deadline, value.minutes) : "")
  }

  function stayAwakeFor(minutes) {
    root.now = Date.now()
    writeTimer({ deadline: root.now + minutes * 60000, minutes: minutes })
    setStayAwake(true)
  }

  function allowIdle() {
    writeTimer(null)
    setStayAwake(false)
  }

  function toggle() {
    if (root.stayAwake) {
      allowIdle()
    } else {
      writeTimer(null)
      setStayAwake(true)
    }
  }

  function cyclePreset() {
    if (root.nextMinutes > 0) stayAwakeFor(root.nextMinutes)
    else allowIdle()
  }

  // Ends an expired timer, and drops a stale one when stay-awake was turned
  // off somewhere else (the built-in indicator, `omarchy toggle idle`).
  function reconcile() {
    if (!root.serviceReady || !root.stateLoaded || root.timer === null) return
    if (!root.stayAwake) {
      writeTimer(null)
      return
    }
    root.now = Date.now()
    if (root.timer.deadline <= root.now) allowIdle()
  }

  function runClean(args) {
    var p = cleanProc.createObject(root, { command: ["bash", root.cleanHelper].concat(args) })
    p.running = true
  }

  function startCleanMode(seconds) {
    runClean(["start", String(Model.cleanSeconds(seconds))])
  }

  function stopCleanMode() {
    runClean(["stop"])
  }

  // One bar per monitor means one widget per monitor; only the first draws
  // the overlay (it already covers every screen). If the bar cannot say which
  // one that is, every instance draws it, which still works.
  function isOverlayOwner() {
    var items = root.bar && typeof root.bar.moduleWidgets === "function" ? root.bar.moduleWidgets(root.moduleName) : []
    var index = items ? Array.prototype.indexOf.call(items, root) : -1
    return index <= 0
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.settings = root.settings
    target.anchorItem = button
    target.hostWidget = root
    target.strings = strings
  }

  onServiceReadyChanged: reconcile()
  onStayAwakeChanged: reconcile()
  onStateLoadedChanged: reconcile()
  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()
  Component.onCompleted: probe()

  Process {
    running: true
    command: ["mkdir", "-p", root.stateDir, root.indicatorDir, root.runDir]
    onExited: cleanFile.reload()
  }

  Process {
    id: toggleProc
    onExited: root.probe()
  }

  // Same source of truth as `omarchy toggle idle status`: the flag file.
  Process {
    id: probeProc
    command: ["test", "-f", root.indicatorDir + "/stay-awake"]
    onExited: function(exitCode) {
      if (toggleProc.running) return   // stale read; toggleProc re-probes when done
      root.stayAwake = exitCode === 0
      root.serviceReady = true
      root.reconcile()
    }
  }

  // The idle service watches this directory the same way.
  FileView {
    path: root.indicatorDir
    printErrors: false
    watchChanges: true
    onFileChanged: root.probe()
  }

  // Backstop in case a directory event is missed.
  Timer { interval: 30000; running: true; repeat: true; onTriggered: root.probe() }

  FileView {
    id: timerFile
    path: root.stateDir + "/timer"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      root.timer = Model.parseState(text())
      root.stateLoaded = true
    }
    onLoadFailed: function() {
      root.timer = null
      root.stateLoaded = true
    }
  }

  // Ticks only while a timed preset runs; minute resolution is enough.
  Timer {
    interval: 5000
    running: root.timed
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.now = Date.now()
      root.reconcile()
    }
  }

  // ---- Clean mode ----

  Component {
    id: cleanProc
    Process {
      onExited: {
        cleanFile.reload()
        destroy()
      }
    }
  }

  FileView {
    path: root.runDir
    printErrors: false
    watchChanges: true
    onFileChanged: cleanFile.reload()
  }

  FileView {
    id: cleanFile
    path: root.runDir + "/clean"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.cleanState = Model.parseCleanState(text())
    onLoadFailed: function() { root.cleanState = null }
  }

  // Backstop for missed directory events: quick while clean mode runs (the
  // phase flips from armed to active), slow otherwise so a menu start still
  // shows up.
  Timer {
    interval: root.cleanActive ? 500 : 2000
    running: true
    repeat: true
    onTriggered: cleanFile.reload()
  }

  Loader {
    id: overlayLoader
    active: root.cleanActive && root.isOverlayOwner()
    source: Qt.resolvedUrl("CleanOverlay.qml")
    onLoaded: {
      item.strings = strings
      item.fontFamily = Qt.binding(function() { return root.bar ? root.bar.fontFamily : Style.font.family })
      item.cleanState = Qt.binding(function() { return root.cleanState })
      item.stopRequested.connect(root.stopCleanMode)
    }
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.cleanActive ? root.broomIcon
      : root.timed && root.showCountdown && !root.vertical ? root.mugIcon + " " + root.countdownText()
      : root.mugIcon
    fontSize: root.vertical || !root.timed || root.cleanActive ? Style.bar.iconFont : Style.font.body
    active: root.stayAwake || root.cleanActive
    dimmed: !root.stayAwake && !root.cleanActive
    tooltipText: root.timed
        ? strings.t("tooltip.timed").arg(root.durationText(root.remaining.total))
            .arg(root.nextMinutes > 0 ? strings.t("tooltip.next").arg(root.durationText(root.nextMinutes)) : strings.t("tooltip.nextOff"))
        : strings.t(root.stayAwake ? "tooltip.on" : "tooltip.off").arg(root.durationText(root.presets[0]))
    onPressed: function(b) {
      if (b === Qt.RightButton) root.cyclePreset()
      else if (b === Qt.LeftButton) root.togglePanel()
    }
  }
}
