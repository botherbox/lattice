import XCTest

@testable import Engine

final class LayoutTests: XCTestCase {
  let ids = (0..<76).map { "a\($0)" }
  var base: Layout { Layout().applying(.discover(ids)) }
  var grouped: Layout { base.applying(.merge("a1", into: "a0", name: "工作")) }
  func testCompaction() {
    for l in [grouped, base.applying(.hide("a2")), base.applying(.remove("a3"))] {
      let p = l.pages(Set(ids), capacity: 35)
      XCTAssertEqual(p.map(\.count), [35, 35, 5])
      XCTAssertEqual(p[0].last?.id, "a35")
      XCTAssertEqual(p[1].last?.id, "a70")
    }
  }
  func testCrossPage() {
    let l = base.applying(.move("a0", before: "a71"))
    XCTAssertEqual(l.items[70].id, "a0")
    XCTAssertEqual(l.applying(.move("a0", before: "a1")), base)
  }
  func testMissing() {
    XCTAssertEqual(base.visible(Set(ids.dropFirst())).first?.id, "a1")
    XCTAssertEqual(base.applying(.discover(ids.reversed())).visible(Set(ids)), base.items)
    XCTAssertEqual(grouped.visible(Set(ids.dropFirst(2))).first?.id, "a2")
    XCTAssertEqual(grouped.visible(Set(ids))[0].apps, ["a0", "a1"])
  }
  func testFolder() {
    let key = grouped.items[0].id  // each new merge creates a fresh identity
    let g = grouped
    let f = g.items[0].id
    XCTAssertNotEqual(key, f)
    XCTAssertEqual(g.applying(.merge(f, into: "a2", name: "")), g)
    XCTAssertEqual(g.applying(.merge("a1", into: f, name: "")), g)
    XCTAssertEqual(g.applying(.move("a0", before: f)), base)
    XCTAssertEqual(g.applying(.hide("a0")).items.first, .app("a1"))
    XCTAssertEqual(g.applying(.remove("a1")).items.first, .app("a0"))
    let h = g.applying(.merge("a2", into: f, name: "")).applying(
      .reorder("a2", inFolder: f, before: "a1"))
    XCTAssertEqual(h.items.first?.apps, ["a0", "a2", "a1"])
  }
  func testHiddenAndNew() {
    let l = base.applying(.hide("a0")).applying(.discover(ids + ["new", "new"]))
    XCTAssertEqual(l.items.map(\.id), Array(ids.dropFirst()) + ["new"])
    XCTAssertEqual(l.applying(.restore("a0")).items.last, .app("a0"))
  }
  func testBackup() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let store = Store(dir)
    defer { try? FileManager.default.removeItem(at: dir) }
    XCTAssertEqual(try store.load(), Layout())
    for i in 0...23 { try store.save(base.applying(.rename("a0", String(i)))) }
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).count, 21)
    XCTAssertEqual(try store.load().names["a0"], "23")
    try Data([0]).write(to: dir.appendingPathComponent("layout.json"))
    XCTAssertEqual(try store.load().names["a0"], "22")
  }
}
