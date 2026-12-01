import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons as C
import qs.Ui as Ui

Ui.BorderSurface {
  id: panel

  required property var dock
  signal closeRequested()

  property string tab: "behavior"
  readonly property color ink: C.Color.popups.text
  readonly property color accent: C.Color.accent
  readonly property color line: Qt.rgba(ink.r, ink.g, ink.b, 0.14)
  readonly property color card: Qt.rgba(ink.r, ink.g, ink.b, 0.055)
  readonly property int hairline: C.Style.spacing.hairline ?? C.Style.space(1)

  function takeFocus() { closeButton.forceActiveFocus() }

  onTabChanged: scroll.contentY = 0
  padding: C.Style.space(16)
  radius: C.Style.cornerRadius
  color: C.Color.popups.background
  borderSpec: C.Border.surfaceSpec("popups", "border", C.Color.popups.border, C.Style.normalBorderWidth)
  implicitHeight: frame.implicitHeight + contentTopInset + contentBottomInset

  C.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  ColumnLayout {
    id: frame

    x: panel.contentLeftInset
    y: panel.contentTopInset
    width: Math.max(0, panel.width - panel.contentLeftInset - panel.contentRightInset)
    height: Math.max(0, panel.height - panel.contentTopInset - panel.contentBottomInset)
    spacing: C.Style.space(12)
    Keys.onEscapePressed: panel.closeRequested()
    Keys.onPressed: function(event) {
      if (!viewport.scrollable) return
      switch (event.key) {
      case Qt.Key_PageUp:
        viewport.scrollBy(-scroll.height * 0.9)
        break
      case Qt.Key_PageDown:
        viewport.scrollBy(scroll.height * 0.9)
        break
      case Qt.Key_Home:
        scroll.contentY = 0
        break
      case Qt.Key_End:
        scroll.contentY = viewport.maximumY
        break
      default:
        return
      }
      event.accepted = true
    }

    RowLayout {
      Layout.fillWidth: true

      Label {
        Layout.fillWidth: true
        text: strings.t("settings")
        font.pixelSize: C.Style.font.title
        font.bold: true
      }

      Ui.Button {
        id: closeButton
        iconText: "󰅖"
        Accessible.name: strings.t("close")
        foreground: panel.ink
        focusable: true
        onClicked: panel.closeRequested()
      }
    }

    Choices {
      options: [["behavior", strings.t("behavior")], ["appearance", strings.t("appearance")]]
      selectedValue: panel.tab
      onPicked: function(value) { panel.tab = value }
    }

    Item {
      id: viewport

      Layout.fillWidth: true
      Layout.preferredHeight: content.implicitHeight
      Layout.minimumHeight: 0
      Layout.fillHeight: true

      readonly property int gutter: C.Style.space(17)
      readonly property real maximumY: Math.max(0, scroll.contentHeight - scroll.height)
      readonly property bool scrollable: maximumY > 0.5

      function scrollBy(delta) {
        scroll.cancelFlick()
        scroll.contentY = Math.max(0, Math.min(maximumY, scroll.contentY + delta))
      }

      Flickable {
        id: scroll

        anchors.fill: parent
        anchors.rightMargin: viewport.gutter
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        clip: true

        Controls.ScrollBar.vertical: scrollbar

        ColumnLayout {
          id: content

          width: scroll.width
          spacing: C.Style.space(10)

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("workspaceModes")

            Choices {
              multiple: true
              options: [
                ["floating", strings.t("layoutFloating")],
                ["dwindle", strings.t("layoutTiling")],
                ["scrolling", strings.t("layoutScrolling")]
              ]
              selectedValue: panel.dock ? panel.dock.settings.workspaceModes : ["floating"]
              onPicked: function(value) { panel.dock.toggleWorkspaceMode(value) }
            }

            Label {
              Layout.fillWidth: true
              visible: !!panel.dock && panel.dock.settings.workspaceModes.length === 0
              text: strings.t("noWorkspaceModes")
              opacity: 0.82
              wrapMode: Text.Wrap
            }
          }

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("appScope")

            Choices {
              options: [["all", strings.t("allWorkspaces")], ["current", strings.t("currentWorkspace")]]
              selectedValue: panel.dock ? panel.dock.settings.appScope : "all"
              onPicked: function(value) { panel.dock.saveSetting("appScope", value) }
            }
          }

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("visibility")

            Choices {
              options: [
                ["fixed", strings.t("fixed")],
                ["autohide", strings.t("autohide")],
                ["dynamic", strings.t("dynamic")]
              ]
              selectedValue: panel.dock ? panel.dock.settings.visibility : "fixed"
              onPicked: function(value) { panel.dock.saveSetting("visibility", value) }
            }

            Label {
              Layout.fillWidth: true
              text: panel.dock ? strings.t(panel.dock.settings.visibility + "Help") : ""
              opacity: 0.82
              wrapMode: Text.Wrap
            }
          }

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("position")

            Choices {
              options: [
                ["left", C.I18n.t("dock.positionLeft")],
                ["bottom", C.I18n.t("dock.positionBottom")],
                ["top", C.I18n.t("dock.positionTop")],
                ["right", C.I18n.t("dock.positionRight")]
              ]
              selectedValue: panel.dock ? panel.dock.position : "bottom"
              onPicked: function(value) { C.Util.execArgv(["omarchy-dock", "position", value]) }
            }
          }

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("windowListSettings")

            HoverOption { settingKey: "hoverWindowList" }
            HoverOption { settingKey: "hoverCloseButton"; enabled: !!panel.dock && panel.dock.settings.hoverWindowList }
            HoverOption { settingKey: "hoverForceButton"; enabled: !!panel.dock && panel.dock.settings.hoverWindowList }
          }

          Group {
            visible: panel.tab === "behavior"
            title: strings.t("clickShortcuts")

            ShortcutChoice { settingKey: "newInstanceShortcut" }
            ShortcutChoice { settingKey: "minimizeShortcut" }
            ShortcutChoice { settingKey: "closeWindowShortcut" }
          }

          Group {
            visible: panel.tab === "appearance"
            title: strings.t("dockTransparency")

            RowLayout {
              Layout.fillWidth: true

              Choices {
                options: [["theme", strings.t("themeTransparency")], ["manual", strings.t("manualTransparency")]]
                selectedValue: panel.dock ? panel.dock.settings.transparencyMode : "theme"
                onPicked: function(value) { panel.dock.saveSetting("transparencyMode", value) }
              }

              ResetButton {
                visible: !!panel.dock && panel.dock.settings.transparencyMode !== panel.dock.defaultTransparencyMode
                settingKey: "transparencyMode"
                settingName: strings.t("dockTransparency")
              }
            }

            SettingSlider {
              visible: !!panel.dock && panel.dock.settings.transparencyMode === "manual"
              settingKey: "transparency"
              percent: true
            }

            Label {
              visible: !panel.dock || panel.dock.settings.transparencyMode === "theme"
              Layout.fillWidth: true
              text: strings.t("themeTransparencyValue").arg(C.I18n.formatNumber(Math.round((1 - C.Color.popups.background.a) * 100)))
              wrapMode: Text.Wrap
              opacity: 0.82
            }
          }

          Group {
            visible: panel.tab === "appearance"
            title: strings.t("icons")

            SettingSlider { settingKey: "iconSize" }
            SettingSlider { settingKey: "iconSpacing" }
            SettingSlider { settingKey: "hoverZoom"; percent: true }
          }

          Group {
            visible: panel.tab === "appearance"
            title: strings.t("surface")

            SettingSlider { settingKey: "padding" }
            SettingSlider { settingKey: "edgeGap" }
            SettingSlider { settingKey: "radius" }
            SettingSlider { settingKey: "borderWidth" }
          }
        }
      }

      Controls.ScrollBar {
        id: scrollbar

        anchors.top: viewport.top
        anchors.bottom: viewport.bottom
        anchors.right: viewport.right
        width: C.Style.space(12)
        padding: C.Style.space(2)
        interactive: true
        visible: viewport.scrollable
        hoverEnabled: true
        policy: viewport.scrollable ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
        minimumSize: Math.min(1, C.Style.space(30) / Math.max(1, height))
        Accessible.name: strings.t("scrollSettings")

        background: Rectangle {
          radius: width / 2
          color: panel.line
        }

        contentItem: Rectangle {
          radius: width / 2
          color: scrollbar.pressed || scrollbar.hovered ? panel.accent
            : Qt.rgba(panel.ink.r, panel.ink.g, panel.ink.b, 0.52)
        }
      }

      // The sliders also handle the mouse wheel. A pointer handler above the
      // scroll area gives vertical scrolling priority and leaves clicks alone.
      Item {
        anchors.fill: scroll

        WheelHandler {
          enabled: viewport.scrollable
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          target: null
          blocking: true

          onWheel: function(event) {
            var pixels = event.pixelDelta.y || event.angleDelta.y * C.Style.space(45) / 120
            if (!pixels) return
            viewport.scrollBy(-pixels)
            event.accepted = true
          }
        }
      }
    }

    Ui.Button {
      visible: panel.tab === "appearance"
      Layout.fillWidth: true
      text: strings.t("resetAppearance")
      focusable: true
      bordered: true
      foreground: panel.ink
      enabled: !!panel.dock && panel.dock.appearanceCustomized
      opacity: enabled ? 1 : 0.5
      onClicked: panel.dock.resetAppearance()
    }

    Label {
      Layout.fillWidth: true
      visible: !!panel.dock && panel.dock.settingsError !== ""
      text: visible ? strings.t(panel.dock.settingsError) : ""
      wrapMode: Text.Wrap
      color: C.Color.urgent
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: panel.ink
    font.family: C.Style.font.family
    font.pixelSize: C.Style.font.body
  }

  component Group: Rectangle {
    id: group

    required property string title
    default property alias controls: groupBody.data
    readonly property int inset: C.Style.spacing.xxl

    Layout.fillWidth: true
    implicitHeight: groupBody.implicitHeight + inset * 2
    radius: C.Style.cornerRadius
    color: panel.card
    border.width: panel.hairline
    border.color: panel.line

    ColumnLayout {
      id: groupBody

      x: group.inset
      y: group.inset
      width: Math.max(0, group.width - group.inset * 2)
      spacing: C.Style.spacing.rowGap

      Label {
        Layout.fillWidth: true
        text: group.title
        font.bold: true
        wrapMode: Text.Wrap
      }
    }
  }

  component Choices: Rectangle {
    id: choices

    required property var options
    required property var selectedValue
    property bool multiple: false
    signal picked(var value)

    Layout.fillWidth: true
    implicitHeight: choiceRow.implicitHeight + 6
    radius: Math.min(C.Style.cornerRadius, C.Style.space(8))
    color: Qt.rgba(panel.ink.r, panel.ink.g, panel.ink.b, 0.055)
    border.width: panel.hairline
    border.color: panel.line

    RowLayout {
      id: choiceRow

      anchors.fill: parent
      anchors.margins: 3
      spacing: 2

      Repeater {
        model: choices.options

        Controls.AbstractButton {
          id: option

          required property var modelData
          readonly property bool selected: choices.multiple
            ? choices.selectedValue.indexOf(modelData[0]) >= 0 : choices.selectedValue === modelData[0]

          Layout.fillWidth: true
          Layout.preferredWidth: 1
          Layout.minimumWidth: 0
          Layout.fillHeight: true
          implicitHeight: Math.max(C.Style.space(30), label.implicitHeight + topPadding + bottomPadding)
          topPadding: C.Style.space(4)
          bottomPadding: C.Style.space(4)
          leftPadding: C.Style.space(4)
          rightPadding: C.Style.space(4)
          text: modelData[1]
          hoverEnabled: true
          focusPolicy: Qt.StrongFocus
          Accessible.checkable: choices.multiple
          Accessible.checked: choices.multiple && selected
          Accessible.selected: selected
          onClicked: choices.picked(modelData[0])
          Keys.onReturnPressed: clicked()
          Keys.onEnterPressed: clicked()

          background: Rectangle {
            radius: Math.min(C.Style.cornerRadius, C.Style.space(6))
            border.width: option.activeFocus || option.selected ? panel.hairline : 0
            border.color: option.activeFocus ? panel.accent : panel.line
            color: option.selected ? C.Style.selectedFillFor(panel.ink, panel.accent)
              : option.hovered ? C.Style.hoverFillFor(panel.ink, panel.accent) : "transparent"
          }

          contentItem: Label {
            id: label

            text: choices.multiple && option.selected ? "✓ " + option.text : option.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.bold: option.selected
          }
        }
      }
    }
  }

  component HoverOption: ColumnLayout {
    id: option

    required property string settingKey
    Layout.fillWidth: true
    spacing: C.Style.space(4)
    opacity: enabled ? 1 : 0.5

    Label {
      Layout.fillWidth: true
      text: strings.t(option.settingKey)
      wrapMode: Text.Wrap
    }

    Choices {
      options: [[true, strings.t("optionOn")], [false, strings.t("optionOff")]]
      selectedValue: !!panel.dock && panel.dock.settings[option.settingKey]
      onPicked: function(value) { panel.dock.saveSetting(option.settingKey, value) }
    }
  }

  component ShortcutChoice: ColumnLayout {
    id: shortcut

    required property string settingKey
    Layout.fillWidth: true
    spacing: C.Style.space(4)

    Label {
      Layout.fillWidth: true
      text: strings.t(shortcut.settingKey)
      wrapMode: Text.Wrap
    }

    Choices {
      options: [
        ["off", strings.t("shortcutOff")],
        ["ctrl", strings.t("shortcutCtrl")],
        ["shift", strings.t("shortcutShift")],
        ["alt", strings.t("shortcutAlt")]
      ]
      selectedValue: panel.dock ? panel.dock.settings[shortcut.settingKey] : "off"
      onPicked: function(value) { panel.dock.setClickShortcut(shortcut.settingKey, value) }
    }
  }

  component SettingSlider: ColumnLayout {
    id: setting

    required property string settingKey
    property bool percent: false
    readonly property var range: panel.dock ? panel.dock.appearanceRanges[settingKey] : [0, 1, 0]
    readonly property string title: strings.t(settingKey)

    Layout.fillWidth: true
    spacing: 0

    RowLayout {
      Layout.fillWidth: true

      Label {
        Layout.fillWidth: true
        text: setting.title
        wrapMode: Text.Wrap
      }

      Label {
        horizontalAlignment: Text.AlignHCenter
        text: setting.percent
          ? strings.t("percent").arg(C.I18n.formatNumber(slider.liveValue))
          : C.I18n.formatNumber(slider.liveValue)
        color: panel.accent
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: C.Style.space(8)

      Ui.PanelSlider {
        id: slider
        Layout.fillWidth: true
        minimum: setting.range[0]
        maximum: setting.range[1]
        value: panel.dock ? panel.dock.settings[setting.settingKey] : setting.range[2]
        integer: true
        step: 1
        trackColor: panel.line
        fillColor: panel.accent
        knobColor: activeFocus ? panel.accent : panel.ink
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: setting.title
        onReleased: function(next) { panel.dock.saveSetting(setting.settingKey, next) }

        Keys.onLeftPressed: adjust(LayoutMirroring.enabled ? 1 : -1)
        Keys.onRightPressed: adjust(LayoutMirroring.enabled ? -1 : 1)

        function adjust(delta) {
          released(Math.max(minimum, Math.min(maximum, value + delta)))
        }
      }

      ResetButton {
        settingKey: setting.settingKey
        settingName: setting.title
        enabled: slider.value !== setting.range[2]
      }
    }
  }

  component ResetButton: Ui.Button {
    id: reset

    required property string settingKey
    required property string settingName

    text: strings.t("reset")
    Accessible.name: strings.t("resetParameter").arg(settingName)
    focusable: true
    foreground: panel.ink
    fontSize: C.Style.font.bodySmall
    verticalPadding: C.Style.space(3)
    horizontalPadding: C.Style.space(6)
    opacity: enabled ? 1 : 0.5
    onClicked: panel.dock.resetAppearance(reset.settingKey)
  }

}
