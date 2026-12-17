import AppKit
import QuartzCore

// A single display link drives active transitions and stops as soon as they settle.
@MainActor final class Motion: NSObject {
  enum Channel { case page, folder, window }
  enum Curve { case easeOut, brisk }
  private struct Step {
    let start: Double, duration: Double
    let curve: Curve
    let apply: (CGFloat) -> Void
  }
  private var steps: [Channel: Step] = [:]
  nonisolated(unsafe) private var link: CADisplayLink?
  var isRunning: Bool { link != nil }
  var enabled: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  func cancel(_ channel: Channel) {
    steps[channel] = nil
    if steps.isEmpty {
      link?.invalidate()
      link = nil
    }
  }
  func stopAll() {
    steps.removeAll()
    link?.invalidate()
    link = nil
  }
  deinit {
    link?.invalidate()
  }
  func run(
    _ channel: Channel, in view: Grid, duration: Double, curve: Curve = .easeOut,
    apply: @escaping (CGFloat) -> Void
  ) {
    cancel(channel)
    guard enabled, view.window?.isVisible == true else {
      apply(1)
      return
    }
    steps[channel] = Step(
      start: CACurrentMediaTime(), duration: duration, curve: curve, apply: apply)
    apply(0)
    if link == nil {
      link = view.displayLink(target: self, selector: #selector(frame))
      link?.add(to: .main, forMode: .common)
    }
    // Occluded and transparent windows may suspend their display link.
    DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.02) { [weak self] in self?.frame()
    }
  }
  private func sample(_ t: CGFloat, curve: Curve) -> CGFloat {
    switch curve {
    case .easeOut:
      return 1 - pow(1 - t, 3)
    case .brisk:
      return 1 - pow(1 - t, 2.3)
    }
  }
  @objc private func frame() {
    let now = CACurrentMediaTime()
    for (key, step) in steps {
      let t = enabled ? min(1, max(0, (now - step.start) / step.duration)) : 1
      if t >= 1 { steps[key] = nil }
      step.apply(sample(t, curve: step.curve))
    }
    if steps.isEmpty {
      link?.invalidate()
      link = nil
    }
  }
}

extension Grid {
  func centeredTransform(
    for layer: CALayer, scaleX: CGFloat, scaleY: CGFloat, around pivot: CGPoint? = nil,
    offset: CGPoint = .zero
  ) -> CATransform3D {
    guard
      abs(scaleX - 1) > 0.0001 || abs(scaleY - 1) > 0.0001 || abs(offset.x) > 0.1
        || abs(offset.y) > 0.1
    else {
      return CATransform3DIdentity
    }
    let center = pivot ?? CGPoint(x: safeBounds.midX, y: safeBounds.midY)
    let cx = center.x - layer.anchorPoint.x * layer.bounds.width
    let cy = center.y - layer.anchorPoint.y * layer.bounds.height
    var t = CATransform3DIdentity
    t = CATransform3DTranslate(t, cx + offset.x, cy + offset.y, 0)
    t = CATransform3DScale(t, scaleX, scaleY, 1)
    t = CATransform3DTranslate(t, -cx, -cy, 0)
    return t
  }
  func applyCenteredScale(
    _ scale: CGFloat, around pivot: CGPoint? = nil, offset: CGPoint = .zero, opacity: Float? = nil
  ) {
    applyCenteredScale(
      scaleX: scale, scaleY: scale, around: pivot, offset: offset, opacity: opacity)
  }
  func applyCenteredScale(
    scaleX: CGFloat, scaleY: CGFloat, around pivot: CGPoint? = nil, offset: CGPoint = .zero,
    opacity: Float? = nil
  ) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if let layer = stage.layer {
      layer.transform = centeredTransform(
        for: layer, scaleX: scaleX, scaleY: scaleY, around: pivot, offset: offset)
      if let opacity { layer.opacity = opacity }
    }
    CATransaction.commit()
  }
  func prepareAppear() {
    motion.cancel(.window)
    motion.cancel(.folder)
    appearScale = motion.enabled ? 1.06 : 1
    applyCenteredScale(appearScale, opacity: 1)
  }
  func resetAppearance() {
    motion.cancel(.window)
    motion.cancel(.folder)
    appearScale = 1
    folderProgress = 0
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    stage.layer?.transform = CATransform3DIdentity
    stage.layer?.opacity = 1
    CATransaction.commit()
  }
  func settlePage(from displacement: CGFloat) {
    motion.cancel(.page)
    offset = 0
    guard abs(displacement) > 0.5 else {
      syncScroll()
      return
    }
    motion.run(.page, in: self, duration: 0.24) { [weak self] t in
      guard let self else { return }
      self.offset = displacement * (1 - t)
      self.syncScroll()
    }
  }
  func applyFolderPose(progress p: CGFloat, from originRect: NSRect, opening: Bool) {
    let center = CGPoint(x: folderFrame.midX, y: folderFrame.midY)
    let origin = CGPoint(x: originRect.midX, y: originRect.midY)
    let dx = origin.x - center.x
    let dy = origin.y - center.y
    let sx0 = max(0.04, originRect.width / max(1, folderFrame.width))
    let sy0 = max(0.04, originRect.height / max(1, folderFrame.height))
    let scaleX = sx0 + (1 - sx0) * p
    let scaleY = sy0 + (1 - sy0) * p
    let offset = CGPoint(x: dx * (1 - p), y: dy * (1 - p))
    let opacity: Float =
      opening
      ? min(1, Float(0.45 + p * 2.2))
      : min(1, max(0, Float(p / 0.25)))
    applyCenteredScale(
      scaleX: scaleX, scaleY: scaleY, around: center, offset: offset, opacity: opacity)
  }
  func revealFolder(from originRect: NSRect) {
    guard motion.enabled else {
      folderProgress = 1
      resetAppearance()
      return
    }
    motion.run(.folder, in: self, duration: 0.20, curve: .brisk) { [weak self] p in
      guard let self else { return }
      self.folderProgress = p
      self.applyFolderPose(progress: p, from: originRect, opening: true)
    }
  }
  func collapseFolder(to originRect: NSRect, completion: @escaping () -> Void) {
    guard motion.enabled, window?.isVisible == true else {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      completion()
      resetAppearance()
      CATransaction.commit()
      return
    }
    closingFolder = true
    let startProgress = max(0.05, folderProgress > 0 ? folderProgress : 1)
    motion.run(.folder, in: self, duration: 0.18, curve: .brisk) { [weak self] t in
      guard let self else { return }
      let p = startProgress * (1 - t)
      self.folderProgress = p
      if t < 1 {
        self.applyFolderPose(progress: p, from: originRect, opening: false)
      } else {
        // Swap out the folder views while still invisible so the full-size folder never flashes.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.stage.layer?.opacity = 0
        self.closingFolder = false
        self.folderProgress = 0
        completion()
        CATransaction.commit()
      }
    }
  }
  func settleRootAfterFolder() {
    guard motion.enabled else {
      resetAppearance()
      return
    }
    motion.run(.folder, in: self, duration: 0.09, curve: .easeOut) { [weak self] t in
      guard let self else { return }
      self.applyCenteredScale(1, opacity: Float(0.25 + 0.75 * t))
    }
  }
  func appear(_ visible: Bool, completion: @escaping () -> Void = {}) {
    motion.cancel(.folder)
    let startAlpha = window?.alphaValue ?? (visible ? 0 : 1)
    let endAlpha: CGFloat = visible ? 1 : 0
    let startScale = motion.enabled ? appearScale : 1
    let endScale: CGFloat = motion.enabled ? (visible ? 1 : 1.06) : 1
    let duration = visible ? 0.20 : 0.15
    motion.run(.window, in: self, duration: duration) { [weak self] t in
      guard let self else { return }
      let alpha = startAlpha + (endAlpha - startAlpha) * t
      let scale = startScale + (endScale - startScale) * t
      self.window?.alphaValue = alpha
      self.appearScale = scale
      self.applyCenteredScale(scale, opacity: 1)
      if t == 1 { completion() }
    }
  }
}
