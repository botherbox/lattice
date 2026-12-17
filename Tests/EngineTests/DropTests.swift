import Engine
import XCTest

final class DropTests: XCTestCase {
  func testCenter() {
    XCTAssertEqual(
      Drop.resolve(x: 0.5, y: 0.5, index: 3, folder: false, canMerge: true), .create(3))
    XCTAssertEqual(Drop.resolve(x: 0.5, y: 0.5, index: 3, folder: true, canMerge: true), .join(3))
  }
  func testEdges() {
    for (x, y) in [(0.1, 0.5), (0.8, 0.5), (0.4, 0.1), (0.6, 0.9), (-1, 1)] {
      XCTAssertEqual(
        Drop.resolve(x: x, y: y, index: 4, folder: false, canMerge: true), .insert(x < 0.5 ? 4 : 5))
    }
  }
  func testNoNesting() {
    XCTAssertEqual(
      Drop.resolve(x: 0.5, y: 0.5, index: 0, folder: true, canMerge: false), .insert(1))
  }
}
