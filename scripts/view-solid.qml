/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Offline viewer of the shipped solid geometry (no compositor): renders one
// shape at one desktop count with the same generators and placement Cube.qml
// uses, then saves a PNG. Needs a real session (working GL):
//
//   qml6 scripts/view-solid.qml -- solid.png star 6
//   qml6 scripts/view-solid.qml -- solid.png globe 8 1
//   qml6 scripts/view-solid.qml -- solid.png star 8 0 40
//
// The default output lands in the system temporary directory (StandardPaths),
// or solid.png in the current directory if it is unavailable.
//
// Shapes: polygon | cylinder | star | globe. Star folds the inverted-V ring at
// 3-4 and odd counts and folds one panel per star point at even counts 6+ (the
// 2N outline is fully covered). The floor plate is the footprint
// floorGeometry.js derives for each shape: a disc, or the 2N star polygon on
// the point branch. The optional 4th argument is 1 to overlay the window-layer
// quads of three faces (skipped for the globe, the stars and the flat sheet,
// which this viewer draws without layers); the 5th is StarPointDepth (40..95, default from the
// schema). The qml runtime keeps the loaded file in Qt.application.arguments,
// so the user arguments start after it and the PNG never overwrites this
// script.

import QtQuick
import QtCore
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/capPlan.js" as CapPlan
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall
import "../package/contents/ui/domain/interior/arcGeometry.js" as Arc
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

Window {
  id: root

  width: 640
  height: 520
  visible: true

  // User args: argv[0] is the runtime, argv[1] the loaded file (qml tool)
  // and the "--" separator sits before the user arguments.
  readonly property var args: {
    const raw = Qt.application.arguments.slice(1).filter((entry) => entry !== "--");
    return raw.length > 0 && String(raw[0]).toLowerCase().endsWith(".qml") ? raw.slice(1) : raw;
  }
  readonly property string defaultOutPath: {
    try {
      const location = StandardPaths.writableLocation(StandardPaths.TempLocation);
      if (location) {
        let dir = String(location);
        if (dir.startsWith("file://localhost/"))
          dir = decodeURIComponent(dir.substring("file://localhost".length));
        else if (dir.startsWith("file://"))
          dir = decodeURIComponent(dir.substring("file://".length));
        if (dir.length > 0)
          return dir.replace(/\/$/, "") + "/solid.png";
      }
    } catch (error) {
    }
    return "solid.png";
  }
  readonly property string outPath: args.length > 0 ? args[0] : root.defaultOutPath
  readonly property string shape: args.length > 1 ? args[1] : "polygon"
  readonly property int count: args.length > 2 ? parseInt(args[2], 10) : 4
  readonly property bool layers: args.length > 3 ? args[3] === "1" : false
  readonly property int depth: args.length > 4 ? parseInt(args[4], 10) : Constants.DEFAULT_STAR_POINT_DEPTH
  // A .qml target is this script itself: never paint over it.
  // String, not url: QQuickItemGrabResult.saveToFile rejects a file URL.
  readonly property string imageTarget: root.outPath.toLowerCase().endsWith(".qml") ? root.defaultOutPath : root.outPath

  readonly property int faceW: 1600
  readonly property int faceH: 900
  readonly property real fovY: 45
  readonly property real pitch: -28
  readonly property real yaw: 22
  readonly property var tints: [[214, 92, 92], [92, 186, 118], [104, 142, 226], [222, 178, 84], [188, 116, 216], [86, 196, 206], [150, 200, 120], [230, 140, 160]]
  readonly property var capTint: [238, 238, 244]
  readonly property var waterTint: [70, 120, 200]
  readonly property var sandTint: [170, 160, 150]
  readonly property var layerTint: [240, 240, 120]
  readonly property var floorTint: [44, 48, 56]

  // Rotation about +Y by deg (the same convention as a node's
  // eulerRotation.y), applied to a point already offset by the node radius.
  function rotY(p, deg) {
    const a = deg * Math.PI / 180;
    const c = Math.cos(a);
    const s = Math.sin(a);
    return { x: p.x * c + p.z * s, y: p.y, z: -p.x * s + p.z * c };
  }

  // World point of a local face point: the node sits at the ring/face radius
  // along its azimuth (Cube, CubeFace) and carries the rotation.
  function place(p, azimuthDeg, radius) {
    return rotY({ x: p.x, y: p.y, z: p.z + radius }, azimuthDeg);
  }

  function build() {
    const slots = Math.max(3, count);
    const faces = Math.max(1, count);
    const apothem = (faceW / 2) / Math.tan(Math.PI / slots);
    const drum = (slots * faceW) / (2 * Math.PI);
    const ball = (faces * faceW) / (2 * Math.PI);
    const isGlobe = shape === "globe";
    const isCyl = shape === "cylinder";
    const isStar = shape === "star";
    const starPoint = isStar && Star.starPointPanels(count);
    const starFolded = isStar && Star.starFolded(count);
    const sheet = count < 3 && !isCyl && !isGlobe && !isStar;
    const half = isGlobe ? ball : faceH / 2;
    const sheetGap = Math.max(1, 0.5 * faceW * 0.005);
    const tent = Star.starTentDegrees(faceW, slots, Constants.STAR_TENT_DEG);
    const creaseDepth = Star.starCreaseDepth(faceW, tent);
    const foldRing = Star.starRingRadius(faceW, slots, tent);
    const foldOuter = Star.starOuterRadius(faceW, slots, tent);
    const foldInner = Star.starInnerRadius(faceW, slots, tent);
    const foldCorner = Star.starPanelCornerRadius(faceW, slots, tent);
    const foldCornerAngle = Star.starPanelCornerAngle(faceW, slots, tent);
    const pointOuter = Star.starPointOuterRadius(faceW, slots, depth);
    const pointInner = Star.starPointInnerRadius(faceW, slots, depth);
    const pointAngle = Star.starPointAngle(faceW, slots, depth);
    const pointWall = Star.starPointWallRadius(faceW, slots, depth);
    // Tank wall of the shape under view (the star uses its core, not the
    // polygon apothem).
    const wall = isGlobe ? ball : isCyl ? drum : isStar ? (starFolded ? foldInner : pointWall) : apothem;
    const tris = [];
    const quad = (pts, color) => {
      tris.push({ p: [pts[0], pts[1], pts[2]], c: color });
      tris.push({ p: [pts[0], pts[2], pts[3]], c: color });
    };
    const placeTriangles = (geo, color, azimuthDeg, radius) => {
      for (let t = 0; t < geo.indexes.length; t += 3) {
        const tri = [geo.indexes[t], geo.indexes[t + 1], geo.indexes[t + 2]].map(k => place(geo.positions[k], azimuthDeg, radius));
        tris.push({ p: tri, c: color });
      }
    };
    const flatQuad = (azimuthDeg, radius, color) => {
      const w = faceW / 2;
      const h = faceH / 2;
      const pts = [{ x: -w, y: -h, z: 0 }, { x: w, y: -h, z: 0 }, { x: w, y: h, z: 0 }, { x: -w, y: h, z: 0 }].map(p => place(p, azimuthDeg, radius));
      quad(pts, color);
    };

    for (let i = 0; i < count; ++i) {
      const color = tints[i % tints.length];
      if (isGlobe) {
        placeTriangles(Globe.globeLuneGeometry(faceW, ball, Globe.globeSegU(faces), 12, Constants.DEFAULT_GLOBE_CAP_SHARE), color, (360 * i) / faces, ball);
      } else if (isCyl) {
        placeTriangles(Arc.cylinderArcGeometry(faceW, faceH, drum, 32), color, (360 * i) / slots, drum);
      } else if (starFolded) {
        placeTriangles(Star.starPanelGeometry(faceW, faceH, tent), color, (360 * i) / slots, foldRing);
      } else if (starPoint) {
        // One desktop folded over the star point: the crease is the node.
        placeTriangles(Star.starPointPanelGeometry(faceW, faceH, pointAngle), color, (360 * i) / slots, pointOuter);
      } else if (sheet) {
        // The sheet lays the quad off the plane at z = +/- sheetGap.
        flatQuad(i * 180, i === 0 ? sheetGap : -sheetGap, color);
      } else {
        flatQuad((360 * i) / slots, wall, color);
      }
    }

    const capsOn = !sheet && !(isStar && count < 3);
    if (isGlobe) {
      const halfSpan = Globe.globeLuneHalfSpan(Constants.DEFAULT_GLOBE_CAP_SHARE);
      // Row count from the cap plan (the same number CapsPair binds), not a
      // fixed 8: the dump shows the real ring density.
      const capRows = CapPlan.capPlan({
        globeActive: true,
        globeRadius: ball,
        globeHalfSpan: halfSpan,
        faceWidth: faceW,
        halfHeight: ball
      }).rows;
      const cap = Globe.globeCapGeometry(ball, halfSpan, faceW, faces, Globe.globeSegU(faces), capRows);
      for (let t = 0; t < cap.indexes.length; t += 3) {
        const tri = [cap.indexes[t], cap.indexes[t + 1], cap.indexes[t + 2]].map(k => cap.positions[k]);
        tris.push({ p: tri, c: capTint });
        tris.push({ p: tri.map(p => ({ x: -p.x, y: -p.y, z: p.z })), c: capTint });
      }
    } else if (capsOn) {
      // Folded star: the gear lid follows the wall (crease, panel corner,
      // ring vertex). Point star: the 2N
      // outline itself. Every other shape: the flat lid (disc or the face
      // N-gon).
      // The drum lid is the same generator Cube draws: its rim rides the wall
      // arcs (32 columns here, like the arcs above), so a seam gap or a cap
      // overhang shows up in the dump instead of hiding behind a coarser
      // polygon.
      const lid = starFolded ? Cap.capGearGeometry(foldInner, foldOuter, foldCorner, foldCornerAngle, slots, half) : starPoint ? Cap.capStarGeometry(pointOuter, pointInner, slots, half) : isCyl ? Cap.capDrumGeometry(drum, faceW, slots, 32, half) : Cap.capPolygonGeometry(apothem, faceW, slots, half);
      for (let t = 0; t < lid.indexes.length; t += 3) {
        const tri = [lid.indexes[t], lid.indexes[t + 1], lid.indexes[t + 2]].map(k => lid.positions[k]);
        tris.push({ p: tri.map(p => ({ x: p.x, y: half, z: p.z })), c: capTint });
        tris.push({ p: tri.map(p => ({ x: -p.x, y: -half, z: p.z })), c: capTint });
      }
    }

    // Star plate: the same 2N polygon as the lid, fan-triangulated.
    const polygonFan = (y, radii, color) => {
      const total = radii.length;
      const step = 2 * Math.PI / total;
      for (let k = 0; k < total; ++k) {
        const a = step * k;
        const b = step * ((k + 1) % total);
        tris.push({ p: [{ x: 0, y: y, z: 0 }, { x: radii[k] * Math.sin(a), y: y, z: radii[k] * Math.cos(a) }, { x: radii[(k + 1) % total] * Math.sin(b), y: y, z: radii[(k + 1) % total] * Math.cos(b) }], c: color });
      }
    };
    const disc = (y, r, color) => {
      const sides = 48;
      const ring = [];
      for (let k = 0; k < sides; ++k) {
        const a = 2 * Math.PI * k / sides;
        ring.push({ x: r * Math.cos(a), y: y, z: r * Math.sin(a) });
      }
      for (let k = 0; k < sides; ++k) {
        tris.push({ p: [{ x: 0, y: y, z: 0 }, ring[k], ring[(k + 1) % sides]], c: color });
      }
    };
    const sandY = isGlobe ? Globe.globeBandY(ball) : -Math.abs(half) * 0.92;
    const sandR = isGlobe ? Globe.globeBandRadius(ball) : Math.abs(wall) * 0.9;
    const waterY = -half + 0.8 * 2 * half;
    const waterR = isGlobe ? Globe.sphereRadiusAt(ball, waterY) : Math.abs(wall) * 0.85;
    disc(sandY, sandR, sandTint);
    disc(waterY, waterR, waterTint);

    // Floor plate: the same footprint Cube draws for every shape (the sheet
    // has no wall and keeps half a face; the polygon uses the cap corner
    // radius; the point star the 2N lid polygon).
    const floorBase = isGlobe ? ball : isCyl ? drum : starFolded ? foldOuter : starPoint ? pointOuter : sheet ? faceW / 2 : Math.hypot(wall, faceW / 2);
    const floorInfo = FloorGeo.floorProfile({
      wallRadius: floorBase,
      sizePercent: Constants.FLOOR_SIZE_DEFAULT,
      distance: Constants.FLOOR_DISTANCE_DEFAULT,
      wallHalfHeight: half,
      starPoints: starPoint ? slots : 0,
      starOuter: pointOuter,
      starInner: pointInner
    });
    if (floorInfo.star !== null) {
      polygonFan(floorInfo.planeY, floorInfo.star.radii, floorTint);
    } else {
      disc(floorInfo.planeY, floorInfo.radius, floorTint);
    }

    if (layers && !isGlobe && !isStar && !sheet) {
      for (let i = 0; i < Math.min(3, count); ++i) {
        const azimuth = (360 * i) / slots;
        const radius = wall;
        const quads = [
          [{ x: -160, y: 40, z: 6 }, { x: 160, y: 40, z: 6 }, { x: 160, y: 240, z: 6 }, { x: -160, y: 240, z: 6 }],
          [{ x: -220, y: -260, z: 12 }, { x: 220, y: -260, z: 12 }, { x: 220, y: -80, z: 12 }, { x: -220, y: -80, z: 12 }]
        ];
        for (const q of quads) {
          const placed = q.map(p => place(p, azimuth, radius));
          tris.push({ p: [placed[0], placed[1], placed[2]], c: layerTint });
          tris.push({ p: [placed[0], placed[2], placed[3]], c: layerTint });
        }
      }
    }

    const outer = starPoint ? pointOuter : starFolded ? foldOuter : wall;
    // The floor plate is part of the view: frame its farthest point too.
    const bound = Math.max(Math.max(Math.abs(outer), Math.abs(half)) + creaseDepth, Math.hypot(floorInfo.radius, floorInfo.planeY));
    return { tris: tris, bound: bound };
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    onPaint: {
      const ctx = getContext("2d");
      ctx.reset();
      ctx.fillStyle = "#0b1220";
      ctx.fillRect(0, 0, width, height);
      const built = root.build();
      const dist = built.bound / Math.sin(root.fovY * Math.PI / 360) * 1.05;
      const ce = Math.cos(root.pitch * Math.PI / 180);
      const se = Math.sin(root.pitch * Math.PI / 180);
      const cy = Math.cos(root.yaw * Math.PI / 180);
      const sy = Math.sin(root.yaw * Math.PI / 180);
      const fpx = (height / 2) / Math.tan(root.fovY * Math.PI / 360);
      const items = [];
      for (const tri of built.tris) {
        const world = tri.p.map((p) => ({ x: p.x * cy + p.z * sy, y: p.y, z: -p.x * sy + p.z * cy }));
        const a = world[0];
        const b = world[1];
        const c = world[2];
        const u = { x: b.x - a.x, y: b.y - a.y, z: b.z - a.z };
        const v = { x: c.x - a.x, y: c.y - a.y, z: c.z - a.z };
        const n = { x: u.y * v.z - u.z * v.y, y: u.z * v.x - u.x * v.z, z: u.x * v.y - u.y * v.x };
        const len = Math.hypot(n.x, n.y, n.z) || 1;
        const k = 0.34 + 0.66 * Math.abs((n.x * 0.35 + n.y * 0.62 + n.z * 0.70) / len);
        const proj = [];
        let depth = 0;
        for (const p of world) {
          const y1 = p.y * ce - p.z * se;
          const z1 = p.y * se + p.z * ce;
          const d = Math.max(1, dist - z1);
          depth += d;
          proj.push([width / 2 + fpx * p.x / d, 22 + height / 2 - fpx * y1 / d]);
        }
        items.push({ d: depth / 3, proj: proj, fill: "rgb(" + Math.round(tri.c[0] * k) + "," + Math.round(tri.c[1] * k) + "," + Math.round(tri.c[2] * k) + ")" });
      }
      items.sort((p, q) => q.d - p.d);
      for (const item of items) {
        ctx.fillStyle = item.fill;
        ctx.beginPath();
        ctx.moveTo(item.proj[0][0], item.proj[0][1]);
        ctx.lineTo(item.proj[1][0], item.proj[1][1]);
        ctx.lineTo(item.proj[2][0], item.proj[2][1]);
        ctx.closePath();
        ctx.fill();
      }
      ctx.fillStyle = "#ffffff";
      ctx.font = "bold 16px sans-serif";
      ctx.fillText(root.shape + "  desktops=" + root.count + (root.layers ? "  layers" : ""), 12, 22);
    }
    Component.onCompleted: requestPaint()
  }

  Timer {
    interval: 700
    running: true
    onTriggered: canvas.grabToImage(function(r) { Qt.exit(r.saveToFile(root.imageTarget) ? 0 : 1) }, Qt.size(root.width, root.height))
  }
}
