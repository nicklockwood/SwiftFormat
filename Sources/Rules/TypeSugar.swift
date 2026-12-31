//
//  TypeSugar.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 2/2/19.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Replace Array<T>, Dictionary<T, U> and Optional<T> with [T], [T: U] and T?
    static let typeSugar = FormatRule(
        help: "Prefer shorthand syntax for Arrays, Dictionaries and Optionals.",
        options: ["short-optionals"]
    ) { formatter in
        // Reuse the declaration while checking optionals in the same type body.
        var enclosingType: TypeDeclaration?
        formatter.forEach(.startOfScope("<")) { i, _ in
            if let type = enclosingType, i > type.range.upperBound {
                enclosingType = nil
            }
            guard let typeIndex = formatter.index(of: .nonSpaceOrLinebreak, before: i),
                  case let .identifier(identifier) = formatter.tokens[typeIndex],
                  let endIndex = formatter.index(of: .endOfScope(">"), after: i),
                  let typeStart = formatter.index(of: .nonSpaceOrLinebreak, in: i + 1 ..< endIndex),
                  var typeEnd = formatter.lastIndex(of: .nonSpaceOrLinebreak, in: i + 1 ..< endIndex),
                  let lastToken = formatter.lastIndex(of: .nonSpaceOrCommentOrLinebreak, in: i + 1 ..< endIndex)
            else {
                return
            }
            let dotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex, if: {
                $0.isOperator(".")
            })
            if let dotIndex, formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: dotIndex, if: {
                ![.identifier("self"), .identifier("Type")].contains($0)
            }) != nil, identifier != "Optional" {
                return
            }
            // Preserve nested types that share a name with a standard library type, like `Foo.Optional<Bar>`
            // or `Foo::Optional<Bar>`
            if let dotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: typeIndex, if: {
                $0.isOperator(".") || $0.isOperator("::")
            }), formatter.last(.nonSpaceOrCommentOrLinebreak, before: dotIndex) != .identifier("Swift") {
                return
            }
            // Workaround for https://bugs.swift.org/browse/SR-12856
            if formatter.last(.nonSpaceOrCommentOrLinebreak, before: typeIndex) != .delimiter(":") ||
                formatter.currentScope(at: i) == .startOfScope("[")
            {
                var startIndex = i
                if formatter.tokens[typeIndex] == .identifier("Dictionary") {
                    startIndex = formatter.index(of: .delimiter(","), in: i + 1 ..< endIndex) ?? startIndex
                }
                if let parenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex, if: {
                    $0 == .startOfScope("(")
                }), let underscoreIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: parenIndex, if: {
                    $0 == .identifier("_")
                }), formatter.next(.nonSpaceOrCommentOrLinebreak, after: underscoreIndex)?.isIdentifier == true {
                    return
                }
            }
            if let prevToken = formatter.last(.nonSpaceOrCommentOrLinebreak, before: typeIndex) {
                switch prevToken {
                case .keyword("struct"), .keyword("class"), .keyword("actor"),
                     .keyword("enum"), .keyword("protocol"), .keyword("typealias"):
                    return
                default:
                    break
                }
            }

            // The shorthand can't end with a trailing comma, or with a line comment that would hide its `]` or `?`
            let hasTrailingComma = formatter.tokens[lastToken] == .delimiter(",")
            let lastTypeToken = hasTrailingComma ? formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: lastToken) : lastToken
            guard let lastTypeToken, lastTypeToken > i,
                  !formatter.tokens[lastTypeToken ..< endIndex].contains(.startOfScope("//")),
                  !hasTrailingComma || !formatter.tokens[lastToken ..< endIndex].contains(where: \.isComment)
            else {
                return
            }
            if hasTrailingComma, let index = formatter.index(of: .nonSpaceOrLinebreak, before: lastToken) {
                typeEnd = index
            }

            switch formatter.tokens[typeIndex] {
            case .identifier("Array"):
                formatter.replaceTokens(in: typeIndex ... endIndex, with:
                    [.startOfScope("[")] + formatter.tokens[typeStart ... typeEnd] + [.endOfScope("]")])

            case .identifier("Dictionary"):
                guard let commaIndex = formatter.index(of: .delimiter(","), in: typeStart ..< typeEnd) else {
                    return
                }
                formatter.replaceToken(at: commaIndex, with: .delimiter(":"))
                formatter.replaceTokens(in: typeIndex ... endIndex, with:
                    [.startOfScope("[")] + formatter.tokens[typeStart ... typeEnd] + [.endOfScope("]")])

            case .identifier("Optional"):
                switch formatter.options.shortOptionals {
                case .always:
                    break
                case .preserveStructInits, .exceptPropertiesDeprecated:
                    let declarations = enclosingType.map { [$0] }
                    if let type = formatter.parseEnclosingType(containing: i, declarations: declarations) {
                        enclosingType = type
                        if type.keyword == "struct",
                           !type.body.contains(where: { $0.keyword == "init" }),
                           let property = type.body.declaration(containing: i),
                           property.keyword == "var",
                           property.isStoredInstanceProperty,
                           property.parsePropertyDeclaration()?.value == nil
                        {
                            return
                        }
                    }
                }

                if formatter.lastSignificantKeyword(at: i) == "case" ||
                    formatter.last(.endOfScope, before: i) == .endOfScope("case") ||
                    (dotIndex != nil && formatter.isInSwitchCasePattern(at: i))
                {
                    // https://bugs.swift.org/browse/SR-13838
                    return
                }
                var typeTokens = formatter.tokens[typeStart ... typeEnd]
                if [.operator("&", .infix), .operator("->", .infix)].contains(where: typeTokens.contains) ||
                    (formatter.options.swiftVersion < "6.4" &&
                        [.identifier("some"), .identifier("any")].contains(where: typeTokens.contains))
                {
                    typeTokens.insert(.startOfScope("("), at: typeTokens.startIndex)
                    typeTokens.append(.endOfScope(")"))
                }
                typeTokens.append(.operator("?", .postfix))
                formatter.replaceTokens(in: typeIndex ... endIndex, with: typeTokens)

            default:
                return
            }

            // Drop leading Swift. namespace or Swift:: module selector
            if let dotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: typeIndex, if: {
                $0.isOperator(".") || $0.isOperator("::")
            }), let swiftTokenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex, if: {
                $0 == .identifier("Swift")
            }) {
                formatter.removeTokens(in: swiftTokenIndex ..< typeIndex)
            }
        }
    } examples: {
        """
        ```diff
        - var foo: Optional<String>
        + var foo: String?
        ```

        ```diff
        - var foo: Array<String>
        + var foo: [String]
        ```

        ```diff
        - var foo: Dictionary<String, Int>
        + var foo: [String: Int]
        ```

        By default, preserves `Optional` types that affect a struct's synthesized memberwise initializer:

        ```swift
        struct Foo {
            var bar: Optional<String>
        }
        ```

        With `var bar: Optional<String>`, `Foo`'s initializer is `init(bar: String?)`. If updated to `var bar String?`, `Foo`'s initializer would become `init(bar: String? = nil)`, which may be unexpected.
        """
    }
}
