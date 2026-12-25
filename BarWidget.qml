import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "pirate.activity"

  property int cpuPercent: -1
  property int memPercent: -1
  readonly property bool ready: cpuPercent >= 0 && memPercent >= 0
  readonly property bool busy: cpuPercent >= 85 || memPercent >= 90
  readonly property string usageScript: Qt.resolvedUrl("usage.py").toString().replace(/^file:\/\//, "")

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (!sampleProc.running)
      sampleProc.running = true
  }

  function applySample(raw) {
    try {
      var data = JSON.parse(String(raw || "").trim())
      var cpu = Number(data.cpu)
      var mem = Number(data.mem)
      if (!isFinite(cpu) || !isFinite(mem))
        return
      cpuPercent = Math.max(0, Math.min(100, Math.round(cpu)))
      memPercent = Math.max(0, Math.min(100, Math.round(mem)))
    } catch (e) {
      // Keep the last good reading if a sample is garbled.
    }
  }

  function openActivityMonitor() {
    Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"])
  }

  Component.onCompleted: refresh()

  Timer {
    interval: 2000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  Process {
    id: sampleProc
    command: ["python3", root.usageScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySample(text)
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.busy
    text: root.ready
      ? strings.t("label")
          .arg(Commons.I18n.formatNumber(root.cpuPercent))
          .arg(Commons.I18n.formatNumber(root.memPercent))
      : "󰻠 …"
    tooltipText: root.ready
      ? strings.t("tooltip")
          .arg(Commons.I18n.formatNumber(root.cpuPercent))
          .arg(Commons.I18n.formatNumber(root.memPercent))
      : ""
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.MiddleButton)
        root.refresh()
      else
        root.openActivityMonitor()
    }
  }
}
