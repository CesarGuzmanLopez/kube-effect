"""Shared scaffolding for the offscreen QML checks in scripts/.

check-cap.py and check-cylinder.py (and, later, the rest of the mesh checks)
load a real QML harness in a headless QML engine, read vertex data back and
validate it in Python. What they had in common lives here, once:

  * require_pyside(): the PySide6 import guard with the skip contract the CI
    depends on — a missing PySide6 (or QtQuick3D.Helpers at load time) makes
    the check print "<label>: skipped (...)" and exit 0, never fail.
  * ROOT: the repository root, derived from this module (scripts/ sits one
    level below the root, exactly like the check scripts themselves), so the
    checks run from any working directory.
  * messages / collect_errors / qml_problems(): the qInstallMessageHandler
    sink that keeps only the QML errors that break a run.
  * boot_qml(): offscreen engine start + QML load + component create, with
    the shared failure prints parameterised by the label.
  (the render-boot view_boot()/pump() and the probe constants of the pixel
  gates retired on 2026-11-27 were dropped with them — see doc/trucos-
  aprendidos.md, section P: restoring those gates from git brings their own
  boot back inside the restored scripts.)
  * read_mesh() (+ to_xyz/to_xy): reading positions/normals/uv0s back from a
    ProceduralMesh; the indexes arrive as a JSON string (QList<uint> has no
    Python converter, see the check-*.qml harnesses).
  * mesh_size_problems(): the array-length preamble every mesh validator
    needs. The message strings are literal on purpose: the selftests of both
    check scripts compare detections by text.
  * dispatch(): the --selftest switch, so each check's main() is only the
    check itself, and selftest_verdict(): the shared --selftest verdict
    print plus exit code.
"""

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Only these signatures fail a render scenario (the check-constants.py list).
# Other qWarnings are legitimate Qt chatter (shader backend, vsync, ...) and
# must NOT break a gate. One tuple, defined once: the render gates used to
# mirror it by hand and drifted.
QML_ERROR_SIGNATURES = ("TypeError", "ReferenceError", "is not defined")
# Signatures that additionally sink a QML load/harness run (collect_errors).
QML_FATAL_EXTRA = ("Cannot assign", "non-existent")

messages: list[str] = []


def collect_errors(_mode, _context, message):
  """QML handler: keep only the errors that sink a check run."""
  if any(signature in message for signature in QML_ERROR_SIGNATURES + QML_FATAL_EXTRA):
    messages.append(message)


def qml_problems():
  """The collected QML errors, formatted the way every check prints them."""
  return [f"qml: {message.strip()}" for message in messages]


def selftest_verdict(label, failures):
  """Print the selftest verdict the way every check's --selftest does.

  Returns the process exit code: 1 when any validator gap was found."""
  print(f"{label} --selftest:", "OK" if not failures else "FAIL")
  for failure in failures:
    print(f" - {failure}")
  return 0 if not failures else 1


def require_pyside(label):
  """Honour the skip contract at import time: no PySide6, no CI failure.

  The check scripts call this at module level, so --selftest is reached
  only when the dependency really imports (the skip print must come
  before anything else the script could print).
  """
  try:
    # The real names the checks bind; boot_qml re-imports them cheaply
    # from the module cache. Guarding the names (not just the packages)
    # is what let the per-script try/except skip a broken PySide6.
    from PySide6.QtCore import QUrl, qInstallMessageHandler  # noqa: F401
    from PySide6.QtGui import QGuiApplication  # noqa: F401
    from PySide6.QtQml import QQmlComponent, QQmlEngine  # noqa: F401
  except ImportError:  # pragma: no cover - optional dependency
    print(f"{label}: skipped (PySide6 is not installed)")
    sys.exit(0)


def boot_qml(label, qml_file):
  """Start the offscreen QML engine and create the harness at qml_file.

  Returns (application, engine, component, harness, status); status is
  None on success, 0 when QtQuick3D.Helpers is missing (skipped) and 1 on
  a load or create error. The caller keeps application/engine/component
  alive for as long as it uses the harness (Qt object lifetimes).
  """
  from PySide6.QtCore import QUrl, qInstallMessageHandler
  from PySide6.QtGui import QGuiApplication
  from PySide6.QtQml import QQmlComponent, QQmlEngine

  os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
  # Same software-only setup as the other load checks: no GPU, no window.
  os.environ.setdefault("QT_QUICK_BACKEND", "software")
  qInstallMessageHandler(collect_errors)
  application = QGuiApplication(sys.argv)
  engine = QQmlEngine()
  component = QQmlComponent(engine)
  component.loadUrl(QUrl.fromLocalFile(str(qml_file)))
  if component.isError():
    errors = " ".join(error.toString() for error in component.errors())
    if "QtQuick3D.Helpers" in errors or "not installed" in errors:
      print(f"{label}: skipped (QtQuick3D.Helpers is not installed)")
      return application, engine, component, None, 0
    print(f"{label}: FAIL")
    for error in component.errors():
      print(f" - {error}")
    return application, engine, component, None, 1
  harness = component.create()
  if harness is None:
    print(f"{label}: FAIL could not create the harness")
    return application, engine, component, None, 1
  return application, engine, component, harness, None


def to_xyz(value):
  """QML list items arrive as QVector2D/3D or plain numbers; normalise."""
  if callable(getattr(value, "x", None)):
    return value.x(), value.y(), value.z()
  return float(value[0]), float(value[1]), float(value[2])


def to_xy(value):
  if callable(getattr(value, "x", None)):
    return float(value.x()), float(value.y())
  return float(value[0]), float(value[1])


def read_mesh(mesh, indexes):
  positions = [to_xyz(v) for v in mesh.property("positions")]
  normals = [to_xyz(v) for v in mesh.property("normals")]
  uvs = [to_xy(v) for v in mesh.property("uv0s")]
  # QList<uint> has no Python converter: the QML harness hands the indexes
  # as a JSON string.
  index_list = [int(v) for v in json.loads(indexes)]
  return positions, normals, uvs, index_list


def mesh_size_problems(
  positions, normals, uvs, indexes, vertex_count, expected_indexes
):
  """Check the mesh arrays against the expected sizes (validator preamble).

  Returns (problems, malformed): malformed is True when the position count
  itself is wrong, so the caller must stop validating — the per-vertex
  loops assume the array lengths. The messages are the literal strings
  both check validators printed before this helper existed; their
  selftests compare detections by text."""
  problems = []
  if len(positions) != vertex_count:
    problems.append(f"positions: {len(positions)} vertices, expected {vertex_count}")
    return problems, True
  if len(normals) != vertex_count:
    problems.append(f"normals: {len(normals)}, expected {vertex_count}")
  if len(uvs) != vertex_count:
    problems.append(f"uvs: {len(uvs)}, expected {vertex_count}")
  if len(indexes) != expected_indexes:
    problems.append(f"indexes: {len(indexes)}, expected {expected_indexes}")
  return problems, False


def dispatch(argv, selftest_main, check_main):
  """Route --selftest to the validator's selftest, else run the check.

  The PySide6 guard (require_pyside) has already run at import time, so
  without the dependency both branches are unreachable — exactly the
  old behaviour of every check script that exits 0 with a skip notice."""
  if "--selftest" in argv[1:]:
    return selftest_main()
  return check_main()


# ------------------------------------------------------------------
# Stub org.kde.kwin QML module.
#
# Shared on purpose: the render gates were removed for cost, but the
# fast wiring gate still instantiates the real Cube.qml against this
# module, and one copy is the only way the two never drift.
STUB_MODULE = {
  "qmldir": """module org.kde.kwin
singleton SceneView 1.0 SceneView.qml
singleton Workspace 1.0 Workspace.qml
VirtualDesktopModel 1.0 VirtualDesktopModel.qml
WindowModel 1.0 WindowModel.qml
WindowFilterModel 1.0 WindowFilterModel.qml
WindowThumbnail 1.0 WindowThumbnail.qml
""",
  "SceneView.qml": """pragma Singleton
import QtQuick
QtObject {
    property var screen: null
}
""",
  "Workspace.qml": """pragma Singleton
import QtQuick
QtObject {
    id: ws
    signal currentDesktopChanged(var previous, var current, var screen)
    property var activeScreen: null
    property var cursorPos: Qt.point(0, 0)
    property var currentActivity: ""
    property var desktops: []
    // A real desktop, not null: Cube.desktopAzimuth(currentDesktop) reads
    // .x11DesktopNumber in the polygon path and used to throw a TypeError
    // here, killing the state rotation binding without failing the test.
    // Parented to the singleton so the object outlives the binding.
    property var firstDesktop: Qt.createQmlObject("import QtQuick; QtObject { property int x11DesktopNumber: 1; property string name: \\"1\\" }", ws)
    function currentDesktopForScreen(screen) { return firstDesktop; }
    function setCurrentDesktopForScreen(desktop, screen) {}
    function createDesktop() { return null; }
    function screenAt(pos) { return null; }
}
""",
  # The desktop role carries a real QObject (verified: ListModel.append()
  # keeps it and delegates read it back), because CubeFace declares
  # "required property QtObject desktop": rows without the role make the
  # delegate fail to build and the render test would never touch the faces
  # or the ADR-022 LOD. x11DesktopNumber is read by Cube.desktopAzimuth.
  # stubDesktopCount (context property) sets the size: 3 = polygon, 2 = sheet.
  "VirtualDesktopModel.qml": """import QtQuick
ListModel {
    id: vdm
    property int stubCount: (typeof stubDesktopCount === "number" && stubDesktopCount > 0) ? stubDesktopCount : 3
    Component.onCompleted: {
        for (let n = 1; n <= stubCount; ++n) {
            // createQmlObject, not a Component child element: a ListModel
            // parses any nested element as a ListElement.
            const desktop = Qt.createQmlObject("import QtQuick; QtObject { property int x11DesktopNumber; property string name }", vdm);
            desktop.x11DesktopNumber = n;
            desktop.name = String(n);
            append({ "desktop": desktop, "x11DesktopNumber": n, "name": String(n) });
        }
    }
}
""",
  "WindowModel.qml": """import QtQuick
ListModel {
}
""",
  # Six fake windows per desktop (the layering gate needs a real stack):
  # three ordinary ones with DISTINCT stackingOrder values (i = 0, 1, 2,
  # varied x/y/w/h) that must win quads, and one each flagged minimized,
  # dock and desktopWindow (i = 3, 4, 5) that must NEVER be layered nor
  # released from the face grab (ADR-028 discards). internalId is
  # "stub-<desktop>-<i>"; the retired render gates mapped the trailing
  # digit to red/green/blue per face, the WindowThumbnail stub below keeps
  # the same colour rule. The old gates (cap, cylinder, video) only need
  # the rows to exist with window/x/y/stackingOrder/minimized present; the
  # extra rows and properties are additive, nothing was removed.
  #
  # THE STUB MIRRORS THE CLASS THE MODEL DELIVERS, header by header — the
  # lesson three measured incidents of the reverted slab left behind (the
  # invented subset boundsMax, then "geometry" — an EffectWindow name the
  # scripting class does not have, so the overlay read frame=0 for three
  # rounds while the gate celebrated a stub of the wrong class). Facts,
  # KWin 6.8.3 (/usr/include/kwin/window.h): the scripting KWin::Window is
  # QML_ELEMENT (:105); x/y/width/height hold the FRAME rect (:143-164,
  # NOTIFY frameGeometryChanged) — there is NO plain "geometry" Q_PROPERTY;
  # frameGeometry itself is :612 (THE same rect). visibleGeometry (frame +
  # shadow, :871) is C++-only: never a QML name, never a stub property. So
  # frameGeometry below equals x/y/width/height EXACTLY (one rect) and the
  # shadow lives only in the thumbnail's PAINTING (see WindowThumbnail.qml
  # below). Knobs: stubNoFrameGeometry omits the frameGeometry name (the
  # noframe scenario: frameSource must read "grab", the box geometry
  # UNCHANGED — x/y/w/h already are the frame). stubNoShadow zeroes the
  # margins (frameless/maximized, acceptance A6: frame == grab == visible).
  "WindowFilterModel.qml": """import QtQuick
ListModel {
    id: wfm
    property var activity
    property var desktop
    property string screenName
    property var windowModel
    Component.onCompleted: {
        if (desktop === null || desktop === undefined) {
            return;
        }
        const number = desktop.x11DesktopNumber;
        for (let i = 0; i < 6; ++i) {
            // createQmlObject: a ListModel parses any nested element as a ListElement.
            const win = Qt.createQmlObject("import QtQuick; QtObject { property string internalId; property real x; property real y; property real width; property real height; property var frameGeometry; property int stackingOrder; property bool minimized; property bool dock; property bool desktopWindow; property int maximizeMode; property bool fullScreen; property bool noBorder }", wfm);
            win.internalId = "stub-" + number + "-" + i;
            win.x = 100 + 150 * i;
            win.y = 80 + 120 * i;
            win.width = 320 - 40 * i;
            win.height = 200 + 30 * i;
            if (!(typeof stubNoFrameGeometry === "boolean" && stubNoFrameGeometry)) {
                // EMPIRICAL model (nested retest 2026-11-28, the fourth
                // failed mental model of the thumbnail): the row's
                // x/y/width/height carry the FULL VISIBLE rect (window +
                // asymmetric Breeze shadow) and the opaque content sits
                // INSET inside it. frameGeometry, when present, is that
                // inset rect. The scene code must NOT derive the box from
                // either name — it MEASURES the content (grabToImage alpha
                // bbox) and the oracle checks the measurement against the
                // stub drawing, which is exact by construction here.
                // Margins Breeze-measured in the nested session: left 20,
                // top 10, right 40, bottom 35; stubNoShadow = frameless/
                // maximized -> the frame IS the row rect (A6).
                win.frameGeometry = (typeof stubNoShadow === "boolean" && stubNoShadow)
                    ? Qt.rect(win.x, win.y, win.width, win.height)
                    : Qt.rect(win.x + 20, win.y + 10, win.width - 60, win.height - 45);
            }
            win.stackingOrder = i;
            // The shadow-band guard reads these (window.h: maximizeMode :673,
            // fullScreen :412, noBorder :645): a maximized/frameless window
            // has NO shadow, so the band must not crop it. stubNoShadow is
            // exactly that case (frame == grab == visible, A6).
            win.maximizeMode = (typeof stubNoShadow === "boolean" && stubNoShadow) ? 3 : 0;
            win.fullScreen = false;
            win.noBorder = false;
            win.minimized = i === 3;
            win.dock = i === 4;
            win.desktopWindow = i === 5;
            append({ "window": win });
        }
    }
}
""",
  # The thumbnail stub reproduces the REAL class the effect imports
  # (org.kde.kwin WindowThumbnail == KWin::WindowThumbnailItem,
  # QML_NAMED_ELEMENT at src/scripting/windowthumbnailitem.h:73; symbols in
  # /usr/lib/libkwin.so 6.8.3) AS OBSERVED IN THE NESTED SESSION, not as
  # derived from any header reading: the nested retest of 2026-11-28 proved
  # for the FOURTH time that every mental model of this item's painting is
  # unreliable (boundsMax, geometry-vs-frameGeometry, crop-comprimido,
  # cero-crop). What the user measured again: the opaque window sits INSET
  # inside the item with Breeze-asymmetric margins (the gap grows to the
  # right/bottom) — so the scene code must MEASURE the visible content
  # (grabToImage + alpha bounding box, calibration per resize) and the
  # gate validates that measurement end-to-end against a stub whose
  # contentRect is exact by construction.
  # stubPaintMode (context property):
  #   "visible" (DEFAULT, faithful to the observed class): the item carries
  #     the full visible rect (window + shadow); the halo paints over the
  #     whole item at alpha 6 (below the measurement threshold 8, so the
  #     alpha bbox ignores it) and the opaque content is inset by the
  #     Breeze margins (left 20, top 10, right 40, bottom 35, scaled with
  #     the item). Exposes "contentRect" (item-local px) — the bbox the
  #     measurement MUST recover.
  #   "aligned": the derived model of the previous attempt (item = frame,
  #     content aligned, halo outside the bounds) — kept as the alternate
  #     painting knob so the oracle can prove the measurement, not a
  #     formula, drives the crop.
  #   "fill": legacy full-face colour block (retired render gates).
  # Row geometry mirrors the WindowFilterModel layout (trailing id digit k:
  # x=100+150k, y=80+120k, width=320-40k, height=200+30k — the FULL VISIBLE
  # rect; stubNoShadow = frameless/maximized: no margins, contentRect ==
  # item, A6).
  "WindowThumbnail.qml": """import QtQuick
Item {
    id: thumb
    property var wId
    // Legacy knob ("fill" mode only): <1 leaves an alpha-0 border.
    readonly property real cover: (typeof stubFaceCoverage === "number" && stubFaceCoverage > 0) ? stubFaceCoverage : 1
    readonly property string paintMode: (typeof stubPaintMode === "string" && stubPaintMode.length > 0) ? stubPaintMode : "visible"
    readonly property int rowId: {
        const parts = String(thumb.wId).split("-");
        const n = parseInt(parts[parts.length - 1], 10);
        return isNaN(n) ? -1 : n;
    }
    readonly property real rowW: thumb.rowId >= 0 ? 320 - 40 * thumb.rowId : 0
    readonly property real rowH: thumb.rowId >= 0 ? 200 + 30 * thumb.rowId : 0
    readonly property bool noShadow: typeof stubNoShadow === "boolean" && stubNoShadow
    readonly property real mL: thumb.noShadow || thumb.rowId < 0 ? 0 : 20
    readonly property real mT: thumb.noShadow || thumb.rowId < 0 ? 0 : 10
    readonly property real mR: thumb.noShadow || thumb.rowId < 0 ? 0 : 40
    readonly property real mB: thumb.noShadow || thumb.rowId < 0 ? 0 : 35
    // "visible" mode: implicit size is the full visible rect (the observed
    // class behaviour that broke the "frame-sized item" assumption); the
    // frame rect is inset by the margins.
    implicitWidth: thumb.paintMode === "aligned" ? Math.max(0, thumb.rowW - thumb.mL - thumb.mR) : thumb.rowW
    implicitHeight: thumb.paintMode === "aligned" ? Math.max(0, thumb.rowH - thumb.mT - thumb.mB) : thumb.rowH
    // Instance assignments (WindowLayers sizes the item to the row rect; a
    // DesktopView delegate leaves the implicit size) REPLACE these bindings
    // — the standard QML rule, mirroring the real class.
    width: thumb.paintMode === "fill" ? (parent !== null ? parent.width * thumb.cover : 0) : implicitWidth
    height: thumb.paintMode === "fill" ? (parent !== null ? parent.height * thumb.cover : 0) : implicitHeight
    readonly property real sx: thumb.rowW > 0 ? width / thumb.rowW : 1
    readonly property real sy: thumb.rowH > 0 ? height / thumb.rowH : 1
    readonly property real bodyW: Math.max(0, thumb.rowW - thumb.mL - thumb.mR) * thumb.sx
    readonly property real bodyH: Math.max(0, thumb.rowH - thumb.mT - thumb.mB) * thumb.sy
    // The bbox the alpha measurement MUST recover (item-local px, y down):
    // exact by construction, the oracle's ground truth.
    readonly property rect contentRect: Qt.rect(thumb.mL * thumb.sx, thumb.mT * thumb.sy, thumb.bodyW, thumb.bodyH)
    // "visible": diffuse halo (alpha 6, below the threshold) + inset body.
    Rectangle {
        visible: thumb.paintMode === "visible"
        anchors.fill: parent
        color: "#06000000"
    }
    Rectangle {
        visible: thumb.paintMode === "visible"
        x: thumb.mL * thumb.sx
        y: thumb.mT * thumb.sy
        width: thumb.bodyW
        height: thumb.bodyH
        color: String(thumb.wId).endsWith("-1") ? "#ff0000"
            : String(thumb.wId).endsWith("-2") ? "#00ff00"
            : String(thumb.wId).endsWith("-3") ? "#0000ff"
            : "#ffa500"
        // Title band: pins the v orientation (top of the window content)
        // for the pixel probe.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 12 * thumb.sy
            color: "#ffffff"
        }
    }
    // "aligned": the derived model of the last attempt (kept as the
    // alternate knob; content fills the item, halo outside its bounds).
    Item {
        visible: thumb.paintMode === "aligned"
        x: -(thumb.mL * thumb.sx)
        y: -(thumb.mT * thumb.sy)
        width: thumb.rowW * thumb.sx
        height: thumb.rowH * thumb.sy
        Rectangle {
            x: thumb.mL * thumb.sx
            y: thumb.mT * thumb.sy
            width: thumb.bodyW
            height: thumb.bodyH
            color: String(thumb.wId).endsWith("-1") ? "#ff0000"
                : String(thumb.wId).endsWith("-2") ? "#00ff00"
                : String(thumb.wId).endsWith("-3") ? "#0000ff"
                : "#ffa500"
        }
    }
    Rectangle {
        visible: thumb.paintMode === "fill"
        anchors.fill: parent
        color: String(thumb.wId).endsWith("-1") ? "#ff0000"
            : String(thumb.wId).endsWith("-2") ? "#00ff00"
            : String(thumb.wId).endsWith("-3") ? "#0000ff"
            : "#ffa500"
    }
}
""",
}


def write_stub_module(directory):
  target = Path(directory) / "org/kde/kwin"
  target.mkdir(parents=True, exist_ok=True)
  for name, contents in STUB_MODULE.items():
    (target / name).write_text(contents, encoding="utf-8")
  return Path(directory)
