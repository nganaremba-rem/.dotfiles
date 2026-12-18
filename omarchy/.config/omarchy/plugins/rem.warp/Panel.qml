import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Cloudflare WARP: bar icon + panel with an on/off switch and a Consumer / Team
// profile picker. All real work is done by ~/.local/bin/warp-profile.
Panel {
  id: root
  moduleName: "rem.warp"
  ipcTarget: "rem.warp"
  manageIpc: false
  // The bar sizes a widget from its root; without these the button has no width.
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Icon glyphs as escapes (surrogate pairs above U+FFFF) so no editor can strip them.
  readonly property string glyphCloud: ""
  readonly property string glyphConsumer: ""
  readonly property string glyphTeam: ""
  readonly property string glyphCheck: ""

  readonly property string tool: (Quickshell.env("HOME") || "") + "/.local/bin/warp-profile"

  // Parsed from `warp-profile info`.
  property string profile: "consumer"
  property string warpState: "Unknown"
  property string reason: ""
  property string org: ""
  property string mode: ""

  property string switchingTo: ""
  property string actionError: ""
  // Optimistic switch position: -1 follows the real state, 0/1 until it catches up.
  property int desired: -1
  property bool cursorActive: false
  property int cursorIndex: 0   // 0 = power switch, 1 = Consumer, 2 = Team

  readonly property bool registered: profile === "team" || profile === "consumer"
  // Never claim "connected" without a registration, whatever the optimistic state says.
  readonly property bool connected: registered && (desired === -1 ? warpState === "Connected" : desired === 1)
  readonly property bool connecting: warpState === "Connecting" || switchingTo !== ""
  readonly property bool busy: infoProc.running || actionProc.running

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, Commons.Color.accent) : "transparent"
  readonly property color selectedFill: bar ? Style.selectedFillFor(bar.foreground, Commons.Color.accent) : "transparent"
  // Same colours as the old command widget: green on, yellow connecting, red off, grey unknown.
  readonly property color statusColor: {
    if (connecting) return Commons.Color.named("yellow")
    if (connected) return Commons.Color.named("green")
    if (warpState === "Disconnected") return Commons.Color.named("red")
    return Commons.Color.named("grey")
  }

  readonly property string profileTitle: profile === "team" ? "Team" : (profile === "consumer" ? "Consumer" : "Not registered")
  // Always the Cloudflare cloud; only the colour (statusColor) shows the state.
  readonly property string iconGlyph: glyphCloud
  readonly property string heroMeta: {
    if (switchingTo !== "") return "Switching to " + (switchingTo === "team" ? "Team" : "Consumer") + "…"
    if (warpState === "Connecting") return "Connecting…"
    if (connected) return "Connected"
    return reason !== "" ? "Disconnected · " + reason : "Disconnected"
  }
  readonly property string toggleHint: connected ? "Turn WARP off" : "Turn WARP on"

  function parseInfo(text) {
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var at = lines[i].indexOf("=")
      if (at < 0) continue
      var key = lines[i].slice(0, at)
      var value = lines[i].slice(at + 1).trim()
      if (key === "profile" && value !== "") profile = value
      else if (key === "state") warpState = value !== "" ? value : "Unknown"
      else if (key === "reason") reason = value
      else if (key === "org") org = value
      else if (key === "mode") mode = value
    }
    if (desired === 1 && warpState === "Connected") desired = -1
    else if (desired === 0 && warpState === "Disconnected") desired = -1
    // "Unable" (no or rejected registration) can never become "Connected": drop the guess.
    else if (warpState === "Unable" || !registered) desired = -1
  }

  function refresh() {
    if (!infoProc.running) infoProc.running = true
  }

  // A new click always wins: a running action (e.g. waiting 5 min for the Team login)
  // is stopped, and this one starts as soon as it has exited.
  property var pendingArgs: null

  function run(args) {
    actionError = ""
    if (actionProc.running) {
      pendingArgs = args
      actionProc.running = false
      return
    }
    actionProc.command = [tool].concat(args)
    actionProc.running = true
    settleTimer.restart()
  }

  function togglePower() {
    if (!registered && !actionProc.running) {
      actionError = "Not registered. Pick Consumer or Team below."
      return
    }
    if (connected) { desired = 0; run(["off"]) }
    else { desired = 1; run(["on"]) }
  }

  function selectProfile(key) {
    if (key === profile) {
      if (!connected) togglePower()
      return
    }
    switchingTo = key
    desired = 1
    run(["use", key])
  }

  function activateCursor() {
    if (cursorIndex === 0) togglePower()
    else selectProfile(cursorIndex === 1 ? "consumer" : "team")
  }

  onOpenedChanged: if (opened) {
    cursorActive = false
    refresh()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  Process {
    id: infoProc
    command: [root.tool, "info"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseInfo(text)
    }
  }

  Process {
    id: actionProc
    stderr: StdioCollector {
      id: actionErr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (root.pendingArgs !== null) {
        // Cancelled on purpose: no error, start the queued action.
        var next = root.pendingArgs
        root.pendingArgs = null
        Qt.callLater(function() { root.run(next) })
        return
      }
      root.switchingTo = ""
      if (exitCode !== 0) {
        root.desired = -1
        var msg = String(actionErr.text || "").trim()
        root.actionError = msg !== "" ? msg.split("\n").slice(-1)[0] : "WARP command failed"
      }
      root.refresh()
    }
  }

  // Keep polling so the bar icon stays honest; also drops a stuck optimistic state.
  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!actionProc.running) root.refresh()
  }

  Timer {
    id: settleTimer
    interval: 15000
    onTriggered: if (!actionProc.running) root.desired = -1
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.iconGlyph
    foreground: root.statusColor
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.togglePower()
      else if (buttonCode === Qt.MiddleButton) root.refresh()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(560))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.cursorIndex = Math.max(0, Math.min(2, root.cursorIndex + (dy > 0 ? 1 : (dy < 0 ? -1 : 0))))
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "t" || t === "T") root.togglePower()
        else if (t === "r" || t === "R") root.refresh()
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        PanelHero {
          id: hero
          width: parent.width
          title: "Cloudflare WARP"
          meta: root.heroMeta
          detail: root.profileTitle
          foreground: root.foreground
          fontFamily: root.fontFamily
          iconComponent: Component {
            Text {
              text: root.iconGlyph
              color: root.statusColor
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
            }
          }
          trailingControl: Component {
            ToggleSwitch {
              id: powerSwitch
              checked: root.connected
              // Never "busy": busy swallows clicks, and the switch must be able to cancel a running switch.
              busy: false
              hasCursor: root.cursorActive && root.cursorIndex === 0
              foreground: hero.foreground
              onHovered: function(on) { if (on) { root.cursorActive = true; root.cursorIndex = 0 } }
              onToggled: root.togglePower()

              PanelToolTip {
                visible: powerSwitch.containsMouse
                text: root.toggleHint
                fontFamily: hero.fontFamily
              }
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: root.actionError !== ""
          width: parent.width
          text: root.actionError
          color: root.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        PanelSeparator { foreground: root.foreground }

        Column {
          width: parent.width
          spacing: Style.space(10)

          PanelSectionHeader {
            text: "PROFILES"
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          ProfileRow {
            width: parent.width
            profileKey: "consumer"
            title: "Consumer"
            subtitle: root.profile === "consumer" ? "Free account · 1.1.1.1 WARP" : "Click to switch and connect"
            glyph: root.glyphConsumer
            rowIndex: 1
          }

          ProfileRow {
            width: parent.width
            profileKey: "team"
            title: "Team"
            subtitle: root.profile === "team" ? (root.org !== "" ? "Zero Trust · " + root.org : "Zero Trust") : "Click to switch and connect"
            glyph: root.glyphTeam
            rowIndex: 2
          }
        }

        PanelSeparator { foreground: root.foreground }

        Column {
          width: parent.width
          spacing: Style.space(6)

          PanelSectionHeader {
            text: "DETAILS"
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Repeater {
            model: [
              { k: "Status", v: root.heroMeta },
              { k: "Profile", v: root.profileTitle },
              { k: "Organization", v: root.org !== "" ? root.org : "—" },
              { k: "Mode", v: root.mode !== "" ? root.mode : "—" }
            ]
            Row {
              required property var modelData
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: parent.modelData.k
                width: Style.space(110)
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
              Text {
                textFormat: Text.PlainText
                text: parent.modelData.v
                width: parent.width - Style.space(110) - Style.space(8)
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }
            }
          }
        }
      }
    }
  }

  component ProfileRow: CursorSurface {
    id: row
    property string profileKey: ""
    property string title: ""
    property string subtitle: ""
    property string glyph: ""
    property int rowIndex: 0
    readonly property bool isCurrent: root.profile === profileKey
    readonly property bool isSwitching: root.switchingTo === profileKey

    hasCursor: root.cursorActive && root.cursorIndex === rowIndex
    current: isCurrent
    foreground: root.foreground
    fill: root.hoverFill
    currentFill: root.selectedFill
    implicitHeight: inner.implicitHeight + Style.spacing.xl

    Row {
      id: inner
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(6)
      anchors.rightMargin: Style.space(6)
      spacing: Style.space(10)

      Text {
        text: row.glyph
        width: Style.space(22)
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        color: row.isCurrent || row.isSwitching ? root.foreground : root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        opacity: row.isSwitching ? 0.5 : 1.0
      }

      Column {
        width: parent.width - Style.space(22) - Style.space(26) - 2 * Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: row.title
          width: parent.width
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: row.isCurrent
          elide: Text.ElideRight
        }
        Text {
          textFormat: Text.PlainText
          text: row.isSwitching ? "Switching…" : row.subtitle
          width: parent.width
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }
      }

      Text {
        text: row.isCurrent ? root.glyphCheck : ""
        width: Style.space(26)
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: { root.cursorActive = true; root.cursorIndex = row.rowIndex }
      onClicked: root.selectProfile(row.profileKey)
    }
  }
}
