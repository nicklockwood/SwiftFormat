//
//  RedundantInit.swift
//  SwiftFormat
//
//  Created by Alejandro Martínez on 6/19/17.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Strip redundant `.init` from type instantiations
    static let redundantInit = FormatRule(
        help: "Remove explicit `init` if not required.",
        orderAfter: [.propertyTypes]
    ) { formatter in
        formatter.forEach(.identifier("init")) { initIndex, _ in
            guard let dotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: initIndex, if: {
                      $0.isOperator(".")
                  }),
                  let openParenOrOpenBraceIndex = formatter.index(of: .nonSpaceOrLinebreak, after: initIndex, if: {
                      $0 == .startOfScope("(") || $0 == .startOfScope("{")
                  }),
                  let closeParenOrCloseBraceIndex = formatter.endOfScope(at: openParenOrOpenBraceIndex),
                  formatter.last(.nonSpaceOrCommentOrLinebreak, before: closeParenOrCloseBraceIndex) != .delimiter(":"),
                  let prevIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex),
                  let prevToken = formatter.token(at: prevIndex),
                  formatter.isValidEndOfType(at: prevIndex),
                  // Find and parse the type that comes before the .init call
                  let startOfTypeIndex = (formatter.startOfPossibleType(before: dotIndex) ..< dotIndex).first(where: { typeIndex in
                      guard let type = formatter.parseType(at: typeIndex) else { return false }
                      return (formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: type.range.upperBound) == dotIndex
                          // Since `Foo.init` is potentially a valid type, the `.init` may be parsed as part of the type name
                          || type.range.upperBound == initIndex)
                          // If this is actually a method call like `type(of: foo).init()`, the token before the "type"
                          // (which in this case looks like a tuple) will be an identifier.
                          && !(formatter.last(.nonSpaceOrComment, before: typeIndex)?.isIdentifier ?? false)
                  }),
                  let type = formatter.parseType(at: startOfTypeIndex),
                  // Filter out values that start with a lowercase letter.
                  // This covers edge cases like `super.init()`, where the `init` is not redundant.
                  let firstChar = type.string.components(separatedBy: ".").last?.first,
                  firstChar != "$",
                  String(firstChar).uppercased() == String(firstChar)
            else { return }

            let lineStart = formatter.startOfLine(at: prevIndex, excludingIndent: true)
            if [.startOfScope("#if"), .keyword("#elseif")].contains(formatter.tokens[lineStart]) {
                return
            }
            // In Swift < 6.4, trailing closure syntax is not allowed after array/dictionary
            // literals (e.g. `[String] { "foo" }`). This was fixed in SE-0508 for Swift 6.4+.
            if formatter.tokens[openParenOrOpenBraceIndex] == .startOfScope("{"),
               prevToken == .endOfScope("]"),
               formatter.options.swiftVersion < "6.4"
            {
                return
            }
            var j = dotIndex
            while let prevIndex = formatter.index(
                of: prevToken, before: j
            ) ?? formatter.index(
                of: .startOfScope, before: j
            ) {
                j = prevIndex
                if prevToken == formatter.tokens[prevIndex],
                   let prevPrevToken = formatter.last(
                       .nonSpaceOrCommentOrLinebreak, before: prevIndex
                   ), [.keyword("let"), .keyword("var")].contains(prevPrevToken)
                {
                    return
                }
            }

            // A function parameter can shadow the type with a metatype value,
            // like `func make<T>(for T: T.Type) -> T { T.init() }`
            if prevToken.isIdentifier, startOfTypeIndex == prevIndex,
               formatter.isFunctionParameter(named: prevToken.string, at: dotIndex)
            {
                return
            }

            if formatter.tokens[openParenOrOpenBraceIndex] == .startOfScope("(") {
                formatter.removeTokens(in: initIndex + 1 ..< openParenOrOpenBraceIndex)
            }

            let endOfTypeIndex = (startOfTypeIndex ..< dotIndex).last(where: {
                formatter.tokens[$0].isNonSpaceOrCommentOrLinebreak
            }) ?? startOfTypeIndex

            formatter.removeTokens(in: (endOfTypeIndex + 1) ... initIndex)
        }
    } examples: {
        """
        ```diff
        - String.init("text")
        + String("text")
        ```
        """
    }
}

extension Formatter {
    /// The earliest index that a type ending before the given index could start at, since types can't
    /// include the start of the enclosing scope, a separator, an assignment, or the end of a block.
    func startOfPossibleType(before index: Int) -> Int {
        let precedingIndex = self.index(before: index, where: { token in
            switch token {
            case .startOfScope, .delimiter, .operator("=", .infix),
                 .endOfScope("}"), .endOfScope("case"), .endOfScope("default"), .endOfScope("#endif"):
                return true
            default:
                return false
            }
        })
        return precedingIndex.map { $0 + 1 } ?? 0
    }

    /// Whether a parameter of a function enclosing the given index has the given internal name
    func isFunctionParameter(named name: String, at index: Int) -> Bool {
        var scopeIndex = index
        while let scopeStart = startOfScope(at: scopeIndex) {
            scopeIndex = scopeStart
            guard tokens[scopeStart] == .startOfScope("{"),
                  let keywordIndex = indexOfLastSignificantKeyword(at: scopeStart, excluding: ["where"]),
                  tokens[keywordIndex].isFunctionDeclarationKeyword,
                  let function = parseFunctionDeclaration(keywordIndex: keywordIndex),
                  function.bodyRange?.lowerBound == scopeStart
            else { continue }

            if function.arguments.contains(where: { $0.internalLabel == name }) {
                return true
            }
        }
        return false
    }
}
