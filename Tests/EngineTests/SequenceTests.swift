import Engine
import XCTest

final class SequenceTests: XCTestCase {
  func testLongEditSequence() {
    let ids = (0..<95).map(String.init)
    var layout = Layout().applying(.discover(ids))
    for i in 0..<600 {
      let source = ids[i * 17 % ids.count]
      let target = layout.items[i * 29 % layout.items.count].id
      let change: Change
      switch i % 6 {
      case 0, 1: change = .merge(source, into: target, name: "Group")
      case 2: change = .move(source, before: target)
      case 3: change = .hide(source)
      case 4: change = .restore(ids[(i - 1) * 17 % ids.count])
      default: change = .discover(ids.reversed())
      }
      layout = layout.applying(change)
      XCTAssertTrue(layout.valid)
      XCTAssertEqual(Set(layout.items.flatMap(\.apps)).union(layout.hidden), Set(ids))
      let pages = layout.pages(Set(ids), capacity: 12)
      XCTAssertTrue(pages.dropLast().allSatisfy { $0.count == 12 })
      XCTAssertEqual(pages.flatMap { $0 }, layout.items)
    }
  }
}
