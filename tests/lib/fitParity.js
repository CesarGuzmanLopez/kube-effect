/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
.pragma library
.import "fitLib.js" as Lib
.import "../../package/contents/ui/domain/common/constants/core.js" as Constants
.import "../../package/contents/ui/domain/interior/globeGeometry.js" as Globe
.import "../../package/contents/ui/domain/interior/starGeometry.js" as Star

function parityRows() {
  const cylinderRadius = Constants.cylinderRadius(4, 800, 0);
  const globeRadius = Constants.globeRadius(3, 800, 0);
  const globeBand = Globe.globeBandHalfHeight(globeRadius, 35);
  const globeFit = 0.6 * 2 * globeBand * 0.8;
  const globeScale = globeFit / 40;
  const globeBand60 = Globe.globeBandHalfHeight(globeRadius, 60);
  const globeFit60 = 0.6 * 2 * globeBand60 * 0.8;
  const globeScale60 = globeFit60 / 40;
  const starPanel = Star.starPointOuterRadius(800, 6, 70, 0);
  const starWall = Star.starPointWallRadius(800, 6, 70, 0) - 2;
  const starFront = starPanel + 81 + 2;
  const starPark60X = Math.sin(Math.PI / 3) * starFront;
  const starPark60Z = Math.cos(Math.PI / 3) * starFront;
  return [
    {
      tag: "model_height",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.solidVolume(),
      options: { scaleMult: 0.8 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "model_width_caps",
      bounds: { width: 200, height: 40, depth: 30 },
      volume: Lib.solidVolume(),
      options: { scaleMult: 0.8 },
      expect: { scale: 4, hx: 400, hy: 80, hz: 60, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "model_depth_caps",
      bounds: { width: 30, height: 40, depth: 200 },
      volume: Lib.solidVolume(),
      options: { scaleMult: 0.8 },
      expect: { scale: 4, hx: 60, hy: 80, hz: 400, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "image_aspect",
      bounds: { width: 200, height: 100, depth: 0 },
      volume: Lib.solidVolume(),
      options: { mode: "image", scaleMult: 0.8 },
      expect: { scale: 2.16, hx: 216, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "image_width_caps",
      bounds: { width: 1000, height: 100, depth: 0 },
      volume: Lib.solidVolume(),
      options: { mode: "image", scaleMult: 0.8 },
      expect: { scale: 0.8, hx: 400, hy: 40, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "image_degenerate",
      bounds: { width: 0, height: 0, depth: 0 },
      volume: Lib.solidVolume(),
      options: { mode: "image", scaleMult: 0.8 },
      expect: { scale: 216, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "image_front_z",
      bounds: { width: 200, height: 100, depth: 0 },
      volume: Lib.solidVolume(),
      options: { mode: "image", scaleMult: 0.8, side: 2 },
      expect: { scale: 2.16, hx: 216, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "preset_base",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "preset_front_z",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, side: 2 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "preset_no_width_cap",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(100, 225, 100),
      options: { mode: "preset", scaleMult: 2 },
      expect: { scale: 5.4, hx: 270, hy: 270, hz: 270, x: 0, y: 0, z: 0, ry: 0, fit: 540, unit: 5.4 }
    },
    {
      tag: "sheet_auto",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true),
      options: { mode: "preset", scaleMult: 0.8 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "sheet_front_park90",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true),
      options: { mode: "preset", scaleMult: 0.8, side: 2, park: 90 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 4, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "sheet_model_width",
      bounds: { width: 200, height: 40, depth: 30 },
      volume: Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true),
      options: { scaleMult: 0.8 },
      expect: { scale: 4, hx: 400, hy: 80, hz: 60, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "sheet_side_front",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true),
      options: { mode: "preset", scaleMult: 0.8, side: 2 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 4, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "sheet_side_behind",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true),
      options: { mode: "preset", scaleMult: 0.8, side: 1 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "drum_front",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("cylinder", cylinderRadius, 225, cylinderRadius, cylinderRadius, 2, false),
      options: { scaleMult: 0.8, side: 2 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: cylinderRadius + 83, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "globe_band",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("globe", globeRadius, globeBand, globeRadius, globeRadius, 2, false),
      options: { scaleMult: 0.8 },
      expect: { scale: globeScale, hx: globeScale * 50, hy: globeScale * 20, hz: globeScale * 15, x: 0, y: 0, z: 0, ry: 0, fit: globeFit, unit: globeFit / 100 }
    },
    {
      tag: "globe_band_share60",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("globe", globeRadius, globeBand60, globeRadius, globeRadius, 2, false),
      options: { scaleMult: 0.8 },
      expect: { scale: globeScale60, hx: globeScale60 * 50, hy: globeScale60 * 20, hz: globeScale60 * 15, x: 0, y: 0, z: 0, ry: 0, fit: globeFit60, unit: globeFit60 / 100 }
    },
    {
      tag: "star_point_park0",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
      options: { scaleMult: 0.8, side: 2, park: 0 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "star_point_park60",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
      options: { scaleMult: 0.8, side: 2, park: 60 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: starPark60X, y: 0, z: starPark60Z, ry: 60, fit: 216, unit: 2.16 }
    },
    {
      tag: "star_point_fixed_park60",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
      options: { scaleMult: 0.8, side: 2, frame: 2, park: 60 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "star_point_view_park60",
      bounds: { width: 100, height: 40, depth: 30 },
      volume: Lib.makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
      options: { scaleMult: 0.8, side: 2, frame: 1, park: 60 },
      expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "anchors_center_px",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, offsetX: 50, offsetY: -30, offsetUnitsX: 1, offsetUnitsY: 1 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 50, y: -30, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "anchors_left_floor_pct",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, anchorX: 1, anchorY: 1, offsetX: 50, offsetY: 25, offsetUnitsX: 0, offsetUnitsY: 0 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: -92, y: -60.75, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "anchors_right_ceiling_clamped",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, anchorX: 2, anchorY: 2, offsetX: 999, offsetY: -999, offsetUnitsX: 0, offsetUnitsY: 0 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 692, y: -108, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "anchors_left_floor_mixed",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, anchorX: 1, anchorY: 1, offsetX: 999, offsetY: -200, offsetUnitsX: 1, offsetUnitsY: 0 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 208, y: -342, z: 0, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "frame_solid_park90",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 0, park: 90 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 510, y: 0, z: 0, ry: 90, fit: 216, unit: 2.16 }
    },
    {
      tag: "frame_view_park90",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 1, park: 90 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "frame_fixed_park90",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 2, park: 90 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
    },
    {
      tag: "frame_left_park90",
      bounds: { width: 100, height: 100, depth: 100 },
      volume: Lib.solidVolume(),
      options: { mode: "preset", scaleMult: 0.8, anchorX: 1, side: 2, frame: 0, park: 90 },
      expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 510, y: 0, z: 292, ry: 90, fit: 216, unit: 2.16 }
    }
  ];
}
