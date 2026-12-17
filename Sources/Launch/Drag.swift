import AppKit
import Engine

extension Grid {
  var folderFrame: NSRect {
    safeBounds.insetBy(dx: safeBounds.width * 0.14, dy: safeBounds.height * 0.12).integral
  }
  var heading: NSRect {
    NSRect(x: folderFrame.minX, y: folderFrame.minY + 12, width: folderFrame.width, height: 38)
  }
  func back() {
    if let id = folder {
      guard !closingFolder else { return }
      if dragged != nil {
        folder = nil
        folderOriginRect = nil
        page = rootPage
        reload()
        return
      }
      let target = folderOriginRect ?? folderFrame
      owner.updatePresentation(folderOpen: false)
      collapseFolder(to: target) { [weak self] in
        guard let self, self.folder == id else { return }
        self.folder = nil
        self.folderOriginRect = nil
        self.page = self.rootPage
        self.reload()
        self.settleRootAfterFolder()
      }
    } else {
      owner.close()
    }
  }
  func folderIconRect(for id: String) -> NSRect {
    if let cell = collection.visibleItems().compactMap({ $0 as? AppCell })
      .first(where: { $0.identity == id })
    {
      return convert(cell.plate.bounds, from: cell.plate)
    }
    let r = box(list.firstIndex(where: { $0.id == id }) ?? 0)
    return r.insetBy(dx: side * 0.09, dy: side * 0.09)
  }
  func openItem(_ item: Item) {
    guard !closingFolder else { return }
    if item.isFolder {
      let originRect = folderIconRect(for: item.id)
      rootPage = page
      folder = item.id
      folderOriginRect = originRect
      page = 0
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      reload()
      revealFolder(from: originRect)
      CATransaction.commit()
    } else {
      owner.launch(item.id)
    }
  }
  func suggestion(_ a: String, _ b: String) -> String {
    guard let c = owner.entries[a]?.category, c == owner.entries[b]?.category else {
      return "新建文件夹"
    }
    let key = String(c.split(separator: ".").last ?? "")
    return [
      "utilities": "实用工具", "developer-tools": "开发工具", "productivity": "效率", "games": "游戏",
      "music": "音乐", "graphics-design": "图形与设计", "social-networking": "社交", "business": "商务",
      "photography": "摄影", "video": "视频",
    ][key] ?? (key.isEmpty ? "新建文件夹" : key.capitalized)
  }
  func batchSuggestion(_ ids: [String]) -> String {
    let categories = Set(ids.compactMap { owner.entries[$0]?.category }.filter { !$0.isEmpty })
    guard categories.count == 1, let first = ids.first else { return "新建文件夹" }
    return suggestion(first, first)
  }
  func beginDrag(_ item: Item) {
    dragged = item
    if selectionMode && !item.isFolder {
      selectedIDs.insert(item.id)
      if folder != nil {
        dragBatch = list.map(\.id).filter { selectedIDs.contains($0) }
      } else {
        dragBatch = owner.layout.items.flatMap(\.apps).filter { selectedIDs.contains($0) }
      }
      updateSelectionAppearance()
    } else {
      dragBatch = []
    }
  }
  func proposal(_ p: NSPoint, _ source: Item) -> Drop {
    let x = max(0, min(cols - 1, Int((p.x - area.minX) / w)))
    let y = max(0, min(rows - 1, Int((p.y - area.minY) / h)))
    let i = page * capacity + y * cols + x
    guard i < list.count else { return .insert(list.count) }
    let r = box(i).offsetBy(dx: -offset, dy: 0)
    let canMerge: Bool
    if !dragBatch.isEmpty {
      let otherBatchCount = dragBatch.filter { $0 != list[i].id }.count
      canMerge =
        folder == nil
        && (list[i].isFolder
          ? dragBatch.contains { !list[i].apps.contains($0) }
          : (list[i].id != source.id && otherBatchCount > 0))
    } else {
      canMerge = folder == nil && !source.isFolder && !list[i].apps.contains(source.id)
    }
    return Drop.resolve(
      x: (p.x - r.minX) / side, y: (p.y - r.minY) / side, index: i, folder: list[i].isFolder,
      canMerge: canMerge)
  }
  func updateDrag(_ p: NSPoint) {
    guard let source = dragged else { return }
    cursor = p
    if folder != nil && !folderFrame.contains(p) { back() }
    let edgeFrame = folder == nil ? bounds : folderFrame
    let direction = p.x < edgeFrame.minX + 32 ? -1 : (p.x > edgeFrame.maxX - 32 ? 1 : 0)
    if direction != edge {
      edge = direction
      edgeToken += 1
      if edge != 0 { flip(edgeToken) }
    }
    let next = proposal(p, source)
    if next != drop || ghost.view.superview == nil {
      let old = painted
      drop = next
      refreshCollection()
      slideNeighbors(from: old)
      let extras = dragBatch.filter { $0 != source.id }
      ghost.configure(
        source, grid: self, size: NSSize(width: w, height: h), stackExtras: extras,
        stackCount: max(1, dragBatch.count))
      if ghost.view.superview == nil { addSubview(ghost.view) }
      ghost.view.alphaValue = 0.92
    }
    ghost.view.setFrameOrigin(NSPoint(x: p.x - w / 2, y: p.y - h / 2 + 12))
  }
  func flip(_ token: Int) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
      guard let self, self.edgeToken == token, self.dragged != nil,
        (0..<self.count).contains(self.page + self.edge)
      else { return }
      self.go(self.page + self.edge)
      self.updateDrag(self.cursor)
      self.flip(token)
    }
  }
  func resetDrag() {
    let hadPreview = dragged != nil || drop != nil
    ghost.viewIfLoaded?.removeFromSuperview()
    pressed = nil
    dragged = nil
    dragBatch = []
    drop = nil
    edge = 0
    edgeToken += 1
    if hadPreview { refreshCollection() }
  }
  func finish(_ source: Item) {
    let targetDrop = drop
    let batch = dragBatch
    var previous = painted
    previous[source.id] = ghost.view.frame
    for id in batch { previous[id] = ghost.view.frame }
    if !batch.isEmpty { selectedIDs.removeAll() }
    resetDrag()
    defer {
      slideNeighbors(from: previous)
    }
    guard let drop = targetDrop else { return }
    if !batch.isEmpty {
      switch drop {
      case .create(let i), .join(let i):
        guard list.indices.contains(i) else { return }
        let target = list[i].id
        owner.commit(.mergeBatch(batch, into: target, name: batchSuggestion(batch + [target])))
      case .insert(let i):
        let pageEnd = min((page + 1) * capacity, list.count)
        if let folder {
          let anchor = i < list.count ? list[i].id : nil
          owner.commit(.reorderBatch(batch, inFolder: folder, before: anchor))
        } else if i == 0 {
          owner.commit(.moveBatch(batch, before: list.first?.id))
        } else if i >= pageEnd {
          owner.commit(.moveBatch(batch, before: nil))
        } else {
          let anchor = i < list.count ? list[i].id : nil
          owner.commit(.moveBatch(batch, before: anchor))
        }
      }
      return
    }
    switch drop {
    case .create(let i), .join(let i):
      guard list.indices.contains(i) else { return }
      let target = list[i].id
      owner.commit(.merge(source.id, into: target, name: suggestion(source.id, target)))
    case .insert(let i):
      let anchor = i < list.count ? list[i].id : nil
      if let folder {
        owner.commit(.reorder(source.id, inFolder: folder, before: anchor))
      } else {
        owner.commit(.move(source.id, before: anchor))
      }
    }
  }
  var painted: [String: NSRect] {
    var positions = [String: NSRect]()
    for case let item as AppCell in collection.visibleItems() where !item.identity.isEmpty {
      positions[item.identity] = convert(item.view.frame, from: collection)
    }
    return positions
  }
  func slideNeighbors(from previous: [String: NSRect]) {
    guard motion.enabled else { return }
    collection.layoutSubtreeIfNeeded()
    for case let item as AppCell in collection.visibleItems() {
      guard let old = previous[item.identity], let layer = item.view.layer else { continue }
      let rect = convert(item.view.frame, from: collection)
      let dx = old.midX - rect.midX
      let dy = old.midY - rect.midY
      guard abs(dx) + abs(dy) > 1 else { continue }
      let animation = CABasicAnimation(keyPath: "transform.translation")
      animation.fromValue = NSValue(point: NSPoint(x: dx, y: dy))
      animation.toValue = NSValue(point: .zero)
      animation.duration = 0.15
      animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
      layer.add(animation, forKey: "reorder")
    }
  }
}
