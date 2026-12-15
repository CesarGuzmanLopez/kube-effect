/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/windowDrag.js" as WindowDrag

TestCase {
  name: "WindowDrag"

  function test_enabled_requires_drag_move_gate_and_activation() {
    compare(WindowDrag.isEnabled(true, true, true), true);
    compare(WindowDrag.isEnabled(false, true, true), false);
    compare(WindowDrag.isEnabled(true, false, true), false);
    compare(WindowDrag.isEnabled(true, true, false), false);
    compare(WindowDrag.isEnabled("true", true, true), false);
    compare(WindowDrag.isEnabled(undefined, undefined, undefined), false);
  }

  function test_hit_extracts_window_and_desktop() {
    const win = {
      internalId: "win-1"
    };
    const desk = {
      x11DesktopNumber: 2
    };
    const layerHit = {
      objectHit: {
        window: win,
        desktop: desk
      }
    };
    compare(WindowDrag.hitWindow(layerHit), win);
    compare(WindowDrag.hitWindowId(layerHit), "win-1");
    compare(WindowDrag.hitDesktop(layerHit), desk);
    compare(WindowDrag.desktopNumber(desk), 2);
    const faceHit = {
      objectHit: {
        desktop: desk
      }
    };
    compare(WindowDrag.hitWindow(faceHit), null);
    compare(WindowDrag.hitWindowId(faceHit), "");
    compare(WindowDrag.hitDesktop(faceHit), desk);
    compare(WindowDrag.hitWindow(null), null);
    compare(WindowDrag.hitDesktop({}), null);
    compare(WindowDrag.hitWindowId({
      objectHit: {
        window: {
          internalId: undefined
        }
      }
    }), "");
  }

  function test_drop_target_and_same_face_noop() {
    const desk1 = {
      x11DesktopNumber: 1
    };
    const desk2 = {
      x11DesktopNumber: 2
    };
    const hit2 = {
      objectHit: {
        desktop: desk2
      }
    };
    const hit1 = {
      objectHit: {
        desktop: desk1
      }
    };
    compare(WindowDrag.canMoveWindow(desk1, desk2), true);
    compare(WindowDrag.canMoveWindow(desk1, desk1), false);
    compare(WindowDrag.sameDesktop(desk1, {
      x11DesktopNumber: 1
    }), true);
    compare(WindowDrag.sameDesktop(desk1, desk2), false);
    compare(WindowDrag.sameDesktop(desk1, null), false);
    compare(WindowDrag.dropTarget(hit2, desk1), desk2);
    compare(WindowDrag.dropTarget(hit1, desk1), null);
    const noTarget = {
      objectHit: {
        desktop: null
      }
    };
    compare(WindowDrag.dropTarget(noTarget, desk1), null);
    compare(WindowDrag.dropTarget(null, desk1), null);
    compare(WindowDrag.dropTarget({
      objectHit: {
        desktop: {
          x11DesktopNumber: "bad"
        }
      }
    }, desk1), null);
  }

  function test_canceled_drag_never_drops() {
    compare(WindowDrag.shouldApplyDrop(true, false), true);
    compare(WindowDrag.shouldApplyDrop(true, true), false);
    compare(WindowDrag.shouldApplyDrop(false, false), false);
    compare(WindowDrag.shouldApplyDrop(false, true), false);
    compare(WindowDrag.shouldApplyDrop(true, undefined), true);
    compare(WindowDrag.shouldApplyDrop("true", false), false);
  }

  function test_face_uv_maps_with_v_flip_and_finite_guards() {
    const rect = {
      x: 100,
      y: 50,
      width: 1600,
      height: 900
    };
    // uvPosition v=1 is the top edge of the grab (local +Y): desktop y grows
    // downward, so the top maps to screenGeometry.y.
    compare(WindowDrag.faceUvToDesktopPoint({
      x: 0,
      y: 1
    }, rect), {
      x: 100,
      y: 50
    });
    compare(WindowDrag.faceUvToDesktopPoint({
      x: 1,
      y: 0
    }, rect), {
      x: 1700,
      y: 950
    });
    compare(WindowDrag.faceUvToDesktopPoint({
      x: 0.5,
      y: 0.5
    }, rect), {
      x: 900,
      y: 500
    });
    const quarter = WindowDrag.faceUvToDesktopPoint({
      x: 0.25,
      y: 0.25
    }, rect);
    compare(quarter.x, 500);
    compare(quarter.y, 725);
    // u/v aliases work too; out-of-range clamps.
    const alias = WindowDrag.faceUvToDesktopPoint({
      u: -1,
      v: 2
    }, rect);
    compare(alias.x, 100);
    compare(alias.y, 50);
    // Invalid inputs answer null, never NaN.
    compare(WindowDrag.faceUvToDesktopPoint(null, rect), null);
    compare(WindowDrag.faceUvToDesktopPoint({
      x: NaN,
      y: 0.5
    }, rect), null);
    compare(WindowDrag.faceUvToDesktopPoint({
      x: 0.5,
      y: 0.5
    }, {
      x: 0,
      y: 0,
      width: 0,
      height: 10
    }), null);
    compare(WindowDrag.faceUvToDesktopPoint({
      x: 0.5,
      y: 0.5
    }, null), null);
  }

  function fakeWindow(overrides) {
    const win = {
      x: 100,
      y: 100,
      width: 400,
      height: 300,
      stackingOrder: 1,
      minimized: false,
      onAllDesktops: false,
      desktops: [{
        x11DesktopNumber: 1
      }],
      activities: ["act1"],
      output: {
        name: "output-a"
      }
    };
    if (overrides !== null && overrides !== undefined) {
      for (const key in overrides) {
        win[key] = overrides[key];
      }
    }
    return win;
  }

  function test_top_window_at_filters_and_stacking() {
    const desk1 = {
      x11DesktopNumber: 1
    };
    const desk2 = {
      x11DesktopNumber: 2
    };
    const base = fakeWindow({});
    const otherDesktop = fakeWindow({
      stackingOrder: 5,
      desktops: [{
        x11DesktopNumber: 2
      }]
    });
    const minimizedTop = fakeWindow({
      stackingOrder: 9,
      minimized: true
    });
    const otherScreen = fakeWindow({
      stackingOrder: 7,
      output: {
        name: "output-b"
      }
    });
    const otherActivity = fakeWindow({
      stackingOrder: 10,
      activities: ["other"]
    });
    const unmanagedTop = fakeWindow({
      stackingOrder: 11,
      managed: false
    });
    const allDesktops = fakeWindow({
      stackingOrder: 4,
      onAllDesktops: true,
      desktops: [],
      activities: []
    });
    const list = [base, otherDesktop, minimizedTop, otherScreen, otherActivity, unmanagedTop, allDesktops];
    const query = {
      desktop: desk1,
      activity: "act1",
      screenName: "output-a",
      x: 150,
      y: 150
    };
    compare(WindowDrag.topWindowAt(list, query), allDesktops);
    // The point outside every rect answers null.
    compare(WindowDrag.topWindowAt(list, {
      desktop: desk1,
      activity: "act1",
      screenName: "output-a",
      x: 999,
      y: 999
    }), null);
    // Without the all-desktops window, base is the top one on desk1.
    const onlyBase = WindowDrag.topWindowAt([base, otherDesktop, minimizedTop, otherScreen, otherActivity], query);
    compare(onlyBase, base);
    // Query desktop2 picks the desktop2 window.
    compare(WindowDrag.topWindowAt(list, {
      desktop: desk2,
      activity: "act1",
      screenName: "output-a",
      x: 150,
      y: 150
    }), otherDesktop);
    // Query empty screen/activity still filters by desktop and geometry.
    compare(WindowDrag.topWindowAt([base], {
      desktop: desk1,
      x: 100,
      y: 100
    }), base);
    // Malformed input stays null or finite.
    compare(WindowDrag.topWindowAt(null, query), null);
    compare(WindowDrag.topWindowAt([base], {
      desktop: desk1,
      x: NaN,
      y: 150
    }), null);
    compare(WindowDrag.windowMatches(null, query), false);
    compare(WindowDrag.windowMatches(base, null), false);
  }

  function test_resolve_drag_source_layered_and_face_geometry() {
    const desk = {
      x11DesktopNumber: 1
    };
    const win = fakeWindow({
      x: 400,
      y: 400,
      width: 200,
      height: 200,
      stackingOrder: 3
    });
    const layeredHit = {
      objectHit: {
        window: win,
        desktop: desk
      }
    };
    compare(WindowDrag.resolveDragSource(layeredHit, [], {
      screenGeometry: {
        x: 0,
        y: 0,
        width: 1000,
        height: 1000
      },
      screenName: "output-a",
      activity: "act1"
    }), {
      win: win,
      desktop: desk
    });
    // Face hit: uv center of a 1000x1000 screen -> (500, 500), inside the
    // window above.
    const faceHit = {
      objectHit: {
        desktop: desk
      },
      uvPosition: {
        x: 0.5,
        y: 0.5
      }
    };
    compare(WindowDrag.resolveDragSource(faceHit, [win], {
      screenGeometry: {
        x: 0,
        y: 0,
        width: 1000,
        height: 1000
      },
      screenName: "output-a",
      activity: "act1"
    }), {
      win: win,
      desktop: desk
    });
    // Face hit outside every window / missing uv -> null.
    compare(WindowDrag.resolveDragSource({
      objectHit: {
        desktop: desk
      },
      uvPosition: {
        x: 0.01,
        y: 0.99
      }
    }, [win], {
      screenGeometry: {
        x: 0,
        y: 0,
        width: 1000,
        height: 1000
      },
      screenName: "output-a",
      activity: "act1"
    }), null);
    compare(WindowDrag.resolveDragSource({
      objectHit: {
        desktop: desk
      }
    }, [win], {
      screenGeometry: {
        x: 0,
        y: 0,
        width: 1000,
        height: 1000
      }
    }), null);
    compare(WindowDrag.resolveDragSource({
      objectHit: {
        desktop: null
      },
      uvPosition: {
        x: 0.5,
        y: 0.5
      }
    }, [win], null), null);
    compare(WindowDrag.hitUv({
      uvPosition: {
        x: "bad",
        y: 0
      }
    }), null);
    compare(WindowDrag.hitUv(null), null);
  }
}
