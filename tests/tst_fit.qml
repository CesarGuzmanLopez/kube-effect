/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/interior/interiorGeometry.js" as Geometry
import "../package/contents/ui/domain/interior/interiorPlacement.js" as Placement
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe
import "../package/contents/ui/domain/interior/starGeometry.js" as Star
import "../package/contents/ui/domain/interior/fit.js" as Fit

TestCase {
  name: "Fit"

  function makeVolume(shape, halfX, halfY, halfZ, facePlaneDistance, sheetGap, isSheet) {
    return {
      halfX: halfX,
      halfY: halfY,
      halfZ: halfZ,
      isSheet: isSheet === true,
      facePlaneDistance: facePlaneDistance,
      sheetGap: sheetGap,
      shape: shape
    };
  }

  function solidVolume(halfX, halfY, halfZ) {
    if (arguments.length === 0) {
      return makeVolume("polygon", 400, 225, 400, 400, 2, false);
    }
    return makeVolume("polygon", halfX, halfY, halfZ, halfX, 2, false);
  }

  function closeTo(actual, expected, tag) {
    verify(Number.isFinite(actual), tag + ": not finite (" + actual + ")");
    verify(Math.abs(actual - expected) <= 1e-9, tag + ": got " + actual + ", want " + expected);
  }

  // Qt.vector3d/Matrix4x4 are float32; the port keeps double precision.
  function closeToQt(actual, expected, tag) {
    verify(Number.isFinite(actual), tag + ": not finite (" + actual + ")");
    verify(Math.abs(actual - expected) <= 1e-3, tag + ": got " + actual + ", want " + expected);
  }

  function verifyFinite(result, tag) {
    const values = [
      result.scale,
      result.fit,
      result.unitScale,
      result.rotationY,
      result.halfExtents.x,
      result.halfExtents.y,
      result.halfExtents.z,
      result.position.x,
      result.position.y,
      result.position.z
    ];
    for (let i = 0; i < values.length; ++i) {
      verify(Number.isFinite(values[i]), tag + " field " + i + " is " + values[i]);
    }
  }

  function checkExpected(result, expected, tag) {
    closeTo(result.scale, expected.scale, tag + " scale");
    closeTo(result.halfExtents.x, expected.hx, tag + " half.x");
    closeTo(result.halfExtents.y, expected.hy, tag + " half.y");
    closeTo(result.halfExtents.z, expected.hz, tag + " half.z");
    closeTo(result.position.x, expected.x, tag + " pos.x");
    closeTo(result.position.y, expected.y, tag + " pos.y");
    closeTo(result.position.z, expected.z, tag + " pos.z");
    closeTo(result.rotationY, expected.ry, tag + " rotationY");
    closeTo(result.fit, expected.fit, tag + " fit");
    closeTo(result.unitScale, expected.unit, tag + " unitScale");
  }

  // Pre-port Interior.qml path + containFitScale + imageFitSize
  // (phase 1 parity oracle). Camera rotation is identity (render transform).
  function legacy(bounds, volume, options) {
    const fit = Constants.INTERIOR_FIT * volume.halfY * 2 * Constants.modelScale(options.scaleMult);
    const unitScale = fit / 100;
    const mode = options.mode === "image" || options.mode === "preset" ? options.mode : "contain";
    let scale = 0;
    let halfX = 0;
    let halfY = 0;
    let halfZ = 0;
    if (mode === "preset") {
      scale = unitScale;
      halfX = fit / 2;
      halfY = fit / 2;
      halfZ = fit / 2;
    } else if (mode === "image") {
      const s = Placement.imageFitSize(fit, volume.halfX, bounds.width, bounds.height);
      const degenerate = bounds.width <= 0 || bounds.height <= 0;
      const w = degenerate ? 1 : bounds.width;
      const h = degenerate ? 1 : bounds.height;
      scale = Geometry.containFitScale(w, h, 0, 2 * volume.halfX, fit, 0);
      halfX = s.width / 2;
      halfY = s.height / 2;
      halfZ = fit / 2;
    } else {
      scale = Geometry.containFitScale(bounds.width, bounds.height, bounds.depth, 2 * volume.halfX, fit, 2 * volume.halfX);
      halfX = scale * bounds.width / 2;
      halfY = scale * bounds.height / 2;
      halfZ = scale * bounds.depth / 2;
    }
    const unitsX = Constants.interiorOffsetUnits(options.offsetUnitsX);
    const unitsY = Constants.interiorOffsetUnits(options.offsetUnitsY);
    const offX = Constants.interiorOffsetPx(options.offsetX, unitsX, volume.halfX);
    const offY = Constants.interiorOffsetPx(options.offsetY, unitsY, volume.halfY);
    const anchorX = Constants.interiorAnchorX(options.anchorX);
    const anchorY = Constants.interiorAnchorY(options.anchorY);
    const side = Constants.interiorSide(options.side);
    const baseX = Constants.interiorAnchorXOffset(anchorX, volume.halfX, halfX) + offX;
    const baseY = Constants.interiorAnchorYOffset(anchorY, volume.halfY, halfY) + offY;
    const baseZ = Constants.interiorZ(side, volume.isSheet, volume.facePlaneDistance, volume.sheetGap, halfZ);
    let position = {
      x: baseX,
      y: baseY,
      z: baseZ
    };
    let rotationY = 0;
    const frame = Constants.interiorFrame(options.frame);
    if (frame === Constants.InteriorFrame.Solid && !volume.isSheet && side === Constants.InteriorSide.Front) {
      const park = options.park === undefined || options.park === null ? 0 : Number(options.park);
      rotationY = Number.isFinite(park) ? park : 0;
      if (rotationY !== 0) {
        const radians = rotationY * Math.PI / 180;
        const sine = Math.sin(radians);
        const cosine = Math.cos(radians);
        position = {
          x: cosine * baseX + sine * baseZ,
          y: baseY,
          z: -sine * baseX + cosine * baseZ
        };
      }
    }
    return {
      scale: scale,
      halfExtents: {
        x: halfX,
        y: halfY,
        z: halfZ
      },
      position: position,
      rotationY: rotationY,
      fit: fit,
      unitScale: unitScale
    };
  }

  function verifyParity(actual, before, tag) {
    closeTo(actual.scale, before.scale, tag + " parity scale");
    closeTo(actual.halfExtents.x, before.halfExtents.x, tag + " parity half.x");
    closeTo(actual.halfExtents.y, before.halfExtents.y, tag + " parity half.y");
    closeTo(actual.halfExtents.z, before.halfExtents.z, tag + " parity half.z");
    closeTo(actual.position.x, before.position.x, tag + " parity pos.x");
    closeTo(actual.position.y, before.position.y, tag + " parity pos.y");
    closeTo(actual.position.z, before.position.z, tag + " parity pos.z");
    closeTo(actual.rotationY, before.rotationY, tag + " parity rotationY");
    closeTo(actual.fit, before.fit, tag + " parity fit");
    closeTo(actual.unitScale, before.unitScale, tag + " parity unitScale");
  }

  function test_parity_table() {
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
    const rows = [
      {
        tag: "model_height",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: solidVolume(),
        options: { scaleMult: 0.8 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "model_width_caps",
        bounds: { width: 200, height: 40, depth: 30 },
        volume: solidVolume(),
        options: { scaleMult: 0.8 },
        expect: { scale: 4, hx: 400, hy: 80, hz: 60, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "model_depth_caps",
        bounds: { width: 30, height: 40, depth: 200 },
        volume: solidVolume(),
        options: { scaleMult: 0.8 },
        expect: { scale: 4, hx: 60, hy: 80, hz: 400, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "image_aspect",
        bounds: { width: 200, height: 100, depth: 0 },
        volume: solidVolume(),
        options: { mode: "image", scaleMult: 0.8 },
        expect: { scale: 2.16, hx: 216, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "image_width_caps",
        bounds: { width: 1000, height: 100, depth: 0 },
        volume: solidVolume(),
        options: { mode: "image", scaleMult: 0.8 },
        expect: { scale: 0.8, hx: 400, hy: 40, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "image_degenerate",
        bounds: { width: 0, height: 0, depth: 0 },
        volume: solidVolume(),
        options: { mode: "image", scaleMult: 0.8 },
        expect: { scale: 216, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "image_front_z",
        bounds: { width: 200, height: 100, depth: 0 },
        volume: solidVolume(),
        options: { mode: "image", scaleMult: 0.8, side: 2 },
        expect: { scale: 2.16, hx: 216, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "preset_base",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "preset_front_z",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, side: 2 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "preset_no_width_cap",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(100, 225, 100),
        options: { mode: "preset", scaleMult: 2 },
        expect: { scale: 5.4, hx: 270, hy: 270, hz: 270, x: 0, y: 0, z: 0, ry: 0, fit: 540, unit: 5.4 }
      },
      {
        tag: "sheet_auto",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: makeVolume("sheet", 400, 225, 400, 2, 2, true),
        options: { mode: "preset", scaleMult: 0.8 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "sheet_front_park90",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: makeVolume("sheet", 400, 225, 400, 2, 2, true),
        options: { mode: "preset", scaleMult: 0.8, side: 2, park: 90 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 4, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "sheet_model_width",
        bounds: { width: 200, height: 40, depth: 30 },
        volume: makeVolume("sheet", 400, 225, 400, 2, 2, true),
        options: { scaleMult: 0.8 },
        expect: { scale: 4, hx: 400, hy: 80, hz: 60, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "sheet_side_front",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: makeVolume("sheet", 400, 225, 400, 2, 2, true),
        options: { mode: "preset", scaleMult: 0.8, side: 2 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 4, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "sheet_side_behind",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: makeVolume("sheet", 400, 225, 400, 2, 2, true),
        options: { mode: "preset", scaleMult: 0.8, side: 1 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: -4, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "drum_front",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("cylinder", cylinderRadius, 225, cylinderRadius, cylinderRadius, 2, false),
        options: { scaleMult: 0.8, side: 2 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: cylinderRadius + 83, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "globe_band",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("globe", globeRadius, globeBand, globeRadius, globeRadius, 2, false),
        options: { scaleMult: 0.8 },
        expect: { scale: globeScale, hx: globeScale * 50, hy: globeScale * 20, hz: globeScale * 15, x: 0, y: 0, z: 0, ry: 0, fit: globeFit, unit: globeFit / 100 }
      },
      {
        tag: "globe_band_share60",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("globe", globeRadius, globeBand60, globeRadius, globeRadius, 2, false),
        options: { scaleMult: 0.8 },
        expect: { scale: globeScale60, hx: globeScale60 * 50, hy: globeScale60 * 20, hz: globeScale60 * 15, x: 0, y: 0, z: 0, ry: 0, fit: globeFit60, unit: globeFit60 / 100 }
      },
      {
        tag: "star_point_park0",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
        options: { scaleMult: 0.8, side: 2, park: 0 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "star_point_park60",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
        options: { scaleMult: 0.8, side: 2, park: 60 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: starPark60X, y: 0, z: starPark60Z, ry: 60, fit: 216, unit: 2.16 }
      },
      {
        tag: "star_point_fixed_park60",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
        options: { scaleMult: 0.8, side: 2, frame: 2, park: 60 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "star_point_view_park60",
        bounds: { width: 100, height: 40, depth: 30 },
        volume: makeVolume("star", starWall, 225, starWall, starPanel, 2, false),
        options: { scaleMult: 0.8, side: 2, frame: 1, park: 60 },
        expect: { scale: 5.4, hx: 270, hy: 108, hz: 81, x: 0, y: 0, z: starFront, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "anchors_center_px",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, offsetX: 50, offsetY: -30, offsetUnitsX: 1, offsetUnitsY: 1 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 50, y: -30, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "anchors_left_floor_pct",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, anchorX: 1, anchorY: 1, offsetX: 50, offsetY: 25, offsetUnitsX: 0, offsetUnitsY: 0 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: -92, y: -60.75, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "anchors_right_ceiling_clamped",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, anchorX: 2, anchorY: 2, offsetX: 999, offsetY: -999, offsetUnitsX: 0, offsetUnitsY: 0 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 692, y: -108, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "anchors_left_floor_mixed",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, anchorX: 1, anchorY: 1, offsetX: 999, offsetY: -200, offsetUnitsX: 1, offsetUnitsY: 0 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 208, y: -342, z: 0, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "frame_solid_park90",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 0, park: 90 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 510, y: 0, z: 0, ry: 90, fit: 216, unit: 2.16 }
      },
      {
        tag: "frame_view_park90",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 1, park: 90 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "frame_fixed_park90",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, side: 2, frame: 2, park: 90 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 0, y: 0, z: 510, ry: 0, fit: 216, unit: 2.16 }
      },
      {
        tag: "frame_left_park90",
        bounds: { width: 100, height: 100, depth: 100 },
        volume: solidVolume(),
        options: { mode: "preset", scaleMult: 0.8, anchorX: 1, side: 2, frame: 0, park: 90 },
        expect: { scale: 2.16, hx: 108, hy: 108, hz: 108, x: 510, y: 0, z: 292, ry: 90, fit: 216, unit: 2.16 }
      }
    ];
    for (let i = 0; i < rows.length; ++i) {
      const row = rows[i];
      const actual = Fit.fitInto(row.bounds, row.volume, row.options);
      verifyFinite(actual, row.tag);
      checkExpected(actual, row.expect, row.tag);
      verifyParity(actual, legacy(row.bounds, row.volume, row.options), row.tag);
    }
  }

  function test_heights_and_bounds_edge_cases() {
    const bounds = { width: 100, height: 40, depth: 30 };
    const validVolume = solidVolume();
    const invalidHeights = [0, -225, NaN, Infinity, -Infinity, null, undefined, "garbage"];
    for (let i = 0; i < invalidHeights.length; ++i) {
      const volume = solidVolume(400, invalidHeights[i], 400);
      const result = Fit.fitInto(bounds, volume, { scaleMult: 0.8 });
      verifyFinite(result, "halfY " + invalidHeights[i]);
      closeTo(result.fit, 0, "halfY invalid fit");
      closeTo(result.unitScale, 0, "halfY invalid unitScale");
      closeTo(result.scale, 0, "halfY invalid scale");
      closeTo(result.halfExtents.x, 0, "halfY invalid half.x");
      closeTo(result.halfExtents.y, 0, "halfY invalid half.y");
      closeTo(result.halfExtents.z, 0, "halfY invalid half.z");
      closeTo(result.position.x, 0, "halfY invalid pos.x");
      closeTo(result.position.y, 0, "halfY invalid pos.y");
      closeTo(result.position.z, 0, "halfY invalid pos.z");
    }
    const badHeights = [0, -40, NaN, Infinity, -Infinity, null, undefined, "bad"];
    for (let j = 0; j < badHeights.length; ++j) {
      const result = Fit.fitInto({ width: 100, height: badHeights[j], depth: 30 }, validVolume, { scaleMult: 0.8 });
      verifyFinite(result, "bounds height " + badHeights[j]);
      closeTo(result.scale, 0, "bounds height invalid scale");
      closeTo(result.halfExtents.x, 0, "bounds height invalid half.x");
      closeTo(result.halfExtents.y, 0, "bounds height invalid half.y");
      closeTo(result.halfExtents.z, 0, "bounds height invalid half.z");
      closeTo(result.fit, 216, "bounds height invalid fit");
    }
    const zeroWidth = Fit.fitInto({ width: 0, height: 40, depth: 30 }, validVolume, { scaleMult: 0.8 });
    closeTo(zeroWidth.scale, 5.4, "zero width scale");
    closeTo(zeroWidth.halfExtents.x, 0, "zero width half.x");
    closeTo(zeroWidth.halfExtents.y, 108, "zero width half.y");
    closeTo(zeroWidth.halfExtents.z, 81, "zero width half.z");
    const zeroDepth = Fit.fitInto({ width: 100, height: 40, depth: 0 }, validVolume, { scaleMult: 0.8 });
    closeTo(zeroDepth.scale, 5.4, "zero depth scale");
    closeTo(zeroDepth.halfExtents.x, 270, "zero depth half.x");
    closeTo(zeroDepth.halfExtents.y, 108, "zero depth half.y");
    closeTo(zeroDepth.halfExtents.z, 0, "zero depth half.z");
    const badWidth = Fit.fitInto({ width: NaN, height: 40, depth: -Infinity }, validVolume, { scaleMult: 0.8 });
    verifyFinite(badWidth, "bad width/depth");
    closeTo(badWidth.scale, 5.4, "bad width/depth scale");
    closeTo(badWidth.halfExtents.x, 0, "bad width/depth half.x");
    closeTo(badWidth.halfExtents.z, 0, "bad width/depth half.z");
    const negativeWidth = Fit.fitInto({ width: -100, height: 40, depth: 30 }, validVolume, { scaleMult: 0.8 });
    verifyFinite(negativeWidth, "negative width");
    closeTo(negativeWidth.halfExtents.x, 0, "negative width half.x");
    const imageDegenerate = Fit.fitInto({ width: 100, height: 0, depth: 0 }, validVolume, { mode: "image", scaleMult: 0.8 });
    verifyFinite(imageDegenerate, "image height 0");
    closeTo(imageDegenerate.scale, 216, "image height 0 scale");
    closeTo(imageDegenerate.halfExtents.x, 108, "image height 0 half.x");
    closeTo(imageDegenerate.halfExtents.y, 108, "image height 0 half.y");
    closeTo(imageDegenerate.halfExtents.z, 108, "image height 0 half.z");
    const nullInput = Fit.fitInto(null, null, null);
    verifyFinite(nullInput, "null inputs");
    closeTo(nullInput.scale, 0, "null scale");
    closeTo(nullInput.fit, 0, "null fit");
    closeTo(nullInput.unitScale, 0, "null unitScale");
    closeTo(nullInput.rotationY, 0, "null rotationY");
    const garbage = Fit.fitInto(bounds, validVolume, {
      heightRatio: NaN,
      scaleMult: "garbage",
      mode: 42,
      anchorX: 99,
      anchorY: -1,
      offsetX: "garbage",
      offsetY: Infinity,
      offsetUnitsX: 99,
      offsetUnitsY: null,
      frame: 99,
      side: 99,
      park: Infinity
    });
    verifyFinite(garbage, "garbage options");
    closeTo(garbage.scale, 5.4, "garbage options scale");
    closeTo(garbage.halfExtents.x, 270, "garbage options half.x");
    closeTo(garbage.position.x, 0, "garbage options pos.x");
    closeTo(garbage.position.y, 0, "garbage options pos.y");
    closeTo(garbage.position.z, 0, "garbage options pos.z");
    const invalidWalls = [0, -10, NaN, Infinity, null, undefined];
    for (let k = 0; k < invalidWalls.length; ++k) {
      const volume = solidVolume(invalidWalls[k], 225, invalidWalls[k]);
      const result = Fit.fitInto(bounds, volume, { scaleMult: 0.8, anchorX: 1, anchorY: 0, offsetX: 50, offsetY: 0, offsetUnitsX: 0, offsetUnitsY: 0 });
      verifyFinite(result, "invalid wall " + invalidWalls[k]);
      closeTo(result.position.x, 0, "invalid wall pos.x");
      closeTo(result.position.y, 0, "invalid wall pos.y");
    }
  }

  function test_offsets_percent_clamped() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = solidVolume();
    const percents = [-1000, -200, -100, -50, 0, 50, 100, 200, 1000];
    for (let i = 0; i < percents.length; ++i) {
      const percent = percents[i];
      const options = {
        mode: "preset",
        scaleMult: 0.8,
        offsetX: percent,
        offsetY: percent,
        offsetUnitsX: 0,
        offsetUnitsY: 0
      };
      const result = Fit.fitInto(bounds, volume, options);
      const clamped = Math.min(100, Math.max(-100, percent));
      closeTo(result.position.x, clamped * 4, "percent x " + percent);
      closeTo(result.position.y, clamped * 2.25, "percent y " + percent);
    }
    const pixels = [-999, -500, 0, 500, 999];
    for (let j = 0; j < pixels.length; ++j) {
      const pixel = pixels[j];
      const result = Fit.fitInto(bounds, volume, {
        mode: "preset",
        scaleMult: 0.8,
        offsetX: pixel,
        offsetY: -pixel,
        offsetUnitsX: 1,
        offsetUnitsY: 1
      });
      const clamped = Math.min(500, Math.max(-500, pixel));
      closeTo(result.position.x, clamped, "pixel x " + pixel);
      closeTo(result.position.y, -clamped, "pixel y " + pixel);
    }
    const defaultUnits = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      offsetX: 50,
      offsetY: -50
    });
    closeTo(defaultUnits.position.x, 200, "default units x");
    closeTo(defaultUnits.position.y, -112.5, "default units y");
  }

  function test_sheet_vs_volume_shape() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const sheet = makeVolume("sheet", 400, 225, 400, 2, 2, true);
    const solid = makeVolume("polygon", 400, 225, 400, 400, 2, false);
    const auto = { mode: "preset", scaleMult: 0.8 };
    const sheetAuto = Fit.fitInto(bounds, sheet, auto);
    const solidAuto = Fit.fitInto(bounds, solid, auto);
    closeTo(sheetAuto.position.z, -4, "sheet auto z");
    closeTo(solidAuto.position.z, 0, "solid auto z");
    const front = { mode: "preset", scaleMult: 0.8, side: 2, park: 90 };
    const sheetFront = Fit.fitInto(bounds, sheet, front);
    const solidFront = Fit.fitInto(bounds, solid, front);
    closeTo(sheetFront.position.z, 4, "sheet front z");
    closeTo(sheetFront.rotationY, 0, "sheet front rotationY");
    closeTo(solidFront.position.z, 0, "solid front z rotated");
    closeTo(solidFront.position.x, 510, "solid front x rotated");
    closeTo(solidFront.rotationY, 90, "solid front rotationY");
    const otherShape = Fit.fitInto(bounds, makeVolume("star", 400, 225, 400, 400, 2, false), front);
    closeTo(otherShape.position.x, solidFront.position.x, "shape ignores resolved volume");
    closeTo(otherShape.position.z, solidFront.position.z, "shape ignores resolved volume z");
    const sheetGapZero = Fit.fitInto(bounds, makeVolume("sheet", 400, 225, 400, 2, 0, true), { mode: "preset", scaleMult: 0.8, side: 2 });
    closeTo(sheetGapZero.position.z, 4, "sheet gap 0 pad floor");
  }

  function frontOptions(park, frame, side, anchorX) {
    return {
      mode: "preset",
      scaleMult: 0.8,
      anchorX: anchorX === undefined ? 0 : anchorX,
      anchorY: 0,
      offsetX: 0,
      offsetY: 0,
      offsetUnitsX: 0,
      offsetUnitsY: 0,
      frame: frame === undefined ? 0 : frame,
      side: side === undefined ? 2 : side,
      park: park
    };
  }

  function test_rotationY_from_source_azimuth() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = solidVolume();
    const parks = [0, 45, 90, 180, -90, 270, 450];
    for (let i = 0; i < parks.length; ++i) {
      const park = parks[i];
      const result = Fit.fitInto(bounds, volume, frontOptions(park));
      verifyFinite(result, "park " + park);
      closeTo(result.rotationY, park, "park " + park + " rotationY");
      const matrix = Qt.matrix4x4();
      matrix.rotate(park, Qt.vector3d(0, 1, 0));
      const expected = matrix.times(Qt.vector3d(0, 0, 510));
      closeToQt(result.position.x, expected.x, "park " + park + " pos.x");
      closeToQt(result.position.y, expected.y, "park " + park + " pos.y");
      closeToQt(result.position.z, expected.z, "park " + park + " pos.z");
      if (park === 0) {
        compare(result.position.x, 0);
        compare(result.position.y, 0);
        compare(result.position.z, 510);
      }
    }
    const view = Fit.fitInto(bounds, volume, frontOptions(90, 1));
    closeTo(view.rotationY, 0, "view rotationY");
    closeTo(view.position.z, 510, "view z");
    const fixed = Fit.fitInto(bounds, volume, frontOptions(90, 2));
    closeTo(fixed.rotationY, 0, "fixed rotationY");
    closeTo(fixed.position.z, 510, "fixed z");
    const auto = Fit.fitInto(bounds, volume, frontOptions(90, 0, 0));
    closeTo(auto.rotationY, 0, "auto side rotationY");
    closeTo(auto.position.z, 0, "auto side z");
    const behind = Fit.fitInto(bounds, volume, frontOptions(90, 0, 1));
    closeTo(behind.rotationY, 0, "behind side rotationY");
    closeTo(behind.position.z, 0, "behind side z");
    const sheet = Fit.fitInto(bounds, makeVolume("sheet", 400, 225, 400, 2, 2, true), frontOptions(90));
    closeTo(sheet.rotationY, 0, "sheet front rotationY");
    closeTo(sheet.position.z, 4, "sheet front z");
    const garbageParks = [NaN, null, undefined, Infinity, -Infinity, "garbage"];
    for (let j = 0; j < garbageParks.length; ++j) {
      const result = Fit.fitInto(bounds, volume, frontOptions(garbageParks[j]));
      verifyFinite(result, "garbage park " + garbageParks[j]);
      closeTo(result.rotationY, 0, "garbage park rotationY");
      closeTo(result.position.x, 0, "garbage park x");
      closeTo(result.position.z, 510, "garbage park z");
    }
    const stringPark = Fit.fitInto(bounds, volume, frontOptions("45"));
    closeTo(stringPark.rotationY, 45, "string park rotationY");
    const solidFallbackFrame = Fit.fitInto(bounds, volume, frontOptions(90, 99));
    closeTo(solidFallbackFrame.rotationY, 90, "bad frame falls back to solid");
  }

  function test_front_azimuth_and_owns_volume() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = solidVolume();
    // -1 mid-sync answers 0: a Front object stays unturned on +Z.
    const noFace = Fit.frontAzimuth({
      currentFaceIndex: -1,
      faceAzimuth: function (index) {
        return index * 60;
      }
    });
    closeTo(noFace, 0, "frontAzimuth -1");
    const unparked = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      side: 2,
      park: noFace
    });
    closeTo(unparked.rotationY, 0, "park -1 rotationY");
    closeTo(unparked.position.x, 0, "park -1 x");
    closeTo(unparked.position.z, 510, "park -1 z");
    const parked = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      side: 2,
      park: Fit.frontAzimuth({
        currentFaceIndex: 2,
        faceAzimuth: function (index) {
          return index * 60;
        }
      })
    });
    closeTo(parked.rotationY, 120, "park face 2 rotationY");
    closeTo(Fit.frontAzimuth(null), 0, "frontAzimuth null");
    closeTo(Fit.frontAzimuth({ currentFaceIndex: 2 }), 0, "frontAzimuth missing delegate");
    closeTo(Fit.frontAzimuth({
      currentFaceIndex: 1.5,
      faceAzimuth: function () {
        return 30;
      }
    }), 0, "frontAzimuth non-integer index");
    // Own-volume sources (Atlantis, Christmas) stay at the volume origin no
    // matter what the fit answer computed.
    const moved = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      anchorX: 1,
      anchorY: 1,
      offsetX: 50,
      offsetY: 50,
      offsetUnitsX: 0,
      offsetUnitsY: 0,
      side: 2
    });
    verify(Math.abs(moved.position.x) > 1e-9 || Math.abs(moved.position.y) > 1e-9 || Math.abs(moved.position.z) > 1e-9, "fit answer must move a source");
    const anchored = Fit.positionFor(moved, true);
    closeTo(anchored.x, 0, "ownsVolume x");
    closeTo(anchored.y, 0, "ownsVolume y");
    closeTo(anchored.z, 0, "ownsVolume z");
    const plain = Fit.positionFor(moved, false);
    closeTo(plain.x, moved.position.x, "normal x");
    closeTo(plain.y, moved.position.y, "normal y");
    closeTo(plain.z, moved.position.z, "normal z");
    const fallback = Fit.positionFor(null, false);
    closeTo(fallback.x, 0, "null result x");
    closeTo(fallback.y, 0, "null result y");
    closeTo(fallback.z, 0, "null result z");
  }
}
