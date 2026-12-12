pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "jmplans.spectral-drift"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool detached: false
  property bool fullScreen: false
  readonly property var effects: ["tunnel", "clouds", "aurora", "bioluminescence", "gravityWell", "christmasSnow", "rainGlass"]
  property int effectIndex: 0
  readonly property string effect: effects[effectIndex]

  function nextEffect() {
    effectIndex = (effectIndex + 1) % effects.length
  }

  property bool captureFailed: false
  property var spectrum: []

  function close() {
    if (!fullScreen && !detached) popupOpen = false
  }

  onPopupOpenChanged: {
    if (!popupOpen) {
      fullScreen = false
      detached = false
    }
    spectrum = []
    captureFailed = false
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  component TextControl: Controls.Button {
    id: control

    property color labelColor: root.detached || root.fullScreen ? "#f3efff" : Commons.Color.popups.text

    background: null
    horizontalPadding: Style.space(3)
    verticalPadding: Style.space(2)
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    contentItem: Text {
      text: control.text
      textFormat: Text.PlainText
      color: control.labelColor
      opacity: control.down ? 0.65 : 1
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.underline: control.hovered || control.visualFocus
      verticalAlignment: Text.AlignVCenter
    }
  }

  component AudioStatus: Text {
    anchors.centerIn: parent
    width: Math.max(0, parent.width - Style.space(24))
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WordWrap
    visible: root.captureFailed
    text: strings.t("unavailable")
    textFormat: Text.PlainText
    color: "#d2cdeb"
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  Process {
    running: root.popupOpen
    command: ["python3", Qt.resolvedUrl("spectrum.py").toString().replace(/^file:\/\//, "")]
    stdout: SplitParser {
      onRead: function(line) {
        if (!root.popupOpen || line.length > 512) return
        const values = line.split(" ").map(Number)
        if (values.length !== 48 || !values.every(v => Number.isFinite(v) && v >= 0 && v <= 1)) return
        root.spectrum = values
      }
    }
    onExited: {
      if (root.popupOpen) {
        root.captureFailed = true
        root.spectrum = []
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰎆"
    tooltipText: strings.t("title")
    active: root.popupOpen
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      if (mouseButton === Qt.RightButton) {
        root.popupOpen = true
        root.fullScreen = true
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen && !root.fullScreen && !root.detached
    contentWidth: fittedContentWidth(Style.space(720))
    contentHeight: fittedContentHeight(footer.implicitHeight + body.spacing + contentWidth * 0.62)
    onOpenChanged: if (open) Qt.callLater(function() {
      if (popup.open) body.forceActiveFocus()
    })

    Item {
      id: popupContent
      width: parent.width
      height: body.height
    }
  }

  Window {
    id: tiledWindow
    title: strings.t("title")
    transientParent: null
    visible: root.popupOpen && root.detached
    width: 720
    height: 520
    color: "#050512"
    onClosing: root.popupOpen = false

    Item {
      id: tiledContent
      anchors.fill: parent
      anchors.margins: Style.space(12)
    }
  }

  Column {
    id: body
    parent: root.detached ? tiledContent : popupContent
    width: parent.width
    spacing: Style.space(8)

    Shortcut {
      sequence: "F"
      enabled: popup.open || (tiledWindow.visible && !root.fullScreen)
      onActivated: root.fullScreen = true
    }

    Shortcut {
      sequence: "Space"
      autoRepeat: false
      enabled: popup.open || (tiledWindow.visible && !root.fullScreen)
      onActivated: root.nextEffect()
    }

    Shortcut {
      sequence: "D"
      autoRepeat: false
      enabled: popup.open || (tiledWindow.visible && !root.fullScreen)
      onActivated: root.detached = !root.detached
    }

    Rectangle {
      width: parent.width
      height: Math.max(0, (root.detached ? tiledContent.height : popup.contentHeight - popup.verticalContentInset)
        - footer.implicitHeight - body.spacing)
      color: "#050512"
      radius: Style.space(10)
      clip: true

      Tunnel {
        anchors.fill: parent
        running: root.popupOpen && !root.fullScreen
        effectName: root.effect
        spectrum: root.spectrum
      }

      AudioStatus {}
    }

    Flow {
      id: footer
      width: body.width
      spacing: Style.space(10)

      TextControl {
        text: strings.t("switchEffect")
        onClicked: root.nextEffect()
      }

      TextControl {
        text: strings.t(root.detached ? "reattach" : "detach")
        onClicked: root.detached = !root.detached
      }

      TextControl {
        text: strings.t("fullscreen")
        onClicked: root.fullScreen = true
      }
    }
  }

  PanelWindow {
    id: theater
    visible: root.fullScreen && screen !== null
    screen: popup.popupScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "spectral-drift"
    color: "#050512"

    IdleInhibitor {
      window: theater
      enabled: theater.visible
    }

    onVisibleChanged: if (visible) Qt.callLater(function() {
      if (theater.visible) theaterContent.forceActiveFocus()
    })

    Item {
      id: theaterContent
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.fullScreen = false
      Keys.onSpacePressed: function(event) {
        if (!event.isAutoRepeat) root.nextEffect()
      }

      Tunnel {
        anchors.fill: parent
        running: theater.visible
        fullScreen: true
        effectName: root.effect
        spectrum: root.spectrum
      }

      AudioStatus {}

      TextControl {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(18)
        focusPolicy: Qt.NoFocus
        text: strings.t("switchEffect")
        onClicked: root.nextEffect()
      }

      TextControl {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(18)
        text: strings.t("exitFullscreen")
        onClicked: root.fullScreen = false
      }
    }
  }
}
