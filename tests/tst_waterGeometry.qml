import QtTest 1.3
import "../package/contents/ui/waterGeometry.js" as W

TestCase {
    name: "WaterGeometry"
    function test_boundary_radius_ngon_and_disc() {
        // N-gon: edge midpoint at the apothem, corner at a/cos(pi/n).
        compare(W.boundaryRadius(Math.PI / 4, 4, 10, false, 0), 10)
        verify(Math.abs(W.boundaryRadius(0, 4, 10, false, 0) - 10 * Math.SQRT2) < 1e-9)
        compare(W.boundaryRadius(0, 4, 10, true, 7), 7)
        compare(W.boundaryRadius(1.234, 4, 10, true, 7), 7)
        compare(W.boundaryRadius(0, 2, 10, false, 0), 0)
        compare(W.boundaryRadius(0, 4, 0, false, 0), 0)
        compare(W.boundaryRadius(null, 4, 10, false, 0), 0)
    }
    function test_level_height_mapping() {
        compare(W.levelHeight(0, 50), -50)
        compare(W.levelHeight(1, 50), 50)
        compare(W.levelHeight(0.5, 50), 0)
        compare(W.levelHeight(null, 50), -50)
        compare(W.levelHeight(2, 50), 50)
        compare(W.levelHeight(0.5, 0), 0)
    }
    function test_edge_fade_monotonic_and_deriv() {
        compare(W.edgeFade(0), 1)
        compare(W.edgeFade(0.5), 1)
        compare(W.edgeFade(1), 0)
        verify(W.edgeFade(0.85) > 0 && W.edgeFade(0.85) < 1)
        verify(W.edgeFade(0.8) > W.edgeFade(0.95))
        compare(W.edgeFadeDeriv(0), 0)
        compare(W.edgeFadeDeriv(1), 0)
        verify(W.edgeFadeDeriv(0.85) < 0)
    }
    function test_wave_field_degenerate_and_bounded() {
        var z = W.waveField(10, 10, 1, 0)
        compare(z.h, 0); compare(z.dx, 0); compare(z.dz, 0)
        var w = W.waveField(30, -20, 0.7, 100)
        verify(w.h >= -1 && w.h <= 1)
        verify(isFinite(w.dx) && isFinite(w.dz))
    }
    function test_mesh_counts_and_degenerate() {
        var disc = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, rings: 12, segments: 48 })
        compare(disc.positions.length, 1 + 12 * 48 + 2 * 48)
        compare(disc.normals.length, disc.positions.length)
        compare(disc.indexes.length, 48 * 3 + 11 * 48 * 6 + 48 * 6)
        var poly = W.buildWaterMesh({ useDisc: false, apothem: 100, sides: 4, halfHeight: 50, levelY: 0, rings: 12, segments: 48 })
        compare(poly.positions.length, disc.positions.length)
        compare(W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 0 }).positions.length, 0)
        compare(W.buildWaterMesh({ useDisc: false, apothem: 0, sides: 4, halfHeight: 50 }).positions.length, 0)
        compare(W.buildWaterMesh({ useDisc: false, apothem: 100, sides: 2, halfHeight: 50 }).positions.length, 0)
        compare(W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, segments: 2 }).positions.length, 0)
    }
    function test_surface_winding_ccw_from_above() {
        var g = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, rings: 12, segments: 48 })
        var p0 = g.positions[g.indexes[0]], p1 = g.positions[g.indexes[1]], p2 = g.positions[g.indexes[2]]
        var ab = Qt.vector3d(p1.x - p0.x, p1.y - p0.y, p1.z - p0.z)
        var ac = Qt.vector3d(p2.x - p0.x, p2.y - p0.y, p2.z - p0.z)
        var crossY = ab.z * ac.x - ab.x * ac.z
        verify(crossY > 0)
    }
    function test_normals_include_tilt() {
        var flat = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, tiltX: 0, tiltZ: 0, waveAmp: 0, rings: 12, segments: 48 })
        verify(Math.abs(flat.normals[0].x) < 1e-9)
        verify(Math.abs(flat.normals[0].y - 1) < 1e-9)
        var tilted = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, tiltX: 0, tiltZ: 8, waveAmp: 0, rings: 12, segments: 48 })
        verify(Math.abs(tilted.normals[0].x) > 0.01)
        var n = tilted.normals[0]
        verify(Math.abs(Math.hypot(n.x, n.y, n.z) - 1) < 1e-6)
    }
    function test_contact_line_clamped_inside_caps() {
        var g = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 49, tiltZ: 8, waveAmp: 20, rings: 12, segments: 48 })
        var maxY = -1e9, minY = 1e9
        for (var i = 0; i < g.positions.length; ++i) {
            maxY = Math.max(maxY, g.positions[i].y)
            minY = Math.min(minY, g.positions[i].y)
        }
        verify(maxY <= 49.5 + 1e-6)
        verify(minY >= -50 - 1e-6)
        // Skirt bottom ring sits exactly on the floor.
        var botBase = 1 + 12 * 48 + 48
        compare(g.positions[botBase].y, -50)
    }
    function test_rim_fade_freezes_contact_line() {
        var a = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, waveAmp: 20, phase: 0, rings: 12, segments: 48 })
        var b = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, waveAmp: 20, phase: 1.0, rings: 12, segments: 48 })
        // Outer ring (i = 12) y is wave-free: identical across phases.
        var outerBase = 1 + 11 * 48
        for (var j = 0; j < 48; ++j) {
            compare(a.positions[outerBase + j].y, b.positions[outerBase + j].y)
        }
        // The centre does oscillate.
        verify(a.positions[0].y !== b.positions[0].y)
    }
    function test_polygon_gap_jets() {
        // n=4, w=20 -> touching apothem = 10; separated above, overlap below.
        var sep = W.polygonGapJets(20, 20, 4, 90)
        compare(sep.length, 4)
        compare(sep[0].azimuth, 45); compare(sep[1].azimuth, 135)
        compare(sep[0].radius, 20)
        verify(sep[0].width > 0)
        compare(W.polygonGapJets(10, 20, 4, 90).length, 0)
        compare(W.polygonGapJets(5, 20, 4, 90).length, 0)
        compare(W.polygonGapJets(20, 20, 2, 90).length, 0)
        compare(W.polygonGapJets(0, 20, 4, 90).length, 0)
    }
    function test_cylinder_seam_jets() {
        var s = W.cylinderSeamJets(100, 10, 4, 90)
        compare(s.length, 4)
        compare(s[0].azimuth, 45); compare(s[0].radius, 100); compare(s[0].width, 10)
        compare(W.cylinderSeamJets(100, 0, 4, 90).length, 0)
        compare(W.cylinderSeamJets(100, -5, 4, 90).length, 0)
        compare(W.cylinderSeamJets(0, 10, 4, 90).length, 0)
    }
    function test_drum_empty_slot_jets() {
        var d = W.drumEmptySlotJets(100, 1, 3, 120)
        compare(d.length, 2)
        compare(d[0].azimuth, 120); compare(d[1].azimuth, 240)
        verify(d[0].width > 0)
        compare(W.drumEmptySlotJets(100, 3, 3, 120).length, 0)
        compare(W.drumEmptySlotJets(100, 2, 3, 120).length, 1)
        compare(W.drumEmptySlotJets(0, 1, 3, 120).length, 0)
    }
    function test_jet_wobble_bounded() {
        compare(W.jetWobbleOffset(1, 10, 0), 0)
        for (var i = 0; i < 50; ++i) {
            var v = W.jetWobbleOffset(i * 0.3, i * 7, 5)
            verify(v >= -5 && v <= 5)
        }
    }
    function test_jet_mesh_counts_winding_degenerate() {
        var jets = [{ azimuth: 0, radius: 50, width: 8, topY: 50, bottomY: -50 }]
        var g = W.buildJetMesh(jets, 0, 2, 8)
        compare(g.positions.length, 2 * 9)
        compare(g.indexes.length, 8 * 6)
        var p0 = g.positions[g.indexes[0]], p1 = g.positions[g.indexes[1]], p2 = g.positions[g.indexes[2]]
        var ab = Qt.vector3d(p1.x - p0.x, p1.y - p0.y, p1.z - p0.z)
        var ac = Qt.vector3d(p2.x - p0.x, p2.y - p0.y, p2.z - p0.z)
        var cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x)
        var n = g.normals[g.indexes[0]]
        verify(cross.x * n.x + cross.y * n.y + cross.z * n.z > 0)
        compare(W.buildJetMesh([], 0, 2, 8).positions.length, 0)
        compare(W.buildJetMesh([{ azimuth: 0, radius: 50, width: 0, topY: 50, bottomY: -50 }], 0, 2, 8).positions.length, 0)
        compare(W.buildJetMesh([{ azimuth: 0, radius: 50, width: 8, topY: 50, bottomY: 50 }], 0, 2, 8).positions.length, 0)
    }
    function test_surface_orientation_regression() {
        // Flat water: the surface ring lies in XZ at levelY, normals ~ +Y, and
        // the XZ extent matches the hull boundary (a horizontal disc, never a
        // vertical plane). Regression for the reported 90-deg symptom.
        var g = W.buildWaterMesh({ useDisc: false, apothem: 100, sides: 4, halfHeight: 50, levelY: 0, waveAmp: 0, phase: 0, rings: 12, segments: 48 })
        var outerBase = 1 + 11 * 48
        var maxX = 0
        for (var j = 0; j < 48; ++j) {
            var p = g.positions[outerBase + j]
            verify(Math.abs(p.y) < 1e-6)
            maxX = Math.max(maxX, Math.abs(p.x))
            verify(g.normals[outerBase + j].y > 0.99)
        }
        verify(Math.abs(maxX - 100 / Math.cos(Math.PI / 4)) < 1.0)
        verify(Math.abs(g.normals[0].y - 1) < 1e-6)
    }
    function test_ring_and_skirt_winding() {
        var g = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, waveAmp: 0, rings: 12, segments: 48 })
        function triNormal(i0) {
            var p0 = g.positions[g.indexes[i0]], p1 = g.positions[g.indexes[i0 + 1]], p2 = g.positions[g.indexes[i0 + 2]]
            var ab = Qt.vector3d(p1.x - p0.x, p1.y - p0.y, p1.z - p0.z)
            var ac = Qt.vector3d(p2.x - p0.x, p2.y - p0.y, p2.z - p0.z)
            return Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x)
        }
        // First ring quad (after the 48*3 centre fan): CCW seen from +Y.
        var ring = triNormal(48 * 3)
        verify(ring.y > 0)
        // First skirt triangle (after fan + 11 ring gaps): CCW from outside.
        var skirtStart = 48 * 3 + 11 * 48 * 6
        var sk = triNormal(skirtStart)
        var vn = g.normals[g.indexes[skirtStart]]
        verify(sk.x * vn.x + sk.y * vn.y + sk.z * vn.z > 0)
    }
    function test_tilt_sign_both_axes() {
        var tz = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, tiltZ: 8, waveAmp: 0, rings: 12, segments: 48 })
        verify(tz.normals[0].x < 0)
        var tx = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, tiltX: 8, waveAmp: 0, rings: 12, segments: 48 })
        verify(tx.normals[0].z > 0)
    }
    function test_multi_jet_mesh_base_accumulation() {
        var jets = [
            { azimuth: 0, radius: 50, width: 8, topY: 50, bottomY: -50 },
            { azimuth: 90, radius: 50, width: 8, topY: 50, bottomY: -50 }
        ]
        var g = W.buildJetMesh(jets, 0, 2, 8)
        compare(g.positions.length, 2 * 2 * 9)
        compare(g.indexes.length, 2 * 8 * 6)
        // Second jet starts at vertex 18; its first index references it.
        compare(g.indexes[8 * 6], 18)
    }
    function test_polygon_jets_within_hull() {
        var jets = W.polygonGapJets(20, 20, 4, 90)
        var corner = 20 / Math.cos(Math.PI / 4)
        for (var i = 0; i < jets.length; ++i) {
            verify(jets[i].radius + jets[i].width / 2 <= corner + 1e-6)
        }
    }
    function test_uvs_gpu_contract() {
        var g = W.buildWaterMesh({ useDisc: true, radius: 100, halfHeight: 50, levelY: 0, waveAmp: 0, rings: 12, segments: 48 })
        compare(g.uvs.length, g.positions.length)
        compare(g.uvs[0].x, 1); compare(g.uvs[0].y, 1)
        var outerBase = 1 + 11 * 48
        compare(g.uvs[outerBase].x, 0); compare(g.uvs[outerBase].y, 1)
        var topBase = 1 + 12 * 48
        compare(g.uvs[topBase].x, 0); compare(g.uvs[topBase].y, 0)
    }
    function test_subpixel_clamp_stays_inside() {
        var g = W.buildWaterMesh({ useDisc: true, radius: 1, halfHeight: 0.2, levelY: 0.1, waveAmp: 0, rings: 4, segments: 12 })
        for (var i = 0; i < g.positions.length; ++i) {
            verify(g.positions[i].y >= -0.2 - 1e-6)
            verify(g.positions[i].y <= 0.2 + 1e-6)
        }
    }
}
