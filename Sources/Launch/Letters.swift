import AppKit
import Engine

extension Grid {
  func switchMode() {
    clearSelection()
    alphabetic.toggle()
    UserDefaults.standard.set(alphabetic, forKey: "alphabetic")
    resetDrag()
    folder = nil
    page = 0
    search.stringValue = ""
    scrollY = 0
    reload()
    window?.makeFirstResponder(search)
  }
  func navigate(_ direction: Int) {
    if vertical { scroll(to: scrollY + CGFloat(direction) * h) } else { go(page + direction) }
  }
  func scroll(to y: CGFloat) {
    scrollY = min(scrollLimit, max(0, y))
    if !refreshing {
      syncScroll()
      updateScrollMask()
    }
  }
  func arrangeLetters() {
    let names = Dictionary(uniqueKeysWithValues: list.flatMap(\.apps).map { ($0, title(.app($0))) })
    list.removeAll()
    tiles.removeAll()
    headers.removeAll()
    var y = area.minY + 18
    for (letter, ids) in Organization.sections(names) {
      headers.append((letter, y))
      y += 40
      for (i, id) in ids.enumerated() {
        list.append(.app(id))
        tiles.append(
          NSRect(
            x: area.minX + CGFloat(i % cols) * w, y: y + CGFloat(i / cols) * h, width: w, height: h)
        )
      }
      y += CGFloat((ids.count + cols - 1) / cols) * h + 16
    }
    y += 28
    scrollLimit = max(0, y - area.maxY)
    scrollY = min(scrollLimit, max(0, scrollY))
  }
  func categories() -> [String: String] {
    owner.entries.compactMapValues {
      Organization.category(path: $0.url.path, id: $0.id, category: $0.category)
    }
  }
  func organize() {
    let categories = categories()
    let old = Set(owner.layout.items.map(\.id))
    let preview = owner.layout.applying(.organizeSystem(categories)).items.filter {
      !old.contains($0.id)
    }
    let alert = NSAlert()
    guard !preview.isEmpty else {
      alert.messageText = "没有可归类的系统应用"
      alert.informativeText = "只整理分页网格中同类的两个或更多独立系统应用。"
      alert.addButton(withTitle: "好")
      presentAlert(alert)
      return
    }
    alert.messageText = "在分页网格中创建 \(preview.count) 个文件夹？"
    alert.informativeText =
      preview.map { "\(title($0))（\($0.apps.count)）" }.joined(separator: "、")
      + "。保留已有文件夹和第三方应用，整理前会自动备份。"
    alert.addButton(withTitle: "归类")
    let cancel = alert.addButton(withTitle: "取消")
    cancel.keyEquivalent = "\u{1b}"
    presentAlert(alert) { [weak self] response in
      guard let self, response == .alertFirstButtonReturn else { return }
      if self.alphabetic { self.switchMode() }
      self.folder = nil
      self.page = 0
      self.search.stringValue = ""
      self.owner.applyOrganization(categories)
    }
  }
  func confirmFlatten() {
    let alert = NSAlert()
    guard owner.layout.items.contains(where: \.isFolder) else {
      alert.messageText = "当前没有文件夹"
      alert.informativeText = "所有应用已经平铺显示。"
      alert.addButton(withTitle: "好")
      presentAlert(alert)
      return
    }
    alert.messageText = "打散全部文件夹？"
    alert.informativeText = "文件夹里的应用会按原有顺序平铺回网格，隐藏的应用保持隐藏。当前布局会先自动备份，也可以先保存为记录。"
    alert.addButton(withTitle: "打散")
    let cancel = alert.addButton(withTitle: "取消")
    cancel.keyEquivalent = "\u{1b}"
    presentAlert(alert) { [weak self] response in
      guard let self, response == .alertFirstButtonReturn else { return }
      self.search.stringValue = ""
      self.owner.flattenFolders()
    }
  }
}
