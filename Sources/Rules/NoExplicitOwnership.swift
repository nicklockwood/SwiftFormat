//
//  NoExplicitOwnership.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 8/27/23.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let noExplicitOwnership = FormatRule(
        help: "Don't use explicit ownership modifiers (borrowing / consuming).",
        disabledByDefault: true
    ) { formatter in
        // Ownership modifiers can't be removed from noncopyable types
        let noncopyableTypes = formatter.noncopyableTypes()

        formatter.forEachToken { keywordIndex, token in
            guard [.identifier("borrowing"), .identifier("consuming")].contains(token),
                  let nextTokenIndex = formatter.index(of: .nonSpaceOrLinebreak, after: keywordIndex)
            else { return }

            // `consuming(...)` and `.consuming` are a declaration, a call or a member named `consuming`,
            // like `case consuming(Int)` or `.consuming(value)`, rather than an ownership modifier
            if formatter.token(at: keywordIndex + 1) == .startOfScope("(")
                || formatter.last(.nonSpaceOrCommentOrLinebreak, before: keywordIndex)?.isOperator(".") == true
            {
                return
            }

            // Use of `borrowing` and `consuming` as ownership modifiers
            // immediately precede a valid type, or the `func` keyword.
            // You could also simply use these names as a property,
            // like `let borrowing = foo` or `func myFunc(borrowing foo: Foo)`.
            // As a simple heuristic to detect the difference, attempt to parse the
            // following tokens as a type, and require that it doesn't start with lower-case letter.
            let isValidOwnershipModifier: Bool
            if formatter.tokens[nextTokenIndex] == .keyword("func") {
                // A `consuming` method of a noncopyable type can consume or mutate `self`
                if token == .identifier("consuming"),
                   formatter.enclosingTypeMayBeNoncopyable(at: keywordIndex, noncopyableTypes: noncopyableTypes)
                {
                    return
                }
                isValidOwnershipModifier = true
            }

            else if let type = formatter.parseType(at: nextTokenIndex),
                    type.string.first?.isLowercase == false
            {
                // A parameter of a noncopyable type must specify its ownership
                if formatter.isNoncopyableType(named: type.nominalTypeName, noncopyableTypes: noncopyableTypes) {
                    return
                }
                // `Optional<T>` is noncopyable when `T` is, like `T?`
                if type.nominalTypeName == "Optional",
                   let genericStart = formatter.index(of: .startOfScope("<"), after: nextTokenIndex),
                   genericStart < type.range.upperBound,
                   let wrappedIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: genericStart),
                   formatter.isNoncopyableType(
                       named: formatter.parseType(at: wrappedIndex)?.nominalTypeName,
                       noncopyableTypes: noncopyableTypes
                   )
                {
                    return
                }
                // `Self` is the enclosing type, which may be declared in another file
                if type.nominalTypeName == "Self",
                   formatter.enclosingTypeMayBeNoncopyable(at: keywordIndex, noncopyableTypes: noncopyableTypes)
                {
                    return
                }
                isValidOwnershipModifier = true
            }

            else {
                isValidOwnershipModifier = false
            }

            if isValidOwnershipModifier {
                formatter.removeTokens(in: keywordIndex ..< nextTokenIndex)
            }
        }
    } examples: {
        """
        ```diff
        - borrowing func foo(_ bar: consuming Bar) { ... }
        + func foo(_ bar: Bar) { ... }
        ```
        """
    }
}
