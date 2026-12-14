/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/capPlan.js" as CapPlan
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Cap plan contract: the shape -> closing-mesh mapping is pure JS (capPlan.js)
// and every branch is asserted against the REAL generator the holder draws, so
// a wrong mapping in CapsPair/FloorMirror cannot stay green. The mirrored cap
// never overhangs the plate Floor.qml draws under it.
TestCase {
  name: "CapPlan"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property real halfHeight: 450
  readonly property int sides: 4
  readonly property real apothem: 0.5 * faceWidth / Math.tan(Math.PI / sides)
  readonly property real drum: sides * faceWidth / (2 * Math.PI)
  readonly property real ball: 900
  readonly property real globeHalfSpan: Globe.globeLuneHalfSpan(Constants.DEFAULT_GLOBE_CAP_SHARE)
  readonly property real foldedTent: Star.starTentDegrees(faceWidth, 5, Constants.STAR_TENT_DEG)
  readonly property real foldOuter: Star.starOuterRadius(faceWidth, 5, foldedTent)
  readonly property real foldCrease: Star.starInnerRadius(faceWidth, 5, foldedTent)
  readonly property real foldCorner: Star.starPanelCornerRadius(faceWidth, 5, foldedTent)
  readonly property real foldCornerAngle: Star.starPanelCornerAngle(faceWidth, 5, foldedTent)
  readonly property real pointOuter: Star.starPointOuterRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH)
  readonly property real pointInner: Star.starPointInnerRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH)

  function maxRadius(geometry) {
    let radius = 0;
    for (const p of geometry.positions) {
      radius = Math.max(radius, Math.hypot(p.x, p.z));
    }
    return radius;
  }

  // The plan inputs CapsPair binds for each shape plus the footprint inputs
  // Cube binds for the same solid.
  function cases() {
    return [
      {
        name: "polygon",
        plan: { globeActive: false, cylinderActive: false, starFolded: false, starPoint: false, wallRadius: apothem, cylinderRadius: drum, faceWidth: faceWidth, halfHeight: halfHeight, sides: sides },
        kind: "polygon",
        y: halfHeight,
        footprint: { wallRadius: apothem, faceWidth: faceWidth, sheet: false },
        mesh: plan => Cap.capPolygonGeometry(plan.apothem, plan.faceWidth, plan.sides, plan.halfHeight)
      },
      {
        name: "cylinder",
        plan: { globeActive: false, cylinderActive: true, starFolded: false, starPoint: false, wallRadius: drum, cylinderRadius: drum, faceWidth: faceWidth, halfHeight: halfHeight, sides: sides },
        kind: "disc",
        y: halfHeight,
        footprint: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: true },
        mesh: plan => Cap.capDrumGeometry(plan.radius, plan.faceWidth, plan.sides, Constants.CYLINDER_SEGMENTS, plan.halfHeight)
      },
      {
        name: "globe",
        plan: { globeActive: true, cylinderActive: false, starFolded: false, starPoint: false, globeRadius: ball, globeHalfSpan: globeHalfSpan, faceWidth: faceWidth, halfHeight: ball, sides: sides },
        kind: "globe",
        y: 0,
        footprint: { wallRadius: ball, faceWidth: faceWidth, globeActive: true },
        mesh: plan => Globe.globeCapGeometry(plan.radius, plan.halfSpan, plan.faceWidth, sides, Globe.globeSegU(sides), 4, true)
      },
      {
        name: "star folded",
        plan: { globeActive: false, cylinderActive: false, starFolded: true, starPoint: false, wallRadius: drum, starWallRadius: Wall.starTankRadius(Star.starPointWallRadius(faceWidth, 5, Constants.DEFAULT_STAR_POINT_DEPTH)), starFoldOuter: foldOuter, starCrease: foldCrease, starFoldCorner: foldCorner, starFoldCornerAngle: foldCornerAngle, faceWidth: faceWidth, halfHeight: halfHeight, sides: 5 },
        kind: "gear",
        y: halfHeight,
        footprint: { wallRadius: drum, faceWidth: faceWidth, starFolded: true, starFoldOuter: foldOuter },
        mesh: plan => Cap.capGearGeometry(plan.gearInner, plan.gearOuter, plan.gearCorner, plan.gearCornerAngle, plan.sides, plan.halfHeight)
      },
      {
        name: "star point",
        plan: { globeActive: false, cylinderActive: false, starFolded: false, starPoint: true, wallRadius: pointOuter, starWallRadius: Star.starPointWallRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH), starPoints: 6, starOuter: pointOuter, starInner: pointInner, faceWidth: faceWidth, halfHeight: halfHeight, sides: 6 },
        kind: "star",
        y: halfHeight,
        footprint: { wallRadius: pointOuter, faceWidth: faceWidth, starPoints: 6, starOuter: pointOuter, starInner: pointInner },
        mesh: plan => Cap.capStarGeometry(plan.starOuter, plan.starInner, plan.starPoints, plan.halfHeight)
      }
    ];
  }

  function plateFor(footprint) {
    const shape = FloorGeo.shapeFootprint(footprint);
    return FloorGeo.floorProfile({
      wallRadius: shape.radius,
      sizePercent: 100,
      distance: 120,
      wallHalfHeight: halfHeight
    });
  }

  function test_plan_maps_every_shape_to_its_real_mesh() {
    for (const item of cases()) {
      const plan = CapPlan.capPlan(item.plan);
      compare(plan.kind, item.kind, item.name);
      compare(plan.sphere, item.kind === "globe", item.name);
      compare(plan.useDisc, item.kind === "disc", item.name);
      compare(plan.useGear, item.kind === "gear", item.name);
      compare(plan.useStar, item.kind === "star", item.name);
      fuzzyCompare(plan.y, item.y, 1e-9, item.name);
      // The side sits on the sphere centre or the +/-H/2 cap plane.
      fuzzyCompare(Math.abs(plan.y), Math.abs(item.y), 1e-9, item.name);
      // The mesh this plan names is the real generator's, and the plate under
      // the mirror covers it.
      const mesh = item.mesh(plan);
      verify(mesh.positions.length > 0, item.name + " mesh");
      verify(maxRadius(mesh) <= plateFor(item.footprint).radius * (1 + 1e-5), item.name + " overhangs the plate");
    }
  }

  function test_cap_rows_follow_the_cap_curvature() {
    // The polar cap is the ball's silhouette over the poles, so its row count
    // comes from the cap angle (capPlan.js), not from a fixed number: the
    // facet stays sub-pixel for every GlobeCapShare at a 1600 px face up to 10
    // desktops (the step is angular, so a wider R asks for more rows).
    const shares = [17.5, Constants.DEFAULT_GLOBE_CAP_SHARE, 50, 70, Constants.GLOBE_CAP_SHARE_MAX];
    for (const share of shares) {
      const halfSpan = Globe.globeLuneHalfSpan(share);
      const plan = CapPlan.capPlan({
        globeActive: true,
        faceWidth: faceWidth,
        globeRadius: ball,
        globeHalfSpan: halfSpan,
        halfHeight: ball
      });
      compare(plan.rows > 0, true, "rows share=" + share);
      const capHalf = Globe.globeCapHalfAngle(share);
      for (const n of [3, 6, 10]) {
        const radius = Constants.globeRadius(n, faceWidth, 0);
        const facet = radius * (1 - Math.cos(capHalf / plan.rows / 2));
        verify(facet < 1, "cap facet share=" + share + " N=" + n + " rows=" + plan.rows + " facet=" + facet);
      }
    }
    // No polar area (share 0): the band reaches the poles and the ring only
    // keeps its floor of rows (globeCapGeometry rejects the edge outright, so
    // these rows are never drawn).
    const noCap = CapPlan.capPlan({
      globeActive: true,
      faceWidth: faceWidth,
      globeRadius: ball,
      globeHalfSpan: Globe.globeLuneHalfSpan(0),
      halfHeight: ball
    });
    compare(noCap.rows, 2);
    // The factory share keeps the measured 16 rows; the schema maximum asks
    // for more (the ring is coarser per degree there, not per pixel). These
    // two pins document the current tuning of GLOBE_CAP_ROW_DEG: retune them
    // together with it (the facet bounds above are the real gate).
    const factory = CapPlan.capPlan({
      globeActive: true,
      faceWidth: faceWidth,
      globeRadius: ball,
      globeHalfSpan: globeHalfSpan,
      halfHeight: ball
    });
    compare(factory.rows, 16);
    const widest = CapPlan.capPlan({
      globeActive: true,
      faceWidth: faceWidth,
      globeRadius: ball,
      globeHalfSpan: Globe.globeLuneHalfSpan(Constants.GLOBE_CAP_SHARE_MAX),
      halfHeight: ball
    });
    compare(widest.rows, 28);
    // Only the sphere has a cap ring: every flat lid answers 0.
    for (const item of cases()) {
      if (item.kind !== "globe") {
        compare(CapPlan.capPlan(item.plan).rows, 0, item.name);
      }
    }
  }

  function test_globe_without_its_mesh_keeps_the_flat_lid() {
    // Shape intent is Globe but the lune mesh failed: wall and cap plan both
    // fall back to the flat polygon solid (apothem, H/2, N-gon lid).
    const wall = Wall.solidWall({
      globeActive: false,
      cylinderActive: false,
      globeRadius: ball,
      cylinderRadius: drum,
      faceDistance: apothem,
      faceHeight: faceHeight
    });
    compare(wall.radius, apothem);
    compare(wall.halfHeight, halfHeight);
    const plan = CapPlan.capPlan({
      globeActive: false,
      cylinderActive: false,
      starFolded: false,
      starPoint: false,
      wallRadius: wall.radius,
      cylinderRadius: drum,
      globeRadius: ball,
      globeHalfSpan: globeHalfSpan,
      faceWidth: faceWidth,
      halfHeight: wall.halfHeight,
      sides: sides
    });
    compare(plan.kind, "polygon");
    compare(plan.sphere, false);
    compare(plan.useDisc, false);
    compare(plan.apothem, apothem);
    fuzzyCompare(plan.y, halfHeight, 1e-9);
    // The flat lid never overhangs the fallback plate either.
    const mesh = Cap.capPolygonGeometry(plan.apothem, plan.faceWidth, plan.sides, plan.halfHeight);
    verify(maxRadius(mesh) <= plateFor({ wallRadius: wall.radius, faceWidth: faceWidth }).radius * (1 + 1e-5));
  }

  function test_degenerate_input_answers_a_harmless_polygon() {
    const plan = CapPlan.capPlan(null);
    compare(plan.kind, "polygon");
    compare(plan.sphere, false);
    compare(plan.apothem, 0);
    compare(plan.y, 0);
  }
}
