import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
  Spaces {
    id: widget
    property int scanCount: 0
    onIconIndexChanged: scanCount++
  }

  Image {
    id: icon
    source: widget.appInfo("spaces-test-window", "").source
    sourceSize.width: 16
    sourceSize.height: 16
  }

  IpcHandler {
    target: "icons"
    function source(): string { return icon.status === Image.Ready ? icon.source.toString() : "" }
    function indexed(name: string): string { return widget.iconIndex[name] || "" }
    function scans(): int { return widget.scanCount }
  }
}
