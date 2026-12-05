import QtQuick
import QtQuick3D
import QtTest
import "../package/contents/ui" as Ui

// SpinNode copy mechanism (floor-mirror phase): a non-negative copyAngle
// replaces the animation with the original's live angle; the original
// (copyAngle -1) keeps animating and freezes where it stops (no reset).
TestCase {
  name: "SpinNodeCopy"

  Ui.SpinNode {
    id: original
    spinning: true
  }
  Ui.SpinNode {
    id: copy
    spinning: false
    copyAngle: original.eulerRotation.y
  }
  Ui.SpinNode {
    id: pinned
    spinning: true
    copyAngle: 123
  }

  function test_copy_angle_overrides_animation() {
    compare(pinned.eulerRotation.y, 123);
  }

  function test_original_animates_and_copy_tracks() {
    wait(250);
    var a = original.eulerRotation.y;
    verify(a > 0, "original animates");
    verify(Math.abs(copy.eulerRotation.y - a) < 0.001, "copy tracks original");
  }

  function test_original_freezes_on_stop() {
    original.spinning = false;
    var frozen = original.eulerRotation.y;
    wait(120);
    verify(Math.abs(original.eulerRotation.y - frozen) < 0.001, "freeze preserved (no reset to 0)");
    verify(Math.abs(copy.eulerRotation.y - frozen) < 0.001, "copy tracks frozen angle");
  }
}
