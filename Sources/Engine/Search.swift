import Foundation

public struct SearchKey: Sendable {
  private let fields: [String]
  private let bundle: String
  public static func fold(_ s: String) -> String {
    s.folding(
      options: [.diacriticInsensitive, .widthInsensitive, .caseInsensitive],
      locale: Locale(identifier: "en_US_POSIX")
    ).filter { !$0.isWhitespace }
  }
  public init(names: [String], id: String) {
    bundle = Self.fold(id)
    var tokens = Set<String>()
    for name in Set(names) where !name.isEmpty {
      tokens.insert(Self.fold(name))
      if name.unicodeScalars.contains(where: { (0x3400...0x9fff).contains($0.value) }),
        let latin = name.applyingTransform(.mandarinToLatin, reverse: false)
      {
        tokens.insert(Self.fold(latin))
        tokens.insert(
          Self.fold(String(latin.split(whereSeparator: { $0.isWhitespace }).compactMap(\.first))))
      }
    }
    fields = Array(tokens)
  }
  public func rank(_ query: String) -> Int? {
    if fields.contains(query) || bundle == query { return 0 }
    if fields.contains(where: { $0.hasPrefix(query) }) { return 1 }
    if fields.contains(where: { $0.contains(query) }) { return 2 }
    return bundle.contains(query) ? 3 : nil
  }
}
