import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "pedrotalaia.activity"

  // Latest reading per metric; null when this machine can't report it.
  property var sample: ({})
  property var netCounters: null
  property bool popupOpen: false

  // Everything the bar can show, in bar order.
  readonly property var metrics: [
    { key: "cpu", setting: "showCpu", icon: "󰻠", shownByDefault: true },
    { key: "mem", setting: "showMem", icon: "󰍛", shownByDefault: true },
    { key: "temp", setting: "showTemp", icon: "󰔏", shownByDefault: false },
    { key: "gpu", setting: "showGpu", icon: "󰢮", shownByDefault: false },
    { key: "disk", setting: "showDisk", icon: "󰋊", shownByDefault: false },
    { key: "net", setting: "showNet", icon: "󰓡", shownByDefault: false },
    { key: "load", setting: "showLoad", icon: "󰊚", shownByDefault: false },
    { key: "swap", setting: "showSwap", icon: "󰾴", shownByDefault: false }
  ]
  readonly property var shown: metrics.filter(function(m) {
    return asBool(setting(m.setting, m.shownByDefault), m.shownByDefault)
  })

  readonly property bool showIcons: asBool(setting("showIcons", true), true)
  readonly property bool clickOpens: asBool(setting("clickOpens", true), true)
  readonly property int intervalSec: clampInt(setting("interval", 2), 2, 1, 10)
  readonly property string diskPath: String(setting("diskPath", "/"))
  readonly property var warnAt: ({
    cpu: clampInt(setting("cpuWarn", 85), 85, 50, 100),
    mem: clampInt(setting("memWarn", 90), 90, 50, 100),
    temp: clampInt(setting("tempWarn", 85), 85, 40, 110),
    disk: clampInt(setting("diskWarn", 90), 90, 50, 100)
  })

  readonly property bool busy: shown.some(function(m) {
    return warnAt[m.key] !== undefined && typeof sample[m.key] === "number" && sample[m.key] >= warnAt[m.key]
  })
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

  function isShown(key) {
    return shown.some(function(m) { return m.key === key })
  }

  // The last metric stays, or there would be no widget left to click.
  function toggleMetric(metric) {
    var on = isShown(metric.key)
    if (on && shown.length === 1) return
    var change = {}
    change[metric.setting] = !on
    persistSettings(change)
    refresh()
  }

  function refresh() {
    if (!sampleProc.running)
      sampleProc.running = true
  }

  function applySample(raw) {
    try {
      var data = JSON.parse(String(raw || "").trim())
      if (!data || typeof data !== "object") return
      var next = {}
      for (var i = 0; i < metrics.length; i++) {
        var key = metrics[i].key
        if (data[key] === undefined) continue
        if (key === "net") next.net = netSpeed(data.net)
        else next[key] = typeof data[key] === "number" && isFinite(data[key]) ? data[key] : null
      }
      sample = next
    } catch (e) {
      // Keep the last good reading if a sample is garbled.
    }
  }

  // Bytes per second since the previous sample. The first one, and one after
  // switching network, has nothing to compare with and stays undefined.
  function netSpeed(now) {
    var before = netCounters
    netCounters = now
    if (!now) return null
    if (!before || before.iface !== now.iface || now.at <= before.at) return undefined
    var seconds = now.at - before.at
    return { down: Math.max(0, (now.rx - before.rx) / seconds), up: Math.max(0, (now.tx - before.tx) / seconds) }
  }

  function openActivityMonitor() {
    Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"])
  }

  function speedText(bytes) {
    var units = ["K", "M", "G"]
    var value = bytes / 1000
    var unit = 0
    while (value >= 999.5 && unit < units.length - 1) { value /= 1000; unit++ }
    return Commons.I18n.formatNumber(value, unit > 0 && value < 9.95 ? 1 : 0) + units[unit]
  }

  function valueText(key) {
    var value = sample[key]
    if (value === undefined) return "…"
    if (value === null) return strings.t("unavailable")
    // Padded, so the bar doesn't shift with every change of speed.
    if (key === "net") return "↓" + speedText(value.down).padStart(4) + " ↑" + speedText(value.up).padStart(4)
    if (key === "load") return Commons.I18n.formatNumber(value, 2)
    return Commons.I18n.formatNumber(Math.round(value)) + (key === "temp" ? "°" : "%")
  }

  function labelText() {
    return shown.map(function(m) {
      return showIcons ? m.icon + " " + valueText(m.key) : valueText(m.key)
    }).join("  ")
  }

  function tooltipText() {
    var lines = shown.map(function(m) {
      return strings.t("line").arg(strings.t("metric." + m.key)).arg(valueText(m.key).replace(/ +/g, " "))
    })
    lines.push(clickOpens ? strings.t("hintOpen") : strings.t("hintSettings"))
    return lines.join("\n")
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
    command: ["python3", root.usageScript, "--disk-path=" + root.diskPath]
      .concat(root.shown.map(function(m) { return m.key }))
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
    contentWidth: popup.fittedContentWidth(Style.space(340))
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

      Grid {
        id: metricGrid
        width: parent.width
        columns: 2
        spacing: Style.space(6)

        Repeater {
          model: root.metrics

          Button {
            required property var modelData

            width: (metricGrid.width - metricGrid.spacing) / 2
            leftAlign: true
            bordered: true
            focusable: true
            iconText: modelData.icon
            text: strings.t("metric." + modelData.key)
            selected: root.isShown(modelData.key)
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onClicked: root.toggleMetric(modelData)
          }
        }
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

      Grid {
        width: parent.width
        columns: 2
        columnSpacing: Style.space(16)
        rowSpacing: Style.space(8)

        Repeater {
          // Values are looked up below: in here, each edit would rebuild the fields.
          model: [
            { setting: "interval", warns: "", from: 1, to: 10 },
            { setting: "cpuWarn", warns: "cpu", from: 50, to: 100 },
            { setting: "memWarn", warns: "mem", from: 50, to: 100 },
            { setting: "tempWarn", warns: "temp", from: 40, to: 110 },
            { setting: "diskWarn", warns: "disk", from: 50, to: 100 }
          ]

          NumberField {
            required property var modelData

            label: strings.t(modelData.setting)
            value: modelData.warns ? root.warnAt[modelData.warns] : root.intervalSec
            from: modelData.from
            to: modelData.to
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onModified: function(v) {
              var change = {}
              change[modelData.setting] = v
              root.persistSettings(change)
            }
          }
        }
      }
    }
  }
}
