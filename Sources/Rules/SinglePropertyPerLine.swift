//
//  SinglePropertyPerLine.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 6/27/25.
//  Copyright © 2025 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let singlePropertyPerLine = FormatRule(
        help: "Use a separate let/var declaration on its own line for every property definition.",
        disabledByDefault: true,
        sharedOptions: ["linebreaks"]
    ) { formatter in
        formatter.forEachToken { i, token in
            guard ["let", "var"].contains(token.string) else { return }

            // Skip if this is part of a guard, if, or while statement
            if formatter.isConditionalStatement(at: i) {
                return
            }

            // Skip `async let` declarations
            if formatter.modifiersForDeclaration(at: i, contains: "async") {
                return
            }

            // If this property is within a parenthesis scope, this is probably
            // within a switch case like `case (let foo, bar):`.
            // In a generic parameter list, it's a value generic like `<let count: Int, Element>`.
            if let startOfScope = formatter.startOfScope(at: i),
               [.startOfScope("("), .startOfScope("<")].contains(formatter.tokens[startOfScope])
            {
                return
            }

            // Handle declarations that define multiple properties like `let foo, bar: Int`
            if let multiplePropertyDecl = formatter.parseMultiplePropertyDeclaration(at: i) {
                let startOfModifiers = formatter.startOfModifiers(at: i, includingAttributes: true)
                let endOfDeclaration = multiplePropertyDecl.range.upperBound
                guard formatter.isEnabled(at: startOfModifiers), formatter.isEnabled(at: endOfDeclaration) else {
                    return
                }

                // In `let a, b: Int, c, d: String`, each type applies to the bare names immediately before it.
                let hasComments = formatter.tokens[startOfModifiers ... endOfDeclaration].contains(where: \.isComment)
                var typeRanges = multiplePropertyDecl.properties.map(\.typeRange)
                var sharedTypeRange: ClosedRange<Int>?
                for (index, property) in multiplePropertyDecl.properties.enumerated().reversed() {
                    if property.valueRange != nil {
                        sharedTypeRange = nil
                    } else if let typeRange = property.typeRange {
                        sharedTypeRange = typeRange
                    } else {
                        guard !hasComments, let sharedTypeRange,
                              formatter.canSharePropertyType(endingAt: sharedTypeRange.upperBound)
                        else {
                            return
                        }
                        typeRanges[index] = sharedTypeRange
                    }
                }

                // Build replacement tokens for all declarations
                var allReplacementTokens: [Token] = []

                let modifierTokens = Array(formatter.tokens[startOfModifiers ..< i])
                let keywordToken = formatter.tokens[i]

                for (index, property) in multiplePropertyDecl.properties.enumerated() {
                    // Add newline and indentation before each declaration except the first
                    if index > 0 {
                        allReplacementTokens.append(.linebreak(formatter.options.linebreak, 1))

                        let indent = formatter.currentIndentForLine(at: i)
                        if !indent.isEmpty {
                            allReplacementTokens.append(.space(indent))
                        }
                    }

                    // Add modifiers and keyword
                    allReplacementTokens.append(contentsOf: modifierTokens)
                    allReplacementTokens.append(keywordToken)
                    allReplacementTokens.append(.space(" "))

                    // Add identifier
                    allReplacementTokens.append(.identifier(property.identifier))

                    // Add type annotation if available or shared
                    if let typeRange = typeRanges[index] {
                        allReplacementTokens.append(.delimiter(":"))
                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(contentsOf: formatter.tokens[typeRange])
                    }

                    // Add value assignment if available
                    if let valueRange = property.valueRange {
                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(.operator("=", .infix))
                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(contentsOf: formatter.tokens[valueRange])
                    }
                }

                // Keep the final token of the type or value in place so insertions stay inside the selected line range.
                formatter.replaceTokens(in: startOfModifiers ..< endOfDeclaration, with: allReplacementTokens.dropLast())
            }

            // Handle tuple destructing properties like `let (foo, bar) = (1, 2)
            if let tupleDecl = formatter.parseTuplePropertyDeclaration(at: i) {
                // If the tuple property has a non-tuple type value, preserve it
                if tupleDecl.type != nil, tupleDecl.type?.tupleTypes == nil {
                    return
                }

                // If the tuple property has a non-tuple RHS value, preserve it
                if tupleDecl.value != nil, tupleDecl.value?.tupleValueRanges == nil {
                    return
                }

                // The property should have at least either a value or a type
                if tupleDecl.value == nil, tupleDecl.type == nil {
                    return
                }

                // Each name needs its own value and type. A parenthesized expression
                // like `(flag ? (a, b) : (b, a))` parses as a single value.
                if let values = tupleDecl.value?.tupleValueRanges, values.count != tupleDecl.identifiers.count {
                    return
                }

                if let types = tupleDecl.type?.tupleTypes, types.count != tupleDecl.identifiers.count {
                    return
                }

                // All values are evaluated before any name is bound, so a value that
                // refers to an earlier name, like `a` in `let (a, b) = (b, a)`, would
                // read the new variable instead once the declaration is split.
                if let values = tupleDecl.value?.tupleValueRanges {
                    for (index, valueRange) in values.enumerated() {
                        let earlierNames = tupleDecl.identifiers[..<index].map(\.name)
                        if earlierNames.contains(where: { name in
                            valueRange.contains { formatter.isReference(to: name, at: $0) }
                        }) {
                            return
                        }
                    }
                }

                // Build replacement tokens for all declarations
                var allReplacementTokens: [Token] = []

                let startOfModifiers = formatter.startOfModifiers(at: i, includingAttributes: true)
                let modifierTokens = Array(formatter.tokens[startOfModifiers ..< i])
                let keywordToken = formatter.tokens[i]

                for (index, identifier) in tupleDecl.identifiers.enumerated() {
                    // Add newline and indentation before each declaration except the first
                    if index > 0 {
                        allReplacementTokens.append(.linebreak(formatter.options.linebreak, 1))

                        let indent = formatter.currentIndentForLine(at: i)
                        if !indent.isEmpty {
                            allReplacementTokens.append(.space(indent))
                        }
                    }

                    // Add modifiers and keyword
                    allReplacementTokens.append(contentsOf: modifierTokens)
                    allReplacementTokens.append(keywordToken)
                    allReplacementTokens.append(.space(" "))

                    // Add identifier
                    allReplacementTokens.append(.identifier(identifier.name))

                    // Add type annotation if available
                    if let types = tupleDecl.type?.tupleTypes, index < types.count {
                        allReplacementTokens.append(.delimiter(":"))
                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(.identifier(types[index].name))
                    }

                    // Add value assignment if available
                    if let value = tupleDecl.value?.tupleValueRanges, index < value.count {
                        let valueRange = value[index]
                        let valueTokens = Array(formatter.tokens[valueRange])

                        var cleanValueTokens = valueTokens
                        while cleanValueTokens.first?.isSpace == true {
                            cleanValueTokens.removeFirst()
                        }
                        while cleanValueTokens.last?.isSpace == true {
                            cleanValueTokens.removeLast()
                        }

                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(.operator("=", .infix))
                        allReplacementTokens.append(.space(" "))
                        allReplacementTokens.append(contentsOf: cleanValueTokens)
                    }
                }

                // Replace the entire tuple declaration with the new tokens
                formatter.replaceTokens(in: startOfModifiers ... tupleDecl.range.upperBound, with: allReplacementTokens)
            }
        }
    } examples: {
        """
        ```diff
        - let a, b, c: Int
        + let a: Int
        + let b: Int
        + let c: Int
        ```

        ```diff
        - public var foo = 10, bar = false
        + public var foo = 10
        + public var bar = false
        ```

        ```diff
        - var (foo, bar) = ("foo", "bar")
        + var foo = "foo"
        + var bar = "bar"
        ```

        ```diff
        - private let (foo, bar): (Int, Bool) = (10, false)
        + private let foo: Int = 10
        + private let bar: Bool = false
        ```

        ```diff
          // Preserved:
          let (foo, bar) = methodCallWithPossibleSideEffects()
        ```
        """
    }
}

extension Formatter {
    /// The type parser can stop early, e.g. after `Int?` in `Int?.Type`. Only copy a complete annotation.
    func canSharePropertyType(endingAt index: Int) -> Bool {
        guard let next = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index) else { return true }
        switch tokens[next] {
        case .delimiter(","), .delimiter(";"), .endOfScope("}"), .startOfScope("#if"), .endOfScope("#endif"):
            return true
        case .identifier, .keyword:
            // A function type can continue on the next line after an attribute or before its effects.
            return !onSameLine(index, next) && !isAttribute(at: index) && parseFunctionDeclarationEffectsClause(at: index) == nil
        default:
            return false
        }
    }
}
