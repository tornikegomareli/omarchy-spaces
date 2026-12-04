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

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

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
        Text { text: strings.t("settings.title"); color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.title; font.bold: true }
        Text { text: strings.t("settings.autoApply"); color: root.fg; opacity: 0.7; font.family: root.fontFamily; font.pixelSize: Style.font.caption }
      }
      Button {
        anchors.right: parent.right
        text: strings.t("settings.close")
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
        model: [{value: "icons", labelKey: "sections.icons"}, {value: "windows", labelKey: "sections.windows"}, {value: "appearance", labelKey: "sections.appearance"},
                {value: "workspaces", labelKey: "sections.workspaces"}, {value: "previews", labelKey: "sections.previews"},
                {value: "behavior", labelKey: "sections.behaviour"}]
        delegate: Button {
          required property var modelData
          width: navigation.width
          leftAlign: true
          text: strings.t(modelData.labelKey)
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
          SectionTitle { text: strings.t("headings.icons") }

          ToggleSetting {
            label: strings.t("icons.show")
            description: root.cfg.showIcons ? strings.t("icons.shownHint") : strings.t("icons.hiddenHint")
            key: "showIcons"
          }

          ChoiceSetting {
            visible: root.cfg.showIcons
            title: strings.t("icons.showOn")
            key: "showApps"
            options: [
              { value: "all", labelKey: "options.always" },
              { value: "active", labelKey: "options.active" },
              { value: "hover", labelKey: "options.activeAndHover" },
              { value: "hoverOnly", labelKey: "options.hover" }
            ]
          }

          ChoiceSetting {
            visible: root.cfg.showIcons
            title: strings.t("icons.style")
            key: "iconStyle"
            options: [
              { value: "color", labelKey: "options.color" },
              { value: "mono", labelKey: "options.mono" }
            ]
          }

          SliderSetting { visible: root.cfg.showIcons; title: strings.t("icons.size"); key: "iconSize"; minimum: 12; maximum: 24; valueFormat: strings.t("units.pixels") }
          SliderSetting { visible: root.cfg.showIcons; title: strings.t("icons.limit"); key: "maxIcons"; minimum: 1; maximum: 20 }


      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "windows"
        SectionTitle { text: strings.t("headings.windows") }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.group"); description: strings.t("windows.groupHint"); key: "groupApps" }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.dim"); description: strings.t("windows.dimHint"); key: "dimUnfocused" }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.focusedTitle"); description: strings.t("windows.focusedTitleHint"); key: "focusedTitle" }
          SliderSetting { visible: root.cfg.showIcons && root.cfg.focusedTitle; title: strings.t("windows.titleLength"); key: "titleLength"; minimum: 8; maximum: 60; valueFormat: strings.t("units.characters") }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.chromiumFavicons"); description: strings.t("windows.chromiumFaviconsHint"); key: "chromiumFavicons" }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.agentStatus"); description: strings.t("windows.agentStatusHint"); key: "agentStatus" }
          ToggleSetting { visible: root.cfg.showIcons; label: strings.t("windows.agentIcons"); description: strings.t("windows.agentIconsHint"); key: "agentIcons" }

        ToggleSetting { label: strings.t("windows.urgent"); description: strings.t("windows.urgentHint"); key: "urgentHighlight" }
        ToggleSetting { label: strings.t("windows.tooltips"); description: strings.t("windows.tooltipsHint"); key: "tooltips" }
      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "appearance"
          // ---- Appearance
          SectionTitle { text: strings.t("headings.appearance") }

          ChoiceSetting {
            title: strings.t("appearance.activeStyle")
            key: "activeStyle"
            options: [
              { value: "subtle", labelKey: "options.subtle" },
              { value: "solid", labelKey: "options.solid" },
              { value: "accent", labelKey: "options.accent" }
            ]
          }

          ToggleSetting {
            label: strings.t("appearance.boldActive")
            description: strings.t("appearance.boldActiveHint")
            key: "boldActive"
          }

          ChoiceSetting {
            title: strings.t("appearance.focusedApp")
            key: "iconHighlight"
            options: [
              { value: "tile", labelKey: "options.tile" },
              { value: "dot", labelKey: "options.dot" }
            ]
          }

          ChoiceSetting {
            title: strings.t("appearance.label")
            key: "labelStyle"
            options: [
              { value: "number", labelKey: "options.number" },
              { value: "glyph", labelKey: "options.glyph" },
              { value: "custom", labelKey: "options.custom" },
              { value: "none", labelKey: "options.none" }
            ]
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
              text: strings.t("appearance.customIconHint")
              color: root.fg
              opacity: 0.7
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            AccordionHeader {
              title: strings.t("appearance.activeIcon")
              group: "active"
            }

            Column {
              width: parent.width
              spacing: Style.space(6)
              visible: root.labelGroup === "active"

              IconField { title: strings.t("appearance.icon"); key: "activeIcon"; fieldWidth: Style.space(96) }

              Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: strings.t("appearance.activeIconHint")
                color: root.fg
                opacity: 0.7
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            AccordionHeader {
              title: strings.t("appearance.workspaceIcons")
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
                  title: Commons.I18n.formatNumber(index + 1)
                  key: "wsIcon" + (index + 1)
                  fieldWidth: (iconGrid.width - (iconGrid.columns - 1) * iconGrid.spacing) / iconGrid.columns
                }
              }
            }
          }

          // ---- Pill size: the two pixel settings plus the pill fill. The heading
          // is the same small-caps label as every other group, and the group keeps
          // the 8 px heading-to-content gap the other settings use.
          Column {
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              text: strings.t("appearance.pillSize")
              foreground: root.fg
              fontFamily: root.fontFamily
            }

            PillPreview { }

            PillSizeSetting {
              title: strings.t("appearance.pillHeight")
              key: "pillHeight"
              maximum: Math.min(Model.PILL_LIMITS.heightMax, Math.max(Model.PILL_LIMITS.heightMin, root.barHeight))
              floor: Model.PILL_LIMITS.heightMin
              shownValue: root.pillHeight
              autoValue: root.autoPillHeight
              hint: strings.t("appearance.pillHeightHint").arg(Commons.I18n.formatNumber(Model.PILL_LIMITS.heightMin))
            }

            PillSizeSetting {
              title: strings.t("appearance.pillPadding")
              key: "pillPadding"
              maximum: Model.PILL_LIMITS.paddingMax
              shownValue: Math.round(root.pillPad)
              autoValue: root.autoPillPad
              hint: strings.t("appearance.pillPaddingHint")
            }

            ChoiceSetting {
              title: strings.t("appearance.pillShape")
              key: "pillShape"
              options: [
                { value: "auto", labelKey: "options.auto" },
                { value: "oval", labelKey: "options.oval" }
              ]
            }

            ChoiceSetting {
              title: strings.t("appearance.pillColors")
              key: "pillColors"
              options: [
                { value: "neutral", labelKey: "options.neutral" },
                { value: "theme", labelKey: "options.theme" }
              ]
            }

            ToggleSetting {
              label: strings.t("appearance.pillBackground")
              description: strings.t("appearance.pillBackgroundHint")
              key: "pillBackground"
            }

            ToggleSetting {
              label: strings.t("appearance.pillBorder")
              description: strings.t("appearance.pillBorderHint")
              key: "pillBorder"
            }
          }

          ChoiceSetting {
            title: strings.t("appearance.density")
            key: "density"
            options: [
              { value: "compact", labelKey: "options.compact" },
              { value: "normal", labelKey: "options.normal" },
              { value: "roomy", labelKey: "options.roomy" }
            ]
          }

          ChoiceSetting {
            title: strings.t("appearance.settingsButton")
            key: "settingsButton"
            options: [
              { value: "hover", labelKey: "options.onHover" },
              { value: "always", labelKey: "options.always" },
              { value: "never", labelKey: "options.rightClickOnly" }
            ]
          }


      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "workspaces"
          // ---- Workspaces
          SectionTitle { text: strings.t("headings.workspaces") }

          SliderSetting { title: strings.t("workspaces.persistent"); key: "persistentWorkspaces"; minimum: 0; maximum: 10 }
          ToggleSetting { label: strings.t("workspaces.hideEmpty"); key: "hideEmpty" }
          ToggleSetting { label: strings.t("workspaces.perMonitor"); key: "perMonitor" }
          ToggleSetting {
            label: strings.t("workspaces.superNumbers")
            description: strings.t("workspaces.superNumbersHint")
            key: "holdSuperNumbers"
          }

      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "previews"
          // ---- Previews
          SectionTitle { text: strings.t("headings.previews") }

          ToggleSetting {
            label: strings.t("previews.enabled")
            description: strings.t("previews.enabledHint")
            key: "previews"
          }

          ToggleSetting {
            visible: root.cfg.previews
            label: strings.t("previews.active")
            description: strings.t("previews.activeHint")
            key: "previewActive"
          }

          ChoiceSetting {
            visible: root.cfg.previews
            title: strings.t("previews.style")
            key: "previewStyle"
            options: [
              { value: "workspace", labelKey: "options.workspace" },
              { value: "windows", labelKey: "sections.windows" }
            ]
          }

          ChoiceSetting {
            visible: root.cfg.previews
            title: strings.t("previews.size")
            key: "previewSize"
            options: [
              { value: "small", labelKey: "options.small" },
              { value: "medium", labelKey: "options.medium" },
              { value: "large", labelKey: "options.large" }
            ]
          }

          ToggleSetting {
            visible: root.cfg.previews
            label: strings.t("previews.live")
            description: strings.t("previews.liveHint")
            key: "previewLive"
          }

      }
      Column {
        width: parent.width
        spacing: Style.space(12)
        visible: root.section === "behavior"
          // ---- Behavior
          SectionTitle { text: strings.t("headings.behaviour") }

          ChoiceSetting {
            title: strings.t("behaviour.activeClick")
            key: "activeClick"
            options: [
              { value: "none", labelKey: "options.doNothing" },
              { value: "previous", labelKey: "options.goBack" }
            ]
          }

          ChoiceSetting {
            title: strings.t("behaviour.activeIconClick")
            key: "activeIconClick"
            options: [
              { value: "cycle", labelKey: "options.cycleWindows" },
              { value: "previous", labelKey: "options.previousWindow" }
            ]
          }
          ToggleSetting { label: strings.t("behaviour.scrollSwitch"); key: "scrollSwitch" }
          ToggleSetting { label: strings.t("behaviour.middleClickClose"); key: "middleClickClose" }
          ToggleSetting {
            label: strings.t("behaviour.movePointer")
            description: strings.t("behaviour.movePointerHint")
            key: "movePointer"
          }
          ToggleSetting {
            label: strings.t("behaviour.keepScratchpad")
            description: strings.t("behaviour.keepScratchpadHint")
            key: "keepScratchpad"
          }

          // ---- Animation
          SectionTitle { text: strings.t("headings.animation") }

          ToggleSetting { label: strings.t("behaviour.animations"); key: "animations" }

          ChoiceSetting {
            visible: root.cfg.animations
            title: strings.t("behaviour.animationSpeed")
            key: "animationSpeed"
            options: [
              { value: "slow", labelKey: "options.slow" },
              { value: "normal", labelKey: "options.normal" },
              { value: "fast", labelKey: "options.fast" }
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
      text: strings.t("settings.resetPrompt")
      color: root.fg
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
    Flow {
      width: parent.width
      spacing: Style.space(8)
      Button {
        text: root.confirmingReset ? strings.t("settings.resetConfirm") : strings.t("settings.reset")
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
        text: strings.t("settings.cancel")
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

  component ChoiceSetting: Column {
    property string title: ""
    property string key: ""
    property var options: []

    width: parent ? parent.width : 0
    spacing: Style.space(8)

    PanelSectionHeader {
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
        model: choices.parent.options
        delegate: Button {
          required property var modelData
          text: strings.t(modelData.labelKey)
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
    property string valueFormat: "%1"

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
        text: sliderSetting.valueFormat.arg(Commons.I18n.formatNumber(Math.round(slider.liveValue)))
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
            textFormat: Text.PlainText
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
        text: strings.t("units.pixels").arg(Commons.I18n.formatNumber(pillSetting.shownValue))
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
        text: strings.t("options.auto")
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
