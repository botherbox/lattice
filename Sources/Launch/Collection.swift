import AppKit
import Engine

// One document, two arrangements. Only the layout owns the document coordinates.
final class LauncherLayout: NSCollectionViewLayout {
  var frames: [NSRect] = []
  var extent = NSSize.zero
  override var collectionViewContentSize: NSSize { extent }
  override func layoutAttributesForItem(at indexPath: IndexPath)
    -> NSCollectionViewLayoutAttributes?
  {
    guard frames.indices.contains(indexPath.item) else { return nil }
    let a = NSCollectionViewLayoutAttributes(forItemWith: indexPath)
    a.frame = frames[indexPath.item]
    return a
  }
  override func layoutAttributesForElements(in rect: NSRect) -> [NSCollectionViewLayoutAttributes] {
    frames.indices.compactMap { i in
      frames[i].insetBy(dx: 0.5, dy: 0.5).intersects(rect)
        ? layoutAttributesForItem(at: IndexPath(item: i, section: 0)) : nil
    }
  }
}

final class LauncherScroll: NSScrollView {
  weak var grid: Grid?
  private var forwarding = false
  override func scrollWheel(with event: NSEvent) {
    guard !forwarding else { return }
    forwarding = true
    defer { forwarding = false }
    if let grid, !grid.vertical { grid.pageWheel(event) } else { super.scrollWheel(with: event) }
  }
}

final class LauncherCollection: NSCollectionView {
  weak var grid: Grid?
  override func setFrameSize(_ newSize: NSSize) {
    // AppKit's default single-axis sizing can shrink a paged document to one screen.
    if let layout = collectionViewLayout as? LauncherLayout, layout.extent.width > 0 {
      super.setFrameSize(layout.extent)
    } else {
      super.setFrameSize(newSize)
    }
  }
  override var acceptsFirstResponder: Bool { false }
  override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
  override func mouseDown(with event: NSEvent) { grid?.mouseDown(with: event) }
  override func mouseDragged(with event: NSEvent) { grid?.mouseDragged(with: event) }
  override func mouseUp(with event: NSEvent) { grid?.mouseUp(with: event) }
  override func rightMouseDown(with event: NSEvent) { grid?.rightMouseDown(with: event) }
  override func scrollWheel(with event: NSEvent) { enclosingScrollView?.scrollWheel(with: event) }
}

final class Flipped: NSView { override var isFlipped: Bool { true } }

final class AppCell: NSCollectionViewItem {
  static let reuse = NSUserInterfaceItemIdentifier("LatticeIcon")
  let caption = NSTextField(labelWithString: "")
  let plate = Flipped()
  let badge = Flipped()
  let badgeIcon = NSImageView()
  let countBadge = Flipped()
  let countLabel = NSTextField(labelWithString: "")
  private var stackLayers: [NSImageView] = []
  private(set) var images: [NSImageView] = []
  private(set) var identity = ""
  private(set) var isFolderItem = false
  private(set) var badgeVisible = false
  private(set) var isChecked = false
  private(set) var isJiggling = false
  static func centeredRotation(_ angle: CGFloat, in size: NSSize) -> CATransform3D {
    let cx = size.width / 2
    let cy = size.height / 2
    var t = CATransform3DIdentity
    t = CATransform3DTranslate(t, cx, cy, 0)
    t = CATransform3DRotate(t, angle, 0, 0, 1)
    t = CATransform3DTranslate(t, -cx, -cy, 0)
    return t
  }
  override func loadView() {
    view = Flipped()
    view.wantsLayer = true
    plate.wantsLayer = true
    plate.layer?.cornerCurve = .continuous
    plate.layer?.masksToBounds = false
    view.addSubview(plate)
    badge.wantsLayer = true
    badge.layer?.zPosition = 10
    badge.layer?.cornerRadius = 11
    badge.layer?.borderWidth = 1.5
    badge.isHidden = true
    badgeIcon.image = NSImage(
      systemSymbolName: "checkmark", accessibilityDescription: nil
    )?.withSymbolConfiguration(.init(pointSize: 11, weight: .bold))
    badgeIcon.imageScaling = .scaleProportionallyDown
    badgeIcon.frame = NSRect(x: 4, y: 4, width: 14, height: 14)
    badgeIcon.setAccessibilityElement(false)
    badge.addSubview(badgeIcon)
    plate.addSubview(badge)
    countBadge.wantsLayer = true
    countBadge.layer?.zPosition = 10
    countBadge.layer?.cornerRadius = 12
    countBadge.layer?.backgroundColor = NSColor.systemBlue.cgColor
    countBadge.layer?.borderColor = NSColor.white.cgColor
    countBadge.layer?.borderWidth = 1.5
    countBadge.isHidden = true
    countLabel.textColor = .white
    countLabel.alignment = .center
    countLabel.font = .systemFont(ofSize: 12, weight: .bold)
    countLabel.isSelectable = false
    countBadge.addSubview(countLabel)
    plate.addSubview(countBadge)
    caption.textColor = .white
    caption.alignment = .center
    caption.lineBreakMode = .byTruncatingTail
    caption.maximumNumberOfLines = 1
    caption.isSelectable = false
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
    shadow.shadowOffset = NSSize(width: 0, height: -1)
    shadow.shadowBlurRadius = 2
    caption.shadow = shadow
    view.addSubview(caption)
  }
  override func prepareForReuse() {
    super.prepareForReuse()
    identity = ""
    isFolderItem = false
    badgeVisible = false
    isChecked = false
    isJiggling = false
    view.layer?.removeAllAnimations()
    plate.layer?.removeAllAnimations()
    plate.alphaValue = 1
    badge.isHidden = true
    countBadge.isHidden = true
    for extra in stackLayers { extra.removeFromSuperview() }
    stackLayers.removeAll()
    for image in images { image.image = nil }
  }
  func configure(
    _ item: Item?, grid: Grid, size: NSSize, highlighted: Bool = false,
    stackExtras: [String] = [], stackCount: Int = 0
  ) {
    _ = view
    view.setFrameSize(size)
    let side = grid.side
    let box = grid.iconBox(in: NSRect(origin: .zero, size: size))
    identity = item?.id ?? ""
    let folder = item?.isFolder == true
    isFolderItem = folder
    plate.frame = folder ? box.insetBy(dx: side * 0.09, dy: side * 0.09) : box
    plate.clipsToBounds = false
    plate.layer?.masksToBounds = false
    plate.layer?.cornerRadius =
      (folder || highlighted || item == nil) ? plate.bounds.width * 0.225 : 0
    let alpha: CGFloat = highlighted ? 0.4 : (folder ? 0.24 : (item == nil ? 0.11 : 0))
    plate.layer?.backgroundColor = NSColor.white.withAlphaComponent(alpha).cgColor
    plate.layer?.borderWidth = folder ? 0.5 : 0
    plate.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
    for extra in stackLayers { extra.removeFromSuperview() }
    stackLayers.removeAll()
    if stackCount >= 2 {
      for (idx, extraID) in stackExtras.prefix(2).enumerated().reversed() {
        guard let entry = grid.owner.entries[extraID] else { continue }
        let iv = NSImageView()
        iv.wantsLayer = true
        iv.imageScaling = .scaleProportionallyUpOrDown
        iv.setAccessibilityElement(false)
        let dx: CGFloat = idx == 0 ? 7 : -6
        let dy: CGFloat = idx == 0 ? -5 : -3
        let angle: CGFloat = idx == 0 ? 0.09 : -0.07
        iv.frame = box.offsetBy(dx: dx, dy: dy)
        iv.image = grid.icons.get(entry, size: side, scale: grid.scale).map {
          NSImage(cgImage: $0, size: iv.bounds.size)
        }
        iv.alphaValue = idx == 0 ? 0.88 : 0.72
        iv.layer?.transform = Self.centeredRotation(angle, in: box.size)
        view.addSubview(iv, positioned: .below, relativeTo: plate)
        stackLayers.append(iv)
      }
    }
    let ids = Array((item?.apps ?? []).prefix(9))
    while images.count < ids.count {
      let image = NSImageView()
      image.wantsLayer = true
      image.layer?.zPosition = 1
      image.imageScaling = .scaleProportionallyUpOrDown
      image.setAccessibilityElement(false)
      plate.addSubview(image, positioned: .below, relativeTo: badge)
      images.append(image)
    }
    let s = folder ? floor(plate.bounds.width * 0.25) : side
    let gap = folder ? floor(plate.bounds.width * 0.04) : 0
    for (i, image) in images.enumerated() {
      guard i < ids.count, let entry = grid.owner.entries[ids[i]] else {
        image.image = nil
        image.isHidden = true
        continue
      }
      image.isHidden = false
      let margin = folder ? (plate.bounds.width - 3 * s - 2 * gap) / 2 : 0
      image.frame = NSRect(
        x: round(margin + CGFloat(i % 3) * (s + gap)),
        y: round(margin + CGFloat(i / 3) * (s + gap)), width: s, height: s)
      image.image = grid.icons.get(entry, size: s, scale: grid.scale).map {
        NSImage(cgImage: $0, size: image.bounds.size)
      }
    }
    badge.frame = NSRect(x: 2, y: 2, width: 22, height: 22)
    if stackCount >= 2 {
      let text = "\(stackCount)"
      let w = max(24, CGFloat(text.count) * 9 + 12)
      countBadge.frame = NSRect(x: plate.bounds.width - w - 2, y: 2, width: w, height: 24)
      countLabel.frame = NSRect(x: 0, y: 4, width: w, height: 16)
      countLabel.stringValue = text
      countBadge.isHidden = false
    } else {
      countBadge.isHidden = true
    }
    caption.frame = NSRect(x: 6, y: box.maxY + 4, width: max(1, size.width - 12), height: 18)
    caption.font = .systemFont(ofSize: min(13, max(10.5, floor(size.width / 13))), weight: .regular)
    caption.stringValue = stackCount >= 2 ? "" : (item.map { grid.title($0) } ?? "")
    view.setAccessibilityLabel(caption.stringValue)
    if stackCount > 0 {
      updateSelection(showBadge: false, checked: false, jiggle: false, dimmed: false)
    } else {
      let show = grid.selectionMode && item != nil && !folder
      let checked = !identity.isEmpty && grid.selectedIDs.contains(identity)
      let dimmed =
        grid.dragged != nil && grid.dragBatch.contains(identity) && identity != grid.dragged?.id
      updateSelection(
        showBadge: show, checked: checked,
        jiggle: show && grid.motion.enabled && grid.dragged == nil,
        dimmed: dimmed)
    }
  }
  func updateSelection(showBadge: Bool, checked: Bool, jiggle: Bool, dimmed: Bool) {
    badgeVisible = showBadge
    isChecked = checked
    isJiggling = jiggle
    badge.isHidden = !showBadge
    if showBadge {
      if checked {
        badge.layer?.backgroundColor = NSColor.systemBlue.cgColor
        badge.layer?.borderColor = NSColor.white.cgColor
        badgeIcon.contentTintColor = .white
        badgeIcon.alphaValue = 1
      } else {
        badge.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.45).cgColor
        badge.layer?.borderColor = NSColor.white.withAlphaComponent(0.88).cgColor
        badgeIcon.contentTintColor = NSColor.white.withAlphaComponent(0.72)
        badgeIcon.alphaValue = 0.75
      }
    }
    plate.alphaValue = dimmed ? 0.52 : 1
    if jiggle {
      if plate.layer?.animation(forKey: "jiggle") == nil {
        let anim = CAKeyframeAnimation(keyPath: "transform")
        let angle: CGFloat = 0.032
        let size = plate.bounds.size
        anim.values = [
          NSValue(caTransform3D: Self.centeredRotation(-angle, in: size)),
          NSValue(caTransform3D: Self.centeredRotation(angle, in: size)),
        ]
        anim.duration = 0.13
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.timeOffset = Double(abs(identity.hashValue) % 100) / 380.0
        plate.layer?.add(anim, forKey: "jiggle")
      }
    } else {
      plate.layer?.removeAnimation(forKey: "jiggle")
    }
  }
}

final class SectionCell: NSCollectionViewItem {
  static let reuse = NSUserInterfaceItemIdentifier("LatticeHeading")
  let letter = NSTextField(labelWithString: "")
  let rule = NSBox()
  override func loadView() {
    view = Flipped()
    letter.textColor = .white
    letter.font = .systemFont(ofSize: 22, weight: .medium)
    letter.frame = NSRect(x: 12, y: 3, width: 36, height: 30)
    view.addSubview(letter)
    rule.boxType = .separator
    view.addSubview(rule)
  }
  func configure(_ text: String, width: CGFloat) {
    _ = view
    letter.stringValue = text
    rule.frame = NSRect(x: 48, y: 17, width: width - 56, height: 1)
  }
}

extension Grid: NSCollectionViewDataSource {
  func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int)
    -> Int
  { displayItems.count + (vertical ? headers.count : 0) }
  func collectionView(
    _ collectionView: NSCollectionView, itemForRepresentedObjectAt path: IndexPath
  ) -> NSCollectionViewItem {
    let i = path.item
    if i >= displayItems.count {
      let header =
        collectionView.makeItem(withIdentifier: SectionCell.reuse, for: path) as! SectionCell
      header.configure(headers[i - displayItems.count].letter, width: area.width)
      return header
    }
    let tile = collectionView.makeItem(withIdentifier: AppCell.reuse, for: path) as! AppCell
    tile.configure(
      displayItems[i], grid: self, size: geometry.frames[i].size,
      highlighted: drop == .create(i) || drop == .join(i))
    return tile
  }
  func installCollection() {
    scrollView.grid = self
    collection.grid = self
    scrollView.drawsBackground = false
    scrollView.borderType = .noBorder
    scrollView.wantsLayer = true
    scrollView.automaticallyAdjustsContentInsets = false
    scrollView.horizontalScrollElasticity = .none
    collection.backgroundColors = [.clear]
    collection.isSelectable = false
    collection.collectionViewLayout = geometry
    collection.register(AppCell.self, forItemWithIdentifier: AppCell.reuse)
    collection.register(SectionCell.self, forItemWithIdentifier: SectionCell.reuse)
    collection.dataSource = self
    scrollView.documentView = collection
    collection.autoresizingMask = []
    scrollView.contentView.postsBoundsChangedNotifications = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(didScroll), name: NSView.boundsDidChangeNotification,
      object: scrollView.contentView)
    stage.addSubview(scrollView)
  }
  func refreshCollection() {
    refreshing = true
    let viewport = area.size
    scrollView.frame = area
    scrollView.verticalScrollElasticity = vertical ? .automatic : .none
    displayItems = list.map(Optional.some)
    if let dragged {
      if case .insert(let i) = drop {
        let pageEnd = min((page + 1) * capacity, list.count)
        let targetSlot =
          (!dragBatch.isEmpty && folder == nil && i >= pageEnd) ? pageEnd : min(i, list.count)
        displayItems.insert(nil, at: targetSlot)
        if let old = displayItems.firstIndex(where: { $0?.id == dragged.id }) {
          displayItems.remove(at: old)
        }
      } else if let old = list.firstIndex(where: { $0.id == dragged.id }) {
        displayItems[old] = nil
      }
    }
    if vertical {
      geometry.frames =
        tiles.map { $0.offsetBy(dx: -area.minX, dy: -area.minY) }
        + headers.map { NSRect(x: 0, y: $0.y - area.minY, width: viewport.width, height: 40) }
      geometry.extent = NSSize(width: viewport.width, height: viewport.height + scrollLimit)
    } else {
      geometry.frames = displayItems.indices.map { i in
        let slot = i % capacity
        return NSRect(
          x: CGFloat(i / capacity) * viewport.width + CGFloat(slot % cols) * w,
          y: CGFloat(slot / cols) * h, width: w, height: h)
      }
      geometry.extent = NSSize(width: viewport.width * CGFloat(count), height: viewport.height)
    }
    geometry.invalidateLayout()
    collection.setFrameSize(geometry.extent)
    collection.reloadData()
    collection.layoutSubtreeIfNeeded()
    scrollView.layoutSubtreeIfNeeded()
    syncScroll()
    updateScrollMask()
    refreshing = false
  }
  func updateScrollMask() {
    guard vertical, scrollView.bounds.height > 80 else {
      scrollView.layer?.mask = nil
      return
    }
    let height = scrollView.bounds.height
    let topFade = min(1, max(0, scrollY / 24))
    let bottomFade = min(1, max(0, (scrollLimit - scrollY) / 24))
    let topStop = Double(min(0.08, 26 / height))
    let bottomStop = Double(max(0.9, 1 - 48 / height))
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    scrollMask.frame = scrollView.bounds
    scrollMask.startPoint = CGPoint(x: 0.5, y: 0)
    scrollMask.endPoint = CGPoint(x: 0.5, y: 1)
    scrollMask.colors = [
      NSColor.black.withAlphaComponent(1 - topFade).cgColor,
      NSColor.black.cgColor,
      NSColor.black.cgColor,
      NSColor.black.withAlphaComponent(1 - bottomFade).cgColor,
    ]
    scrollMask.locations = [
      0, NSNumber(value: topStop), NSNumber(value: bottomStop), 1,
    ]
    if scrollView.layer?.mask !== scrollMask { scrollView.layer?.mask = scrollMask }
    CATransaction.commit()
  }
  func syncScroll() {
    let point =
      vertical ? NSPoint(x: 0, y: scrollY) : NSPoint(x: CGFloat(page) * area.width - offset, y: 0)
    scrollView.contentView.scroll(to: point)
    scrollView.reflectScrolledClipView(scrollView.contentView)
  }
  @objc func didScroll() {
    guard vertical, !refreshing else { return }
    scrollY = min(scrollLimit, max(0, scrollView.contentView.bounds.minY))
    updateScrollMask()
  }
}
