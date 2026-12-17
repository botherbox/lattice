import AppKit
import CoreImage
import Engine

final class Grid: NSView {
  unowned let owner: Launcher
  let search = NSSearchField(), icons = Icons(), motion = Motion()
  let stage = Flipped()
  let scrollView = LauncherScroll(), collection = LauncherCollection(), geometry = LauncherLayout()
  let scrollMask = CAGradientLayer()
  let folderPlate = NSView(), folderButton = NSButton(), settingsButton = NSButton()
  let wallpaperLayer = CALayer()
  let message = NSTextField(labelWithString: "")
  var navigation: [NSButton] = []
  var preferences: NSPopover?
  var dismissedPopoverAt: CFTimeInterval = 0
  var closingPopoverProgrammatically = false
  var suppressClick = false
  var refreshing = false, displayItems: [Item?] = []
  var alphabetic = UserDefaults.standard.bool(forKey: "alphabetic")
  var vertical = false, scrollY: CGFloat = 0, scrollLimit: CGFloat = 0
  var headers: [(letter: String, y: CGFloat)] = [], tiles: [NSRect] = []
  var keys = [String: SearchKey]()
  var list: [Item] = [], page = 0, offset: CGFloat = 0, tick = 0, lastWheel: TimeInterval = 0
  var appearScale: CGFloat = 1
  var folderProgress: CGFloat = 0
  var optionDown = false
  var selectedIDs = Set<String>()
  var dragBatch: [String] = []
  nonisolated(unsafe) var flagsMonitor: Any?
  nonisolated(unsafe) var shortcutMonitor: Any?
  var folder: String?, folderOriginRect: NSRect?, closingFolder = false, rootPage = 0
  var pressed: Item?, dragged: Item?, start = NSPoint.zero, cursor = NSPoint.zero
  var drop: Drop?, edge = 0, edgeToken = 0
  var canSelect: Bool { !vertical && query.isEmpty }
  var selectionMode: Bool { canSelect && (optionDown || !selectedIDs.isEmpty) }
  let ghost = AppCell()
  let scale: CGFloat
  var safeBounds: NSRect
  static func safeBounds(for screen: NSScreen) -> NSRect {
    let f = screen.frame
    let v = screen.visibleFrame
    let top = max(0, screen.safeAreaInsets.top)
    let bottom = max(0, v.minY - f.minY)
    let left = max(0, v.minX - f.minX)
    let right = max(0, f.maxX - v.maxX)
    return NSRect(
      x: left, y: top, width: max(200, f.width - left - right),
      height: max(200, f.height - top - bottom)
    ).integral
  }
  var cols: Int {
    folder == nil ? max(4, min(12, UserDefaults.standard.integer(forKey: "cols"))) : 5
  }
  var rows: Int {
    folder == nil ? max(3, min(8, UserDefaults.standard.integer(forKey: "rows"))) : 3
  }
  var capacity: Int { rows * cols }
  var count: Int { max(1, (list.count + capacity - 1) / capacity) }
  var pagedArea: NSRect {
    (folder == nil
      ? NSRect(
        x: safeBounds.minX + safeBounds.width * 0.06, y: safeBounds.minY + 58,
        width: safeBounds.width * 0.88, height: max(200, safeBounds.height - 102))
      : folderFrame.insetBy(dx: 24, dy: 52)).integral
  }
  var area: NSRect {
    guard vertical else { return pagedArea }
    let top = (search.frame.maxY + 14).rounded()
    return NSRect(
      x: pagedArea.minX, y: top, width: pagedArea.width, height: max(200, safeBounds.maxY - top)
    )
    .integral
  }
  var w: CGFloat { pagedArea.width / CGFloat(cols) }
  var h: CGFloat { pagedArea.height / CGFloat(rows) }
  var side: CGFloat { floor(min(96, w * 0.56, h * 0.60, h - 38)) }
  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
  init(owner: Launcher, screen: NSScreen) {
    self.owner = owner
    scale = screen.backingScaleFactor
    safeBounds = Self.safeBounds(for: screen)
    super.init(frame: NSRect(origin: .zero, size: screen.frame.size))
    UserDefaults.standard.register(defaults: ["cols": 7, "rows": 5])
    appearance = NSAppearance(named: .darkAqua)
    wantsLayer = true
    installBackground(screen)
    stage.frame = bounds
    stage.wantsLayer = true
    addSubview(stage)
    folderPlate.wantsLayer = true
    folderPlate.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.46).cgColor
    folderPlate.layer?.cornerRadius = 34
    folderPlate.frame = folderFrame
    stage.addSubview(folderPlate)
    installCollection()
    setupSearch()
    installControls()
    flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
      MainActor.assumeIsolated {
        guard let self, self.window?.isVisible == true else { return }
        self.setOption(event.modifierFlags.contains(.option))
      }
      return event
    }
  }
  required init?(coder: NSCoder) { fatalError() }
  override func viewWillMove(toWindow newWindow: NSWindow?) {
    super.viewWillMove(toWindow: newWindow)
    if newWindow == nil {
      motion.stopAll()
      endShortcutRecording()
      if let monitor = flagsMonitor {
        NSEvent.removeMonitor(monitor)
        flagsMonitor = nil
      }
      NotificationCenter.default.removeObserver(self)
    }
  }
  deinit {
    NotificationCenter.default.removeObserver(self)
    if let monitor = shortcutMonitor { NSEvent.removeMonitor(monitor) }
    if let monitor = flagsMonitor { NSEvent.removeMonitor(monitor) }
  }
  func beginShortcutRecording(_ handler: @escaping @MainActor (NSEvent) -> Void) {
    endShortcutRecording()
    owner.hotKey.suspend()
    shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      MainActor.assumeIsolated {
        guard self != nil else { return }
        handler(event)
      }
      return nil
    }
  }
  func endShortcutRecording() {
    if let monitor = shortcutMonitor {
      NSEvent.removeMonitor(monitor)
      shortcutMonitor = nil
      owner.hotKey.resume()
    }
  }
  func setOption(_ down: Bool) {
    let effective = down && canSelect
    guard optionDown != effective else { return }
    let wasActive = selectionMode
    optionDown = effective
    if wasActive != selectionMode {
      updateSelectionAppearance()
    }
  }
  func clearSelection() {
    let changed = optionDown || !selectedIDs.isEmpty || !dragBatch.isEmpty
    optionDown = false
    selectedIDs.removeAll()
    dragBatch.removeAll()
    if changed { updateSelectionAppearance() }
  }
  func toggleSelection(_ id: String) {
    if selectedIDs.contains(id) {
      selectedIDs.remove(id)
    } else {
      selectedIDs.insert(id)
    }
    updateSelectionAppearance()
  }
  func updateSelectionAppearance() {
    let active = selectionMode
    let jiggleActive = active && motion.enabled && dragged == nil
    for case let cell as AppCell in collection.visibleItems() {
      let show = active && !cell.identity.isEmpty && !cell.isFolderItem
      let checked = show && selectedIDs.contains(cell.identity)
      let dimmed =
        dragged != nil && dragBatch.contains(cell.identity) && cell.identity != dragged?.id
      cell.updateSelection(
        showBadge: show, checked: checked, jiggle: show && jiggleActive, dimmed: dimmed)
    }
  }
  func updateSafeBounds(for screen: NSScreen) {
    guard folder == nil else { return }
    let next = Self.safeBounds(for: screen)
    guard next != safeBounds else { return }
    safeBounds = next
    updateChromeLayout()
  }
  private func installBackground(_ screen: NSScreen) {
    let gradient = CAGradientLayer()
    gradient.frame = bounds
    gradient.colors = [
      NSColor(srgbRed: 0.09, green: 0.21, blue: 0.28, alpha: 1).cgColor,
      NSColor(srgbRed: 0.08, green: 0.06, blue: 0.15, alpha: 1).cgColor,
    ]
    gradient.startPoint = .zero
    gradient.endPoint = CGPoint(x: 1, y: 1)
    layer?.addSublayer(gradient)
    wallpaperLayer.contentsGravity = .resizeAspectFill
    wallpaperLayer.frame = bounds
    wallpaperLayer.opacity = 0
    layer?.insertSublayer(wallpaperLayer, above: gradient)
    guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return }
    if let cached = owner.wallpaperCache {
      wallpaperLayer.contents = cached.image
      wallpaperLayer.opacity = 0.59
      if cached.url == url { return }
    }
    let hadImage = wallpaperLayer.contents != nil
    Task { [weak self, weak owner] in
      let image = await Task.detached { () -> CGImage? in
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let thumb = CGImageSourceCreateThumbnailAtIndex(
            source, 0,
            [
              kCGImageSourceCreateThumbnailFromImageAlways: true,
              kCGImageSourceThumbnailMaxPixelSize: 480,
            ] as CFDictionary)
        else { return nil }
        let ci = CIImage(cgImage: thumb)
        return CIContext(options: [.useSoftwareRenderer: true]).createCGImage(
          ci.clampedToExtent().applyingGaussianBlur(sigma: 12), from: ci.extent)
      }.value
      guard let image else { return }
      owner?.wallpaperCache = (url, image)
      guard let self else { return }
      if !hadImage {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 0.59
        fade.duration = 0.18
        self.wallpaperLayer.add(fade, forKey: "fade")
      }
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      self.wallpaperLayer.contents = image
      self.wallpaperLayer.opacity = 0.59
      CATransaction.commit()
    }
  }
  func reload() {
    list = results(owner.layout.visible(Set(owner.entries.keys)))
    if let id = folder {
      if let item = list.first(where: { $0.id == id }) {
        folderButton.title = title(item)
        list = item.apps.map(Item.app)
      } else {
        folder = nil
        page = rootPage
      }
    }
    vertical = alphabetic && folder == nil && query.isEmpty
    if !canSelect {
      optionDown = false
      selectedIDs.removeAll()
    }
    if vertical { arrangeLetters() }
    page = vertical ? 0 : max(0, min(count - 1, page))
    offset = 0
    tick += 1
    motion.cancel(.page)
    refreshCollection()
    refreshControls()
    owner.updatePresentation(folderOpen: folder != nil)
  }
  func go(_ value: Int, animated: Bool = true) {
    guard !vertical else { return }
    let next = max(0, min(count - 1, value))
    let delta = next - page
    let distance = offset + CGFloat(delta.signum()) * area.width
    page = next
    tick += 1
    settlePage(from: animated ? min(area.width, max(-area.width, distance)) : 0)
    updateIndex()
  }
  func cell(_ i: Int) -> NSRect {
    if vertical { return tiles[i].offsetBy(dx: 0, dy: -scrollY) }
    let slot = i % capacity
    return NSRect(
      x: area.minX + CGFloat(slot % cols) * w + CGFloat(i / capacity - page) * area.width + offset,
      y: area.minY + CGFloat(slot / cols) * h, width: w, height: h)
  }
  func box(_ i: Int) -> NSRect { iconBox(in: cell(i)) }
  func iconBox(in r: NSRect) -> NSRect {
    NSRect(x: round(r.midX - side / 2), y: round(r.midY - side / 2 - 12), width: side, height: side)
  }
  func hit(_ p: NSPoint) -> Int? {
    guard area.contains(p) else { return nil }
    return list.indices.first { box($0).insetBy(dx: -3, dy: -6).contains(p) }
  }
  func title(_ item: Item) -> String {
    if case .folder(_, let name, _) = item { return name }
    return owner.layout.names[item.id] ?? owner.entries[item.id]?.title ?? item.id
  }
  override func scrollWheel(with event: NSEvent) { scrollView.scrollWheel(with: event) }
  func pageWheel(_ event: NSEvent) {
    guard event.momentumPhase.isEmpty else { return }
    let d =
      abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
      ? event.scrollingDeltaX : event.scrollingDeltaY
    if !event.hasPreciseScrollingDeltas {
      if event.timestamp - lastWheel > 0.22 && d != 0 {
        go(page + (d < 0 ? 1 : -1))
        lastWheel = event.timestamp
      }
      return
    }
    motion.cancel(.page)
    offset = max(page == count - 1 ? 0 : -area.width, min(page == 0 ? 0 : area.width, offset + d))
    syncScroll()
    tick += 1
    let token = tick
    DispatchQueue.main.asyncAfter(deadline: .now() + (event.phase.contains(.ended) ? 0 : 0.14)) {
      [weak self] in
      guard let self, self.tick == token else { return }
      self.go(self.page + (abs(self.offset) > 60 ? (self.offset < 0 ? 1 : -1) : 0))
    }
  }
  override func keyDown(with e: NSEvent) {
    switch e.keyCode {
    case 53: escape()
    case 123, 126: navigate(-1)
    case 124, 125: navigate(1)
    default:
      window?.makeFirstResponder(search)
      search.currentEditor()?.keyDown(with: e)
    }
  }
  func point(_ e: NSEvent) -> NSPoint { convert(e.locationInWindow, from: nil) }
  override func mouseDown(with e: NSEvent) {
    guard !closingFolder else { return }
    if preferences?.isShown == true || CACurrentMediaTime() - dismissedPopoverAt < 0.25 {
      if preferences?.isShown == true { dismissSettings() }
      suppressClick = true
      pressed = nil
      return
    }
    suppressClick = false
    if canSelect { setOption(e.modifierFlags.contains(.option)) }
    resetDrag()
    start = point(e)
    pressed = hit(start).map { list[$0] }
  }
  override func mouseDragged(with e: NSEvent) {
    guard !closingFolder else { return }
    guard !suppressClick else { return }
    guard query.isEmpty && !vertical else { return }
    let p = point(e)
    if dragged == nil, let pressed, hypot(p.x - start.x, p.y - start.y) > 5 {
      beginDrag(pressed)
    }
    updateDrag(p)
  }
  override func mouseUp(with e: NSEvent) {
    guard !closingFolder else { return }
    if suppressClick || preferences?.isShown == true
      || CACurrentMediaTime() - dismissedPopoverAt < 0.25
    {
      if preferences?.isShown == true { dismissSettings() }
      suppressClick = false
      pressed = nil
      return
    }
    let p = point(e)
    if let dragged {
      updateDrag(p)
      finish(dragged)
      return
    }
    guard hypot(p.x - start.x, p.y - start.y) < 6 else { return }
    if selectionMode {
      if let i = hit(p), pressed?.id == list[i].id {
        if !list[i].isFolder { toggleSelection(list[i].id) }
      } else if pressed == nil {
        if !selectedIDs.isEmpty {
          selectedIDs.removeAll()
          updateSelectionAppearance()
        } else if !optionDown {
          back()
        }
      }
      return
    }
    if let i = hit(p), pressed?.id == list[i].id {
      openItem(list[i])
    } else if pressed == nil {
      back()
    }
  }
  override func rightMouseDown(with e: NSEvent) {
    guard !closingFolder else { return }
    if preferences?.isShown == true || CACurrentMediaTime() - dismissedPopoverAt < 0.25 {
      if preferences?.isShown == true { dismissSettings() }
      return
    }
    let p = point(e)
    if let i = hit(p) { menu(list[i].id, p) } else { showSettings() }
  }
}
