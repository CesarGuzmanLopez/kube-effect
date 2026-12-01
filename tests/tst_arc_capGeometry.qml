import QtTest 1.3
import "../package/contents/ui/arcGeometry.js" as Arc
import "../package/contents/ui/capGeometry.js" as Cap

TestCase {
    name: "ArcAndCapGeometry"
    function test_cylinder_arc_geometry_winding_normals_uvs() {
        var g = Arc.cylinderArcGeometry(20, 10, 20, 4)
        compare(g.positions.length, 10); compare(g.normals.length, 10)
        compare(g.uvs.length, 10); compare(g.indexes.length, 24)
        for (var i = 0; i < g.normals.length; ++i) {
            var n = g.normals[i]
            compare(Math.hypot(n.x, n.y, n.z), 1)
            verify(g.uvs[i].x >= 0 && g.uvs[i].x <= 1)
            verify(g.uvs[i].y >= 0 && g.uvs[i].y <= 1)
        }
        var a = g.positions[g.indexes[0]], b = g.positions[g.indexes[1]], c = g.positions[g.indexes[2]]
        var ab = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z)
        var ac = Qt.vector3d(c.x - a.x, c.y - a.y, c.z - a.z)
        var cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y,
                                ab.z * ac.x - ab.x * ac.z,
                                ab.x * ac.y - ab.y * ac.x)
        var nn = g.normals[g.indexes[0]]
        verify(cross.x * nn.x + cross.y * nn.y + cross.z * nn.z > 0)
        compare(Arc.cylinderArcGeometry(0, 10, 20, 4).positions.length, 0)
    }
    function test_cap_touching_and_separated_branches() {
        var touching = Cap.capPolygonGeometry(10, 2 * 10 * Math.tan(Math.PI / 4), 4, 5)
        compare(touching.positions.length, 5); compare(touching.indexes.length, 12)
        var separated = Cap.capPolygonGeometry(10, 2, 4, 5)
        compare(separated.positions.length, 9); compare(separated.indexes.length, 24)
        var normal = touching.normals[1]
        compare(normal.x, 0); compare(normal.y, 1); compare(normal.z, 0)
        for (var i = 0; i < separated.uvs.length; ++i) {
            verify(separated.uvs[i].x >= 0 && separated.uvs[i].x <= 1)
            verify(separated.uvs[i].y >= 0 && separated.uvs[i].y <= 1)
        }
        compare(Cap.capPolygonGeometry(0, 2, 4, 5).positions.length, 0)
        compare(Cap.capPolygonGeometry(10, -2, 4, 5).positions.length, 0)
    }
    function test_cap_disc_and_degenerate_inputs() {
        var d = Cap.capDiscGeometry(10, 8, 5)
        compare(d.positions.length, 9); compare(d.indexes.length, 24); compare(d.normals[0].y, 1)
        compare(Cap.capDiscGeometry(10, 2, 5).positions.length, 0)
        compare(Cap.capDiscGeometry(10, 8, null).positions.length, 0)
    }
}
