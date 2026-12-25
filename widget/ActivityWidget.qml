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
  property bool popupOpen: false

  readonly property bool showCpu: asBool(setting("showCpu", true), true)
  readonly property bool showMem: asBool(setting("showMem", true), true)
  readonly property bool showIcons: asBool(setting("showIcons", true), true)
  readonly property bool clickOpens: asBool(setting("clickOpens", true), true)
  readonly property int intervalSec: clampInt(setting("interval", 2), 2, 1, 10)
  readonly property int cpuWarn: clampInt(setting("cpuWarn", 85), 85, 50, 100)
  readonly property int memWarn: clampInt(setting("memWarn", 90), 90, 50, 100)

  readonly property bool ready: (showCpu ? cpuPercent >= 0 : true) && (showMem ? memPercent >= 0 : true)
    && (showCpu || showMem)
  readonly property bool busy: (showCpu && cpuPercent >= cpuWarn) || (showMem && memPercent >= memWarn)
  readonly property string usageScript: Qt.resolvedUrl("../usage.py").toString().replace(/^file:\/\//, "")

  Translations { id: strings; directory: Qt.resolvedUrl("../i18n") }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function close() { popupOpen = false }

  function asBool(value, fallback) {
    if (value === undefined || value === null) return fallback
    if (typeof value === "boolean") return value
    if (typeof value === "number") return value !== 0
    var text = String(value).trim().toLowerCase()
    if (text === "true" || text === "1" || text === "yes" || text === "on") return true
    if (text === "false" || text === "0" || text === "no" || text === "off") return false
    return fallback
  }

  function clampInt(value, fallback, from, to) {
    var n = Math.round(Number(value))
    if (!isFinite(n)) n = fallback
    return Math.max(from, Math.min(to, n))
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings)
      if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) {
      if (values[key] === undefined) delete entry[key]
      else entry[key] = values[key]
    }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function toggleShowCpu() {
    if (showCpu && !showMem) return
    persistSettings({ showCpu: !showCpu })
  }

  function toggleShowMem() {
    if (showMem && !showCpu) return
    persistSettings({ showMem: !showMem })
  }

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

  function metricPart(icon, value) {
    var number = Commons.I18n.formatNumber(value) + "%"
    return showIcons ? (icon + " " + number) : number
  }

  function labelText() {
    if (!ready) return showIcons ? "󰻠 …" : "…"
    var parts = []
    if (showCpu) parts.push(metricPart("󰻠", cpuPercent))
    if (showMem) parts.push(metricPart("󰍛", memPercent))
    return parts.join("  ")
  }

  function tooltipText() {
    if (!ready) return ""
    var parts = []
    if (showCpu)
      parts.push(strings.t("cpuLine").arg(Commons.I18n.formatNumber(cpuPercent)))
    if (showMem)
      parts.push(strings.t("memLine").arg(Commons.I18n.formatNumber(memPercent)))
    parts.push(clickOpens ? strings.t("hintOpen") : strings.t("hintSettings"))
    return parts.join("\n")
  }

  Component.onCompleted: refresh()

  Timer {
    interval: root.intervalSec * 1000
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
    text: root.labelText()
    tooltipText: root.popupOpen ? "" : root.tooltipText()
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.MiddleButton) {
        root.refresh()
      } else if (mouseButton === Qt.RightButton) {
        root.popupOpen = !root.popupOpen
      } else if (root.clickOpens) {
        root.openActivityMonitor()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settingsTitle")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Toggle {
        width: parent.width
        label: strings.t("showCpu")
        checked: root.showCpu
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onClicked: root.toggleShowCpu()
      }

      Toggle {
        width: parent.width
        label: strings.t("showMem")
        checked: root.showMem
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onClicked: root.toggleShowMem()
      }

      Toggle {
        width: parent.width
        label: strings.t("showIcons")
        checked: root.showIcons
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onClicked: root.persistSettings({ showIcons: !root.showIcons })
      }

      Toggle {
        width: parent.width
        label: strings.t("clickOpens")
        description: strings.t("clickOpensHint")
        checked: root.clickOpens
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onClicked: root.persistSettings({ clickOpens: !root.clickOpens })
      }

      NumberField {
        width: parent.width
        label: strings.t("interval")
        value: root.intervalSec
        from: 1
        to: 10
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onModified: function(v) { root.persistSettings({ interval: v }) }
      }

      NumberField {
        width: parent.width
        label: strings.t("cpuWarn")
        value: root.cpuWarn
        from: 50
        to: 100
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onModified: function(v) { root.persistSettings({ cpuWarn: v }) }
      }

      NumberField {
        width: parent.width
        label: strings.t("memWarn")
        value: root.memWarn
        from: 50
        to: 100
        foreground: Commons.Color.popups.text
        accent: Commons.Color.accent
        onModified: function(v) { root.persistSettings({ memWarn: v }) }
      }
    }
  }
}
