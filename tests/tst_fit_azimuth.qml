/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/interior/fit.js" as Fit
import "lib/fitLib.js" as Lib

TestCase {
  name: "FitAzimuth"

  function test_rotationY_from_source_azimuth() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = Lib.solidVolume();
    const parks = [0, 45, 90, 180, -90, 270, 450];
    for (let i = 0; i < parks.length; ++i) {
      const park = parks[i];
      const result = Fit.fitInto(bounds, volume, Lib.frontOptions(park));
      Lib.verifyFinite(this, result, "park " + park);
      Lib.closeTo(this, result.rotationY, park, "park " + park + " rotationY");
      const matrix = Qt.matrix4x4();
      matrix.rotate(park, Qt.vector3d(0, 1, 0));
      const expected = matrix.times(Qt.vector3d(0, 0, 510));
      Lib.closeToQt(this, result.position.x, expected.x, "park " + park + " pos.x");
      Lib.closeToQt(this, result.position.y, expected.y, "park " + park + " pos.y");
      Lib.closeToQt(this, result.position.z, expected.z, "park " + park + " pos.z");
      if (park === 0) {
        compare(result.position.x, 0);
        compare(result.position.y, 0);
        compare(result.position.z, 510);
      }
    }
    const view = Fit.fitInto(bounds, volume, Lib.frontOptions(90, 1));
    Lib.closeTo(this, view.rotationY, 0, "view rotationY");
    Lib.closeTo(this, view.position.z, 510, "view z");
    const fixed = Fit.fitInto(bounds, volume, Lib.frontOptions(90, 2));
    Lib.closeTo(this, fixed.rotationY, 0, "fixed rotationY");
    Lib.closeTo(this, fixed.position.z, 510, "fixed z");
    const auto = Fit.fitInto(bounds, volume, Lib.frontOptions(90, 0, 0));
    Lib.closeTo(this, auto.rotationY, 0, "auto side rotationY");
    Lib.closeTo(this, auto.position.z, 0, "auto side z");
    const behind = Fit.fitInto(bounds, volume, Lib.frontOptions(90, 0, 1));
    Lib.closeTo(this, behind.rotationY, 0, "behind side rotationY");
    Lib.closeTo(this, behind.position.z, 0, "behind side z");
    const sheet = Fit.fitInto(bounds, Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true), Lib.frontOptions(90));
    Lib.closeTo(this, sheet.rotationY, 0, "sheet front rotationY");
    Lib.closeTo(this, sheet.position.z, 4, "sheet front z");
    const garbageParks = [NaN, null, undefined, Infinity, -Infinity, "garbage"];
    for (let j = 0; j < garbageParks.length; ++j) {
      const result = Fit.fitInto(bounds, volume, Lib.frontOptions(garbageParks[j]));
      Lib.verifyFinite(this, result, "garbage park " + garbageParks[j]);
      Lib.closeTo(this, result.rotationY, 0, "garbage park rotationY");
      Lib.closeTo(this, result.position.x, 0, "garbage park x");
      Lib.closeTo(this, result.position.z, 510, "garbage park z");
    }
    const stringPark = Fit.fitInto(bounds, volume, Lib.frontOptions("45"));
    Lib.closeTo(this, stringPark.rotationY, 45, "string park rotationY");
    const solidFallbackFrame = Fit.fitInto(bounds, volume, Lib.frontOptions(90, 99));
    Lib.closeTo(this, solidFallbackFrame.rotationY, 90, "bad frame falls back to solid");
  }

  function test_front_azimuth_and_owns_volume() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = Lib.solidVolume();
    // -1 mid-sync answers 0: a Front object stays unturned on +Z.
    const noFace = Fit.frontAzimuth({
      currentFaceIndex: -1,
      faceAzimuth: function (index) {
        return index * 60;
      }
    });
    Lib.closeTo(this, noFace, 0, "frontAzimuth -1");
    const unparked = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      side: 2,
      park: noFace
    });
    Lib.closeTo(this, unparked.rotationY, 0, "park -1 rotationY");
    Lib.closeTo(this, unparked.position.x, 0, "park -1 x");
    Lib.closeTo(this, unparked.position.z, 510, "park -1 z");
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
    Lib.closeTo(this, parked.rotationY, 120, "park face 2 rotationY");
    Lib.closeTo(this, Fit.frontAzimuth(null), 0, "frontAzimuth null");
    Lib.closeTo(this, Fit.frontAzimuth({ currentFaceIndex: 2 }), 0, "frontAzimuth missing delegate");
    Lib.closeTo(this, Fit.frontAzimuth({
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
    Lib.closeTo(this, anchored.x, 0, "ownsVolume x");
    Lib.closeTo(this, anchored.y, 0, "ownsVolume y");
    Lib.closeTo(this, anchored.z, 0, "ownsVolume z");
    const plain = Fit.positionFor(moved, false);
    Lib.closeTo(this, plain.x, moved.position.x, "normal x");
    Lib.closeTo(this, plain.y, moved.position.y, "normal y");
    Lib.closeTo(this, plain.z, moved.position.z, "normal z");
    const fallback = Fit.positionFor(null, false);
    Lib.closeTo(this, fallback.x, 0, "null result x");
    Lib.closeTo(this, fallback.y, 0, "null result y");
    Lib.closeTo(this, fallback.z, 0, "null result z");
  }
}
