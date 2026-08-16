import QtQuick
import Quickshell
import qs.Ui
import qs.Commons

// Bar entry point for tomv.network-rate. Displays the live ↓/↑ rate at a
// fixed width (no reflow as digits change), and hosts the details panel.
BarWidget {
  id: root
  moduleName: "tomv.network-rate"

  readonly property int refreshInterval: Math.max(1, root.setting("refreshIntervalSec", 1))
  readonly property real labelMargin: Number(root.setting("horizontalMargin", 2))
  // 0 = pin to the widest plausible reading; > 0 = explicit total width in px.
  readonly property int fixedWidth: Math.max(0, Math.round(Number(root.setting("fixedWidth", 0))))

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function open() {
    if (panelLoader.item) panelLoader.item.open()
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function toggle() {
    if (panelLoader.item) panelLoader.item.toggle()
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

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

  // Widest plausible combined reading, used to pin a constant button width so
  // the bar never reflows as the digit count changes (e.g. "↓9 B/s ↑9 B/s"
  // vs "↓999.9 MiB/s ↑999.9 MiB/s"). Monospace units are all 5 chars, so the
  // 4-digit mantissa is the widest case.
  TextMetrics {
    id: widthMetrics
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: 12
    text: "↓999.9 GiB/s ↑999.9 GiB/s"
  }

  readonly property real pinnedWidth: root.fixedWidth > 0
    ? root.fixedWidth
    : widthMetrics.width + 2 * Style.spaceReal(root.labelMargin)

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: (panelLoader.item ? panelLoader.item.rateText : "") || "…"
    labelVisible: true
    hasVisualContent: text !== ""
    horizontalMargin: root.labelMargin
    fixedWidth: root.pinnedWidth
    fontSize: 12
    tooltipText: "Current network rate"
    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (panelLoader.item) panelLoader.item.refresh()
      } else {
        root.toggle()
      }
    }
  }
}
