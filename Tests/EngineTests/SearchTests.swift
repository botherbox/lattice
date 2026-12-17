import Engine
import XCTest

final class SearchTests: XCTestCase {
  let key = SearchKey(names: ["微信", "WeChat", "通讯工具"], id: "com.tencent.xinWeChat")
  func testAliases() {
    for s in ["微信", "WECHAT", "wēi xìn", "wx", "通讯工具", "txgj", "tencent", "信"] {
      XCTAssertNotNil(key.rank(SearchKey.fold(s)), s)
    }
  }
  func testRank() {
    XCTAssertEqual(key.rank("wechat"), 0)
    XCTAssertEqual(key.rank("wei"), 1)
    XCTAssertEqual(key.rank("chat"), 2)
    XCTAssertEqual(key.rank("tencent"), 3)
    XCTAssertNil(key.rank("xyz"))
  }
}
