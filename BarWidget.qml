import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The theme marketplace on the bar: a click opens or closes it (ThemeBrowser.qml,
// an overlay the shell keeps loaded). The bar is one way in; a keybinding is
// the other (see README.md).
BarWidget {
  id: root
  moduleName: "tahayvr.theme-marketplace"

  readonly property string pluginId: "tahayvr.theme-marketplace"
  readonly property string icon: String(setting("icon", "") || "󰸌")

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function toggleBrowser() {
    var shell = root.bar ? root.bar.shell : null
    if (shell && typeof shell.toggle === "function" && shell.toggle(root.pluginId, "{}")) return
    Quickshell.execDetached(["omarchy-shell", "shell", "toggle", root.pluginId, "{}"])
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.icon
    tooltipText: strings.t("bar.tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.toggleBrowser()
    }
  }
}
