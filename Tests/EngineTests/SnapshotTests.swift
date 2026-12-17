import XCTest

@testable import Engine

final class SnapshotTests: XCTestCase {
  let ids = (0..<12).map { "a\($0)" }
  var base: Layout { Layout().applying(.discover(ids)) }
  var grouped: Layout {
    base.applying(.merge("a1", into: "a0", name: "甲")).applying(.merge("a5", into: "a4", name: "乙"))
  }
  func testFlattenKeepsOrder() {
    let flat = grouped.applying(.flatten)
    XCTAssertTrue(flat.valid)
    XCTAssertEqual(flat.items.map(\.id), ids)  // folders expand where they stood
    XCTAssertTrue(flat.items.allSatisfy { !$0.isFolder })
    XCTAssertEqual(flat.applying(.flatten), flat)
  }
  func testAdoptRestoresArrangement() {
    let snapshot = grouped
    let scrambled = base.applying(.move("a11", before: "a0")).applying(.hide("a3"))
    let adopted = scrambled.applying(.adopt(snapshot))
    XCTAssertTrue(adopted.valid)
    XCTAssertEqual(adopted.hidden, ["a3"])  // current hiding wins
    XCTAssertEqual(adopted.items.first, snapshot.items.first)
    XCTAssertEqual(Set(adopted.items.flatMap(\.apps)), Set(ids).subtracting(["a3"]))
  }
  func testAdoptDissolvesFolderEmptiedByHidden() {
    let current = base.applying(.hide("a1"))
    let adopted = current.applying(.adopt(grouped))
    XCTAssertTrue(adopted.valid)
    XCTAssertEqual(adopted.items.first, .app("a0"))  // folder lost a member and dissolved
    XCTAssertFalse(adopted.items.flatMap(\.apps).contains("a1"))
  }
  func testAdoptKeepsNewApps() {
    let snapshot = grouped
    let current = grouped.applying(.discover(ids + ["new"]))
    let adopted = current.applying(.adopt(snapshot))
    XCTAssertEqual(adopted.items.last, .app("new"))
    XCTAssertEqual(snapshot.applying(.adopt(snapshot)), snapshot)
  }
  func testRecordLimitAndOrder() {
    var s = Snapshots()
    var layout = base
    for i in 0..<5 {
      layout = layout.applying(.move("a\(i)", before: nil))
      s = s.adding(.init(title: "r\(i)", layout: layout))
    }
    XCTAssertEqual(s.records.map(\.title), ["r4", "r3", "r2"])
    let again = s.adding(.init(title: "dup", layout: layout))
    XCTAssertEqual(again, s)
    XCTAssertEqual(s.removing(s.records[1].id).records.map(\.title), ["r4", "r2"])
  }
  func testOriginalCapturedOnce() {
    let s = Snapshots().capturingOriginal(base).capturingOriginal(grouped)
    XCTAssertEqual(s.original, base)
    XCTAssertNil(s.clearingOriginal().original)
  }
  func testStorePersistsAndSanitizes() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = Store(dir)
    XCTAssertEqual(store.loadSnapshots(), Snapshots())
    let s = Snapshots().capturingOriginal(base).adding(.init(title: "分组", layout: grouped))
    try store.saveSnapshots(s)
    XCTAssertEqual(store.loadSnapshots().original, base)
    XCTAssertEqual(store.loadSnapshots().records.map(\.title), ["分组"])
    try Data("{bad".utf8).write(to: dir.appendingPathComponent("snapshots.json"))
    XCTAssertEqual(store.loadSnapshots(), Snapshots())
    XCTAssertEqual(try store.load(), Layout())  // layout storage is independent
  }
}
