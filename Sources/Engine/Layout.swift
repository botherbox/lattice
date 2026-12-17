import Foundation

public enum Item: Codable, Equatable, Sendable {
  case app(String)
  case folder(UUID, String, [String])
  public var id: String {
    switch self {
    case .app(let id): id
    case .folder(let key, _, _): "folder:\(key)"
    }
  }
  public var apps: [String] {
    switch self {
    case .app(let id): [id]
    case .folder(_, _, let children): children
    }
  }
  public var isFolder: Bool {
    if case .folder = self { return true }
    return false
  }
}

public enum Change {
  case organizeSystem([String: String])
  // Dissolve every folder in place, keeping the flat order.
  case flatten
  // Dissolve a single folder in place, expanding its apps at its current index.
  case dissolve(String)
  // Adopt a saved arrangement without disturbing hidden apps, names or newly installed apps.
  case adopt(Layout)
  case discover([String])
  case hide(String)
  case restore(String)
  case remove(String)
  case rename(String, String)
  // Insert before this root item, or append if nil.
  case move(String, before: String?)
  case merge(String, into: String, name: String)
  case reorder(String, inFolder: String, before: String?)
  case moveBatch([String], before: String?)
  case mergeBatch([String], into: String, name: String)
  case reorderBatch([String], inFolder: String, before: String?)
}

public struct Layout: Codable, Equatable, Sendable {
  public private(set) var version = 1
  public private(set) var items: [Item] = []
  public private(set) var hidden: Set<String> = []
  public private(set) var names: [String: String] = [:]
  public init() {}
  public var valid: Bool {
    let ids = items.flatMap(\.apps) + items.filter(\.isFolder).map(\.id)
    return version == 1 && Set(ids).count == ids.count && hidden.isDisjoint(with: ids)
      && items.allSatisfy { !$0.isFolder || $0.apps.count >= 2 }
  }
  // Missing apps keep their place in the ledger, but occupy no visible cell.
  public func visible(_ available: Set<String>) -> [Item] {
    items.compactMap { item in
      let live = item.apps.filter(available.contains)
      guard !live.isEmpty else { return nil }
      if case .folder(let key, let name, _) = item { return .folder(key, name, live) }
      return item
    }
  }
  public func pages(_ available: Set<String>, capacity: Int) -> [[Item]] {
    guard capacity > 0 else { return [] }
    let list = visible(available)
    return stride(from: 0, to: list.count, by: capacity).map {
      Array(list[$0..<min($0 + capacity, list.count)])
    }
  }
  public func applying(_ change: Change) -> Self {
    var next = self
    next.apply(change)
    assert(next.valid)
    return next
  }
  private func index(_ id: String) -> Int? { items.firstIndex { $0.id == id } }
  private mutating func detach(_ id: String) -> Item? {
    if let i = index(id) { return items.remove(at: i) }
    for (i, item) in items.enumerated() {
      if case .folder(let key, let name, let apps) = item, apps.contains(id) {
        let rest = apps.filter { $0 != id }
        if rest.isEmpty {
          items.remove(at: i)
        } else {
          items[i] = rest.count == 1 ? .app(rest[0]) : .folder(key, name, rest)
        }
        return .app(id)
      }
    }
    return nil
  }
  private func orderedApps(_ ids: [String]) -> [String] {
    let wanted = Set(ids)
    return items.flatMap(\.apps).filter { wanted.contains($0) }
  }
  private mutating func apply(_ change: Change) {
    switch change {
    case .flatten:
      items = items.flatMap { $0.apps.map(Item.app) }
    case .dissolve(let id):
      guard let i = index(id), case .folder(_, _, let apps) = items[i] else { return }
      items.replaceSubrange(i...i, with: apps.map(Item.app))
    case .adopt(let snapshot):
      var seen = Set<String>()
      var next = [Item]()
      for item in snapshot.items {
        let apps = item.apps.filter { !hidden.contains($0) && seen.insert($0).inserted }
        if case .folder(let key, let name, _) = item, apps.count >= 2 {
          next.append(.folder(key, name, apps))
        } else {
          next.append(contentsOf: apps.map(Item.app))
        }
      }
      for id in items.flatMap(\.apps) where seen.insert(id).inserted { next.append(.app(id)) }
      items = next
    case .organizeSystem(let categories):
      // Only replace top-level apps, placing each group at its first member.
      var members = [String: [String]]()
      for case .app(let id) in items {
        if let name = categories[id] { members[name, default: []].append(id) }
      }
      items = items.compactMap { item in
        guard case .app(let id) = item, let name = categories[id], let apps = members[name],
          apps.count > 1
        else { return item }
        return id == apps.first ? .folder(UUID(), name, apps) : nil
      }
    case .discover(let apps):
      var known = hidden.union(items.flatMap(\.apps)).union(items.map(\.id))
      for id in apps where known.insert(id).inserted { items.append(.app(id)) }
    case .hide(let id), .remove(let id):
      guard !items.contains(where: { $0.isFolder && $0.id == id }) else { return }
      let found = detach(id) != nil
      if case .hide = change {
        if found { hidden.insert(id) }
      } else {
        hidden.remove(id)
        names[id] = nil
      }
    case .restore(let id): if hidden.remove(id) != nil { items.append(.app(id)) }
    case .rename(let id, let value):
      let title = value.trimmingCharacters(in: .whitespacesAndNewlines)
      if let i = index(id), case .folder(let key, _, let apps) = items[i] {
        if !title.isEmpty { items[i] = .folder(key, title, apps) }
      } else if items.contains(where: { $0.apps.contains(id) }) {
        names[id] = title.isEmpty ? nil : title
      }
    case .move(let id, let anchor):
      guard id != anchor, anchor == nil || anchor.flatMap(index) != nil else { return }
      let old = anchor.flatMap(index)
      guard let item = detach(id) else { return }
      items.insert(item, at: anchor.flatMap(index) ?? old ?? items.count)
    case .merge(let id, let target, let name):
      guard let t = index(target), !items[t].apps.contains(id),
        items.contains(where: { $0.apps.contains(id) }),
        detach(id) != nil, let i = index(target)
      else { return }
      switch items[i] {
      case .app: items[i] = .folder(UUID(), name, [target, id])
      case .folder(let key, let title, let apps): items[i] = .folder(key, title, apps + [id])
      }
    case .reorder(let id, let parent, let anchor):
      guard let i = index(parent), case .folder(let key, let name, var apps) = items[i],
        id != anchor,
        let j = apps.firstIndex(of: id),
        anchor == nil || anchor.flatMap(apps.firstIndex(of:)) != nil
      else { return }
      apps.remove(at: j)
      apps.insert(id, at: anchor.flatMap(apps.firstIndex(of:)) ?? apps.count)
      items[i] = .folder(key, name, apps)
    case .moveBatch(let ids, let anchor):
      let ordered = orderedApps(ids)
      guard !ordered.isEmpty, anchor == nil || anchor.flatMap(index) != nil else { return }
      let moving = Set(ordered)
      var survivingAnchor: String?
      if let anchor, let start = index(anchor) {
        for item in items[start...] {
          let rest = item.apps.filter { !moving.contains($0) }
          if !rest.isEmpty {
            survivingAnchor = rest.count == 1 ? rest[0] : item.id
            break
          }
        }
      }
      for id in ordered { _ = detach(id) }
      let insertAt = survivingAnchor.flatMap(index) ?? items.count
      items.insert(contentsOf: ordered.map(Item.app), at: insertAt)
    case .mergeBatch(let ids, let target, let name):
      guard let t = index(target) else { return }
      let ordered = orderedApps(ids)
      guard !ordered.isEmpty else { return }
      switch items[t] {
      case .folder:
        let existing = Set(items[t].apps)
        let incoming = ordered.filter { !existing.contains($0) }
        guard !incoming.isEmpty else { return }
        for id in incoming { _ = detach(id) }
        guard let i = index(target), case .folder(let key, let title, let apps) = items[i] else {
          return
        }
        items[i] = .folder(key, title, apps + incoming)
      case .app(let targetID):
        let incoming = ordered.filter { $0 != targetID }
        guard !incoming.isEmpty else { return }
        for id in incoming { _ = detach(id) }
        guard let i = index(targetID) else { return }
        items[i] = .folder(UUID(), name, [targetID] + incoming)
      }
    case .reorderBatch(let ids, let parent, let anchor):
      guard let i = index(parent), case .folder(let key, let name, var apps) = items[i],
        anchor == nil || anchor.flatMap(apps.firstIndex(of:)) != nil
      else { return }
      let wanted = Set(ids)
      let ordered = apps.filter { wanted.contains($0) }
      guard !ordered.isEmpty else { return }
      let surviving = anchor.flatMap(apps.firstIndex(of:)).flatMap { start in
        apps[start...].first { !wanted.contains($0) }
      }
      apps.removeAll { wanted.contains($0) }
      let insertAt = surviving.flatMap(apps.firstIndex(of:)) ?? apps.count
      apps.insert(contentsOf: ordered, at: insertAt)
      items[i] = .folder(key, name, apps)
    }
  }
}
