import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import qs.Commons
import "Model.js" as Model
Window {
  id: testWindow
  visible: true
  width: Style.space(680) + 32
  height: Math.max(Style.space(520), form.implicitHeight) + 32
  SpacesSettings {
    id: form
    anchors.fill: parent
    anchors.margins: 16
    cfg: Model.resolveSettings({})
    onSettingChanged: function(delta) { cfg = Model.resolveSettings(Object.assign({}, cfg, delta)) }
    onResetRequested: cfg = Model.resolveSettings({})
  }
  Timer {
    interval: 500
    running: true
    onTriggered: {
      try { checks.test_settings(); console.log("Interaction checks passed"); Qt.quit() }
      catch (error) { console.error(error); Qt.exit(1) }
    }
  }
  TestCase {
    id: checks
    name: "SpacesSettings"
    // Quickshell supplies its own application, so invoke the checks from
    // the timer and use QtTest only for input synthesis.
    when: false
    function find(item, prop, value) {
      if (item[prop] === value) return item
      for (var i = 0; i < item.children.length; i++) {
        var result = find(item.children[i], prop, value)
        if (result) return result
      }
      return null
    }
    function equal(actual, expected) {
      if (actual !== expected)
        throw new Error("Expected " + expected + ", got " + actual)
    }
    function test_settings() {
      var workspaces = find(form, "text", "Workspaces")
      mouseClick(workspaces)
      equal(form.section, "workspaces")
      var toggle = find(form, "key", "hideEmpty")
      toggle.forceActiveFocus()
      keyClick(Qt.Key_Space)
      equal(form.cfg.hideEmpty, true)
      var row = find(form, "key", "persistentWorkspaces")
      var slider = find(row, "integer", true)
      slider.forceActiveFocus()
      keyClick(Qt.Key_Right)
      equal(form.cfg.persistentWorkspaces, 6)
      keyClick(Qt.Key_End)
      equal(form.cfg.persistentWorkspaces, 10)
      keyClick(Qt.Key_Home)
      equal(form.cfg.persistentWorkspaces, 0)
      mouseClick(find(form, "text", "Reset to defaults…"))
      equal(form.confirmingReset, true)
      equal(form.cfg.hideEmpty, true)
      keyClick(Qt.Key_Escape)
      equal(form.confirmingReset, false)
      mouseClick(find(form, "text", "Reset to defaults…"))
      mouseClick(find(form, "text", "Reset all settings"))
      equal(form.cfg.hideEmpty, false)
      equal(form.cfg.persistentWorkspaces, 5)
      form.section = "appearance"
      wait(50)
      var pairs = [["activeStyle", "iconHighlight"], ["labelStyle", "boldActive"],
        ["pillShape", "pillHeight"], ["pillColors", "pillPadding"],
        ["pillBackground", "pillBorder"], ["density", "settingsButton"]]
      for (var pair of pairs) {
        var left = find(form, "key", pair[0])
        var right = find(form, "key", pair[1])
        equal(left.y, right.y)
        if (left.x >= right.x)
          throw new Error(pair[0] + " should sit to the left of " + pair[1])
      }
      var shapeSetting = find(form, "key", "pillShape")
      var colorSetting = find(form, "key", "pillColors")
      var heightSetting = find(form, "key", "pillHeight")
      var paddingSetting = find(form, "key", "pillPadding")
      equal(shapeSetting.width, Math.max(shapeSetting.naturalWidth, colorSetting.naturalWidth))
      equal(colorSetting.width, shapeSetting.width)
      equal(heightSetting.width, heightSetting.parent.width - heightSetting.x)
      equal(paddingSetting.width, heightSetting.width)
      if (heightSetting.width <= shapeSetting.width)
        throw new Error("Expected the slider column to use more width")
      var backgroundSetting = find(form, "key", "pillBackground")
      var borderSetting = find(form, "key", "pillBorder")
      equal(backgroundSetting.height, borderSetting.height)
      equal(borderSetting.x + borderSetting.width, borderSetting.parent.width)
      var densitySetting = find(form, "key", "density")
      var settingsButton = find(form, "key", "settingsButton")
      equal(densitySetting.width, densitySetting.naturalWidth)
      equal(backgroundSetting.width, densitySetting.width)
      equal(borderSetting.x, settingsButton.x)
      equal(borderSetting.width, settingsButton.width)
      if (densitySetting.y < backgroundSetting.y + backgroundSetting.height)
        throw new Error("Expected Density to sit below Pill background")
      var onHover = find(settingsButton, "text", "On hover")
      var rightClickOnly = find(settingsButton, "text", "Right-click only")
      equal(rightClickOnly.y, onHover.y)
      testWindow.width = Style.space(540) + 32
      wait(50)
      equal(shapeSetting.x, heightSetting.x)
      if (shapeSetting.y >= heightSetting.y)
        throw new Error("Pill settings did not stack at narrow widths")
      equal(backgroundSetting.width, backgroundSetting.parent.width)
      equal(borderSetting.width, borderSetting.parent.width)
      if (backgroundSetting.y >= borderSetting.y)
        throw new Error("Pill toggles did not stack at narrow widths")
      testWindow.width = Style.space(680) + 32
      wait(50)
      var heightSlider = find(find(form, "key", "pillHeight"), "integer", true)
      heightSlider.forceActiveFocus()
      keyClick(Qt.Key_Right)
      equal(form.cfg.pillHeight, 8)
      keyClick(Qt.Key_Home)
      equal(form.cfg.pillHeight, 0)
      var paddingSlider = find(find(form, "key", "pillPadding"), "integer", true)
      paddingSlider.forceActiveFocus()
      keyClick(Qt.Key_Right)
      equal(form.cfg.pillPadding, 1)
      keyClick(Qt.Key_End)
      equal(form.cfg.pillPadding, 24)
      keyClick(Qt.Key_Home)
      equal(form.cfg.pillPadding, 0)
      form.cfg = Model.resolveSettings({labelStyle: "custom"})
      wait(50)
      var workspacesHeader = find(form, "group", "workspaces")
      equal(form.labelGroup, "")
      equal(workspacesHeader.expanded, false)
      workspacesHeader.clicked()
      equal(form.labelGroup, "workspaces")
      equal(workspacesHeader.expanded, true)
      // The open group shows ten numbered boxes in five columns, and typing in
      // one saves it like any other setting.
      var iconGrid = find(form, "key", "wsIcon3").parent
      equal(iconGrid.visible, true)
      equal(iconGrid.columns, 5)
      for (var slot = 1; slot <= 10; slot++)
        equal(find(iconGrid, "key", "wsIcon" + slot) !== null, true)
      var iconInput = find(find(form, "key", "wsIcon3"), "activeFocusOnTab", true)
      iconInput.text = "★"
      iconInput.editingFinished()
      equal(form.cfg.wsIcon3, "★")
      var activeHeader = find(form, "group", "active")
      activeHeader.clicked()
      equal(form.labelGroup, "active")
      equal(workspacesHeader.expanded, false)
      activeHeader.clicked()
      equal(form.labelGroup, "")
      form.labelGroup = ""
      // Group headings are all the same small-caps label; a title-case heading
      // of its own would stand out from every other group.
      equal(find(form, "text", "Pill size"), null)
      equal(find(form, "text", "PILL SIZE") !== null, true)
      form.cfg = Model.resolveSettings({})
      mouseClick(find(form, "text", "App icons"))
      wait(50)
      mouseClick(find(form, "text", "Monochrome"))
      equal(form.cfg.iconStyle, "mono")
      mouseClick(find(form, "key", "showIcons"))
      equal(form.cfg.showIcons, false)
      equal(find(form, "key", "iconSize").visible, false)
      mouseClick(find(form, "text", "Behaviour"))
      wait(50)
      mouseClick(find(form, "text", "Previous window"))
      equal(form.cfg.activeIconClick, "previous")
      mouseClick(find(form, "text", "Cycles windows"))
      equal(form.cfg.activeIconClick, "cycle")
      mouseClick(find(form, "text", "Previews"))
      wait(50)
      var activePreview = find(form, "key", "previewActive")
      equal(form.cfg.previewActive, false)
      mouseClick(activePreview)
      equal(form.cfg.previewActive, true)
      mouseClick(activePreview)
      equal(form.cfg.previewActive, false)
      mouseClick(find(form, "key", "previews"))
      equal(activePreview.visible, false)
      form.cfg = Model.resolveSettings({focusedTitle: true})
      for (var section of ["icons", "windows", "appearance", "workspaces", "previews", "behavior"]) {
        form.section = section
        form.confirmingReset = true
        wait(50)
        var content = find(form, "objectName", "settingsContent")
        var footer = find(form, "objectName", "settingsFooter")
        if (content.y + content.implicitHeight > footer.y)
          throw new Error("Settings overlap the footer in " + section)
      }
      console.log("All settings assertions completed")
    }
  }
}
