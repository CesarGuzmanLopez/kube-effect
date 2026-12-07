import QtTest 1.3
import "../package/contents/ui/edges.js" as E

TestCase {
  name: "Edges"
  function test_parse_string() {
    compare(E.parseEdges("1,7"), [1, 7]);
    compare(E.parseEdges(" 2 , 8 "), [2, 8]);
    compare(E.parseEdges("8,1"), [8, 1]);
    compare(E.parseEdges("1,2,3,4,5,6,7,8"), [1, 2, 3, 4, 5, 6, 7, 8]);
    compare(E.parseEdges("8"), [8]);
    compare(E.parseEdges("1,1"), [1, 1]);
  }
  function test_edge_index() {
    compare(E.edgeIndex(1), 0);
    compare(E.edgeIndex(8), 7);
  }
  function test_parse_list() {
    compare(E.parseEdges([1, 7]), [1, 7]);
    compare(E.parseEdges(["2", "5"]), [2, 5]);
    compare(E.parseEdges([1, 1]), [1, 1]);
  }
  function test_parse_empty() {
    compare(E.parseEdges(""), []);
    compare(E.parseEdges(null), []);
    compare(E.parseEdges(undefined), []);
  }
  // The scalar path is whole-integer-only, exactly like the array path:
  // parseInt used to read "3.5" and "3px" as 3.
  function test_parse_scalar_whole_integers() {
    compare(E.parseEdges("3.5"), []);
    compare(E.parseEdges("3px"), []);
    compare(E.parseEdges(" 3 "), [3]);
    compare(E.parseEdges("3, 3.5, 5px, 7"), [3, 7]);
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
