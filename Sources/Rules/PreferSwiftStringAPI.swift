//
//  PreferSwiftStringAPI.swift
//  SwiftFormat
//
//  Created by Sutheesh Sukumaran on 05/04/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Replace Objective-C bridged String methods with their Swift equivalents
    /// Disabled by default since `replacing(_:with:)` is only available in iOS 16+ / macOS 13+.
    static let preferSwiftStringAPI = FormatRule(
        help: "Replace Objective-C bridged String methods with Swift equivalents.",
        disabledByDefault: true
    ) { formatter in
        // replacing(_:with:) was introduced in Swift 5.7
        guard formatter.options.swiftVersion >= "5.7" else { return }

        let bindings = formatter.tokens.contains(.identifier("replacingOccurrences")) ? formatter.explicitBindingTypes() : [:]
        formatter.forEach(.identifier("replacingOccurrences")) { i, _ in
            // Must be a method call (preceded by a dot)
            guard let prevIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: i),
                  formatter.tokens[prevIndex] == .operator(".", .infix)
            else { return }

            // Must be followed immediately by a `(` argument list
            guard let openParenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: i),
                  formatter.tokens[openParenIndex] == .startOfScope("(")
            else { return }

            // Only transform the two-argument form: `replacingOccurrences(of:with:)`
            let args = formatter.parseFunctionCallArguments(startOfScope: openParenIndex)
            guard args.count == 2,
                  args[0].label == "of",
                  args[1].label == "with",
                  // `replacing("", with:)` inserts between every character,
                  // so preserving `replacingOccurrences(of: "", with:)` avoids changing behavior.
                  args[0].value != "\"\"",
                  let ofLabelIndex = args[0].labelIndex
            else { return }

            // `NSString` has no `replacing(_:with:)` method
            guard !formatter.memberCallReceiverIsNSString(endingAt: prevIndex, bindings: bindings) else { return }

            // Remove the `of:` label and any whitespace up to the value.
            // Since ofLabelIndex > i, this does not invalidate index i.
            let valueStart = args[0].valueRange.lowerBound
            formatter.removeTokens(in: ofLabelIndex ..< valueStart)

            // Rename `replacingOccurrences` → `replacing`
            formatter.replaceToken(at: i, with: .identifier("replacing"))
        }
    } examples: {
        """
        ```diff
        - str.replacingOccurrences(of: "foo", with: "bar")
        + str.replacing("foo", with: "bar")
        ```
        """
    }
}

extension Formatter {
    /// Whether the receiver of the member call at `dotIndex` is known to be an `NSString`: a cast like
    /// `(foo as NSString)`, an `NSString(...)` call, or a name declared in this file with that type.
    /// Any other receiver's type can't be determined from the tokens.
    func memberCallReceiverIsNSString(
        endingAt dotIndex: Int,
        bindings: [String: [ExplicitBindingType]]
    ) -> Bool {
        let nsStringTypes: Set = ["NSString", "NSMutableString"]

        // Look through optional chaining and force unwrapping
        guard let receiverIndex = index(before: dotIndex, where: {
            !$0.isSpaceOrCommentOrLinebreak && !$0.isUnwrapOperator
        }) else { return false }

        switch tokens[receiverIndex] {
        case .endOfScope(")"):
            guard let openParenIndex = startOfScope(at: receiverIndex) else { return false }
            // The type precedes the parens in `NSString(...)`, but ends them in `(foo as NSString)`
            let isFunctionCall = scopeType(at: openParenIndex) == .functionCall
            let typeToken = last(.nonSpaceOrCommentOrLinebreak, before: isFunctionCall ? openParenIndex : receiverIndex)
            return typeToken.map { nsStringTypes.contains($0.string) } ?? false

        case let .identifier(name):
            // A member like `foo.bar` can't be looked up by name alone
            guard last(.nonSpaceOrCommentOrLinebreak, before: receiverIndex)?.isOperator(".") != true else { return false }
            // Leaving the call unchanged is always safe, so any matching declaration in scope is enough
            return bindings[name, default: []].contains(where: {
                $0.scope?.range.contains(receiverIndex) != false && nsStringTypes.contains(baseTypeName(of: $0.type))
            })

        default:
            return false
        }
    }
}
