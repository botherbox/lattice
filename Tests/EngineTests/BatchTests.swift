import XCTest

@testable import Engine

final class BatchTests: XCTestCase {
  let ids = (0..<12).map { "a\($0)" }
  var base: Layout { Layout().applying(.discover(ids)) }

  func testMoveBatchToFrontPreservesPriorOrderBeforeFolders() {
    // Layout starts with a folder [a0, a1] followed by a2..a11.
    let withFolder = base.applying(.merge("a1", into: "a0", name: "甲"))
    let firstID = withFolder.items[0].id
    // Pass selection out of order; result must follow prior layout order [a3, a7, a10].
    let next = withFolder.applying(.moveBatch(["a10", "a3", "a7"], before: firstID))
    XCTAssertTrue(next.valid)
    XCTAssertEqual(Array(next.items.prefix(3)), [.app("a3"), .app("a7"), .app("a10")])
    XCTAssertEqual(next.items[3].id, firstID)
  }

  func testMoveBatchToEndAppendsAfterFolders() {
    let withEndFolder = base.applying(.merge("a11", into: "a10", name: "尾"))
    let lastFolderID = withEndFolder.items.last!.id
    let next = withEndFolder.applying(.moveBatch(["a8", "a2", "a5"], before: nil))
    XCTAssertTrue(next.valid)
    XCTAssertEqual(Array(next.items.suffix(3)), [.app("a2"), .app("a5"), .app("a8")])
    XCTAssertEqual(next.items[next.items.count - 4].id, lastFolderID)
  }

  func testMoveBatchWhenAnchorIsSelected() {
    let next = base.applying(.moveBatch(["a4", "a0", "a2"], before: "a0"))
    XCTAssertTrue(next.valid)
    XCTAssertEqual(Array(next.items.prefix(4)), [.app("a0"), .app("a2"), .app("a4"), .app("a1")])
  }

  func testMergeBatchIntoFolder() {
    let withFolder = base.applying(.merge("a1", into: "a0", name: "甲"))
    let folderID = withFolder.items[0].id
    let next = withFolder.applying(.mergeBatch(["a9", "a3", "a6"], into: folderID, name: "忽略"))
    XCTAssertTrue(next.valid)
    XCTAssertEqual(next.items[0].apps, ["a0", "a1", "a3", "a6", "a9"])
    XCTAssertEqual(next.items.count, 8)
  }

  func testMergeBatchOntoUnselectedAppCreatesFolderInPlace() {
    let next = base.applying(.mergeBatch(["a8", "a2", "a5"], into: "a4", name: "新组"))
    XCTAssertTrue(next.valid)
    // a2 detached (before a4), so new folder sits at index 3 (where a4 shifted).
    XCTAssertEqual(next.items[3].apps, ["a4", "a2", "a5", "a8"])
    if case .folder(_, let name, _) = next.items[3] {
      XCTAssertEqual(name, "新组")
    } else {
      XCTFail("expected folder")
    }
  }

  func testMergeBatchOntoSelectedAppCreatesFolderInPlace() {
    // Target a4 is itself part of the selected batch.
    let next = base.applying(.mergeBatch(["a8", "a4", "a2"], into: "a4", name: "选中建夹"))
    XCTAssertTrue(next.valid)
    XCTAssertEqual(next.items[3].apps, ["a4", "a2", "a8"])
    XCTAssertEqual(next.items.count, 10)
  }

  func testMergeSingleSelectedOntoSelfIsNoOp() {
    let next = base.applying(.mergeBatch(["a4"], into: "a4", name: "无效"))
    XCTAssertEqual(next, base)
  }

  func testMoveBatchOutOfFolderDissolvesAndRemovesFolder() {
    let f1 = base.applying(.merge("a1", into: "a0", name: "甲"))
    let fid = f1.items[0].id
    let f2 = f1.applying(.merge("a2", into: fid, name: ""))
    // Pull 2 of 3 apps out -> 1 remains -> folder dissolves to .app("a2")
    let dissolved = f2.applying(.moveBatch(["a1", "a0"], before: nil))
    XCTAssertTrue(dissolved.valid)
    XCTAssertEqual(dissolved.items.first, .app("a2"))
    XCTAssertEqual(Array(dissolved.items.suffix(2)), [.app("a0"), .app("a1")])
    // Pull all 3 apps out -> folder completely removed
    let emptied = f2.applying(.moveBatch(["a2", "a0", "a1"], before: nil))
    XCTAssertTrue(emptied.valid)
    XCTAssertEqual(emptied.items.first, .app("a3"))
    XCTAssertEqual(Array(emptied.items.suffix(3)), [.app("a0"), .app("a1"), .app("a2")])
  }

  func testReorderBatchInsideFolder() {
    let f1 = base.applying(.merge("a1", into: "a0", name: "甲"))
    let fid = f1.items[0].id
    let f3 = f1.applying(.merge("a2", into: fid, name: "")).applying(
      .merge("a3", into: fid, name: ""))
    let moved = f3.applying(.reorderBatch(["a3", "a1"], inFolder: fid, before: "a0"))
    XCTAssertTrue(moved.valid)
    XCTAssertEqual(moved.items[0].apps, ["a1", "a3", "a0", "a2"])
  }

  func testDissolveSingleFolderExpandsInPlaceWithoutTouchingOthers() {
    let first = base.applying(.merge("a1", into: "a0", name: "甲"))
    let second = first.applying(.merge("a4", into: "a3", name: "乙"))
    let secondID = second.items[2].id
    let third = second.applying(.merge("a5", into: secondID, name: ""))
    // Layout: [folder(a0,a1), a2, folder(a3,a4,a5), a6, ...]
    let dissolved = third.applying(.dissolve(secondID))
    XCTAssertTrue(dissolved.valid)
    XCTAssertTrue(dissolved.items[0].isFolder)
    XCTAssertEqual(dissolved.items[0].apps, ["a0", "a1"])
    XCTAssertEqual(
      Array(dissolved.items[1...5]),
      [.app("a2"), .app("a3"), .app("a4"), .app("a5"), .app("a6")])
  }

  func testDissolveNonFolderIsNoOp() {
    let next = base.applying(.dissolve("a0"))
    XCTAssertEqual(next, base)
  }
}
