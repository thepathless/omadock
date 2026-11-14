import QtQuick 6.11
import "../DockLabels.js" as DockLabels

// A tooltip caption that wraps inside its plate instead of stretching it.
//
// A long name (or the status / media line under it) used to be a Text with no
// width, so the plate took the whole line's width: past the popup's own
// surface it was cut, and the text spilled outside the rounded body. Here the
// block keeps the plate's width (DockLabels.tooltipCaptionWidth) and takes as
// many lines as the text needs; the plate grows in height only. The breaks are
// made once, by DockLabels.wrapText, and drawn as explicit newlines, so the
// line count a test pins is the one on screen - not a second guess in the
// renderer.
Text {
  id: caption

  property string fullText: ""
  // The widest the block may be. Zero or less takes the natural width.
  property real maxWidth: 0

  property var block: ({ lines: [], text: "", width: 0 })
  readonly property int wrappedLines: caption.block.lines.length

  // Implied by the property writes, not a binding: measuring writes text into
  // the metrics the measurement reads, so a binding on it would re-enter.
  function refresh() {
    caption.block = DockLabels.wrapText(caption.fullText,
      caption.maxWidth > 0 ? caption.maxWidth : 1e9,
      function(t) { metrics.text = t; return metrics.advanceWidth })
  }
  onFullTextChanged: caption.refresh()
  onMaxWidthChanged: caption.refresh()
  onFontChanged: caption.refresh()
  Component.onCompleted: caption.refresh()

  text: caption.block.text
  // Drawn line for line, exactly as the rule broke them.
  width: Math.max(1, Math.ceil(caption.block.width) + 1)
  wrapMode: Text.NoWrap
  textFormat: Text.PlainText
  horizontalAlignment: Text.AlignHCenter
  verticalAlignment: Text.AlignVCenter

  TextMetrics {
    id: metrics
    font: caption.font
  }
}
