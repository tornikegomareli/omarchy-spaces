import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Kept separate from the workspace widget so the form can be previewed in isolation.
Item {
  id: root
  required property var cfg
  property QtObject bar: null
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property string section: "icons"
  // Which workspace-icon accordion is open; one at a time, both closed by default.
  property string labelGroup: ""
  property bool confirmingReset: false
  signal settingChanged(var delta)
  signal resetRequested()
  signal closeRequested()

  // Same geometry the widget renders, so the pill-size preview and the "Auto"
  // labels show the real numbers instead of a second opinion.
  readonly property int barHeight: bar ? bar.barSize : Style.bar.sizeHorizontal
  readonly property int autoPillHeight: Model.pillThickness(barHeight, 0, Style.space(Model.PILL_LIMITS.autoInset))
  readonly property int pillHeight: Model.pillThickness(barHeight, cfg ? cfg.pillHeight : 0, Style.space(Model.PILL_LIMITS.autoInset))
  readonly property int autoPillPad: Model.autoPillPad(Style.space(Model.densityMetrics(cfg ? cfg.density : "normal").pad),
    pillHeight, cfg ? cfg.pillShape : "auto")
  readonly property real pillPad: Model.pillPad(cfg ? cfg.pillPadding : 0, autoPillPad)

  function applySetting(delta) { settingChanged(delta) }
  implicitHeight: header.implicitHeight + Math.max(navigation.implicitHeight, form.implicitHeight)
    + footer.implicitHeight + Style.space(40)
  onSectionChanged: confirmingReset = false
  Keys.onEscapePressed: {
    if (confirmingReset) confirmingReset = false
    else closeRequested()
  }

  Column {
    id: header
    width: parent.width
    spacing: Style.space(12)
    Item {
      width: parent.width
      implicitHeight: heading.implicitHeight
      Column {
        id: heading
        spacing: Style.space(3)
        Text { text: "Spaces settings"; color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.title; font.bold: true }
        Text { text: "Changes apply automatically"; color: root.fg; opacity: 0.7; font.family: root.fontFamily; font.pixelSize: Style.font.caption }
      }
      Button {
        anchors.right: parent.right
        text: "Close"
        focusable: true
        foreground: root.fg
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.closeRequested()
      }
    }
    PanelSeparator { foreground: root.fg }
  }

  Column {
    id: navigation
    anchors.top: header.bottom
    anchors.topMargin: Style.space(16)
    width: Style.space(126)
      spacing: Style.space(6)
      Repeater {
        model: [{value: "icons", label: "App icons"}, {value: "windows", label: "Windows"}, {value: "appearance", label: "Appearance"},
                {value: "workspaces", label: "Workspaces"}, {value: "previews", label: "Previews"},
                {value: "behavior", label: "Behaviour"}]
        delegate: Button {
          required property var modelData
          width: navigation.width
          leftAlign: true
          text: modelData.label
          selected: root.section === modelData.value
          bordered: true
          focusable: true
          foreground: root.fg
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: root.section = modelData.value
        }
      }
    }
  Column {
      id: form
      objectName: "settingsContent"
      anchors.top: header.bottom
      anchors.topMargin: Style.space(16)
      anchors.left: navigation.right
      anchors.leftMargin: Style.space(20)
      anchors.right: parent.right
      spacing: Style.space(12)
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "icons"
          // ---- App icons
          SectionTitle { text: "APP ICONS" }

          ToggleSetting {
            label: "Show app icons"
            description: root.cfg.showIcons ? "Icons of open apps appear in workspace pills" : "Hidden: only workspace labels are shown"
            key: "showIcons"
          }

          ChoiceSetting {
            visible: root.cfg.showIcons
            title: "SHOW ICONS ON"
            key: "showApps"
            options: [
              { value: "all", label: "Always" },
              { value: "active", label: "Active" },
              { value: "hover", label: "Active + hover" },
              { value: "hoverOnly", label: "Hover" }
            ]
          }

          ChoiceSetting {
            visible: root.cfg.showIcons
            title: "ICON STYLE"
            key: "iconStyle"
            options: [
              { value: "color", label: "Color" },
              { value: "mono", label: "Monochrome" }
            ]
          }

          SliderSetting { visible: root.cfg.showIcons; title: "ICON SIZE"; key: "iconSize"; minimum: 12; maximum: 24; suffix: "px" }
          SliderSetting { visible: root.cfg.showIcons; title: "MAX ICONS PER WORKSPACE"; key: "maxIcons"; minimum: 1; maximum: 20 }


      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "windows"
        SectionTitle { text: "WINDOWS" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Group windows by app"; description: "One icon per app with a window count"; key: "groupApps" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Dim unfocused windows"; description: "On the active workspace"; key: "dimUnfocused" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Show focused window title"; description: "Next to its icon"; key: "focusedTitle" }
          SliderSetting { visible: root.cfg.showIcons && root.cfg.focusedTitle; title: "TITLE LENGTH"; key: "titleLength"; minimum: 8; maximum: 60; suffix: " characters" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Chromium tab favicons"; description: "Opt in to reading Chromium's history and favicon files for browser tab icons"; key: "chromiumFavicons" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Agent status"; description: "Badges on terminals running coding agents"; key: "agentStatus" }
          ToggleSetting { visible: root.cfg.showIcons; label: "Agent icons"; description: "Claude, Codex and Grok logos on terminals running them"; key: "agentIcons" }

        ToggleSetting { label: "Highlight urgent windows"; description: "Pulse workspaces asking for attention"; key: "urgentHighlight" }
        ToggleSetting { label: "Tooltips"; description: "Window titles on hover"; key: "tooltips" }
      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "appearance"
          // ---- Appearance
          SectionTitle { text: "APPEARANCE" }

          SettingsGrid {
            ChoiceSetting {
              width: parent.cellWidth
              title: "ACTIVE WORKSPACE"
              key: "activeStyle"
              options: [
                { value: "subtle", label: "Subtle" },
                { value: "solid", label: "Solid" },
                { value: "accent", label: "Accent" }
              ]
            }

            ChoiceSetting {
              width: parent.cellWidth
              title: "FOCUSED APP"
              key: "iconHighlight"
              options: [
                { value: "tile", label: "Tile" },
                { value: "dot", label: "Dot" }
              ]
            }

            ChoiceSetting {
              width: parent.cellWidth
              title: "WORKSPACE LABEL"
              key: "labelStyle"
              options: [
                { value: "number", label: "Number" },
                { value: "glyph", label: "Glyph" },
                { value: "custom", label: "Custom" },
                { value: "none", label: "None" }
              ]
            }

            ToggleSetting {
              width: parent.cellWidth
              label: "Bold active workspace"
              description: "Draw the active workspace's number or glyph in bold"
              key: "boldActive"
            }
          }

          // ---- Workspace icons (label style "custom"). Two accordions keep the
          // form short: the ten fields live in a grid instead of a scroll box.
          Column {
            width: parent.width
            spacing: Style.space(8)
            visible: root.cfg.labelStyle === "custom"

            Text {
              width: parent.width
              wrapMode: Text.WordWrap
              text: "Emoji or Nerd Font glyphs. Empty fields fall back to the number."
              color: root.fg
              opacity: 0.7
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            AccordionHeader {
              title: "Active workspace icon"
              group: "active"
            }

            Column {
              width: parent.width
              spacing: Style.space(6)
              visible: root.labelGroup === "active"

              IconField { title: "ICON"; key: "activeIcon"; fieldWidth: Style.space(96) }

              Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Used by the focused workspace when it has no icon of its own."
                color: root.fg
                opacity: 0.7
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            AccordionHeader {
              title: "Workspaces 1-10"
              group: "workspaces"
            }

            Grid {
              id: iconGrid
              width: parent.width
              visible: root.labelGroup === "workspaces"
              columns: 5
              spacing: Style.space(8)

              Repeater {
                model: 10
                delegate: IconField {
                  required property int index
                  title: String(index + 1)
                  key: "wsIcon" + (index + 1)
                  fieldWidth: (iconGrid.width - (iconGrid.columns - 1) * iconGrid.spacing) / iconGrid.columns
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              text: "PILL SIZE"
              foreground: root.fg
              fontFamily: root.fontFamily
            }

            PillPreview { }
          }

          SettingsGrid {
            preferredFirstColumnWidth: Math.max(pillShapeChoice.naturalWidth, pillColorsChoice.naturalWidth)

            ChoiceSetting {
              id: pillShapeChoice
              width: parent.firstColumnWidth
              title: "PILL SHAPE"
              key: "pillShape"
              options: [
                { value: "auto", label: "Auto" },
                { value: "oval", label: "Oval" }
              ]
            }

            PillSizeSetting {
              width: parent.secondColumnWidth
              title: "PILL HEIGHT"
              key: "pillHeight"
              maximum: Math.min(Model.PILL_LIMITS.heightMax, Math.max(Model.PILL_LIMITS.heightMin, root.barHeight))
              floor: Model.PILL_LIMITS.heightMin
              shownValue: root.pillHeight
              autoValue: root.autoPillHeight
              hint: Model.PILL_LIMITS.heightMin + " px min, bar height max."
            }

            ChoiceSetting {
              id: pillColorsChoice
              width: parent.firstColumnWidth
              title: "PILL COLOURS"
              key: "pillColors"
              options: [
                { value: "neutral", label: "Neutral" },
                { value: "theme", label: "Theme" }
              ]
            }

            PillSizeSetting {
              width: parent.secondColumnWidth
              title: "PILL PADDING"
              key: "pillPadding"
              maximum: Model.PILL_LIMITS.paddingMax
              shownValue: Math.round(root.pillPad)
              autoValue: root.autoPillPad
              hint: "Same on both sides."
            }
          }

          SettingsGrid {
            preferredFirstColumnWidth: densityChoice.naturalWidth
            minimumSecondColumnWidth: settingsButtonChoice.naturalWidth
            readonly property real cardHeight: Math.max(pillBackgroundToggle.implicitHeight, pillBorderToggle.implicitHeight)

            ToggleSetting {
              id: pillBackgroundToggle
              width: parent.firstColumnWidth
              height: parent.columns === 2 ? parent.cardHeight : implicitHeight
              label: "Pill background"
              description: "Fill occupied and hovered workspaces"
              key: "pillBackground"
            }

            ToggleSetting {
              id: pillBorderToggle
              width: parent.secondColumnWidth
              height: parent.columns === 2 ? parent.cardHeight : implicitHeight
              label: "Pill border"
              description: "Outline around a workspace's number and icons, so they read as one box"
              key: "pillBorder"
            }

            ChoiceSetting {
              id: densityChoice
              width: parent.firstColumnWidth
              title: "DENSITY"
              key: "density"
              options: [
                { value: "compact", label: "Compact" },
                { value: "normal", label: "Normal" },
                { value: "roomy", label: "Roomy" }
              ]
            }

            ChoiceSetting {
              id: settingsButtonChoice
              width: parent.secondColumnWidth
              title: "SETTINGS BUTTON"
              key: "settingsButton"
              options: [
                { value: "hover", label: "On hover" },
                { value: "always", label: "Always" },
                { value: "never", label: "Right-click only" }
              ]
            }
          }


      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "workspaces"
          // ---- Workspaces
          SectionTitle { text: "WORKSPACES" }

          SliderSetting { title: "ALWAYS SHOW WORKSPACES"; key: "persistentWorkspaces"; minimum: 0; maximum: 10 }
          ToggleSetting { label: "Hide empty workspaces"; key: "hideEmpty" }
          ToggleSetting { label: "Only this monitor's workspaces"; key: "perMonitor" }
          ToggleSetting {
            label: "Show numbers while holding Super"
            description: "Hold Super to peek at numbers. Needs keybindings, see README"
            key: "holdSuperNumbers"
          }

      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "previews"
          // ---- Previews
          SectionTitle { text: "PREVIEWS" }

          ToggleSetting {
            label: "Workspace previews"
            description: "Hover another workspace to see a live miniature of it"
            key: "previews"
          }

          ToggleSetting {
            visible: root.cfg.previews
            label: "Preview current workspace"
            description: "Also show previews when hovering the current workspace or its app icons"
            key: "previewActive"
          }

          ChoiceSetting {
            visible: root.cfg.previews
            title: "PREVIEW STYLE"
            key: "previewStyle"
            options: [
              { value: "workspace", label: "Workspace" },
              { value: "windows", label: "Windows" }
            ]
          }

          ChoiceSetting {
            visible: root.cfg.previews
            title: "PREVIEW SIZE"
            key: "previewSize"
            options: [
              { value: "small", label: "Small" },
              { value: "medium", label: "Medium" },
              { value: "large", label: "Large" }
            ]
          }

          ToggleSetting {
            visible: root.cfg.previews
            label: "Live video"
            description: "Off shows a still frame and saves power"
            key: "previewLive"
          }

      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "behavior"
          // ---- Behavior
          SectionTitle { text: "BEHAVIOR" }

          ChoiceSetting {
            title: "CLICKING THE ACTIVE WORKSPACE"
            key: "activeClick"
            options: [
              { value: "none", label: "Does nothing" },
              { value: "previous", label: "Goes back" }
            ]
          }

          ChoiceSetting {
            title: "CLICKING THE FOCUSED APP ICON"
            key: "activeIconClick"
            options: [
              { value: "cycle", label: "Cycles windows" },
              { value: "previous", label: "Previous window" }
            ]
          }
          ToggleSetting { label: "Scroll to switch workspaces"; key: "scrollSwitch" }
          ToggleSetting { label: "Middle-click icon closes window"; key: "middleClickClose" }
          ToggleSetting {
            label: "Move pointer to clicked window"
            description: "Off keeps it where you clicked"
            key: "movePointer"
          }
          ToggleSetting {
            label: "Keep an open scratchpad"
            description: "Clicking a window switches the workspace under it"
            key: "keepScratchpad"
          }

          // ---- Animation
          SectionTitle { text: "ANIMATION" }

          ToggleSetting { label: "Animations"; key: "animations" }

          ChoiceSetting {
            visible: root.cfg.animations
            title: "SPEED"
            key: "animationSpeed"
            options: [
              { value: "slow", label: "Slow" },
              { value: "normal", label: "Normal" },
              { value: "fast", label: "Fast" }
            ]
          }

      }
  }

  Column {
    id: footer
    objectName: "settingsFooter"
    anchors.bottom: parent.bottom
    width: parent.width
    spacing: Style.space(8)
    PanelSeparator { foreground: root.fg }
    Text {
      visible: root.confirmingReset
      width: parent.width
      wrapMode: Text.WordWrap
      text: "Reset all Spaces settings to their defaults?"
      color: root.fg
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
    Flow {
      width: parent.width
      spacing: Style.space(8)
      Button {
        text: root.confirmingReset ? "Reset all settings" : "Reset to defaults…"
        foreground: root.fg
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        bordered: true
        focusable: true
        onClicked: {
          if (root.confirmingReset) { root.resetRequested(); root.confirmingReset = false }
          else root.confirmingReset = true
        }
      }
      Button {
        visible: root.confirmingReset
        text: "Cancel"
        foreground: root.fg
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        focusable: true
        onClicked: root.confirmingReset = false
      }
    }
  }
  component SectionTitle: Text {
    color: root.fg
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }

  component SettingsGrid: Grid {
    property real preferredFirstColumnWidth: 0
    property real minimumSecondColumnWidth: Style.space(200)
    width: parent.width
    columns: width >= Math.max(Style.space(450), preferredFirstColumnWidth + columnSpacing + minimumSecondColumnWidth) ? 2 : 1
    rowSpacing: Style.space(12)
    columnSpacing: Style.space(16)
    readonly property real cellWidth: (width - (columns - 1) * columnSpacing) / columns
    readonly property real firstColumnWidth: columns === 2 && preferredFirstColumnWidth > 0 ? preferredFirstColumnWidth : cellWidth
    readonly property real secondColumnWidth: columns === 2 ? width - firstColumnWidth - columnSpacing : width
  }

  component ChoiceSetting: Column {
    property string title: ""
    property string key: ""
    property var options: []
    readonly property real naturalWidth: {
      var total = 0
      for (const child of choices.children) {
        if (child !== choiceButtons) total += child.implicitWidth + choices.spacing
      }
      return Math.ceil(Math.max(choiceHeading.implicitWidth, total - choices.spacing))
    }

    width: parent ? parent.width : 0
    spacing: Style.space(8)

    PanelSectionHeader {
      id: choiceHeading
      text: parent.title
      foreground: root.fg
      fontFamily: root.fontFamily
    }

    Flow {
      id: choices
      width: parent.width
      property string settingKey: parent.key
      spacing: Style.space(6)
      Repeater {
        id: choiceButtons
        model: choices.parent.options
        delegate: Button {
          required property var modelData
          text: modelData.label
          selected: String(root.cfg[choices.settingKey]) === modelData.value
          bordered: true
          foreground: root.fg
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          focusable: true
          onClicked: {
            var delta = ({})
            delta[choices.settingKey] = modelData.value
            root.applySetting(delta)
          }
        }
      }
    }
  }

  component SliderSetting: Column {
    id: sliderSetting
    property string title: ""
    property string key: ""
    property int minimum: 0
    property int maximum: 10
    property string suffix: ""

    width: parent ? parent.width : 0
    spacing: Style.space(8)

    Item {
      width: parent.width
      implicitHeight: sliderHeader.implicitHeight
      PanelSectionHeader {
        id: sliderHeader
        text: sliderSetting.title
        foreground: root.fg
        fontFamily: root.fontFamily
      }
      Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(slider.liveValue) + sliderSetting.suffix
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
    }

    PanelSlider {
      id: slider
      activeFocusOnTab: true
      Keys.onLeftPressed: released(Math.max(minimum, value - 1))
      Keys.onRightPressed: released(Math.min(maximum, value + 1))
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Home) { released(minimum); event.accepted = true }
        else if (event.key === Qt.Key_End) { released(maximum); event.accepted = true }
      }
      Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        visible: slider.activeFocus
        color: "transparent"
        border.color: root.fg
        radius: Style.cornerRadius
      }
      width: parent.width
      bar: root.bar
      minimum: sliderSetting.minimum
      maximum: sliderSetting.maximum
      step: 1
      integer: true
      value: Number(root.cfg[sliderSetting.key])
      onReleased: function(value) {
        var delta = ({})
        delta[sliderSetting.key] = Math.round(value)
        root.applySetting(delta)
      }
    }
  }

  component ToggleSetting: Toggle {
    property string key: ""
    width: parent ? parent.width : 0
    checked: root.cfg[key] === true
    foreground: root.fg
    fontFamily: root.fontFamily
    onClicked: {
      var delta = ({})
      delta[key] = !checked
      root.applySetting(delta)
    }
  }

  // A slice of the real bar: a few pills with the real labels, the active one
  // filled and every pill at the chosen height and padding.
  component PillPreview: Item {
    id: preview

    function label(id, active) {
      var custom = Model.workspaceIcon(root.cfg, id, active)
      if (custom !== "") return custom
      return Model.workspaceLabel(id, active, root.cfg.labelStyle, -1)
    }

    width: parent ? parent.width : 0
    implicitHeight: Math.max(root.barHeight, Style.space(20))

    Rectangle {
      anchors.fill: parent
      radius: Style.cornerRadius
      color: root.bar ? root.bar.background : Util.alpha(root.fg, 0.07)
      border.color: Util.alpha(root.fg, 0.22)
      border.width: Math.max(1, Style.space(1))
    }

    Row {
      anchors.left: parent.left
      anchors.leftMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(Model.pillGap(root.cfg.density))

      Repeater {
        model: 5
        delegate: Rectangle {
          required property int index
          readonly property int workspaceId: index + 1
          readonly property bool active: workspaceId === 3
          readonly property string pillLabel: preview.label(workspaceId, active)

          height: root.pillHeight
          width: labelText.implicitWidth + root.pillPad * 2
          radius: Model.pillRadius(height, Style.cornerRadius > 0, root.cfg.pillShape)
          color: active ? (root.cfg.pillColors === "theme" ? Style.selectedAccentFill : Util.alpha(root.fg, 0.18)) : "transparent"

          Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
          Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

          Text {
            id: labelText
            anchors.centerIn: parent
            text: parent.pillLabel
            color: root.fg
            opacity: parent.active ? 1 : 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            font.bold: parent.active && root.cfg.boldActive
          }
        }
      }
    }
  }

  // One pixel size: value with unit, slider, -/+ buttons, and "Auto" under the
  // slider start. 0 means automatic and the header shows the resulting pixels.
  component PillSizeSetting: Column {
    id: pillSetting
    property string title: ""
    property string key: ""
    property string hint: ""
    property int autoValue: 0
    // Pixels the widget actually renders, so the header never lies.
    property int shownValue: 0
    property int maximum: 24
    // Smallest usable explicit value; 0 always means automatic.
    property int floor: 1

    readonly property int current: Number(root.cfg[pillSetting.key]) || 0

    width: parent ? parent.width : 0
    spacing: Style.space(6)

    function commit(value) {
      var next = Math.round(value)
      if (next > 0 && next < pillSetting.floor) next = pillSetting.floor
      var delta = ({})
      delta[pillSetting.key] = Math.max(0, Math.min(pillSetting.maximum, next))
      root.applySetting(delta)
    }
    // Stepping away from Auto starts at the value the bar already shows, and
    // stepping below the floor goes back to Auto.
    function step(delta) {
      var base = pillSetting.current > 0 ? pillSetting.current : pillSetting.autoValue
      var next = base + delta
      if (next < pillSetting.floor) next = 0
      pillSetting.commit(next)
    }
    // A drag reports the same integer while the pointer stays inside one step,
    // so only a changed value is written; the bar and the preview follow it.
    function follow(value) {
      if (Math.round(value) !== pillSetting.current) pillSetting.commit(value)
    }

    Item {
      width: parent.width
      implicitHeight: pillHeader.implicitHeight
      PanelSectionHeader {
        id: pillHeader
        text: pillSetting.title
        foreground: root.fg
        fontFamily: root.fontFamily
      }
      Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: pillSetting.shownValue + " px"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
    }

    Item {
      width: parent.width
      implicitHeight: pillSlider.implicitHeight

      Button {
        id: pillMinus
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(26)
        text: "\u2212"
        foreground: root.fg
        fontFamily: root.fontFamily
        fontSize: Style.font.body
        bordered: true
        focusable: true
        enabled: pillSetting.current > 0
        opacity: enabled ? 1 : 0.35
        onClicked: pillSetting.step(-1)
      }
      Button {
        id: pillPlus
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(26)
        text: "+"
        foreground: root.fg
        fontFamily: root.fontFamily
        fontSize: Style.font.body
        bordered: true
        focusable: true
        enabled: pillSetting.current < pillSetting.maximum
        opacity: enabled ? 1 : 0.35
        onClicked: pillSetting.step(1)
      }
      PanelSlider {
        id: pillSlider
        activeFocusOnTab: true
        Keys.onLeftPressed: released(Math.max(minimum, value - 1))
        Keys.onRightPressed: released(Math.min(maximum, value + 1))
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Home) { released(minimum); event.accepted = true }
          else if (event.key === Qt.Key_End) { released(maximum); event.accepted = true }
        }
        anchors.left: pillMinus.right
        anchors.right: pillPlus.left
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        bar: root.bar
        minimum: 0
        maximum: pillSetting.maximum
        step: 1
        integer: true
        value: pillSetting.current
        onMoved: function(value) { pillSetting.follow(value) }
        onReleased: function(value) { pillSetting.commit(value) }
      }
    }

    // "Auto" marks the left end of the track; the hint sits beside it so the
    // control stays three rows tall.
    Item {
      width: parent.width
      implicitHeight: autoLabel.implicitHeight

      Text {
        id: autoLabel
        x: Style.space(26) + Style.space(8)
        text: "Auto"
        color: root.fg
        opacity: 0.6
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
      Text {
        anchors.right: parent.right
        anchors.verticalCenter: autoLabel.verticalCenter
        text: pillSetting.hint
        color: root.fg
        opacity: 0.7
        elide: Text.ElideRight
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }

  // One-at-a-time accordion header for the workspace-icon fields.
  component AccordionHeader: Button {
    id: accordionHeader
    property string title: ""
    property string group: ""

    readonly property bool expanded: root.labelGroup === accordionHeader.group

    width: parent ? parent.width : 0
    leftAlign: true
    text: (accordionHeader.expanded ? "▾  " : "▸  ") + accordionHeader.title
    selected: accordionHeader.expanded
    bordered: true
    focusable: true
    foreground: root.fg
    fontFamily: root.fontFamily
    fontSize: Style.font.bodySmall
    onClicked: root.labelGroup = accordionHeader.expanded ? "" : accordionHeader.group
  }

  // One compact icon field: a small caption and a short, centred box.
  component IconField: Column {
    id: iconField
    property string title: ""
    property string key: ""
    property real fieldWidth: Style.space(96)

    width: iconField.fieldWidth
    spacing: Style.space(4)

    Text {
      text: iconField.title
      color: root.fg
      opacity: 0.7
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }

    TextField {
      width: parent.width
      activeFocusOnTab: true
      foreground: root.fg
      horizontalAlignment: Text.AlignHCenter
      text: root.cfg[iconField.key] || ""
      onEditingFinished: {
        var delta = ({})
        delta[iconField.key] = text
        root.applySetting(delta)
      }
    }
  }
}
