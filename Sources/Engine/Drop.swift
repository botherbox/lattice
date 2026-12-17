public enum Drop: Equatable {
  case insert(Int)
  case create(Int)
  case join(Int)
  // Coordinates relative to the target icon's top left, measured in icon widths.
  public static func resolve(x: Double, y: Double, index: Int, folder: Bool, canMerge: Bool) -> Drop
  {
    if canMerge && abs(x - 0.5) < 0.28 && abs(y - 0.5) < 0.28 {
      return folder ? .join(index) : .create(index)
    }
    return .insert(index + (x >= 0.5 ? 1 : 0))
  }
}
