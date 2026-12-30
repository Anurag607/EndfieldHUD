import Foundation

/// English-only presentation with compatible saved language identifiers.
enum SystemLanguages {
    struct Reading {
        let identifiers = ["en"]
        let language = AppLanguage.english
        let time: TimeInterval = 0
    }
    static let current = Reading()
    static func invalidate() {}
}

enum L10n {
    static var language: AppLanguage = .system

    static var resolvedLanguage: AppLanguage {
        resolve(language)
    }

    static var isChinese: Bool { false }
    static var isCJK: Bool { false }

    static func resolveLanguage(preferredLanguages: [String]) -> AppLanguage {
        .english
    }

    private static func resolve(_ selection: AppLanguage) -> AppLanguage {
        .english
    }

    static func text(_ english: Text, _ legacy: Text? = nil, language selection: AppLanguage? = nil) -> String {
        english.value
    }

    /// Join interface messages while preserving existing sentence punctuation.
    static func sentences(_ first: String, _ second: String?) -> String {
        guard let second, !second.isEmpty else { return first }
        let separator = [".", "!", "?", "…"].contains { first.hasSuffix($0) } ? " " : ". "
        return first + separator + second
    }

    /// Render each placeholder once. Inserted text is never rescanned or passed
    /// through a printf formatter, even if it contains braces or percent signs.
    static func render(_ template: String, arguments: [String]) -> String? {
        let matches = placeholderPattern.matches(in: template, range: NSRange(template.startIndex..., in: template))
        var result = "", position = template.startIndex
        var used = Set<Int>()
        for match in matches {
            guard let range = Range(match.range, in: template), let indexRange = Range(match.range(at: 1), in: template),
                  let index = Int(template[indexRange]), arguments.indices.contains(index) else { return nil }
            result += template[position..<range.lowerBound]
            result += arguments[index]
            used.insert(index)
            position = range.upperBound
        }
        guard used == Set(arguments.indices) else { return nil }
        result += template[position...]
        return result
    }

    private static let placeholderPattern = try! NSRegularExpression(pattern: #"\{([0-9]+)\}"#)

    struct Text: ExpressibleByStringLiteral, ExpressibleByStringInterpolation {
        let template: String
        let arguments: [String]
        let value: String

        /// For strings that are already materialized. Prefer literals/interpolation
        /// at call sites so the translation key remains independent of values.
        init(_ value: String) {
            self.template = value; self.arguments = []; self.value = value
        }

        init(stringLiteral value: String) { self.init(value) }
        init(stringInterpolation: StringInterpolation) {
            template = stringInterpolation.template
            arguments = stringInterpolation.arguments
            value = stringInterpolation.value
        }

        struct StringInterpolation: StringInterpolationProtocol {
            var template = ""
            var arguments: [String] = []
            var value = ""

            init(literalCapacity: Int, interpolationCount: Int) {
                template.reserveCapacity(literalCapacity)
                value.reserveCapacity(literalCapacity)
                arguments.reserveCapacity(interpolationCount)
            }
            mutating func appendLiteral(_ literal: String) {
                template += literal; value += literal
            }
            mutating func appendInterpolation<T>(_ argument: T) {
                let rendered = String(describing: argument)
                template += "{\(arguments.count)}"
                arguments.append(rendered)
                value += rendered
            }
        }
    }
}
