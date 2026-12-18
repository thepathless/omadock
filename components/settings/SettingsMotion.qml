import QtQuick
import qs.Commons
import qs.Ui
import "../strings"

// Settings page: hover motion, launch bounce, shadow and blur/grain rows.
// Instantiated by SettingsPanel, which injects root (the Dock, for
// values and setters) and panel (page/edit state).

Column {
  property var root: null
  property var panel: null
  width: parent.width


  SectionLabel { title: "Motion" }

  ChoiceRow {
    key: "animations"
    label: "Animations"
    hint: "Reduced keeps short fades and drops movement and bounces. Off changes everything at once."
    options: [
      { value: "full", label: "Full" },
      { value: "reduced", label: "Reduced" },
      { value: "off", label: "Off" }
    ]
    value: root ? root.animations : "full"
    onPicked: function(v) { root.setOption("animations", v) }
  }
  ChoiceRow {
    key: "hoverEffect"
    label: "Hover effect"
    options: [
      { value: "zoom", label: "Zoom" },
      { value: "wave", label: "Wave" },
      { value: "lift", label: "Lift" },
      { value: "glow", label: "Glow" },
      { value: "glitch", label: "Glitch" },
      { value: "highlight", label: "Highlight" },
      { value: "off", label: "None" }
    ]
    value: root ? root.hoverEffect : "zoom"
    onPicked: function(v) { root.setHoverEffect(v) }
  }
  SwitchRow {
    key: "launchBounce"
    label: "Launch bounce"
    hint: "Bounce the icon while an app is starting."
    checked: root ? root.launchBounce : true
    onToggled: root.setOption("launchBounce", !root.launchBounce)
  }
  ChoiceRow {
    key: "launchBounceFrom"
    label: "Bounce launches from"
    hint: "Anywhere also bounces apps launched through GIO (for example non-terminal apps from Omarchy's launcher or another app's Open With), not only from the dock. Terminal entries, command keybindings and launches that bypass GIO are not seen."
    available: root ? root.launchBounce : true
    options: [
      { value: "dock", label: "The dock" },
      { value: "anywhere", label: "Anywhere" }
    ]
    value: root ? root.launchBounceFrom : "dock"
    onPicked: function(v) { root.setOption("launchBounceFrom", v) }
  }
  ChoiceRow {
    key: "urgentBounce"
    label: "Attention bounce"
    hint: "When a window asks for attention. Once is one hop; Until focused keeps bouncing until you switch to the app."
    available: root ? root.showUrgentHint : true
    options: [
      { value: "brief", label: "Brief" },
      { value: "once", label: "Once" },
      { value: "focus", label: "Until focused" },
      { value: "off", label: "Off" }
    ]
    value: root ? root.urgentBounce : "brief"
    onPicked: function(v) { root.setOption("urgentBounce", v) }
  }
  ChoiceRow {
    key: "notificationBounce"
    label: "Notification bounce"
    hint: "When an app sends a notification."
    available: root ? (root.showUrgentHint && root.urgentOnNotification) : true
    options: [
      { value: "brief", label: "Brief" },
      { value: "once", label: "Once" },
      { value: "focus", label: "Until focused" },
      { value: "off", label: "Off" }
    ]
    value: root ? root.notificationBounce : "brief"
    onPicked: function(v) { root.setOption("notificationBounce", v) }
  }
  ChoiceRow {
    key: "attentionHop"
    label: "Attention hop"
    hint: "High jumps higher for attention than for a launch, so the two read apart."
    options: [
      { value: "same", label: "Same" },
      { value: "high", label: "High" }
    ]
    value: root ? root.attentionHop : "same"
    onPicked: function(v) { root.setOption("attentionHop", v) }
  }
  SliderRow {
    key: "attentionSeconds"
    label: "Brief bounce"
    hint: "How long a Brief attention or notification bounce lasts while the dock is shown or peeking over a hidden dock's edge."
    minimum: 2
    maximum: 30
    step: 1
    suffix: " s"
    value: root ? root.attentionSeconds : 10
    onCommitted: function(v) { root.setOption("attentionSeconds", Math.round(v)) }
  }
  ChoiceRow {
    key: "hiddenBounce"
    label: "Bounce while hidden"
    hint: "With autohide, Wait bounces when the dock is next shown; Peek shows the bouncing icon over the screen edge and counts Brief time while it peeks."
    available: root ? root.autohide : true
    options: [
      { value: "wait", label: "Wait" },
      { value: "peek", label: "Peek" }
    ]
    value: root ? root.hiddenBounce : "wait"
    onPicked: function(v) { root.setOption("hiddenBounce", v) }
  }

  SettingsSection {
    title: Tr.t("settings.effectsTuning", "Advanced shadow, blur & grain")
  SectionLabel { title: "Shadow" }

  SwitchRow {
    key: "showShadow"
    label: "Shadow"
    hint: "Under the dock; with the background off, under each icon."
    checked: root ? root.showShadow : true
    onToggled: root.setOption("showShadow", !root.showShadow)
  }
  SliderRow {
    key: "shadowStrength"
    label: "Strength"
    available: root ? root.showShadow : true
    minimum: 0
    maximum: 1
    step: 0.05
    displayScale: 100
    suffix: "%"
    value: root ? root.shadowStrength : 0.4
    onCommitted: function(v) { root.setOption("shadowStrength", Math.round(v * 100) / 100) }
  }

  // Blur and grain paint on the background card, so the rows keep
  // the old gating and show only while the background is on.
  Column {
    width: parent.width
    visible: (root ? root.showBackground : true) || panel.revealGroup(["blurSystem", "blur", "blurSize", "grain"])

    SectionLabel { title: "Blur & Grain" }

    SwitchRow {
      key: "blurSystem"
      label: "Blur from system"
      hint: "Leave blur behind the dock to your Hyprland layer rules."
      checked: root ? root.blurMode === "system" : true
      onToggled: root.setBlurMode(root.blurMode === "system" ? "on" : "system")
    }
    SwitchRow {
      key: "blur"
      label: "Blur"
      hint: panel.systemBlurEnabled
        ? Tr.t("setting.blur.hintOn", "Frosted glass behind the dock.")
        : Tr.t("setting.blur.hintOff", "Hyprland blur is off (decoration:blur:enabled), so this has no visible effect.")
      available: root ? root.blurMode !== "system" : false
      checked: root ? root.blurMode === "on" : false
      onToggled: root.setBlurMode(root.blurMode === "on" ? "off" : "on")
    }
    SliderRow {
      key: "blurSize"
      label: "Blur strength"
      hint: "Hyprland has one blur size for everything, so this also changes it for windows and other panels. Back to your own value when blur leaves this mode."
      available: root ? root.blurMode === "on" : false
      minimum: 1
      maximum: 20
      step: 1
      value: root ? (root.blurSize > 0 ? root.blurSize : (panel.currentBlurSize > 0 ? panel.currentBlurSize : 6)) : 6
      onCommitted: function(v) { root.setBlurSize(v, panel.currentBlurSize) }
    }
    SliderRow {
      key: "grain"
      label: "Grain"
      hint: "Film grain over the background. Works on solid, translucent and blurred backgrounds alike."
      minimum: 0
      maximum: 1
      step: 0.05
      displayScale: 100
      suffix: "%"
      value: root ? root.grain : 0
      onCommitted: function(v) { root.setOption("grain", Math.round(v * 100) / 100) }
    }
  }
  }
}
