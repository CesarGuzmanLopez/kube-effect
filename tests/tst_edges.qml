import QtTest 1.3
import "../package/contents/ui/domain/windowlayers/edges.js" as E

TestCase {
  name: "Edges"

  function test_edge_index() {
    compare(E.edgeIndex(1), 0);
    compare(E.edgeIndex(8), 7);
  }

  function test_parse_discards_garbage() {
    compare(E.parseEdges("0,9,10,-1"), []);
    compare(E.parseEdges("abc,,"), []);
    compare(E.parseEdges([0, 9, NaN, "x"]), []);
    compare(E.parseEdges("3,abc,5"), [3, 5]);
    compare(E.parseEdges(3), []);
    compare(E.parseEdges([1.7]), []);
    compare(E.parseEdges(["2.5", 4]), [4]);
  }

}
