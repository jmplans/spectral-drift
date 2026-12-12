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
  moduleName: "jmp.spectral-drift"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool detached: false
  property bool fullScreen: false
  property bool demo: true
  readonly property var effects: ["tunnel", "clouds", "aurora", "bioluminescence", "gravityWell", "christmasSnow"]
  property int effectIndex: 0
  readonly property string effect: effects[effectIndex]

  function nextEffect() {
    effectIndex = (effectIndex + 1) % effects.length
  }

  property bool captureFailed: false
  property var spectrum: []
  property real peak: 0

  function close() {
    if (!fullScreen && !detached) popupOpen = false
  }

  onPopupOpenChanged: {
    if (!popupOpen) {
      fullScreen = false
      detached = false
    }
    spectrum = []
    peak = 0
    captureFailed = false
  }

  onDemoChanged: {
    spectrum = []
    peak = 0
    captureFailed = false
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    running: root.popupOpen && !root.demo
    command: ["python3", Qt.resolvedUrl("spectrum.py").toString().replace(/^file:\/\//, "")]
    stdout: SplitParser {
      onRead: function(line) {
        if (!root.popupOpen || root.demo || line.length > 512) return
        const values = line.split(" ").map(Number)
        if (values.length !== 48 || !values.every(v => Number.isFinite(v) && v >= 0 && v <= 1)) return
        root.spectrum = values
        root.peak = Math.max(...values)
      }
    }
    onExited: {
      if (root.popupOpen && !root.demo) {
        root.captureFailed = true
        root.peak = 0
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
    contentHeight: fittedContentHeight(toolbar.height + effectControls.height + body.spacing * 2 + contentWidth * 0.62)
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

    Flow {
      id: toolbar
      width: body.width
      spacing: Style.space(8)

      Row {
        spacing: Style.space(8)
        Repeater {
          model: ["demo", "live"]
          Controls.Button {
            required property string modelData
            text: strings.t(modelData)
            highlighted: root.demo === (modelData === "demo")
            onClicked: {
              if (root.captureFailed && modelData === "live") {
                root.demo = true
                root.demo = false
              } else {
                root.demo = modelData === "demo"
              }
            }
          }
        }
      }
      Controls.Button {
        text: strings.t("fullscreen")
        onClicked: root.fullScreen = true
      }
      Controls.Button {
        text: strings.t(root.detached ? "reattach" : "detach")
        onClicked: root.detached = !root.detached
      }
    }

    Flow {
      id: effectControls
      width: body.width
      spacing: Style.space(8)
      Repeater {
        model: root.effects
        Controls.Button {
          required property string modelData
          text: strings.t(modelData)
          highlighted: root.effect === modelData
          onClicked: root.effectIndex = root.effects.indexOf(modelData)
        }
      }
    }

    Rectangle {
      width: parent.width
      height: root.detached
        ? Math.max(0, tiledContent.height - y)
        : Math.min(width * 0.62, Math.max(0, popup.contentHeight - popup.verticalContentInset - y))
      color: "#050512"
      radius: Style.space(10)
      clip: true

      Tunnel {
        anchors.fill: parent
        running: root.popupOpen && !root.fullScreen
        effectName: root.effect
        demo: root.demo
        spectrum: root.spectrum
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(12)
        visible: !root.demo && root.peak < 0.025
        text: strings.t(root.captureFailed ? "unavailable" : "waiting")
        textFormat: Text.PlainText
        color: "#d2cdeb"
        font.family: Style.font.family
        font.pixelSize: Style.font.body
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
        demo: root.demo
        spectrum: root.spectrum
      }

      Controls.Button {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(18)
        focusPolicy: Qt.NoFocus
        text: strings.t("switchEffect").arg(strings.t(root.effect))
        onClicked: root.nextEffect()
      }

      Controls.Button {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(18)
        text: strings.t("exitFullscreen")
        onClicked: root.fullScreen = false
      }
    }
  }
}
