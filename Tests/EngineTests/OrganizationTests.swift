import Engine
import XCTest

final class OrganizationTests: XCTestCase {
  func testLetters() {
    let sections = Organization.sections([
      "w": "微信", "a": "Ａpple", "z": "照片", "w2": "WeChat", "b": "备忘录", "n": "3D", "a2": "app2",
      "a10": "app10", "i": "📚阅读",
    ])
    XCTAssertEqual(sections.map { $0.0 }, ["A", "B", "W", "Z", "#"])
    XCTAssertEqual(sections.first?.1, ["a2", "a10", "a"])
    XCTAssertEqual(Set(sections[2].1), ["w", "w2"])
  }
  func testSystemOnly() {
    XCTAssertNil(
      Organization.category(
        path: "/Applications/Notes.app", id: "test", category: "public.app-category.productivity"))
    XCTAssertEqual(
      Organization.category(path: "/System/Applications/Notes.app", id: "test", category: ""),
      "效率与记录")
    XCTAssertEqual(
      Organization.category(
        path: "/System/Applications/Other.app", id: "test", category: "public.app-category.music"),
      "影音与娱乐")
  }
  func testPreserveManual() {
    let original = Layout().applying(
      .discover(["first", "user", "second", "third", "last", "hidden", "solo"])
    ).applying(.merge("third", into: "last", name: "自建")).applying(.hide("hidden"))
    let action = Change.organizeSystem([
      "first": "X", "second": "X", "third": "X", "last": "X", "hidden": "X", "solo": "Y",
    ])
    let next = original.applying(action)
    XCTAssertTrue(next.valid)
    XCTAssertEqual(
      next.items.map(\.apps), [["first", "second"], ["user"], ["last", "third"], ["solo"]])
    XCTAssertEqual(next.items[2], original.items[3])
    XCTAssertEqual(next.hidden, ["hidden"])
    XCTAssertEqual(next.applying(action), next)
  }
}
