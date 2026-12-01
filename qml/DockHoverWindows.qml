import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons as C
import qs.Ui as Ui

Ui.BorderSurface {
  id: panel

  required property var dock
  required property var app
  property bool allowClose: true
  property bool allowForce: false
  property var confirmation: null

  readonly property var windows: app ? app.windows : []
  readonly property bool hovered: hover.hovered
  signal activateRequested(var window)
  signal closeRequested(var window)
  signal forceRequested(var window)

  readonly property string appName: dock && app ? dock.nameFor(app) : ""
  readonly property real actionPadding: C.Style.space(5)
  readonly property real rowGap: C.Style.space(2)
  readonly property real menuWidth: {
    var titleWidth = windows.reduce(function(width, window) {
      return Math.max(width, titleFont.advanceWidth(displayTitle(window)))
    }, 0)
    var actionInset = actionPadding * 2 + C.Style.space(4) + rowGap
    var closeWidth = allowClose ? actionFont.advanceWidth(strings.t("closeWindowRow")) + actionInset : 0
    var forceWidth = allowForce ? actionFont.advanceWidth(strings.t("forceWindowRow")) + actionInset : 0
    var insets = contentLeftInset + contentRightInset
    var rowWidth = titleWidth + closeWidth + forceWidth + C.Style.space(18)
    var headerWidth = actionFont.advanceWidth(appName) + C.Style.space(12)
    return Math.min(C.Style.space(312),
      Math.max(C.Style.space(168), Math.max(rowWidth, headerWidth) + insets))
  }

  padding: C.Style.space(6)
  radius: C.Style.cornerRadius
  color: C.Color.popups.background
  borderSpec: C.Border.surfaceSpec("popups", "border", C.Color.popups.border, C.Style.normalBorderWidth)
  implicitWidth: confirmation ? Math.max(menuWidth, C.Style.space(255)) : menuWidth
  implicitHeight: Math.max(confirmation ? confirmation.previousHeight : 0,
    column.implicitHeight + contentTopInset + contentBottomInset)

  onVisibleChanged: if (!visible) confirmation = null
  onAllowForceChanged: if (!allowForce) confirmation = null
  onWindowsChanged: if (confirmation && !findConfirmedWindow()) confirmation = null

  function findConfirmedWindow() {
    if (!confirmation) return null
    return windows.find(function(window) {
      return window.client === confirmation.client && window.address === confirmation.address
    }) || null
  }

  function displayTitle(window) {
    return (dock ? dock.windowTitle(window) : "") || strings.t("untitledWindow")
  }

  function requestForce(window) {
    if (allowForce && window && dock && dock.windowAddress(window))
      confirmation = { client: window.client, address: window.address, title: displayTitle(window), previousHeight: height }
  }

  function confirmForce() {
    var target = findConfirmedWindow()
    confirmation = null
    if (allowForce && target) panel.forceRequested(target)
  }

  C.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  HoverHandler { id: hover }

  FontMetrics {
    id: titleFont
    font.family: C.Style.font.family
    font.pixelSize: C.Style.font.body
    font.bold: true
  }

  FontMetrics {
    id: actionFont
    font.family: C.Style.font.family
    font.pixelSize: C.Style.font.bodySmall
  }

  ColumnLayout {
    id: column

    x: panel.contentLeftInset
    y: panel.contentTopInset
    width: Math.max(0, panel.width - panel.contentLeftInset - panel.contentRightInset)
    height: Math.max(0, panel.height - panel.contentTopInset - panel.contentBottomInset)
    spacing: C.Style.space(4)

    Label {
      Layout.fillWidth: true
      Layout.leftMargin: C.Style.space(5)
      Layout.rightMargin: C.Style.space(5)
      text: panel.confirmation ? strings.t("forceConfirmTitle") : panel.appName
      font.bold: !!panel.confirmation
      font.pixelSize: panel.confirmation ? C.Style.font.body : C.Style.font.bodySmall
      opacity: panel.confirmation ? 1 : 0.76
      elide: Text.ElideRight
    }

    ListView {
      id: list
      visible: !panel.confirmation
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0
      Layout.preferredHeight: Math.min(6, count) * rowHeight + Math.max(0, Math.min(6, count) - 1) * spacing
      readonly property int rowHeight: Math.max(C.Style.space(27), titleFont.height + C.Style.space(8))

      model: panel.windows
      spacing: panel.rowGap
      boundsBehavior: Flickable.StopAtBounds
      clip: true

      Controls.ScrollBar.vertical: Controls.ScrollBar {
        policy: list.contentHeight > list.height + 1 ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
      }

      delegate: RowLayout {
        id: row
        required property var modelData
        readonly property string title: panel.displayTitle(modelData)
        width: Math.max(0, list.width - (list.contentHeight > list.height + 1 ? C.Style.space(12) : 0))
        height: list.rowHeight
        spacing: panel.rowGap

        Ui.Button {
          Layout.fillWidth: true
          Layout.fillHeight: true
          Layout.minimumWidth: 0
          leftAlign: true
          horizontalPadding: C.Style.space(6)
          verticalPadding: C.Style.space(2)
          text: row.title
          tooltipText: titleFont.advanceWidth(row.title) > width - horizontalPadding * 2 - C.Style.space(4)
            ? row.title : ""
          foreground: C.Color.popups.text
          selected: !!panel.dock && panel.dock.isWindowActive(row.modelData)
          onClicked: panel.activateRequested(row.modelData)
        }

        RowAction {
          visible: panel.allowClose
          text: strings.t("closeWindowRow")
          Accessible.name: strings.t("closeSelectedWindow").arg(row.title)
          onClicked: panel.closeRequested(row.modelData)
        }

        RowAction {
          visible: panel.allowForce
          enabled: !!panel.dock && !!panel.dock.windowAddress(row.modelData)
          text: strings.t("forceWindowRow")
          Accessible.name: strings.t("forceSelectedWindow").arg(row.title)
          foreground: C.Color.urgent
          tooltipText: strings.t("forceConfirmButton")
          onClicked: panel.requestForce(row.modelData)
        }
      }
    }

    ColumnLayout {
      visible: !!panel.confirmation
      Layout.fillWidth: true
      Layout.leftMargin: C.Style.space(5)
      Layout.rightMargin: C.Style.space(5)
      spacing: C.Style.space(5)

      Label {
        Layout.fillWidth: true
        text: panel.confirmation ? panel.confirmation.title : ""
        elide: Text.ElideRight
      }

      Label {
        Layout.fillWidth: true
        text: strings.t("forceConfirmMessage")
        font.pixelSize: C.Style.font.bodySmall
        wrapMode: Text.Wrap
      }

      RowLayout {
        Layout.fillWidth: true

        Item { Layout.fillWidth: true }

        RowAction {
          text: strings.t("cancelForce")
          onClicked: panel.confirmation = null
        }

        RowAction {
          text: strings.t("forceConfirmButton")
          bordered: true
          foreground: C.Color.urgent
          onClicked: panel.confirmForce()
        }
      }
    }
  }

  component RowAction: Ui.Button {
    Layout.fillHeight: true
    Layout.minimumHeight: C.Style.space(25)
    horizontalPadding: panel.actionPadding
    verticalPadding: C.Style.space(2)
    fontSize: C.Style.font.bodySmall
    foreground: C.Color.popups.text
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: C.Color.popups.text
    font.family: C.Style.font.family
    font.pixelSize: C.Style.font.body
  }
}
