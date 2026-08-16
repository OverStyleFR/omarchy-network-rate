import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "Model.js" as Model

// Panneau de détails du plugin tomv.network-rate : classement des apps les
// plus gourmandes (ss -tanpi, sockets du user courant), débit global ↓/↑ et
// totaux par interface. Le script scripts/network-rate fait le calcul de
// débit et émet le JSON consommé ici.
// Clavier : Esc ferme, r/R rafraîchit.
Panel {
  id: root
  moduleName: "tomv.network-rate"
  ipcTarget: "tomv.network-rate"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null

  property var netState: ({})
  property var networkProcesses: []
  property var networkProcessPrev: ({})

  readonly property int refreshInterval: Math.max(1, root.setting("refreshIntervalSec", 1))
  readonly property int topAppsCount: Math.max(1, Math.round(Number(root.setting("topAppsCount", 5))))
  readonly property string rateText: Model.barText(netState)
  readonly property bool hasData: netState && netState.interface !== undefined && netState.interface !== ""

  // Résout un chemin vers un fichier du plugin (scripts self-contained).
  function pluginScript(name) {
    var url = String(Qt.resolvedUrl("scripts/" + name))
    return decodeURIComponent(url.replace(/^file:\/\//, ""))
  }

  function refresh() {
    if (!rateProc.running) rateProc.running = true
  }

  function refreshProcesses() {
    if (root.opened && !ssProc.running) ssProc.running = true
  }

  function updateState(raw) {
    var parsed = Model.parseJson(raw)
    if (parsed) netState = parsed
  }

  function handleProcessSample(raw) {
    var now = Date.now()
    var result = Model.parseNetworkProcesses(raw, root.networkProcessPrev, now)
    root.networkProcessPrev = result.previous
    root.networkProcesses = result.list
  }

  onOpenedChanged: {
    if (opened) refreshProcesses()
  }

  Timer {
    id: poll
    interval: root.refreshInterval * 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      root.refresh()
      root.refreshProcesses()
    }
  }

  Process {
    id: rateProc
    command: ["bash", "-c", root.pluginScript("network-rate") + " --json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateState(text)
    }
  }

  Process {
    id: ssProc
    command: ["bash", "-lc", "ss -H -tanpi 2>/dev/null"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.handleProcessSample(text)
    }
  }

  IpcHandler {
    target: "tomv.network-rate"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): void { root.refresh() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(340))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") root.refresh()
      }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // ---------------------------- Top consumers ---------------------
        Text {
          text: "TOP CONSUMERS"
          color: Qt.darker(root.bar.foreground, 1.4)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
          font.letterSpacing: 1.2
          width: parent.width
        }

        Text {
          visible: root.networkProcesses.length === 0
          width: parent.width
          text: "No active connections detected yet."
          color: Qt.darker(root.bar.foreground, 1.5)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Repeater {
          model: root.networkProcesses.slice(0, root.topAppsCount)
          delegate: RowLayout {
            required property var modelData
            width: parent.width
            spacing: Style.space(10)

            Text {
              Layout.fillWidth: true
              text: modelData.name + " · " + modelData.pid
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
            }

            Text {
              text: "↓ " + Model.humanRate(modelData.rxRate) + "  ↑ " + Model.humanRate(modelData.txRate)
              color: Qt.darker(root.bar.foreground, 1.2)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }
        }

        PanelSeparator {
          foreground: root.bar.foreground
        }

        // ----------------------------- Hero débit ----------------------
        Item {
          width: parent.width
          implicitHeight: Math.max(heroLabels.implicitHeight, heroRates.implicitHeight)

          Column {
            id: heroLabels
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: "NETWORK RATE"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              text: root.hasData ? "Active link: " + Model.interfaceLabel(netState) : "Waiting for data…"
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Column {
            id: heroRates
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: "↓ " + Model.humanRate(root.netState ? root.netState.rxRate : 0)
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.right: parent.right
            }

            Text {
              text: "↑ " + Model.humanRate(root.netState ? root.netState.txRate : 0)
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.right: parent.right
            }
          }
        }

        PanelSeparator {
          foreground: root.bar.foreground
        }

        // ------------------------------ Détails ------------------------
        GridLayout {
          width: parent.width
          columns: 2
          columnSpacing: Style.space(20)
          rowSpacing: Style.spacing.labelGap

          InfoLabel { text: "Interface" }
          InfoValue { text: Model.interfaceLabel(netState) }

          InfoLabel { text: "Active links" }
          InfoValue { text: String(Model.activeLinks(netState)) }

          InfoLabel { text: "Total RX" }
          InfoValue { text: root.hasData ? Model.formatBytes(netState.rx) : "--" }

          InfoLabel { text: "Total TX" }
          InfoValue { text: root.hasData ? Model.formatBytes(netState.tx) : "--" }
        }

        Text {
          visible: !root.hasData
          text: "Rates appear after the first sample (poll interval " + root.refreshInterval + "s)."
          color: Qt.darker(root.bar.foreground, 1.5)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
          width: parent.width
        }
      }
    }
  }

  component InfoLabel: Text {
    color: root.bar.foreground
    opacity: 0.6
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    color: root.bar.foreground
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    Layout.fillWidth: true
    horizontalAlignment: Text.AlignRight
  }
}
