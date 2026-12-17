import AppKit
import Engine

extension Grid: NSSearchFieldDelegate {
  func setupSearch() {
    search.frame = searchFrame
    search.controlSize = .large
    search.appearance = NSAppearance(named: .darkAqua)
    search.placeholderString = "搜索应用"
    search.delegate = self
    addSubview(search)
  }
  var searchFrame: NSRect {
    NSRect(x: safeBounds.midX - 150, y: safeBounds.minY + 20, width: 300, height: 28).integral
  }
  var query: String { SearchKey.fold(search.stringValue) }
  func results(_ items: [Item]) -> [Item] {
    let q = query
    guard !q.isEmpty else { return items }
    var buckets = [[Item]](repeating: [], count: 4)
    for id in items.flatMap(\.apps) {
      guard let entry = owner.entries[id] else { continue }
      if keys[id] == nil {
        keys[id] = SearchKey(
          names: entry.localized + [
            entry.title, entry.original, entry.url.deletingPathExtension().lastPathComponent,
            title(.app(id)),
          ], id: id)
      }
      if let rank = keys[id]?.rank(q) { buckets[rank].append(.app(id)) }
    }
    return buckets.flatMap { $0 }
  }
  func controlTextDidChange(_ notification: Notification) {
    guard (search.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
    clearSelection()
    folder = nil
    page = 0
    reload()
  }
  func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    guard !textView.hasMarkedText() else { return false }
    switch selector {
    case #selector(NSResponder.insertNewline(_:)):
      if !query.isEmpty, let first = list.first { openItem(first) }
      return true
    case #selector(NSResponder.cancelOperation(_:)):
      escape()
      return true
    case #selector(NSResponder.moveLeft(_:)), #selector(NSResponder.moveUp(_:)),
      #selector(NSResponder.moveWordLeft(_:)):
      if query.isEmpty {
        navigate(-1)
        return true
      }
    case #selector(NSResponder.moveRight(_:)), #selector(NSResponder.moveDown(_:)),
      #selector(NSResponder.moveWordRight(_:)):
      if query.isEmpty {
        navigate(1)
        return true
      }
    default: break
    }
    return false
  }
  func escape() {
    if preferences?.isShown == true {
      dismissSettings()
    } else if dragged != nil {
      resetDrag()
    } else if !selectedIDs.isEmpty {
      selectedIDs.removeAll()
      updateSelectionAppearance()
    } else if !search.stringValue.isEmpty {
      search.stringValue = ""
      page = 0
      reload()
    } else {
      back()
    }
  }
}
