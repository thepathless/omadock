import QtQuick

// A frame whose content can be kept as a still (Thumbs) and then torn down at
// any moment, even while the still is being drawn.
//
// Item.grabToImage() finishes on the render thread, and since Qt 6.12 the
// pending result is a QObject child of the grabbed item: destroying the item
// frees the result under the render thread, which then segfaults in
// QQuickItemGrabResult::render(). Previews are destroyed all the time (the
// pointer moves on, a window closes, the tooltip's popup goes), and a grab
// cannot be cancelled or waited for from a destructor.
//
// So nothing here grabs an item of its own. The content goes into `stage`, an
// item drawn inside this frame but owned by the Thumbs singleton, and the grab
// is of the stage: the frame, its content and its window may go first.
//
// Content sets `parent: <frame>.stage`. Opacity on the frame itself is not
// part of the still.
Item {
  id: frame

  readonly property Item stage: Thumbs.stageFor(frame)

  // Takes a 2x still of the stage. `done` (optional) runs once it is stored;
  // it never runs for a frame that is gone by then.
  function keep(address, aspect, done) {
    return Thumbs.keep(frame.stage, address, aspect,
      Qt.size(Math.round(frame.width * 2), Math.round(frame.height * 2)), done)
  }

  Component.onDestruction: Thumbs.retire(frame.stage)
}
