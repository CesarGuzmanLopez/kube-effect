import QtTest 1.3
import QtQuick
import QtQuick3D
import "../package/contents/ui"

// The controller's Behavior durations bind to effect.animationDuration;
// a sibling id named effect satisfies that dynamic-scope reference outside
// KWin, exactly like main.qml's SceneEffect root does inside it.

// CubeCameraController instantiated offscreen: the qualified PropertyChanges
// (root.radius / root.rotation, Qt 6.6+ syntax) must compile AND apply, and
// the state formulas must keep their close<distant ordering. The controller
// reads only the fake solid's geometry surface, so a plain Node with
// ad-hoc properties/functions is a complete fixture.
TestCase {
    name: "CubeCameraControllerStates"
    when: windowShown

    QtObject {
        id: effect
        readonly property int animationDuration: 0
    }
    Node {
        id: solidFake
        property size faceSize: Qt.size(400, 300)
        property real faceDistance: 500
        property real safeViewRadius: 600
        property int faceCount: 3
        property real angleTick: 120
        property var currentDesktop: null
        function desktopAzimuth(desktop) { return 0 }
        function faceAzimuth(index) { return 120 * index }
    }
    PerspectiveCamera { id: cam }
    CubeCameraController {
        id: ctl
        viewCamera: cam
        solid: solidFake
    }

    function test_compile() {
        // Reaching here means the document (states with qualified
        // PropertyChanges included) compiled in the real engine.
        verify(ctl !== null)
    }

    function test_close_state_applies_qualified_propertychanges() {
        ctl.state = "close"
        // closeRadius = faceDistance + faceFit = 500 + 150/tan(fov/2)
        var faceFit = 0.5 * 300 / Math.tan(0.5 * cam.fieldOfView * Math.PI / 180)
        fuzzyCompare(ctl.radius, 500 + faceFit, 0.001)
        var euler = ctl.rotation.toEulerAngles()
        fuzzyCompare(euler.y, 0, 0.01)
        fuzzyCompare(euler.x, 0, 0.01)
    }

    function test_distant_state_orders_and_pitches() {
        ctl.state = "close"
        var near = ctl.radius
        ctl.state = "distant"
        // distantRadius = safeViewRadius * 1.75 + faceFit ≈ 1412
        verify(ctl.radius > near, "distant " + ctl.radius + " must exceed close " + near)
        verify(isFinite(ctl.radius))
        var euler = ctl.rotation.toEulerAngles()
        fuzzyCompare(euler.y, 0, 0.01)
        fuzzyCompare(euler.x, -20, 0.01)
    }

    function test_resync_keeps_state_values() {
        ctl.state = "distant"
        var before = ctl.radius
        ctl.resyncToState()
        fuzzyCompare(ctl.radius, before, 0.01)
        var euler = ctl.rotation.toEulerAngles()
        fuzzyCompare(euler.x, -20, 0.01)
    }

    function test_updateCamera_places_view() {
        ctl.state = "close"
        ctl.updateCamera()
        verify(isFinite(cam.position.x) && isFinite(cam.position.y) && isFinite(cam.position.z))
        verify(Math.hypot(cam.position.x, cam.position.y, cam.position.z) > 0)
        compare(cam.rotation, ctl.rotation)
    }
}
