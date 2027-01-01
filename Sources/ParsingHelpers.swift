//
//  ParsingHelpers.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 08/04/2019.
//  Copyright © 2019 Nick Lockwood. All rights reserved.
//

import Foundation

// MARK: - shared helper methods

public extension Formatter {
    /// The ranges of the arguments of availability attributes and conditions, like `@available(...)`
    internal func availabilityArgumentRanges(for availabilityKeywords: [Token] = [
        .keyword("@available"), .keyword("@backDeployed"), .keyword("@_backDeploy"),
        .keyword("@_originallyDefinedIn"), .keyword("@_spi_available"), .keyword("@_specialize"),
        .keyword("#available"), .keyword("#unavailable"),
    ]) -> [ClosedRange<Int>] {
        var ranges = [ClosedRange<Int>]()
        forEachToken(onlyWhereEnabled: false) { i, token in
            guard token == .startOfScope("("),
                  let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i),
                  availabilityKeywords.contains(tokens[prevIndex]),
                  let endOfScope = endOfScope(at: i)
            else { return }
            ranges.append(i ... endOfScope)
        }
        return ranges
    }

    /// Returns the index of the first token of the line containing the specified index
    func startOfLine(at index: Int, excludingIndent: Bool = false) -> Int {
        var index = min(index, tokens.count)
        while let token = token(at: index - 1) {
            if case .linebreak = token {
                break
            }
            index -= 1
        }
        if excludingIndent, case .space? = token(at: index) {
            return index + 1
        }
        return index
    }

    /// Returns the index of the linebreak token at the end of the line containing the specified index
    func endOfLine(at index: Int) -> Int {
        var index = index
        while let token = token(at: index) {
            if case .linebreak = token {
                break
            }
            index += 1
        }
        return index
    }

    /// Whether or not the index is on an `#if` or `#elseif` line, whose condition can't be wrapped
    func isInConditionalCompilationDirective(at index: Int) -> Bool {
        switch token(at: startOfLine(at: index, excludingIndent: true)) {
        case .startOfScope("#if")?, .keyword("#elseif")?:
            return true
        default:
            return false
        }
    }

    /// Whether or not the two indices represent tokens on the same line
    func onSameLine(_ lhs: Int, _ rhs: Int) -> Bool {
        startOfLine(at: lhs) == startOfLine(at: rhs)
    }

    /// Returns the current space at the start of the line containing the specified index
    func currentIndentForLine(at index: Int) -> String {
        if case let .space(string)? = token(at: startOfLine(at: index)) {
            return string
        }
        return ""
    }

    /// Returns the length (in characters) of the specified token
    func tokenLength(_ token: Token) -> Int {
        let tabWidth = options.tabWidth > 0 ? options.tabWidth : options.indent.count
        return token.columnWidth(tabWidth: tabWidth)
    }

    /// Returns the length (in characters) of the line at the specified index
    func lineLength(at index: Int) -> Int {
        lineLength(upTo: endOfLine(at: index))
    }

    /// Returns the length (in characters) up to (but not including) the specified token index
    func lineLength(upTo index: Int) -> Int {
        lineLength(from: startOfLine(at: index), upTo: index)
    }

    /// Returns the length (in characters) of the specified token range
    func lineLength(from start: Int, upTo end: Int) -> Int {
        if options.assetLiteralWidth == .actualWidth {
            return tokens[start ..< end].reduce(0) { total, token in
                total + tokenLength(token)
            }
        }
        var length = 0
        var index = start
        while index < end {
            let token = tokens[index]
            switch token {
            case .keyword("#colorLiteral"), .keyword("#imageLiteral"):
                guard let startIndex = self.index(of: .startOfScope("("), after: index),
                      let endIndex = endOfScope(at: startIndex)
                else {
                    fallthrough
                }
                length += 2 // visible length of asset literal in Xcode
                index = endIndex + 1
            default:
                length += tokenLength(token)
                index += 1
            }
        }
        return length
    }

    /// Returns white space made up of indent characters equivalent to the specified width
    func spaceEquivalentToWidth(_ width: Int) -> String {
        if !options.smartTabs, options.useTabs, options.tabWidth > 0 {
            let tabs = width / options.tabWidth
            let remainder = width % options.tabWidth
            return String(repeating: "\t", count: tabs) + String(repeating: " ", count: remainder)
        }
        return String(repeating: " ", count: width)
    }

    /// Returns white space made up of indent characters equvialent to the specified token range
    func spaceEquivalentToTokens(from start: Int, upTo end: Int) -> String {
        if !options.smartTabs, options.useTabs, options.tabWidth > 0 {
            return spaceEquivalentToWidth(lineLength(from: start, upTo: end))
        }
        var result = ""
        var index = start
        while index < end {
            let token = tokens[index]
            switch token {
            case let .space(string):
                result += string
            case .keyword("#colorLiteral"), .keyword("#imageLiteral"):
                guard let startIndex = self.index(of: .startOfScope("("), after: index),
                      let endIndex = endOfScope(at: startIndex)
                else {
                    fallthrough
                }
                let length = lineLength(from: index, upTo: endIndex + 1)
                result += String(repeating: " ", count: length)
                index = endIndex
            default:
                result += String(repeating: " ", count: tokenLength(token))
            }
            index += 1
        }
        return result
    }

    /// Returns the starting token for the containing scope at the specified index
    func currentScope(at index: Int) -> Token? {
        last(.startOfScope, before: index)
    }

    /// Returns the index of the starting token for the current scope
    func startOfScope(at index: Int) -> Int? {
        self.index(of: .startOfScope, before: index).flatMap {
            if [.startOfScope("//"), .startOfScope("#!")].contains(tokens[$0]),
               self.index(of: .linebreak, after: $0) ?? index < index
            {
                return nil
            }
            return $0
        }
    }

    /// Returns the index of the ending token for the current scope
    func endOfScope(at index: Int) -> Int? {
        // TODO: should this return the closing `}` for `switch { ...` instead of nested `case`?
        var startIndex: Int
        guard var startToken = token(at: index) else { return nil }
        if case .startOfScope = startToken {
            startIndex = index
        } else if let index = self.index(of: .startOfScope, before: index, if: {
            $0 != .startOfScope("//") && $0 != .startOfScope("#!")
        }) {
            startToken = tokens[index]
            startIndex = index
        } else {
            return nil
        }
        guard startToken == .startOfScope("{") else {
            var endIndex: Int? = startIndex
            while let i = endIndex, i < index || !tokens[i].isEndOfScope(startToken) {
                endIndex = self.index(after: i, where: {
                    $0.isEndOfScope(startToken) || $0 == .endOfScope("#endif")
                })
            }
            assert(endIndex ?? index >= index)
            return endIndex
        }
        return endOfBraceScope(at: startIndex)
    }

    /// Returns the index of the closing brace for the opening brace at the given index.
    /// Cached because these scopes can be very long, and are looked up by many different rules.
    private func endOfBraceScope(at openBraceIndex: Int) -> Int? {
        if derivedCaches.endOfBraceScopes.mutationCount != mutationCount {
            derivedCaches.endOfBraceScopes = (mutationCount, [:])
        } else if let endOfScope = derivedCaches.endOfBraceScopes.value[openBraceIndex] {
            return endOfScope
        }
        var endOfScope: Int?
        var startIndex = openBraceIndex
        var startToken = tokens[openBraceIndex]
        while let endIndex = index(after: startIndex, where: { $0.isEndOfScope(startToken) }) {
            // Each `case` of a switch statement closes the previous one
            startIndex = endIndex
            startToken = tokens[endIndex]
            if startToken == .endOfScope("}") {
                endOfScope = endIndex
                break
            }
        }
        derivedCaches.endOfBraceScopes.value[openBraceIndex] = .some(endOfScope)
        return endOfScope
    }

    /// Returns the end of the expression at the specified index, optionally stopping at any of the specified tokens
    func endOfExpression(at index: Int, upTo delimiters: [Token]) -> Int? {
        var index: Int? = index
        if token(at: index!)?.isEndOfScope == true {
            index = self.index(of: .nonSpaceOrLinebreak, after: index!)
        }
        var lastIndex = index
        var wasOperator = true
        while var i = index {
            let token = tokens[i]
            if delimiters.contains(token) {
                return lastIndex
            }
            switch token {
            case .operator(_, .infix):
                wasOperator = true
            case .operator(_, .prefix) where wasOperator, .operator(_, .postfix):
                break
            case .keyword("as"):
                wasOperator = true
                if self.token(at: i + 1)?.isUnwrapOperator == true {
                    i += 1
                }
            case .keyword where token.isMacro, .number, .identifier:
                guard wasOperator else {
                    return lastIndex
                }
                wasOperator = false
            case .startOfScope("<"),
                 .startOfScope where wasOperator,
                 .startOfScope("{") where isStartOfClosure(at: i),
                 .startOfScope("(") where isSubscriptOrFunctionCall(at: i) ||
                     last(.nonSpaceOrComment, before: i)?.isMacro == true,
                 .startOfScope("[") where isSubscriptOrFunctionCall(at: i):
                wasOperator = false
                guard let endIndex = endOfScope(at: i) else {
                    return nil
                }
                i = endIndex
            default:
                return lastIndex
            }
            lastIndex = i
            index = self.index(of: .nonSpaceOrCommentOrLinebreak, after: i)
        }
        return lastIndex
    }
}

enum ScopeType {
    case array
    case arrayType
    case captureList
    case dictionary
    case dictionaryType
    case functionCall
    case parameterList
    case `subscript`
    case tuple
    case tupleType
    case throwsType

    var isType: Bool {
        switch self {
        case .array, .captureList, .parameterList, .dictionary, .subscript, .functionCall, .tuple:
            return false
        case .arrayType, .dictionaryType, .tupleType:
            return true
        case .throwsType:
            return false // the body is a type, but the scope/parens aren't part of it
        }
    }
}

extension Formatter {
    /// Returns true if a token at this position is expected to be a type.
    /// Note: Doesn't actually look at the token to see if it plausibly *is* a type.
    func isTypePosition(at index: Int) -> Bool {
        guard let prevIndex = self.index(
            of: .nonSpaceOrCommentOrLinebreak,
            before: index
        ) else {
            return false
        }
        switch tokens[prevIndex] {
        case .operator("->", .infix), .startOfScope("<"),
             .keyword("is"), .keyword("as"):
            return true
        case .delimiter(":"), .delimiter(","):
            // Check for property declaration
            if let token = last(.keyword, before: index),
               [.keyword("let"), .keyword("var")].contains(token)
            {
                return true
            }
            // Check for function declaration
            if let scopeStart = startOfScope(at: index) {
                switch tokens[scopeStart] {
                case .startOfScope("("):
                    if last(.keyword, before: scopeStart) == .keyword("func") {
                        return true
                    }
                    fallthrough
                case .startOfScope("["):
                    return isInClosureArguments(at: scopeStart)
                default:
                    break
                }
            }
            fallthrough
        default:
            return scopeType(at: index)?.isType ?? false
        }
    }

    /// Returns the type of the containing scope at the specified index
    func scopeType(at index: Int) -> ScopeType? {
        guard let token = token(at: index) else {
            return nil
        }
        guard case .startOfScope = token else {
            guard let startIndex = self.index(of: .startOfScope, before: index) else {
                return nil
            }
            return scopeType(at: startIndex)
        }
        switch token {
        case .startOfScope("("):
            if last(.nonSpaceOrLinebreak, before: index) == .keyword("throws") {
                return .throwsType
            }
            fallthrough
        case .startOfScope("["):
            guard let endIndex = endOfScope(at: index) else {
                return nil
            }
            var isType = false
            if let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex, if: {
                   $0.isOperator(".")
               }),
               [.identifier("self"), .identifier("init")]
                   .contains(next(.nonSpaceOrCommentOrLinebreak, after: nextIndex))
            {
                isType = true
            } else if next(.nonSpaceOrComment, after: endIndex) == .startOfScope("(") {
                isType = true
            } else if var prevIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index) {
                if let attributeIndex = startOfAttribute(at: prevIndex) {
                    prevIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: attributeIndex) ?? prevIndex
                }
                let prevToken = tokens[prevIndex]
                switch prevToken {
                case .operator where prevToken.isUnwrapOperator:
                    if ![.keyword("as"), .keyword("try")].contains(last(.nonSpaceOrComment, before: prevIndex)) {
                        fallthrough
                    }
                    isType = true
                case .endOfScope where token.isStringDelimiter, .identifier, .endOfScope(")"), .endOfScope("]"):
                    if tokens[prevIndex + 1 ..< index].contains(where: \.isLinebreak) {
                        break
                    }
                    return token == .startOfScope("(") ? .functionCall : .subscript
                case .startOfScope("{") where isInClosureArguments(at: index):
                    return token == .startOfScope("(") ? .parameterList : .captureList
                case .delimiter(":"), .delimiter(","):
                    // Check for type declaration
                    if let scopeStart = self.index(of: .startOfScope, before: prevIndex) {
                        switch tokens[scopeStart] {
                        case .startOfScope("("):
                            if last(.keyword, before: scopeStart) == .keyword("func") {
                                isType = true
                                break
                            }
                            fallthrough
                        case .startOfScope("["):
                            guard let type = scopeType(at: scopeStart) else {
                                return nil
                            }
                            isType = type.isType
                        default:
                            break
                        }
                    }
                    if let token = last(.keyword, before: index),
                       [.keyword("let"), .keyword("var")].contains(token)
                    {
                        isType = true
                    }
                case .operator("->", _), .startOfScope("<"), .keyword("extension"):
                    isType = true
                case .startOfScope("["), .startOfScope("("):
                    guard let type = scopeType(at: prevIndex) else {
                        return nil
                    }
                    isType = type.isType
                case .operator("=", .infix):
                    isType = lastSignificantKeyword(at: prevIndex) == "typealias"
                default:
                    break
                }
            }
            if token == .startOfScope("(") {
                return isType ? .tupleType : .tuple
            } else if self.index(of: .delimiter(":"), after: index) != nil {
                return isType ? .dictionaryType : .dictionary
            } else {
                return isType ? .arrayType : .array
            }
        default:
            return nil
        }
    }

    /// Returns true if the token at specified index is a modifier
    func isModifier(at index: Int) -> Bool {
        guard let token = token(at: index), token.isModifierKeyword else {
            return false
        }

        if token == .keyword("class"),
           let nextToken = next(.nonSpaceOrCommentOrLinebreak, after: index)
        {
            return nextToken.isDeclarationTypeKeyword || nextToken.isModifierKeyword
        }

        // Async is only a valid modifier on local let/var declarations.
        if token == .identifier("async") {
            guard let nextDeclaration = self.index(after: index, where: \.isDeclarationTypeKeyword),
                  ["let", "var"].contains(tokens[nextDeclaration].string)
            else {
                return false
            }

            // If we're inside a type body, this cannot be an `async let` declaration.
            if let startOfScope = startOfScope(at: index),
               let keyword = lastSignificantKeyword(at: startOfScope, excluding: ["where"]),
               Token.swiftTypeKeywords.contains(keyword)
            {
                return false
            }
        }

        return true
    }

    /// Returns true if the paren at the specified index starts the argument of a modifier,
    /// like the `(set)` in `private(set)` or the `(unsafe)` in `nonisolated(unsafe)`
    func isStartOfModifierArgument(at index: Int) -> Bool {
        guard tokens[index] == .startOfScope("("),
              let prevIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              isModifier(at: prevIndex),
              let argumentIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              ["set", "safe", "unsafe", "nonsending"].contains(tokens[argumentIndex].string)
        else {
            return false
        }
        return next(.nonSpaceOrCommentOrLinebreak, after: argumentIndex) == .endOfScope(")")
    }

    /// Returns true if the modifiers list for the given declaration contain a
    /// modifier matching the specified predicate
    func modifiersForDeclaration(at index: Int, contains: (Int, String) -> Bool) -> Bool {
        var index = index
        while var prevIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index) {
            switch tokens[prevIndex] {
            case let token where isModifier(at: prevIndex) || token.isAttribute:
                if case .identifier = token,
                   let nextToken = last(.nonSpaceOrCommentOrLinebreak, before: prevIndex),
                   nextToken == .keyword("case") || nextToken == .keyword("var") || nextToken == .keyword("let")
                   || nextToken.isOperator(ofType: .infix) || nextToken.isOperator(ofType: .prefix)
                {
                    // Part of previous declaration, e.g. a property named `open` without a type annotation
                    return false
                }

                // Modifiers can be fully-qualified types like `@ArrayBuilder<String>`, macros like `@Foo(.bar)`,
                // or module-qualified attributes like `@SwiftUI::State`.
                // Use the full modifier name instead of just the first token.
                var modifierRange = prevIndex ... prevIndex
                if token.isAttribute, let endOfAttr = endOfAttribute(at: prevIndex), endOfAttr > prevIndex {
                    modifierRange = prevIndex ... endOfAttr
                } else if let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: prevIndex),
                          tokens[nextIndex] == .startOfScope("<") || tokens[nextIndex] == .startOfScope("("),
                          let endOfScope = endOfScope(at: nextIndex)
                {
                    modifierRange = prevIndex ... endOfScope
                }

                if contains(prevIndex, tokens[modifierRange].string) {
                    return true
                }
            case .endOfScope(")"):
                guard let startIndex = self.index(of: .startOfScope("("), before: prevIndex),
                      let identifierIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: startIndex)
                else {
                    return false
                }
                let identifierToken = tokens[identifierIndex]
                guard identifierToken.isAttribute
                    || _FormatRules.allModifiers.contains(identifierToken.string)
                    || identifierToken == .endOfScope(">")
                    || (identifierToken.isIdentifier && startOfAttribute(at: identifierIndex) != nil)
                else {
                    return false
                }
                if let prevToken = last(.nonSpaceOrCommentOrLinebreak, before: identifierIndex),
                   prevToken == .delimiter(",") || prevToken.isDeclarationTypeKeyword
                {
                    return false
                }
                prevIndex = startIndex
            case .endOfScope(">"):
                guard let startIndex = self.index(of: .startOfScope("<"), before: prevIndex),
                      let identifierIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: startIndex),
                      startOfAttribute(at: identifierIndex) != nil
                else {
                    return false
                }
                prevIndex = startIndex
            case .identifier:
                guard let startIndex = startOfAttribute(at: prevIndex),
                      let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex)
                else {
                    return false
                }
                prevIndex = nextIndex
            default:
                return false
            }
            index = prevIndex
        }
        return false
    }

    /// Returns true if the modifiers list for the given declaration contain the
    /// specified modifier, ignoring any arguments that the modifier may have.
    func modifiersForDeclaration(at index: Int, contains expectedModifier: String) -> Bool {
        modifiersForDeclaration(at: index, contains: { firstIndex, fullModifier in
            tokens[firstIndex].string == expectedModifier || fullModifier == expectedModifier
        })
    }

    /// Returns the index of the specified modifier for a given declaration, or
    /// nil if the type doesn't have that modifier
    func indexOfModifier(_ modifier: String, forDeclarationAt index: Int) -> Int? {
        var i: Int?
        return modifiersForDeclaration(at: index, contains: {
            i = $0
            return $1 == modifier
        }) ? i : nil
    }

    /// Returns the index of the first modifier in a list
    func startOfModifiers(at index: Int, includingAttributes: Bool) -> Int {
        var startIndex = index
        _ = modifiersForDeclaration(at: index, contains: { i, name in
            if !includingAttributes, name.isAttribute {
                return true
            }
            startIndex = i
            return false
        })
        return startIndex
    }

    /// Return true if token at specified index in a function in the given list
    func isSymbol(at i: Int, in names: Set<String>) -> Bool {
        // TODO: more sophisticated checks involving full signature, namespace, etc
        guard let name = token(at: i)?.unescaped() else {
            return false
        }
        return names.contains(name)
    }

    /// Gather declared variable names, starting at index after let/var keyword
    func processDeclaredVariables(at index: inout Int, names: inout Set<String>) {
        processDeclaredVariables(at: &index, names: &names, removeSelfKeyword: nil,
                                 onlyLocal: false, scopeAllowsImplicitSelfRebinding: false,
                                 selfRequired: options.selfRequired)
    }

    /// Returns true if token is inside the return type of a function or subscript
    func isInReturnType(at i: Int) -> Bool {
        startOfReturnType(at: i) != nil
    }

    /// Returns the index of the `->` operator for the current return type declaration if
    /// the specified index is in a return type declaration.
    func startOfReturnType(at i: Int) -> Int? {
        guard let startIndex = indexOfLastSignificantKeyword(
            at: i, excluding: ["throws", "rethrows"]
        ), ["func", "subscript"].contains(tokens[startIndex].string) else {
            return nil
        }

        let endIndex = index(of: .startOfScope("{"), after: i) ?? i

        return index(of: .operator("->", .infix), in: startIndex + 1 ..< endIndex)
    }

    /// Given the index of the `.` immediately before a member call (e.g. the `.` before
    /// `foo` in `receiver.foo(...)`), returns the index of the first token of the receiver
    /// expression the member is called on — the position where a prefix operator like `!`
    /// could be inserted to negate the whole expression.
    ///
    /// Walks backwards across member-access dots and balanced trailing scopes (subscripts, call
    /// parentheses, and generic argument clauses), stopping at the first token that bounds the
    /// expression (an infix operator, delimiter, keyword, or start of an enclosing scope).
    ///
    /// Returns `nil` when a prefix operator couldn't be placed safely:
    /// - optional chaining / force-unwrap in the receiver (`foo?.bar()`), since the result type
    ///   then differs (e.g. an `Optional`),
    /// - a leading-dot (implicit member) receiver (`.foo.bar()`), where a prefix operator would be
    ///   malformed,
    /// - a prefix operator immediately before the receiver (`-foo.bar()`), where inserting another
    ///   prefix operator would juxtapose unary operators.
    ///
    /// Pass `stoppingAtLeadingNegation: true` when the caller wants to *cancel* an existing prefix
    /// `!` rather than insert one (e.g. `!xs.filter { … }.isEmpty` → `xs.contains(where: …)`). A
    /// leading prefix `!` then bounds the receiver on the left (the returned index is the receiver
    /// root just after the `!`) instead of causing a `nil` bail; the caller can find the `!` itself
    /// with `index(of:.nonSpaceOrCommentOrLinebreak, before:)`.
    /// Whether the receiver of the member call whose dot is at `dotIndex` is reached through `lazy`,
    /// making it a lazy sequence rather than an eager collection.
    ///
    /// `lazy` need not be adjacent to the call in question — `xs.lazy.filter { ... }.map { ... }` is
    /// every bit as lazy as `xs.lazy.map { ... }` — so the receiver chain is checked as well. That
    /// walk gives up on a receiver it can't read to the end of, notably one using optional chaining,
    /// so a `false` result means "no `lazy` found", not "definitely eager".
    func memberCallReceiverIsLazy(endingAt dotIndex: Int) -> Bool {
        guard tokens[dotIndex] == .operator(".", .infix) else { return false }

        // Check the immediately preceding token first, and without consulting the receiver walk.
        // `.lazy` directly before the call is the shape a rule inserting it produces, so recognising
        // that shape unconditionally is what lets such a rule reach a fixed point — including on the
        // receivers the walk below refuses to read.
        if last(.nonSpaceOrCommentOrLinebreak, before: dotIndex) == .identifier("lazy") {
            return true
        }

        guard let startIndex = startOfMemberCallReceiver(endingAt: dotIndex) else { return false }
        return tokens[startIndex ... dotIndex].contains(.identifier("lazy"))
    }

    /// When inspecting a chain, look through postfix unwraps without trying to prefix the receiver.
    func startOfMemberCallReceiver(
        endingAt dotIndex: Int,
        stoppingAtLeadingNegation: Bool = false,
        inspectingChain: Bool = false
    ) -> Int? {
        var start = dotIndex
        var crossedUnwrap = false
        while let prev = index(of: .nonSpaceOrCommentOrLinebreak, before: start) {
            switch tokens[prev] {
            case .operator(".", _), .delimiter("."):
                // A leading-dot implicit member (`.foo`) has no value token to prefix.
                guard let beforeDot = index(of: .nonSpaceOrCommentOrLinebreak, before: prev),
                      tokens[beforeDot].isIdentifier || tokens[beforeDot].isEndOfScope || tokens[beforeDot].isUnwrapOperator
                else { return crossedUnwrap ? prev : nil }
                start = prev

            case .identifier:
                // An identifier directly followed by another identifier (`start`) is a juxtaposition
                // that can't occur mid-expression — it means `prev` is the last token of a *previous*
                // statement on the line above (Swift's newline statement terminator isn't a token, so
                // it can't otherwise bound the walk). The current `start` is the receiver root.
                if tokens[start].isIdentifier {
                    return start
                }
                start = prev

            case .operator("!", .prefix) where stoppingAtLeadingNegation:
                // Leading boolean negation the caller intends to cancel — it bounds the receiver on
                // the left. Return the receiver root (the current `start`, just after the `!`).
                return start

            case let token where inspectingChain && token.isUnwrapOperator:
                // A dot on the next line continues the chain. Otherwise the unwrap
                // can belong to a previous statement, as in `_ = a!\nb.map { ... }`.
                guard tokens[start].isOperator(".") || onSameLine(prev, start) else { return start }
                crossedUnwrap = true
                start = prev

            case .operator("?", _), .operator("!", _), .operator(_, .prefix):
                // A prefix operator or ternary bounds an unwrapped chain. It still
                // isn't safe to insert another prefix here.
                return crossedUnwrap ? start : nil

            case .endOfScope(")"), .endOfScope("]"), .endOfScope(">"), .endOfScope("}"):
                // A closing scope directly followed by an identifier (`start`) is a juxtaposition
                // that can't occur mid-expression (a member access would need a `.` between them), so
                // `prev` closes a *previous* statement on the line above and `start` is the receiver
                // root. Otherwise skip the balanced trailing scope: call parens `()`, subscripts `[]`,
                // generic argument clauses `<>`, and trailing closures `{}` (`foo.filter { ... }.bar`).
                if tokens[start].isIdentifier {
                    return start
                }
                guard let scopeStart = startOfScope(at: prev) else { return nil }
                start = scopeStart

            default:
                // Any other token (infix operator, delimiter, keyword, start of scope) bounds
                // the receiver expression.
                return start
            }
        }
        return start
    }

    /// Recursively searches to the start of scopes until we either no longer find a scope or we know we are in a closure.
    func isInClosure(at index: Int) -> Bool {
        guard let startOfScopeIndex = startOfScope(at: index) else {
            return false
        }
        if isStartOfClosure(at: startOfScopeIndex) {
            return true
        } else {
            return isInClosure(at: startOfScopeIndex)
        }
    }

    /// Whether the given index is within the body of the given function declaration,
    /// and not inside a nested closure or nested function.
    func isInFunctionBody(of functionDecl: FunctionDeclaration, at index: Int) -> Bool {
        guard let bodyRange = functionDecl.bodyRange,
              bodyRange.contains(index),
              let startOfScopeIndex = startOfScope(at: index)
        else {
            return false
        }

        if startOfScopeIndex == bodyRange.lowerBound {
            return true
        }

        if isStartOfClosure(at: startOfScopeIndex) {
            return false
        }

        // If this is a function scope, but not the body of the function itself,
        // then this is some nested function.
        if lastSignificantKeyword(at: startOfScopeIndex, excluding: ["where"]) == "func",
           startOfScopeIndex != bodyRange.lowerBound
        {
            return false
        }

        // Recursively check parent scope
        return isInFunctionBody(of: functionDecl, at: startOfScopeIndex)
    }

    /// Whether or not the given index is within a string body or string interpolation
    func isInStringInterpolation(at index: Int) -> Bool {
        guard let startOfScopeIndex = startOfScope(at: index) else {
            return false
        }

        // If the code is in a string, then it could be inside a string interpolation
        if tokens[startOfScopeIndex].isStringDelimiter {
            return true
        }

        return isInStringInterpolation(at: startOfScopeIndex)
    }

    /// Whether or not the `try` keyword is supported at the given index
    /// within the given function declaration, if it were throwing.
    func tryKeywordSupported(at index: Int, in functionDecl: FunctionDeclaration) -> Bool {
        isInFunctionBody(of: functionDecl, at: index)
            // String interpolation is a non-throwing autoclosure, so can't use `try`
            && !isInStringInterpolation(at: index)
            // Errors can't be thrown out of a defer body
            && !isInDeferBody(at: index)
    }

    /// Whether or not the given index is within the body of a `defer` statement
    func isInDeferBody(at index: Int) -> Bool {
        guard let startOfScopeIndex = startOfScope(at: index) else {
            return false
        }

        if tokens[startOfScopeIndex] == .startOfScope("{"),
           last(.nonSpaceOrCommentOrLinebreak, before: startOfScopeIndex) == .keyword("defer")
        {
            return true
        }

        return isInDeferBody(at: startOfScopeIndex)
    }

    /// Whether or not this index the start of scope of a closure literal, eg `{` but not some other type of scope.
    func isStartOfClosure(at i: Int) -> Bool {
        guard token(at: i) == .startOfScope("{") else {
            return false
        }
        if derivedCaches.closures.mutationCount != mutationCount {
            derivedCaches.closures = (mutationCount, [:])
        } else if let isClosure = derivedCaches.closures.value[i] {
            return isClosure
        }
        let isClosure = isOpenBraceStartOfClosure(at: i)
        derivedCaches.closures.value[i] = isClosure
        return isClosure
    }

    private func isOpenBraceStartOfClosure(at i: Int) -> Bool {
        if isConditionalStatement(at: i) {
            guard let endIndex = endOfScope(at: i) else {
                return false
            }
            switch next(.nonSpaceOrComment, after: endIndex) {
            case .startOfScope("("), .startOfScope("["), .operator(".", .infix):
                return true
            default:
                break
            }
            // The body of a statement can't be followed by any of these tokens, so this must be a closure in the condition
            switch next(.nonSpaceOrCommentOrLinebreak, after: endIndex) {
            case .startOfScope("{"), .delimiter(","), .keyword("as"), .keyword("is"), .keyword("where"),
                 .operator("?", .postfix), .operator("!", .postfix):
                return true
            case let .operator(name, .infix):
                return name != "."
            default:
                return false
            }
        }
        guard var prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i) else {
            return true
        }
        switch tokens[prevIndex] {
        case .startOfScope("("), .startOfScope("["), .startOfScope("{"),
             .operator(_, .infix), .operator(_, .prefix), .delimiter, .keyword("return"),
             .keyword("in"), .keyword("where"), .keyword("try"), .keyword("throw"), .keyword("await"):
            return true
        case .operator(_, .none),
             .keyword("deinit"), .keyword("catch"), .keyword("else"), .keyword("repeat"),
             .keyword("throws"), .keyword("rethrows"):
            return false
        case .endOfScope("}"):
            guard let startOfScope = index(of: .startOfScope("{"), before: prevIndex) else {
                return false
            }
            return !isStartOfClosure(at: startOfScope)
        case .endOfScope(")"), .endOfScope(">"):
            guard var startOfScope = index(of: .startOfScope, before: prevIndex),
                  var prev = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfScope)
            else {
                return true
            }
            if tokens[prevIndex] == .endOfScope(">"), tokens[prev] == .endOfScope(")") {
                startOfScope = index(of: .startOfScope, before: prev) ?? startOfScope
                prev = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfScope) ?? prev
            }
            switch tokens[prev] {
            case let token where token.isMacro:
                // Trailing closure of a macro with arguments, e.g. `#m(x) { ... }`
                return true
            case .identifier:
                prevIndex = prev
            case .operator("?", .postfix), .operator("!", .postfix):
                switch token(at: prev - 1) {
                case .identifier?:
                    prevIndex = prev - 1
                case .keyword("init")?:
                    return false
                default:
                    return true
                }
            case .operator("->", .infix), .keyword("init"), .keyword("subscript"), .keyword("throws"):
                return false
            case .endOfScope(">"):
                guard let startIndex = index(of: .startOfScope("<"), before: prev) else {
                    fatalError("Expected <", at: prev - 1)
                    return false
                }
                if last(.nonSpaceOrComment, before: startIndex)?.isMacro == true {
                    return true
                }
                guard let prevIndex = index(of: .nonSpaceOrComment, before: startIndex, if: {
                    $0.isIdentifier
                }) else {
                    return false
                }
                return last(.nonSpaceOrCommentOrLinebreak, before: prevIndex) != .keyword("func")
            default:
                return false
            }
            fallthrough
        case .identifier, .number, .operator("?", .postfix), .operator("!", .postfix),
             .endOfScope where tokens[prevIndex].isStringDelimiter:
            if let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i),
               isAccessorKeyword(at: nextIndex) || isAccessorKeyword(at: prevIndex)
            {
                return false
            }
            guard let prevKeywordIndex = indexOfLastSignificantKeyword(at: prevIndex, excluding: ["where"]) else {
                return true
            }
            switch tokens[prevKeywordIndex].string {
            case "var":
                if lastIndex(of: .operator("=", .infix), in: prevKeywordIndex + 1 ..< i) != nil {
                    return true
                }
                var index = prevKeywordIndex
                while let nextIndex = self.index(of: .nonSpaceOrComment, after: index),
                      nextIndex < i
                {
                    switch tokens[nextIndex] {
                    case .operator("=", .infix):
                        return true
                    case .linebreak:
                        guard let nextIndex =
                            self.index(of: .nonSpaceOrCommentOrLinebreak, after: nextIndex)
                        else {
                            return true
                        }
                        if tokens[nextIndex] != .startOfScope("{"),
                           isEndOfStatement(at: index), isStartOfStatement(at: nextIndex)
                        {
                            return true
                        }
                        index = nextIndex
                    default:
                        index = nextIndex
                    }
                }
                return false
            case "class", "actor", "struct", "enum", "protocol", "extension",
                 "func", "init", "subscript", "catch":
                return false
            case "throws", "rethrows":
                return next(.keyword, after: prevKeywordIndex) == .keyword("in")
            default:
                return true
            }
        case let token where token.isMacro:
            // Trailing closure of a macro without arguments, e.g. `#m { ... }`
            return true
        case .keyword, .endOfScope("]"), .endOfScope(">"):
            return false
        default:
            return true
        }
    }

    /// Whether or not the index is the start of a valid closure type
    func isStartOfClosureType(at i: Int) -> Bool {
        guard let type = parseType(at: i),
              index(of: .operator("->", .infix), in: type.range) != nil
        else { return false }

        // Avoid confusing the arguments + return type of a function declaration with a closure type
        if let previousKeyword = indexOfLastSignificantKeyword(at: i, excluding: ["where"]),
           tokens[previousKeyword] == .keyword("func"),
           let functionDeclaration = parseFunctionDeclaration(keywordIndex: previousKeyword),
           functionDeclaration.argumentsRange.lowerBound == type.range.lowerBound
        {
            return false
        }

        return true
    }

    /// Returns true if the index is within a closure's argument list (between `{` and `in`).
    func isInClosureArguments(at i: Int) -> Bool {
        // Find the enclosing `{` scope, walking past any nested scopes
        var scopeStart = i
        while let startIndex = startOfScope(at: scopeStart) {
            if tokens[startIndex] == .startOfScope("{") {
                guard isStartOfClosure(at: startIndex),
                      let closureArgs = parseClosureArguments(at: startIndex)
                else {
                    return false
                }
                return i > startIndex && i <= closureArgs.inKeywordIndex
            }
            scopeStart = startIndex
        }
        return false
    }

    func isAccessorKeyword(at i: Int, checkKeyword: Bool = true) -> Bool {
        guard !checkKeyword ||
            token(at: i)?.isPropertyAccessorKeyword == true,
            var prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i)
        else {
            return false
        }
        if tokens[prevIndex] == .endOfScope("}"),
           let startIndex = index(of: .startOfScope("{"), before: prevIndex),
           let prev = index(of: .nonSpaceOrCommentOrLinebreak, before: startIndex)
        {
            prevIndex = prev
            if tokens[prevIndex] == .endOfScope(")"),
               let startIndex = index(of: .startOfScope("("), before: prevIndex),
               let prev = index(of: .nonSpaceOrCommentOrLinebreak, before: startIndex)
            {
                prevIndex = prev
            }
            return isAccessorKeyword(at: prevIndex)
        } else if tokens[prevIndex] == .startOfScope("{") {
            switch lastSignificantKeyword(at: prevIndex, excluding: ["where"]) {
            case "var"?, "subscript"?:
                return true
            default:
                return false
            }
        }
        return false
    }

    /// Returns true if the token at the specified index is part of a conditional statement
    func isConditionalStatement(at i: Int, excluding: Set<String> = []) -> Bool {
        startOfConditionalStatement(at: i, excluding: excluding) != nil
    }

    /// Returns true if the `if` keyword at the given index is being used as an if expression
    /// (as opposed to an if statement). If expressions can appear in three locations:
    /// 1. Immediately following an `=` operator (`let foo = if ...`)
    /// 2. As the single expression in a function/var/closure body
    /// 3. Nested within other if/switch expressions
    func isIfExpression(at i: Int) -> Bool {
        guard tokens[i] == .keyword("if") else { return false }
        // If expressions are only valid in Swift 5.9+
        guard options.swiftVersion >= "5.9" else { return false }

        // Find the outermost if/switch that contains this if by expanding outward through
        // { if/switch scopes. A nested if can only be an if expression if the outermost
        // containing if/switch is itself an if expression.
        let outermostIndex = outermostConditionalKeyword(startingAt: i)

        // The outermost conditional must be a valid expression, unlike `if foo { return bar } else { baaz }`
        guard endOfConditionalExpression(at: outermostIndex, allowing: .conditionalExpressions) != nil else {
            return false
        }

        // Case 1: The outermost if/switch directly follows an = operator (e.g. `let foo = if ...`)
        if isConditionalAssignment(at: outermostIndex) {
            return true
        }

        // Case 2: The outermost if is the single expression in a function/var/closure body
        guard let containingScope = startOfScope(at: outermostIndex) else {
            return false
        }

        // If the containing scope is a for/while/repeat/guard/do, this is a statement
        if let keyword = lastSignificantKeyword(at: containingScope, excluding: ["where"]),
           ["for", "while", "repeat", "guard", "do", "else", "catch"].contains(keyword)
        {
            return false
        }

        // If the containing scope is a conditional statement (if/switch) body,
        // it's only an expression if the parent conditional is itself an expression
        if let parentConditional = startOfConditionalStatement(at: containingScope),
           [.keyword("if"), .keyword("switch")].contains(tokens[parentConditional])
        {
            // Already handled by outermostConditionalKeyword walk above
        }

        // If the containing scope belongs to a func/subscript/init without a return type,
        // the if is a statement, not an expression
        if let funcKeywordIndex = indexOfLastSignificantKeyword(at: containingScope, excluding: ["where"]),
           tokens[funcKeywordIndex].isFunctionDeclarationKeyword
        {
            if let funcDecl = parseFunctionDeclaration(keywordIndex: funcKeywordIndex),
               funcDecl.returnType == nil
            {
                return false
            }
        }

        return scopeBodyIsSingleExpression(at: containingScope, allowing: .conditionalExpressions)
    }

    /// Walks outward from the given if/switch keyword index through `{` if/switch scopes,
    /// returning the outermost containing if/switch keyword index.
    func outermostConditionalKeyword(startingAt i: Int) -> Int {
        var current = i
        while true {
            // If preceded by `else`, this is part of an else-if chain.
            // Walk backward through the preceding } ... { to find the parent if/switch.
            if let prevNonSpace = index(of: .nonSpaceOrCommentOrLinebreak, before: current),
               tokens[prevNonSpace] == .keyword("else"),
               let closingBrace = index(of: .nonSpaceOrCommentOrLinebreak, before: prevNonSpace),
               tokens[closingBrace] == .endOfScope("}"),
               let openingBrace = startOfScope(at: closingBrace),
               let parentKeyword = startOfConditionalStatement(at: openingBrace),
               [.keyword("if"), .keyword("switch")].contains(tokens[parentKeyword])
            {
                current = parentKeyword
                continue
            }

            // If inside a conditional statement's { scope, walk up to the parent if/switch.
            // But stop if `current` is itself a conditional assignment — it's self-contained.
            if let containingScope = startOfScope(at: current),
               tokens[containingScope] == .startOfScope("{"),
               let parentKeyword = startOfConditionalStatement(at: containingScope),
               [.keyword("if"), .keyword("switch")].contains(tokens[parentKeyword]),
               !isConditionalAssignment(at: current)
            {
                current = parentKeyword
                continue
            }

            break
        }
        return current
    }

    /// Returns true if the token at the specified index is part of a conditional assignment
    /// (e.g. an if or switch expression following an `=` token)
    func isConditionalAssignment(at i: Int) -> Bool {
        guard let startOfConditional = startOfConditionalStatement(at: i) else { return false }
        // Walk backwards past any try/await that may precede the conditional expression
        var j = startOfConditional
        while let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: j) {
            switch tokens[prevIndex] {
            case .keyword("try"), .keyword("await"):
                j = prevIndex
            case _ where tokens[prevIndex].isUnwrapOperator:
                guard let beforeOp = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
                      tokens[beforeOp] == .keyword("try")
                else { return false }
                j = beforeOp
            default:
                return tokens[prevIndex].isOperator("=")
            }
        }
        return false
    }

    /// If the token at the specified index is part of a conditional statement, returns the index of the first
    /// token in the statement (e.g. `if`, `guard`, `while`, etc.), otherwise returns nil
    func startOfConditionalStatement(at i: Int, excluding: Set<String> = []) -> Int? {
        guard var index = indexOfLastSignificantKeyword(at: i, excluding: excluding.union(["else"])) else {
            return nil
        }

        if tokens[index] == .keyword("where") {
            if lastToken(before: index, where: {
                [.endOfScope("case"), .endOfScope("}")].contains($0)
            }) == .endOfScope("case") {
                return nil
            }
            index = indexOfLastSignificantKeyword(at: index, excluding: ["where"]) ?? index
        }

        if tokens[index] == .keyword("case"),
           let i = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index)
        {
            if tokens[i] == .delimiter(",") {
                return startOfConditionalStatement(at: i) ?? index
            }
            index = i
        }

        switch tokens[index].string {
        case "let", "var", "await":
            guard let prevIndex = self
                .index(of: .nonSpaceOrCommentOrLinebreak, before: index)
            else {
                return nil
            }
            switch tokens[prevIndex] {
            case .keyword("case"):
                return startOfConditionalStatement(at: prevIndex)
            case let .keyword(name) where
                ["if", "guard", "while", "for", "catch"].contains(name):
                return prevIndex
            case .delimiter(","):
                return startOfConditionalStatement(at: prevIndex)
            default:
                return nil
            }
        case "if", "guard", "while", "for", "repeat", "case":
            return index
        case "switch":
            return next(.startOfScope, after: i) == .startOfScope(":") ? nil : index
        default:
            return nil
        }
    }

    func lastSignificantKeyword(at i: Int, excluding: Set<String> = []) -> String? {
        guard let index = indexOfLastSignificantKeyword(at: i, excluding: excluding),
              case let .keyword(keyword) = tokens[index]
        else {
            return nil
        }
        return keyword
    }

    /// Returns true if the given index is inside a protocol declaration
    func isInsideProtocol(at index: Int) -> Bool {
        guard let scopeStart = startOfScope(at: index) else {
            return false
        }

        // Exclude "class" because `protocol Foo: class { }` uses class as a constraint, not a type keyword
        return lastSignificantKeyword(at: scopeStart, excluding: ["where", "class"]) == "protocol"
    }

    func indexOfLastSignificantKeyword(at i: Int, excluding: Set<String> = []) -> Int? {
        guard let token = token(at: i),
              let index = token.isKeyword ? i : index(of: .keyword, before: i),
              case let .keyword(keyword) = tokens[index]
        else {
            return nil
        }

        func isFollowedByInfixOperatorOnNextLine(_ braceIndex: Int) -> Bool {
            guard let nextToken = next(.nonSpaceOrCommentOrLinebreak, after: braceIndex) else { return false }
            return nextToken.isOperator(ofType: .infix) && nextToken != .operator(".", .infix)
        }

        func isAfterBrace(_ index: Int, _ i: Int) -> Bool {
            if let scopeStart = lastIndex(of: .startOfScope, in: index ..< i) {
                return isAfterBrace(index, scopeStart)
            }
            guard let braceIndex = lastIndex(
                of: .endOfScope("}"),
                in: index ..< i
            ) else {
                return false
            }
            guard let nextToken = next(.nonSpaceOrComment, after: braceIndex),
                  !nextToken.isOperator(ofType: .infix),
                  !nextToken.isOperator(ofType: .postfix),
                  nextToken != .startOfScope("("),
                  nextToken != .startOfScope("{"),
                  nextToken != .delimiter(","),
                  ![.keyword("as"), .keyword("is"), .keyword("where")].contains(nextToken),
                  !isFollowedByInfixOperatorOnNextLine(braceIndex)
            else {
                return isAfterBrace(index, braceIndex)
            }
            return true
        }

        if isAfterBrace(index, i) {
            return nil
        }

        switch keyword {
        case let name where name.hasPrefix("#") || excluding.contains(name):
            fallthrough
        case "in", "is", "as", "try", "await", "consume":
            return indexOfLastSignificantKeyword(at: index - 1, excluding: excluding)
        default:
            return index
        }
    }

    /// Returns true if the token at the specified index is part of an @attribute
    func isAttribute(at i: Int) -> Bool {
        startOfAttribute(at: i) != nil
    }

    /// If the token at the specified index is part of an @attribute, returns the index of the first
    /// token in the attribute
    func startOfAttribute(at i: Int) -> Int? {
        switch tokens[i] {
        case let token where token.isAttribute:
            return i
        case .endOfScope(")"):
            guard let openParenIndex = index(of: .startOfScope("("), before: i),
                  let prevTokenIndex = index(of: .nonSpaceOrComment, before: openParenIndex)
            else {
                return nil
            }
            return startOfAttribute(at: prevTokenIndex)
        case .endOfScope(">"):
            guard let openAngleIndex = index(of: .startOfScope("<"), before: i),
                  let prevTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: openAngleIndex)
            else {
                return nil
            }
            return startOfAttribute(at: prevTokenIndex)
        case .identifier:
            guard let separatorIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i, if: {
                $0.isOperator(".") || $0.isOperator("::")
            }), let prevTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: separatorIndex) else {
                return nil
            }
            return startOfAttribute(at: prevTokenIndex)
        default:
            return nil
        }
    }

    /// If the token at the specified index is part of an @attribute, returns the index of the last
    /// token in the attribute
    func endOfAttribute(at i: Int) -> Int? {
        guard let startIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i) else {
            return i
        }
        switch tokens[startIndex] {
        case .startOfScope("(") where !tokens[i + 1 ..< startIndex].contains(where: \.isLinebreak):
            guard let closeParenIndex = index(of: .endOfScope(")"), after: startIndex) else {
                return nil
            }
            return closeParenIndex
        case .operator(".", .infix):
            guard let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex) else {
                return nil
            }
            return endOfAttribute(at: nextIndex)
        case .operator("::", .infix) where !tokens[i + 1 ..< startIndex].contains(where: \.isLinebreak):
            guard let nextIndex = index(of: .nonSpaceOrComment, after: startIndex),
                  !tokens[nextIndex].isLinebreak
            else {
                return i
            }
            return endOfAttribute(at: nextIndex)
        case .startOfScope("<"):
            guard let nextIndex = index(of: .endOfScope(">"), after: startIndex) else {
                return nil
            }
            return endOfAttribute(at: nextIndex)
        default:
            return i
        }
    }

    /// Whether or not this property at the given introducer index (either `var` or `let`)
    /// is a stored property or a computed property.
    func isStoredProperty(atIntroducerIndex introducerIndex: Int) -> Bool {
        guard let property = parsePropertyDeclaration(atIntroducerIndex: introducerIndex) else {
            return false
        }

        // If this property doesn't have a body, then it's definitely a stored property.
        guard let bodyRange = property.body?.range else { return true }

        var firstIndex = bodyRange.lowerBound
        while tokens[firstIndex].isAttribute || tokens[firstIndex] == .startOfScope("#if") {
            let end = tokens[firstIndex].isAttribute
                ? endOfAttribute(at: firstIndex)
                : endOfConditionalAttributeBlock(at: firstIndex, followedByDeclaration: false)
            guard let attributeEnd = end,
                  let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: attributeEnd),
                  bodyRange.contains(nextIndex)
            else { return false }
            firstIndex = nextIndex
        }

        // A stored property body starts with a `didSet` or `willSet` observer.
        return [.identifier("willSet"), .identifier("didSet")].contains(tokens[firstIndex])
    }

    /// Determine if next line after this token should be indented
    func isEndOfStatement(at i: Int, in scope: Token? = nil) -> Bool {
        guard let token = token(at: i) else { return true }
        if token == .identifier("unsafe"),
           let forIndex = index(of: .keyword("for"), before: i),
           let patternStart = startOfForLoopPattern(after: forIndex),
           i < patternStart
        {
            return false
        }
        switch token {
        case .endOfScope("case"), .endOfScope("default"):
            return false
        case let .keyword(string):
            // TODO: handle context-specific keywords
            // associativity, convenience, dynamic, didSet, final, get, infix, indirect,
            // lazy, left, mutating, none, nonmutating, open, optional, override, postfix,
            // precedence, prefix, Protocol, required, right, set, Type, unowned, weak, willSet
            switch string {
            case "let", "func", "var", "if", "as", "import", "try", "guard", "case",
                 "for", "init", "switch", "throw", "where", "subscript", "is",
                 "while", "associatedtype", "inout", "await":
                return false
            case "in":
                return lastSignificantKeyword(at: i) != "for"
            case "return":
                guard let nextToken = next(.nonSpaceOrCommentOrLinebreak, after: i) else {
                    return true
                }
                switch nextToken {
                case .keyword where !nextToken.isMacro, .endOfScope("case"), .endOfScope("default"),
                     .endOfScope("#endif"):
                    return true
                default:
                    return false
                }
            default:
                return true
            }
        case .delimiter(","):
            // For arrays or argument lists, we already indent
            guard let scope = scope ?? currentScope(at: i) else { return false }
            return ["<", "[", "(", "case", "default"].contains(scope.string)
        case .delimiter(":"):
            guard let scope = scope ?? currentScope(at: i) else {
                return false
            }
            // For arrays or argument lists, we already indent
            return ["case", "default", "("].contains(scope.string)
        case .operator(_, .infix), .operator(_, .prefix):
            return false
        case .operator("?", .postfix), .operator("!", .postfix):
            switch self.token(at: i - 1) {
            case .keyword("as")?, .keyword("try")?:
                return false
            default:
                return true
            }
        default:
            if let attributeIndex = startOfAttribute(at: i),
               let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: attributeIndex)
            {
                return isEndOfStatement(at: prevIndex, in: scope)
            }
            return true
        }
    }

    /// Determine if line starting with this token should be indented
    func isStartOfStatement(at i: Int, in scope: Token? = nil,
                            treatingCollectionKeysAsStart: Bool = true) -> Bool
    {
        guard let token = token(at: i) else { return true }
        switch token {
        case let .keyword(string) where [
            "where", "dynamicType", "rethrows", "throws",
        ].contains(string):
            return false
        case .keyword("as"):
            // For case statements, we already indent
            return (scope ?? currentScope(at: i))?.string == "case"
        case .keyword("in"):
            let scope = (scope ?? currentScope(at: i))?.string
            // For case statements and closures, we already indent
            return scope == "case" || (scope == "{" && lastSignificantKeyword(at: i) != "for")
        case .keyword("is"):
            guard let lastToken = last(.nonSpaceOrCommentOrLinebreak, before: i) else {
                return false
            }
            return [.endOfScope("case"), .keyword("case"), .delimiter(",")].contains(lastToken)
        case .space, .delimiter, .operator(_, .infix), .operator(_, .postfix),
             .endOfScope("}"), .endOfScope("]"), .endOfScope(")"), .endOfScope(">"),
             .identifier where isTrailingClosureLabel(at: i):
            return false
        case .startOfScope("{") where isStartOfClosure(at: i):
            guard last(.nonSpaceOrComment, before: i)?.isLinebreak == true,
                  let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i),
                  let prevToken = self.token(at: prevIndex)
            else {
                return false
            }
            if prevToken.isIdentifier, !prevToken.isLiteralIdentifier {
                return false
            }
            if [.endOfScope(")"), .endOfScope("]")].contains(prevToken),
               let startIndex = index(of: .startOfScope, before: prevIndex),
               !tokens[startIndex ..< prevIndex].contains(where: \.isLinebreak)
               || currentIndentForLine(at: startIndex) == currentIndentForLine(at: prevIndex)
            {
                return false
            }
            return true
        case .identifier("async"):
            if next(.nonSpaceOrCommentOrLinebreak, after: i) == .keyword("let") {
                return true
            }
            if last(.nonSpaceOrCommentOrLinebreak, before: i) == .endOfScope(")"),
               lastSignificantKeyword(at: i) == "func"
            {
                return false
            }
            fallthrough
        case .startOfScope where token.isStringDelimiter && !treatingCollectionKeysAsStart,
             .number where !treatingCollectionKeysAsStart, .keyword where token.isMacro, .identifier:
            if !treatingCollectionKeysAsStart,
               let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i),
               case let prevToken = tokens[prevIndex], [
                   .delimiter(","), .startOfScope("["), .startOfScope("(")
               ].contains(prevToken) || (
                   [
                       .operator("?", .postfix), .operator("!", .postfix),
                   ].contains(prevToken) && [
                       .keyword("try"), .keyword("as"),
                   ].contains(last(.nonSpaceOrComment, before: prevIndex) ?? .space(""))
               )
            {
                return false
            }
            fallthrough
        case .keyword("try"), .keyword("await"):
            guard let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i) else {
                return true
            }
            let prevToken = tokens[prevIndex]
            switch prevToken {
            case .operator("?", .postfix)
                where [.keyword("try"), .keyword("as")].contains(
                    last(.nonSpaceOrCommentOrLinebreak, before: prevIndex) ?? .space("")
                ),
                 .operator("!", .postfix)
                     where [.keyword("try"), .keyword("as")].contains(
                         last(.nonSpaceOrCommentOrLinebreak, before: prevIndex) ?? .space("")
                     ):
                return false
            case .number, .operator(_, .postfix), .endOfScope, .identifier,
                 .startOfScope("{"), .startOfScope(":"), .delimiter(";"),
                 .keyword("in") where lastSignificantKeyword(at: i) != "for",
                 .keyword("#else"):
                return true
            default:
                return false
            }
        case .keyword:
            return true
        default:
            guard let prevToken = last(.nonSpaceOrComment, before: i) else {
                return true
            }
            guard prevToken.isLinebreak else {
                return false
            }
            if let prevToken = last(.nonSpaceOrCommentOrLinebreak, before: i),
               prevToken == .keyword("return") || prevToken.isOperator(ofType: .infix) ||
               currentScope(at: i)?.isMultilineStringDelimiter == true
            {
                return false
            }
            return true
        }
    }

    /// Include contiguous standalone leading comments in the following statement.
    func startOfStatementIncludingComments(at index: Int) -> Int {
        guard self.index(of: .nonSpaceOrCommentOrLinebreak, in: startOfLine(at: index) ..< index) == nil else { return index }
        var start = index
        while let linebreak = self.index(of: .linebreak, before: startOfLine(at: start)),
              let commentEnd = self.index(of: .nonSpace, before: linebreak),
              tokens[commentEnd].isComment,
              let commentStart = tokens[commentEnd].isStartOfScope ? commentEnd : startOfScope(at: commentEnd),
              startOfLine(at: commentStart, excludingIndent: true) == commentStart
        {
            start = commentStart
        }
        return start
    }

    /// Whether the given index is a `startOfScope("{")` that represents the start of a type body
    func isStartOfTypeBody(at scopeIndex: Int) -> Bool {
        guard tokens[scopeIndex] == .startOfScope("{"),
              let lastKeyword = lastSignificantKeyword(at: scopeIndex, excluding: ["where"])
        else {
            return false
        }

        return Token.swiftTypeKeywords.contains(lastKeyword)
    }

    /// Whether the given index is a `startOfScope("{")` that represents the body of a declaration
    /// like a function, computed property or type, rather than a branch of the enclosing statement
    func isStartOfDeclarationBody(at scopeIndex: Int) -> Bool {
        guard tokens[scopeIndex] == .startOfScope("{"),
              let keywordIndex = indexOfLastSignificantKeyword(at: scopeIndex, excluding: ["where"]),
              tokens[keywordIndex].isDeclarationTypeKeyword
        else { return false }

        // Conditions like `if let foo = bar {` also have a declaration keyword as their last
        // significant keyword, but their braces belong to the conditional statement.
        return !isConditionalStatement(at: scopeIndex)
    }

    func isTrailingClosureLabel(at i: Int) -> Bool {
        if case .identifier? = token(at: i),
           last(.nonSpaceOrCommentOrLinebreak, before: i) == .endOfScope("}"),
           let nextIndex = index(of: .nonSpaceOrComment, after: i, if: { $0 == .delimiter(":") }),
           let nextNextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: nextIndex),
           isStartOfClosure(at: nextNextIndex)
        {
            return true
        }
        return false
    }

    func isSubscriptOrFunctionCall(at i: Int) -> Bool {
        guard case let .startOfScope(string)? = token(at: i), ["[", "("].contains(string),
              let prevToken = last(.nonSpaceOrComment, before: i)
        else {
            return false
        }
        switch prevToken {
        case .identifier, .operator(_, .postfix),
             .endOfScope("]"), .endOfScope(")"), .endOfScope(">"), .endOfScope("}"),
             .endOfScope where prevToken.isStringDelimiter:
            return true
        case let .keyword(name) where name.isMacro:
            // Freestanding macro expansion, e.g. `#URL("...")`
            return string == "("
        default:
            return false
        }
    }

    /// Detect whether code may be inside a result builder.
    /// Uses indexed closure parameters and protocol requirements, otherwise falls back to syntax heuristics.
    func isInResultBuilder(at i: Int) -> Bool {
        var i = i
        while let startIndex = index(before: i, where: {
            [.startOfScope("{"), .startOfScope("("), .startOfScope(":"), .startOfScope("#if")].contains($0)
        }) {
            if tokens[startIndex] == .startOfScope("{"),
               ["func", "var", "subscript"].contains(lastSignificantKeyword(at: startIndex, excluding: ["where", "throws", "rethrows"]) ?? "") ||
               last(.nonSpaceOrCommentOrLinebreak, before: startIndex)?.string == "get",
               let fileURL = currentFileURL,
               let project = projectIndex(requiring: [.declarations]),
               project.hasInheritedResultBuilder(at: startIndex, in: self, visibleFrom: fileURL)
            {
                return true
            }
            if tokens[startIndex] == .startOfScope("{"), isStartOfClosure(at: startIndex),
               let fileURL = currentFileURL,
               let project = projectIndex(requiring: [.declarations]),
               let isBuilder = project.isResultBuilderClosure(at: startIndex, in: self, visibleFrom: fileURL)
            {
                return isBuilder
            }
            guard let prevIndex = index(before: startIndex, where: {
                !$0.isSpaceOrCommentOrLinebreak && !$0.isEndOfScope
            }) else {
                return false
            }

            // Check if this is a type definition rather than a result builder
            if tokens[startIndex] == .startOfScope("{"),
               let lastKeyword = lastSignificantKeyword(at: startIndex, excluding: ["where"]),
               Token.swiftTypeKeywords.contains(lastKeyword)
            {
                // This is a type body, not a result builder
                if tokens[prevIndex].isStartOfScope, i != startIndex {
                    i = startIndex
                } else {
                    i = prevIndex
                }
                continue
            }

            if isStartOfClosure(at: startIndex) || isStartOfDeclarationBody(at: startIndex),
               !scopeBodySupportsResultBuilder(at: startIndex, incompatibleKeywords: ["return"])
            {
                return false
            }

            if case let .identifier(name) = tokens[prevIndex], name.first?.isUppercase == true {
                switch last(.nonSpaceOrCommentOrLinebreak, before: prevIndex) {
                case .identifier("some")?, .delimiter?, .startOfScope?, .endOfScope?,
                     .operator(_, .infix)?, .operator(_, .prefix)?, nil:
                    return true
                default:
                    break
                }
            }

            if tokens[prevIndex].string == "#Preview" {
                return true
            }

            if tokens[prevIndex].isStartOfScope, i != startIndex {
                i = startIndex
            } else {
                i = prevIndex
            }
        }
        return false
    }

    /// Detect if identifier requires backtick escaping
    func backticksRequired(at i: Int, ignoreLeadingDot: Bool = false) -> Bool {
        guard let token = token(at: i), token.isIdentifier else {
            return false
        }

        return backticksRequired(forName: token.unescaped(), at: i, ignoreLeadingDot: ignoreLeadingDot)
    }

    /// Detect if the given unescaped identifier name would require backtick escaping at the given index
    func backticksRequired(forName unescaped: String, at i: Int, ignoreLeadingDot: Bool = false) -> Bool {
        // This identifier may be a raw identifier like ``func `function name with spaces`()``.
        // Validate that the escaped identifier is a valid standard identifier.
        var scalarView = UnicodeScalarView(unescaped.unicodeScalars)
        let parsedIdentifier = scalarView.parseIdentifier()
        guard parsedIdentifier == .identifier(unescaped) || parsedIdentifier == .keyword(unescaped) else {
            return true
        }

        if !unescaped.isSwiftKeyword {
            switch unescaped {
            case "_", "$":
                return true
            case "self":
                if last(.nonSpaceOrCommentOrLinebreak, before: i)?.isOperator(".") == true {
                    return true
                }
                fallthrough
            case "super", "nil", "true", "false":
                if options.swiftVersion < "4" {
                    return true
                }
            case "Self", "Any":
                if let prevToken = last(.nonSpaceOrCommentOrLinebreak, before: i),
                   [.delimiter(":"), .operator("->", .infix)].contains(prevToken)
                {
                    // TODO: check for other cases where it's safe to use unescaped
                    return false
                }
            case "Type", "Protocol":
                // A type member can't be named `Type` or `Protocol` without backticks,
                // since `Foo.Type` and `Foo.Protocol` are metatype expressions
                if currentScope(at: i) == .startOfScope("{") {
                    // TODO: check it's actually inside a type declaration, otherwise backticks aren't needed
                    return true
                }
                if last(.nonSpaceOrCommentOrLinebreak, before: i)?.isOperator(".") == true {
                    return true
                }
                return false
            case let keyword where Token.identifier(keyword).isPropertyAccessorKeyword:
                return isAccessorKeyword(at: i, checkKeyword: false)
            case "actor":
                if last(.nonSpaceOrCommentOrLinebreak, before: i)?.isOperator(ofType: .infix) == true {
                    return false
                }
            default:
                return false
            }
        }
        if let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i, if: {
            $0.isOperator(".")
        }) {
            if unescaped == "init" {
                return true
            }
            if options.swiftVersion >= "5" || token(at: prevIndex - 1)?.isOperator("\\") != true {
                return ignoreLeadingDot
            }
            return true
        }
        if index(of: .nonSpaceOrCommentOrLinebreak, before: i, if: { $0.isOperator("::") }) != nil {
            // After :: (module selector), keywords are ordinary identifiers except for these
            return ["deinit", "init", "subscript"].contains(unescaped)
        }
        guard !["let", "var", "inout"].contains(unescaped) else {
            return true
        }
        return !isArgumentPosition(at: i)
    }

    /// Is token at argument position
    func isArgumentPosition(at i: Int) -> Bool {
        assert(tokens[i].isIdentifierOrKeyword)
        guard let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i) else {
            return false
        }
        let nextToken = tokens[nextIndex]
        if nextToken == .delimiter(":") || (nextToken.isIdentifier &&
            next(.nonSpaceOrCommentOrLinebreak, after: nextIndex) == .delimiter(":")),
            currentScope(at: i) == .startOfScope("(")
        {
            return true
        }
        return false
    }

    /// Determine if the specified token is the start of a commented line of code
    func isCommentedCode(at i: Int) -> Bool {
        if token(at: i) == .startOfScope("//"), token(at: i - 1)?.isSpace != true {
            switch token(at: i + 1) {
            case nil, .linebreak?:
                return true
            case let .space(space)? where space.hasPrefix(options.indent):
                return true
            default:
                break
            }
        }
        return false
    }

    /// Returns true if the identifier at the specified index is a label
    func isLabel(at i: Int) -> Bool {
        guard case .identifier = token(at: i) else {
            return false
        }
        return next(.nonSpaceOrCommentOrLinebreak, after: i) == .delimiter(":")
    }

    /// Whether the token at the given index refers to a variable with the given name,
    /// rather than being a member like `.name` or an argument label like `name:`
    func isReference(to name: String, at index: Int) -> Bool {
        guard tokens[index] == .identifier(name),
              last(.nonSpaceOrCommentOrLinebreak, before: index)?.isOperator(".") != true
        else { return false }

        return !isLabel(at: index) || startOfScope(at: index).map { tokens[$0] } != .startOfScope("(")
    }

    /// Returns true if the token at the specified index is the opening delimiter of a parameter list
    /// (i.e. either the `(` for a function, or the `<` for some generic parameters)
    func isParameterList(at i: Int) -> Bool {
        assert([.startOfScope("("), .startOfScope("<")].contains(tokens[i]))
        guard let endIndex = endOfScope(at: i),
              let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex)
        else { return false }
        switch tokens[nextIndex] {
        case .operator("->", .infix), .keyword("throws"), .keyword("rethrows"):
            return true
        case .keyword("in"):
            return last(.nonSpaceOrLinebreak, before: i) != .keyword("for")
        case .identifier("async"):
            if let nextToken = next(.nonSpaceOrCommentOrLinebreak, after: nextIndex),
               [.operator("->", .infix), .keyword("throws"), .keyword("rethrows"),
                .startOfScope("{")].contains(nextToken)
            {
                return true
            }
        default:
            if let funcIndex = index(of: .keywordOrAttribute, before: i, if: {
                [.keyword("func"), .keyword("init"), .keyword("subscript"), .keyword("macro")].contains($0)
            }), lastIndex(of: .endOfScope("}"), in: funcIndex ..< i) == nil {
                // Is parameters at start of function
                return true
            }
        }
        return false
    }

    /// Returns if the `case` keyword at the specified index is part of an enum (as opposed to `if case`)
    func isEnumCase(at i: Int) -> Bool {
        assert(tokens[i] == .keyword("case"))
        let prevToken = last(.nonSpaceOrCommentOrLinebreak, before: i)
        switch prevToken {
        case .identifier?, .endOfScope(")")?, .startOfScope("{")?,
             // The raw value of the previous case, e.g. `case foo = 1` or `case foo = "foo"`
             .number?,
             .endOfScope? where prevToken?.isStringDelimiter == true:
            return true
        default:
            return false
        }
    }

    /// If the `=` operator at the specified index belongs to a property declaration, enum case raw value,
    /// or assignment statement that starts on the same line, returns the index of the first token of that
    /// declaration or statement (including any attributes). These are the assignments that can be aligned
    /// with the assignments on neighboring lines.
    func startOfAlignableAssignment(at equalsIndex: Int) -> Int? {
        // Must be the first `=` in the line, at the same scope as the start of the line
        let startOfLineIndex = startOfLine(at: equalsIndex, excludingIndent: true)
        guard index(of: .operator("=", .infix), in: startOfLineIndex ..< equalsIndex + 1) == equalsIndex else {
            return nil
        }

        let startIndex: Int
        if let introducerIndex = index(in: startOfLineIndex ..< equalsIndex, where: {
            [.keyword("let"), .keyword("var"), .keyword("case")].contains($0)
        }) {
            // Exclude conditions like `if let foo = bar` or `if case .foo = bar`
            startIndex = startOfModifiers(at: introducerIndex, includingAttributes: true)
            guard startIndex <= startOfLineIndex else {
                return nil
            }
            if tokens[introducerIndex] == .keyword("case") {
                guard let scopeIndex = startOfScope(at: introducerIndex),
                      lastSignificantKeyword(at: scopeIndex, excluding: ["where"]) == "enum"
                else {
                    return nil
                }
            }
        } else if tokens[startOfLineIndex].isIdentifier {
            startIndex = startOfLineIndex
        } else {
            return nil
        }

        // Must be a statement in a code block, rather than a default argument
        // or a condition that continues from the previous line
        switch currentScope(at: startIndex) {
        case nil, .startOfScope("{")?, .startOfScope(":")?, .startOfScope("#if")?:
            break
        default:
            return nil
        }
        if let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: startIndex),
           !isEndOfStatement(at: prevIndex)
        {
            return nil
        }
        return startIndex
    }

    /// Parses a type name starting at the given index, of one of the following forms:
    ///  - `Foo`
    ///  - `[...]`
    ///  - `(...)`
    ///  - `Foo<...>`
    ///  - `(...) (async|throws|throws(Error)) -> ...`
    ///  - `...?`
    ///  - `...!`
    ///  - `any ...`
    ///  - `some ...`
    ///  - `borrowing ...`
    ///  - `consuming ...`
    ///  - `sending ...`
    ///  - `repeat ...`
    ///  - `each ...`
    ///  - `inout ...`
    ///  - `~...`
    ///  - any `@attribute ...`
    ///  - `(type).(type)`
    ///  - `(type) & (type)`
    func parseType(
        at startOfTypeIndex: Int,
        excludeLowercaseIdentifiers: Bool = false,
        excludeProtocolCompositions: Bool = false
    ) -> TypeName? {
        guard let baseType = parseNonOptionalType(
            at: startOfTypeIndex,
            excludeLowercaseIdentifiers: excludeLowercaseIdentifiers,
            excludeProtocolCompositions: excludeProtocolCompositions
        )
        else { return nil }

        // Any type can be optional, so check for a trailing `?` or `!`.
        // There cannot be any other tokens between the type and the operator:
        //
        //   let foo: String? // allowed
        //   let foo: String???? // allowed
        //   let foo: String ? // not allowed
        //   let foo: String/*bar*/? // not allowed
        //
        if token(at: baseType.range.upperBound + 1)?.isUnwrapOperator == true {
            var endOfOptionalType = baseType.range.upperBound + 1

            while token(at: endOfOptionalType + 1)?.isUnwrapOperator == true {
                endOfOptionalType += 1
            }

            return TypeName(range: baseType.range.lowerBound ... endOfOptionalType, formatter: self)
        }

        // Any type can be followed by a `.` or `&` which can then continue the type
        let continuationOperators: [Token]
        if excludeProtocolCompositions {
            continuationOperators = [.operator(".", .infix)]
        } else {
            continuationOperators = [.operator(".", .infix), .operator("&", .infix)]
        }

        if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: baseType.range.upperBound),
           continuationOperators.contains(tokens[nextTokenIndex]),
           let followingToken = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex),
           let followingType = parseType(at: followingToken, excludeLowercaseIdentifiers: excludeLowercaseIdentifiers)
        {
            return TypeName(range: startOfTypeIndex ... followingType.range.upperBound, formatter: self)
        }

        // `::` can also continue a type (e.g. `Module::Type`), but unlike `.` and `&`,
        // there must be no newline between `::` and the following identifier.
        if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: baseType.range.upperBound),
           tokens[nextTokenIndex] == .operator("::", .infix),
           let afterDoubleColonIndex = index(of: .nonSpaceOrComment, after: nextTokenIndex),
           !tokens[afterDoubleColonIndex].isLinebreak,
           let followingType = parseType(at: afterDoubleColonIndex, excludeLowercaseIdentifiers: excludeLowercaseIdentifiers)
        {
            return TypeName(range: startOfTypeIndex ... followingType.range.upperBound, formatter: self)
        }

        return baseType
    }

    /// Parses an integer literal used as a generic argument or constraint.
    func parseGenericValue(at index: Int) -> TypeName? {
        var valueIndex = index
        if tokens[valueIndex].isOperator("-"),
           let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: valueIndex)
        {
            valueIndex = nextIndex
        }
        switch tokens[valueIndex] {
        case .number(_, .integer), .number(_, .binary), .number(_, .octal):
            break
        case let .number(value, .hex) where !value.lowercased().contains("p"):
            break
        default:
            return nil
        }
        return TypeName(range: index ... valueIndex, formatter: self)
    }

    private func parseNonOptionalType(
        at startOfTypeIndex: Int,
        excludeLowercaseIdentifiers: Bool,
        excludeProtocolCompositions: Bool
    ) -> TypeName? {
        let startToken = tokens[startOfTypeIndex]

        // Helpers that calls `parseType` with all of the optional params passed in by default
        func parseType(at index: Int) -> TypeName? {
            self.parseType(
                at: index,
                excludeLowercaseIdentifiers: excludeLowercaseIdentifiers,
                excludeProtocolCompositions: excludeProtocolCompositions
            )
        }

        // Parse types of the form `[...]`
        if startToken == .startOfScope("["), let endOfScope = endOfScope(at: startOfTypeIndex) {
            guard let innerTypeStartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfTypeIndex)
            else { return nil }
            let innerType = parseType(at: innerTypeStartIndex)
            guard let firstElement = innerType ?? parseGenericValue(at: innerTypeStartIndex),
                  let indexAfterType = index(of: .nonSpaceOrCommentOrLinebreak, after: firstElement.range.upperBound)
            else { return nil }

            // Arrays contain a type; dictionaries use `:`, and inline arrays use `of`.
            if indexAfterType == endOfScope {
                guard innerType != nil else { return nil }
            } else {
                guard tokens[indexAfterType] == .identifier("of") ||
                    (tokens[indexAfterType] == .delimiter(":") && innerType != nil),
                    let secondTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: indexAfterType),
                    let secondType = parseType(at: secondTypeIndex),
                    let indexAfterSecondType = index(of: .nonSpaceOrCommentOrLinebreak, after: secondType.range.upperBound),
                    indexAfterSecondType == endOfScope
                else { return nil }
            }

            return TypeName(range: startOfTypeIndex ... endOfScope, formatter: self)
        }

        // Parse types of the form `(...)` or `(...) -> ...`
        if startToken == .startOfScope("("), let endOfScope = endOfScope(at: startOfTypeIndex) {
            // Parse types of the form `(...) (async|throws|throws(Error)) -> ...`.
            // Look for the `->` token, skipping over any `async`, `throws`, or `throws(Error)`s.
            var searchIndex = endOfScope

            if let effectsRange = parseFunctionDeclarationEffectsClause(at: endOfScope)?.range {
                searchIndex = effectsRange.upperBound
            }

            // If we find a return arrow, this is a closure with a return type.
            if let closureReturnIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: searchIndex),
               tokens[closureReturnIndex] == .operator("->", .infix),
               let returnTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: closureReturnIndex),
               let returnTypeRange = parseType(at: returnTypeIndex)?.range
            {
                return TypeName(range: startOfTypeIndex ... returnTypeRange.upperBound, formatter: self)
            }

            // If we find an expression-only keyword (like `as`, `is`, `try`) then this is
            // an expression, not a type. But we allow function-type keywords like `throws`,
            // `rethrows`, `async` that can appear in nested closure types like `(() throws -> Void)`.
            // `repeat` isn't included, since it can be a parameter pack expansion like `(repeat each T)`,
            // and a `repeat` loop always includes `while`.
            let expressionKeywords = Set(["as", "is", "try", "await", "if", "switch", "for", "while", "guard", "in", "return", "throw"])
            if tokens[startOfTypeIndex ... endOfScope].contains(where: {
                $0.isKeyword && expressionKeywords.contains($0.string)
            }) {
                return nil
            }

            // Otherwise this is just `(...)`
            return TypeName(range: startOfTypeIndex ... endOfScope, formatter: self)
        }

        // Parse types of the form `Foo<...>`
        if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfTypeIndex),
           tokens[nextTokenIndex] == .startOfScope("<"),
           let endOfScope = endOfScope(at: nextTokenIndex)
        {
            return TypeName(range: startOfTypeIndex ... endOfScope, formatter: self)
        }

        // A type attribute can have its own arguments, e.g. `@convention(swift) (Int) -> Int`.
        if startToken.isAttribute, token(at: startOfTypeIndex + 1) == .startOfScope("("),
           !isParameterList(at: startOfTypeIndex + 1),
           let end = endOfScope(at: startOfTypeIndex + 1),
           let next = index(of: .nonSpaceOrCommentOrLinebreak, after: end),
           let followingType = parseType(at: next)
        {
            return TypeName(range: startOfTypeIndex ... followingType.range.upperBound, formatter: self)
        }

        // Parse types with any of the following prefixes, along with any `@attribute`.
        let typePrefixes = Set(["any", "some", "borrowing", "consuming", "sending", "repeat", "each", "~", "inout"])
        if typePrefixes.contains(startToken.string) || startToken.isAttribute,
           let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfTypeIndex),
           let followingType = parseType(at: nextToken)
        {
            return TypeName(range: startOfTypeIndex ... followingType.range.upperBound, formatter: self)
        }

        // Otherwise this is just a single identifier
        if case let .identifier(name) = startToken, name != "init" {
            let firstCharacter = name.drop { $0 == "_" || $0 == "`" }.first.flatMap(String.init) ?? ""
            let isLowercaseIdentifier = firstCharacter.uppercased() != firstCharacter
            guard !excludeLowercaseIdentifiers || !isLowercaseIdentifier else { return nil }

            return TypeName(range: startOfTypeIndex ... startOfTypeIndex, formatter: self)
        }

        return nil
    }

    /// Whether or not the token at this index could potentially be the last token in a type.
    /// For a full list of all supported type patterns, check the documentation of `parseType(at:)`.
    func isValidEndOfType(at index: Int) -> Bool {
        if tokens[index].isIdentifier {
            return true
        }

        let validEndOfTypeTokens = ["]", ")", ">", "?", "!"]
        if validEndOfTypeTokens.contains(tokens[index].string) {
            return true
        }

        return false
    }

    /// Whether `unsafe` introduces an expression instead of naming a value.
    func isUnsafeExpression(at index: Int) -> Bool {
        guard token(at: index) == .identifier("unsafe"),
              last(.nonSpaceOrCommentOrLinebreak, before: index)?.isOperator(".") != true,
              let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              onSameLine(index, nextIndex)
        else { return false }
        switch tokens[nextIndex] {
        case .identifier, .number, .operator(_, .prefix),
             .keyword("try"), .keyword("await"),
             .keyword("if"), .keyword("switch"):
            return true
        case .startOfScope("{"):
            return isStartOfClosure(at: nextIndex)
        case .startOfScope("("), .startOfScope("["):
            return nextIndex > index + 1
        case .startOfScope where tokens[nextIndex].isStringDelimiter:
            return true
        case .keyword where tokens[nextIndex].string.isMacroOrCompilerDirective:
            return true
        default:
            return false
        }
    }

    /// Whether the expression starting at the given index is the right-hand operand
    /// of an operator or cast, like `foo` in `1 + foo`, `!foo`, or `bar = foo`
    func isPrecededByOperator(at index: Int) -> Bool {
        switch last(.nonSpaceOrCommentOrLinebreak, before: index) {
        case .operator(_, .prefix)?, .operator(_, .infix)?, .keyword("as")?, .keyword("is")?:
            return true
        default:
            return false
        }
    }

    /// Whether the expression ending at the given index is the left-hand operand
    /// of an operator or cast, like `foo` in `foo + 1`, `foo as Bar`, `foo.bar`, or `foo[0]`
    func isFollowedByOperator(at index: Int) -> Bool {
        switch next(.nonSpaceOrCommentOrLinebreak, after: index) {
        case .operator(_, .postfix)?, .operator(_, .infix)?, .keyword("as")?, .keyword("is")?:
            return true
        default:
            return isFollowedByPostfixExpression(at: index)
        }
    }

    /// Whether the expression ending at the given index is followed by a member access,
    /// call, subscript, or postfix operator, like `foo` in `foo.bar`, `foo()`, `foo[0]`, or `foo!`
    func isFollowedByPostfixExpression(at index: Int) -> Bool {
        if next(.nonSpaceOrCommentOrLinebreak, after: index)?.isOperator(".") == true {
            return true
        }
        // A paren or bracket on the next line is a separate statement
        switch next(.nonSpaceOrComment, after: index) {
        case .startOfScope("[")?, .startOfScope("(")?, .operator(_, .postfix)?:
            return true
        default:
            return false
        }
    }

    /// Parses the expression starting at the given index.
    ///
    /// A full list of expression types are available here:
    /// https://docs.swift.org/swift-book/documentation/the-swift-programming-language/expressions/
    ///
    /// Can be any of:
    ///  - `identifier`
    ///  - `1` (integer literal)
    ///  - `1.0` (double literal)
    ///  - `"foo"` (string literal)
    ///  - `(...)` (tuple)
    ///  - `[...]` (array or dictionary)
    ///  - `{ ... }` (closure)
    ///  - `#selector(...)` / macro invocations
    ///  - An `if/switch` expression (only allowed if this is the only expression in
    ///    a code block or if following an assignment `=` operator).
    ///  - Any value can be preceded by a prefix operator
    ///  - Any value can be preceded by `try`, `try?`, `try!`, or `await`
    ///  - Any value can be followed by a postfix operator
    ///  - Any value can be followed by an infix operator plus a right-hand-side expression.
    ///  - Any value can be followed by an arbitrary number of method calls `(...)`, subscripts `[...]`, or generic arguments `<...>`.
    ///  - Any value can be followed by a `.identifier`
    ///  - Any value can be followed by a postfix `#if` block, like `foo #if DEBUG .bar() #endif`
    func parseExpressionRange(
        startingAt startIndex: Int,
        allowConditionalExpressions: Bool = false
    ) -> ClosedRange<Int>? {
        // Any expression can start with a prefix operator or an effect keyword.
        let prefixKeywords = ["await", "repeat", "each"]
        if tokens[startIndex].isOperator(ofType: .prefix) || prefixKeywords.contains(tokens[startIndex].string) || isUnsafeExpression(at: startIndex),
           let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex),
           let followingExpression = parseExpressionRange(startingAt: nextTokenIndex, allowConditionalExpressions: allowConditionalExpressions)
        {
            return startIndex ... followingExpression.upperBound
        }

        // Any value can be preceded by `try`
        if tokens[startIndex].string == "try" {
            guard var nextTokenAfterTry = index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex) else { return nil }

            // `try` can either be by itself, or followed by `?` or `!` (`try`, `try?`, or `try!`).
            // If present, skip the operator.
            if tokens[nextTokenAfterTry].isUnwrapOperator {
                guard let nextTokenAfterTryOperator = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenAfterTry) else { return nil }
                nextTokenAfterTry = nextTokenAfterTryOperator
            }

            if let followingExpression = parseExpressionRange(startingAt: nextTokenAfterTry, allowConditionalExpressions: allowConditionalExpressions) {
                return startIndex ... followingExpression.upperBound
            }
        }

        // Parse the base of any potential method call or chain,
        // which is always a simple identifier or a simple literal.
        var endOfExpression: Int
        switch tokens[startIndex] {
        case .identifier, .number:
            endOfExpression = startIndex

        case let .startOfScope(name):
            // All types of scopes (tuples, arrays, closures, strings) are considered expressions
            // _except_ for conditional complication blocks.
            if ["#if", "#elseif", "#else"].contains(name) {
                return nil
            }

            guard let endOfScope = endOfScope(at: startIndex) else { return nil }
            endOfExpression = endOfScope

        case let .keyword(keyword) where keyword.isMacroOrCompilerDirective:
            // #selector() and macro expansions like #macro() are parsed into keyword tokens.
            endOfExpression = startIndex

        case .keyword("if"), .keyword("switch"):
            guard allowConditionalExpressions,
                  let conditionalBranches = conditionalBranches(at: startIndex),
                  let lastBranch = conditionalBranches.last
            else { return nil }
            endOfExpression = lastBranch.endOfBranch

        default:
            return nil
        }

        while let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfExpression),
              let nextToken = token(at: nextTokenIndex)
        {
            switch nextToken {
            // Any expression can be followed by an arbitrary number of method calls `(...)`, subscripts `[...]`, or generic arguments `<...>`.
            case .startOfScope("("), .startOfScope("["), .startOfScope("<"):
                // If there's a linebreak between an expression and a paren or subscript,
                // then it's not parsed as a method call and is actually a separate expression
                if tokens[endOfExpression ..< nextTokenIndex].contains(where: \.isLinebreak) {
                    return startIndex ... endOfExpression
                }

                guard let endOfScope = endOfScope(at: nextTokenIndex) else { return nil }
                endOfExpression = endOfScope

            // Any value can be followed by a `.identifier`
            case .delimiter("."), .operator(".", _):
                guard let nextIdentifierIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex),
                      tokens[nextIdentifierIndex].isIdentifier
                else { return startIndex ... endOfExpression }

                endOfExpression = nextIdentifierIndex

            // Any value can be followed by a postfix `#if` block
            case .startOfScope("#if"):
                guard let endOfPostfixIfdef = endOfPostfixConditionalCompilationBlock(at: nextTokenIndex) else {
                    return startIndex ... endOfExpression
                }

                endOfExpression = endOfPostfixIfdef

            // Any value can be followed by a postfix operator
            case .operator(_, .postfix):
                endOfExpression = nextTokenIndex

            // Any value can be followed by an infix operator, plus another expression
            //  - However, the assignment operator (`=`) is special and _isn't_ an expression
            case let .operator(operatorString, .infix) where operatorString != "=":
                guard let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex),
                      let nextExpression = parseExpressionRange(startingAt: nextTokenIndex)
                else { return startIndex ... endOfExpression }

                endOfExpression = nextExpression.upperBound

            // Any value can be followed by `is`, `as`, `as?`, or `as?`, plus another expression
            case .keyword("is"), .keyword("as"):
                guard var nextTokenAfterKeyword = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex) else { return nil }

                // `as` can either be by itself, or followed by `?` or `!` (`as`, `as?`, or `as!`).
                // If present, skip the operator.
                if tokens[nextTokenAfterKeyword].isUnwrapOperator {
                    guard let nextTokenAfterOperator = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenAfterKeyword) else { return nil }
                    nextTokenAfterKeyword = nextTokenAfterOperator
                }

                guard let followingExpression = parseExpressionRange(startingAt: nextTokenAfterKeyword) else {
                    return startIndex ... endOfExpression
                }

                endOfExpression = followingExpression.upperBound

            // Any value can be followed by a trailing closure
            case .startOfScope("{") where isStartOfClosure(at: nextTokenIndex):
                guard let endOfScope = endOfScope(at: nextTokenIndex) else { return nil }
                endOfExpression = endOfScope

            // Some values can be followed by a labeled trailing closure,
            // like (expression) trailingClosure: { ... }
            case .identifier:
                guard let colonIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex),
                      tokens[colonIndex] == .delimiter(":"),
                      let startOfClosureIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
                      tokens[startOfClosureIndex] == .startOfScope("{"),
                      let endOfClosureScope = endOfScope(at: startOfClosureIndex)
                else { return startIndex ... endOfExpression }

                endOfExpression = endOfClosureScope

            default:
                return startIndex ... endOfExpression
            }
        }

        return startIndex ... endOfExpression
    }

    /// Parses the expression ending at the given index.
    ///
    /// This is the reverse counterpart to `parseExpressionRange(startingAt:)`.
    /// It works backwards from an ending position to find where the expression starts.
    func parseExpressionRange(
        endingAt endIndex: Int
    ) -> ClosedRange<Int>? {
        let token = tokens[endIndex]

        // Assignment is a statement boundary, not part of an expression.
        guard token != .operator("=", .infix) else { return nil }

        // First, check what comes BEFORE this token to see if we're part of a larger expression
        if let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: endIndex) {
            let prevToken = tokens[prevIndex]

            // Check for dot notation (foo.bar)
            if prevToken == .operator(".", .infix) || prevToken == .delimiter(".") {
                guard let beforeDotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
                      let previousExpression = parseExpressionRange(endingAt: beforeDotIndex)
                else { return nil }
                return previousExpression.lowerBound ... endIndex
            }

            // Check for infix operators (foo + bar, but not foo = bar)
            if prevToken.isOperator(ofType: .infix), prevToken.string != "=" {
                guard let beforeOperatorIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
                      let previousExpression = parseExpressionRange(endingAt: beforeOperatorIndex)
                else { return nil }
                return previousExpression.lowerBound ... endIndex
            }

            // Prefix operators have to be the start of a subexpression,
            // but can come after infix operators like `foo == !bar`.
            if prevToken.isOperator(ofType: .prefix),
               let tokenBeforeOperator = index(of: .nonSpaceOrComment, before: prevIndex),
               tokens[tokenBeforeOperator].isOperator(ofType: .infix),
               let previousExpression = parseExpressionRange(endingAt: prevIndex)
            {
                return previousExpression.lowerBound ... endIndex
            }

            // Check for type casting keywords (as, is)
            if prevToken == .keyword("as") || prevToken == .keyword("is") {
                guard let beforeKeywordIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
                      let previousExpression = parseExpressionRange(endingAt: beforeKeywordIndex)
                else { return nil }
                return previousExpression.lowerBound ... endIndex
            }

            // Check for as?, as! (unwrap operator after "as")
            if prevToken.isUnwrapOperator,
               let asIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
               tokens[asIndex] == .keyword("as")
            {
                guard let beforeAsIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: asIndex),
                      let previousExpression = parseExpressionRange(endingAt: beforeAsIndex)
                else { return nil }
                return previousExpression.lowerBound ... endIndex
            }

            // Check for prefix operators or effect keywords.
            let prefixKeywords = ["await", "try", "repeat", "each"]
            if prevToken.isOperator(ofType: .prefix) || prefixKeywords.contains(prevToken.string) || isUnsafeExpression(at: prevIndex) {
                let startIndex = parseExpressionRange(endingAt: prevIndex)?.lowerBound ?? prevIndex
                return startIndex ... endIndex
            }

            // Check for operators after prefix keywords (try!, try?, await!)
            if prevToken.isUnwrapOperator || prevToken == .operator("?", .postfix),
               let beforeOperatorIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: prevIndex),
               prefixKeywords.contains(tokens[beforeOperatorIndex].string)
            {
                let startIndex = parseExpressionRange(endingAt: beforeOperatorIndex)?.lowerBound ?? beforeOperatorIndex
                return startIndex ... endIndex
            }
        }

        // Handle postfix and infix operators (!, ?, +) that can be preceded by other parts of the expression
        if token.isOperator(ofType: .postfix) || token.isOperator(ofType: .infix) {
            guard let prevIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: endIndex),
                  let previousExpression = parseExpressionRange(endingAt: prevIndex)
            else { return nil }
            return previousExpression.lowerBound ... endIndex
        }

        // Handle end of scope tokens ), ], }, ", #endif
        if case .endOfScope = token {
            guard let startOfScope = index(of: .startOfScope, before: endIndex) else { return nil }

            let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfScope)
            // Like the forward parser, keep a call or subscript suffix on the same line as its base.
            if [.endOfScope(")"), .endOfScope("]"), .endOfScope(">")].contains(token),
               let previous, !onSameLine(previous, startOfScope)
            {
                return startOfScope ... endIndex
            }
            let previousExpression = previous.flatMap { parseExpressionRange(endingAt: $0) }

            // An `#endif` is only part of an expression if it ends a postfix `#if` block
            if token == .endOfScope("#endif") {
                guard let previousExpression,
                      endOfPostfixConditionalCompilationBlock(at: startOfScope) == endIndex
                else { return nil }
                return previousExpression.lowerBound ... endIndex
            }

            // Check if there's something before the scope (method call, subscript)
            if let previousExpression {
                return previousExpression.lowerBound ... endIndex
            }

            // The scope itself is the expression (array literal, closure, etc)
            return startOfScope ... endIndex
        }

        // Base cases: identifiers, numbers, literals, and macro expansions.
        if token.isIdentifier || token.isNumber || (token.isKeyword && token.string.isMacroOrCompilerDirective) {
            return endIndex ... endIndex
        }

        return nil
    }

    /// Parses the expression that contains the token at the given index.
    func parseExpressionRange(
        containing index: Int
    ) -> ClosedRange<Int>? {
        // To find the complete expression, parse forwards from the input index to the end of the expression,
        // and then parse backwards from the end of that expression to the start of the complete expression.
        var forwardRange = parseExpressionRange(startingAt: index)

        // If this is an operator that can't ever be the start of an expression, parse from some previous token
        if forwardRange == nil,
           tokens[index].isOperator(ofType: .postfix) || tokens[index].isOperator(ofType: .infix)
        {
            var parseToken = index
            while let previousToken = self.index(of: .nonSpaceOrCommentOrLinebreak, before: parseToken) {
                // Check if this previous token is the start of a subexpression that contains the given index
                if let forwardRangeFromPreviousToken = parseExpressionRange(startingAt: parseToken),
                   forwardRangeFromPreviousToken.contains(index)
                {
                    forwardRange = forwardRangeFromPreviousToken
                    break
                }

                parseToken = previousToken
            }
            forwardRange = parseExpressionRange(startingAt: parseToken)
        }

        guard let forwardRange,
              let backwardRange = parseExpressionRange(endingAt: forwardRange.upperBound),
              backwardRange.contains(index)
        else { return nil }

        return backwardRange
    }

    /// The index of the `#endif` of the postfix `#if` block at the given index, like:
    ///
    ///     Text("foo")
    ///     #if os(iOS)
    ///         .bold()
    ///     #endif
    ///
    func endOfPostfixConditionalCompilationBlock(at ifIndex: Int) -> Int? {
        // The first branch must start with a member access, but the others can be empty
        guard tokens[ifIndex] == .startOfScope("#if"),
              let firstTokenInBlock = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfLine(at: ifIndex)),
              tokens[firstTokenInBlock].isOperator(".") || tokens[firstTokenInBlock] == .startOfScope("#if"),
              let branches = conditionalCompilationBranches(at: ifIndex),
              branches.allSatisfy({ branch in
                  let range = branch.startOfBranch + 1 ..< branch.endOfBranch
                  return isMemberAccessChain(in: range) || index(of: .nonSpaceOrCommentOrLinebreak, in: range) == nil
              })
        else { return nil }
        return branches.last?.endOfBranch
    }

    /// Whether the tokens in the given range are member accesses, like `.foo().bar`
    func isMemberAccessChain(in range: Range<Int>) -> Bool {
        guard var startOfMemberAccess = index(of: .nonSpaceOrCommentOrLinebreak, in: range) else { return false }
        while startOfMemberAccess < range.upperBound {
            let endOfMemberAccess: Int?
            if tokens[startOfMemberAccess].isOperator(".") {
                endOfMemberAccess = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfMemberAccess)
                    .flatMap { parseExpressionRange(startingAt: $0)?.upperBound }
            } else {
                endOfMemberAccess = endOfPostfixConditionalCompilationBlock(at: startOfMemberAccess)
            }
            guard let endOfMemberAccess,
                  let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfMemberAccess)
            else { return false }
            startOfMemberAccess = nextIndex
        }
        return startOfMemberAccess == range.upperBound
    }

    /// The indices of the directives of the `#if` block at the given index, from `#if` to `#endif`
    func conditionalCompilationDirectives(at ifIndex: Int) -> [Int]? {
        guard tokens[ifIndex] == .startOfScope("#if") else { return nil }
        var directives = [ifIndex]
        var depth = 0
        // Matched manually, since `endOfScope` fails when directives wrap switch cases
        for i in ifIndex ..< tokens.count {
            switch tokens[i] {
            case .startOfScope("#if"):
                depth += 1
            case .keyword("#elseif") where depth == 1, .keyword("#else") where depth == 1:
                directives.append(i)
            case .endOfScope("#endif"):
                depth -= 1
                if depth == 0 {
                    return directives + [i]
                }
            default:
                break
            }
        }
        return nil
    }

    /// A branch of an `#if` block: its directive, and the bounds of its code
    typealias ConditionalCompilationBranch = (directiveIndex: Int, startOfBranch: Int, endOfBranch: Int)

    /// The branches of the `#if` block at the given index
    func conditionalCompilationBranches(at ifIndex: Int) -> [ConditionalCompilationBranch]? {
        guard let directives = conditionalCompilationDirectives(at: ifIndex) else { return nil }
        var branches = [ConditionalCompilationBranch]()
        for (directiveIndex, nextDirectiveIndex) in zip(directives, directives.dropFirst()) {
            // Each directive must be on its own line
            let endOfDirective = endOfLine(at: directiveIndex)
            guard endOfDirective < nextDirectiveIndex else { return nil }
            branches.append((directiveIndex: directiveIndex, startOfBranch: endOfDirective, endOfBranch: nextDirectiveIndex))
        }
        return branches
    }

    /// The index of the `#endif` of the `#if` block at the given index, if the block
    /// only contains attributes of the declaration that directly follows it, like:
    ///
    ///     #if hasAttribute(nonexhaustive)
    ///         @nonexhaustive
    ///     #endif
    ///     public enum Kind { ... }
    ///
    func endOfConditionalAttributeBlock(at ifIndex: Int, followedByDeclaration: Bool = true) -> Int? {
        guard tokens[ifIndex] == .startOfScope("#if"),
              let firstTokenInBlock = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfLine(at: ifIndex)),
              tokens[firstTokenInBlock].isAttribute || [.keyword("#else"), .keyword("#elseif")].contains(tokens[firstTokenInBlock]),
              let branches = conditionalCompilationBranches(at: ifIndex),
              let endifIndex = branches.last?.endOfBranch
        else { return nil }

        if followedByDeclaration {
            guard let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endifIndex),
                  let declarationIndex = indexOfNextDeclarationStart(after: endifIndex),
                  startOfModifiers(at: declarationIndex, includingAttributes: true) == nextIndex,
                  // Another block of conditional attributes can follow, but not other conditional code
                  tokens[declarationIndex] != .startOfScope("#if") || endOfConditionalAttributeBlock(at: declarationIndex) != nil
            else { return nil }
        }

        var containsAttribute = false
        for branch in branches {
            var index = branch.startOfBranch
            while let attributeIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
                  attributeIndex < branch.endOfBranch
            {
                guard tokens[attributeIndex].isAttribute,
                      let endOfAttribute = endOfAttribute(at: attributeIndex)
                else { return nil }
                containsAttribute = true
                index = endOfAttribute
            }
        }
        return containsAttribute ? endifIndex : nil
    }

    /// The start of any conditional attribute blocks directly before the given index,
    /// or the index itself if there are none
    func startOfConditionalAttributeBlocks(before index: Int, skippingComments: Bool = false) -> Int {
        var startIndex = index
        let precedingTokenType: TokenType = skippingComments ? .nonSpaceOrCommentOrLinebreak : .nonSpaceOrLinebreak
        while let endifIndex = self.index(of: precedingTokenType, before: startIndex),
              tokens[endifIndex] == .endOfScope("#endif"),
              let ifIndex = self.index(of: .startOfScope("#if"), before: endifIndex),
              endOfConditionalAttributeBlock(at: ifIndex) == endifIndex
        {
            startIndex = ifIndex
        }
        return startIndex
    }

    /// Constructs a single expression body can contain besides a plain expression
    struct SingleExpressionOptions: OptionSet {
        let rawValue: Int

        /// A `return` before the expression, like `{ return foo }`.
        /// The branches of an `if` or `switch` use `returnStatementsInConditionalBranches` instead.
        static let returnStatement = SingleExpressionOptions(rawValue: 1 << 0)

        /// An `if` or `switch` expression, like `{ if foo { bar } else { baaz } }`. Requires Swift 5.9.
        static let conditionalExpressions = SingleExpressionOptions(rawValue: 1 << 1)

        /// A `return` in the branches of an `if` or `switch` expression
        static let returnStatementsInConditionalBranches = SingleExpressionOptions(rawValue: 1 << 2)

        /// An `#if` block with an `#else` branch. Requires Swift 5.4.
        /// Unlike an expression, it can't be moved after an `=`, so this only applies to the top
        /// level of the body. The branches of an `if` or `switch` expression can always use them.
        static let conditionalCompilationBlocks = SingleExpressionOptions(rawValue: 1 << 3)
    }

    /// Whether the body of the scope at the given index is a single expression,
    /// like `var foo: Int { bar }`. `allowed` lists any other constructs it can contain.
    func scopeBodyIsSingleExpression(at startOfScopeIndex: Int, allowing allowed: SingleExpressionOptions = []) -> Bool {
        guard let endOfScopeIndex = endOfScope(at: startOfScopeIndex) else { return false }
        let startOfBody = startOfBody(atStartOfScope: startOfScopeIndex)
        return isSingleExpression(in: startOfBody + 1 ..< endOfScopeIndex, allowing: allowed)
    }

    /// Whether the tokens in the given range are a single expression, like the body of a scope
    /// or branch. The upper bound is the token that ends the body, like a closing `}`.
    func isSingleExpression(in range: Range<Int>, allowing allowed: SingleExpressionOptions = []) -> Bool {
        guard var startIndex = index(of: .nonSpaceOrCommentOrLinebreak, in: range) else { return false }

        let endIndex: Int
        if tokens[startIndex] == .startOfScope("#if") {
            // Without an `#else`, the body would be empty when no condition is met
            guard allowed.contains(.conditionalCompilationBlocks),
                  options.swiftVersion >= "5.4",
                  let branches = conditionalCompilationBranches(at: startIndex),
                  let lastBranch = branches.last,
                  tokens[lastBranch.directiveIndex] == .keyword("#else"),
                  branches.allSatisfy({ branch in
                      isSingleExpression(in: branch.startOfBranch + 1 ..< branch.endOfBranch, allowing: allowed)
                  })
            else { return false }
            endIndex = lastBranch.endOfBranch
        } else {
            if tokens[startIndex] == .keyword("return") {
                guard allowed.contains(.returnStatement),
                      let expressionIndex = index(of: .nonSpaceOrCommentOrLinebreak, in: startIndex + 1 ..< range.upperBound)
                else { return false }
                startIndex = expressionIndex
            }

            if conditionalBranches(at: startIndex) != nil {
                guard let endOfConditional = endOfConditionalExpression(at: startIndex, allowing: allowed) else {
                    return false
                }
                endIndex = endOfConditional
            } else {
                guard let expressionRange = parseExpressionRange(startingAt: startIndex) else { return false }
                endIndex = expressionRange.upperBound
            }
        }

        return index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex) == range.upperBound
    }

    /// The end of the `if` or `switch` expression at the given index, or `nil` if it isn't valid.
    /// An `if` needs an `else`, and each branch must be a single expression or throw an error.
    func endOfConditionalExpression(at startIndex: Int, allowing allowed: SingleExpressionOptions) -> Int? {
        guard allowed.contains(.conditionalExpressions),
              options.swiftVersion >= "5.9",
              let branches = conditionalBranches(at: startIndex),
              let lastBranch = branches.last,
              let keywordIndex = index(in: startIndex ..< lastBranch.endOfBranch, where: {
                  [.keyword("if"), .keyword("switch")].contains($0)
              }),
              conditionalBranchesAreExhaustive(conditionKeywordIndex: keywordIndex, branches: branches)
        else { return nil }

        var branchAllowed = allowed.union(.conditionalCompilationBlocks)
        if allowed.contains(.returnStatementsInConditionalBranches) {
            branchAllowed.insert(.returnStatement)
        } else {
            branchAllowed.remove(.returnStatement)
        }

        let branchesAreExpressions = branches.allSatisfy { branch in
            let range = branch.startOfBranch + 1 ..< branch.endOfBranch
            return !conditionalBranchHasUnsupportedCastOperator(startOfScopeIndex: branch.startOfBranch)
                && (isSingleExpression(in: range, allowing: branchAllowed) || isThrowingBranch(branch))
        }
        return branchesAreExpressions ? lastBranch.endOfBranch : nil
    }

    /// A throwing branch may have statements before its final `throw`, but none may return from the enclosing function.
    func isThrowingBranch(_ branch: ConditionalBranch) -> Bool {
        guard let lastTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: branch.endOfBranch),
              lastTokenIndex > branch.startOfBranch,
              let errorRange = parseExpressionRange(endingAt: lastTokenIndex),
              let throwIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: errorRange.lowerBound),
              throwIndex > branch.startOfBranch,
              tokens[throwIndex] == .keyword("throw")
        else { return false }

        return !(branch.startOfBranch + 1 ..< throwIndex).contains { i in
            tokens[i] == .keyword("return") && !indexIsWithinNestedClosure(i, startOfScopeIndex: branch.startOfBranch)
        }
    }

    /// Whether or not the conditional statement that starts at the given index
    /// has branches that are exhaustive
    func conditionalBranchesAreExhaustive(
        conditionKeywordIndex: Int,
        branches: [Formatter.ConditionalBranch]
    ) -> Bool {
        // Switch statements are compiler-guaranteed to be exhaustive
        if tokens[conditionKeywordIndex] == .keyword("switch") {
            return true
        }

        // If statements are only exhaustive if the last branch
        // is `else` (not `else if`).
        else if tokens[conditionKeywordIndex] == .keyword("if"),
                let lastCondition = branches.last,
                let tokenBeforeLastCondition = index(of: .nonSpaceOrCommentOrLinebreak, before: lastCondition.startOfBranch)
        {
            return tokens[tokenBeforeLastCondition] == .keyword("else")
        }

        return false
    }

    /// Parses all of the declarations in the source file.
    ///
    /// The result is shared between rules until the tokens or a declaration's range change.
    /// Files containing directives are parsed per-rule, since disabled regions are excluded.
    /// Set `_useForEachToken` to false for read-only queries inside token iteration.
    func parseDeclarations(_useForEachToken: Bool = true) -> [Declaration] {
        let cacheable = canCacheDeclarations
        if cacheable, !derivedCaches.declarationsAreStale,
           let cached = derivedCaches.declarations, cached.mutationCount == mutationCount
        {
            return cached.value
        }
        let declarations = parseDeclarations(in: tokens.indices, _useForEachToken: _useForEachToken)
        if cacheable {
            derivedCaches.declarations = (mutationCount, declarations)
            derivedCaches.declarationsAreStale = false
        }
        return declarations
    }

    /// Parses the declarations in the given range.
    func parseDeclarations(in range: Range<Int>) -> [Declaration] {
        parseDeclarations(in: range, _useForEachToken: true)
    }

    /// Parses the declarations in the given range.
    ///
    /// Uses `forEachToken` to iterate through the tokens in the given range.
    /// This enables declarations to read the `isEnabled` state from comment directives.
    /// This can be disabled with `_useForEachToken: false` to avoid reentrancy if you
    /// need to call `parseDeclarations` from within an existing `forEachToken` call.
    func parseDeclarations(in range: Range<Int>, _useForEachToken: Bool) -> [Declaration] {
        // A temporary declaration value. We can't create a `DeclarationV2` directly
        // within the `forEachToken` call, since `forEachToken` doesn't support reentrancy.
        struct _Declaration {
            let keyword: String
            let keywordIndex: Int
            let range: ClosedRange<Int>
        }

        var declarations = [_Declaration]()
        var startOfDeclaration = range.lowerBound

        let isDeclarationStart = { [self] (index: Int, token: Token) in
            token.isDeclarationTypeKeyword
                // Conditional attributes are part of the declaration that follows them.
                // `indexOfNextDeclarationStart` still treats them as a declaration start,
                // so the previous declaration ends before the `#if`.
                || (token == .startOfScope("#if") && endOfConditionalAttributeBlock(at: index) == nil)
                || isFreestandingMacroExpansion(at: index, in: range)
        }

        let handleIndex = { [self] (index: Int, token: Token) in
            // Tokens between the end of the previous declaration and this index are at the
            // same scope unless one of them opens a scope that is still unclosed at `index`.
            guard range.contains(index),
                  index >= startOfDeclaration,
                  isDeclarationStart(index, token),
                  lastIndex(in: startOfDeclaration ..< index, where: \.isStartOfScope) == nil
            else {
                return
            }

            let keywordIndex = index
            let declarationKeyword = declarationType(at: keywordIndex) ?? token.string
            let endOfDeclaration = _endOfDeclarationInTypeBody(atDeclarationKeyword: keywordIndex)

            let declarationRange = startOfDeclaration ... min(endOfDeclaration ?? .max, range.upperBound - 1)
            startOfDeclaration = declarationRange.upperBound + 1

            // If the current rule is disabled at this index, don't keep the declaration.
            // This makes it easy for parseDeclarations-based rules to support directives
            // like disable and disable:next.
            if isEnabled {
                declarations.append(_Declaration(
                    keyword: declarationKeyword,
                    keywordIndex: keywordIndex,
                    range: declarationRange
                ))
            }
        }

        if _useForEachToken {
            forEachToken(in: range, onlyWhereEnabled: false) { index, token in
                handleIndex(index, token)
            }
        } else {
            for index in range.clamped(to: tokens.indices) {
                handleIndex(index, tokens[index])
            }
        }

        return declarations.map { declaration in
            // If this declaration represents a type, we need to parse its inner declarations as well.
            if Token.swiftTypeKeywords.contains(declaration.keyword),
               let bodyOpenBrace = self.index(of: .startOfScope("{"), after: declaration.keywordIndex),
               let endOfScope = endOfScope(at: bodyOpenBrace)
            {
                // The type body excludes any leading linebreaks or trailing spaces.
                let body: [Declaration]
                if let startOfBody = self.index(of: .nonLinebreak, after: bodyOpenBrace),
                   let endOfBody = self.index(of: .nonSpace, before: endOfScope),
                   startOfBody <= endOfBody
                {
                    body = parseDeclarations(
                        in: Range(startOfBody ... endOfBody),
                        _useForEachToken: _useForEachToken
                    )
                } else {
                    body = parseDeclarations(
                        in: (bodyOpenBrace + 1) ..< endOfScope,
                        _useForEachToken: _useForEachToken
                    )
                }

                return TypeDeclaration(
                    keyword: declaration.keyword,
                    range: declaration.range,
                    body: body,
                    formatter: self
                )
            }

            // If this declaration represents a conditional compilation block,
            // we also have to parse its inner declarations.
            else if declaration.keyword == "#if",
                    let endOfScope = endOfScope(at: declaration.keywordIndex)
            {
                // The conditional compilation body excludes any leading linebreaks or trailing spaces.
                let body: [Declaration]
                if let startOfBody = self.index(of: .nonLinebreak, after: endOfLine(at: declaration.keywordIndex)),
                   let endOfBody = self.index(of: .nonSpace, before: endOfScope),
                   startOfBody <= endOfBody
                {
                    body = parseDeclarations(
                        in: Range(startOfBody ... endOfBody),
                        _useForEachToken: _useForEachToken
                    )
                } else {
                    body = parseDeclarations(
                        in: (endOfLine(at: declaration.keywordIndex) + 1) ..< endOfScope,
                        _useForEachToken: _useForEachToken
                    )
                }

                return ConditionalCompilationDeclaration(
                    range: declaration.range,
                    body: body,
                    formatter: self
                )
            }

            else {
                return SimpleDeclaration(
                    keyword: declaration.keyword,
                    range: declaration.range,
                    formatter: self
                )
            }
        }
        .filter(\.isValid)
    }

    /// Returns the end index of the `Declaration` containing `declarationKeywordIndex`.
    /// This is mostly an implementation detail of `parseDeclarations` and only correctly
    /// handles declarations within type bodies (not within function bodies).
    ///  - The token at `declarationKeywordIndex` must be a declaration start,
    ///    e.g. a keyword like `let`, `var`, `func`, `#if`, or a freestanding macro expansion.
    func _endOfDeclarationInTypeBody(atDeclarationKeyword declarationKeywordIndex: Int) -> Int? {
        assert(tokens[declarationKeywordIndex].isDeclarationTypeKeyword
            || tokens[declarationKeywordIndex] == .startOfScope("#if")
            || tokens[declarationKeywordIndex].string.isMacro)

        // Get declaration keyword
        var searchIndex = declarationKeywordIndex
        let declarationKeyword = declarationType(at: declarationKeywordIndex) ?? tokens[declarationKeywordIndex].string
        var endOfDeclaration: Int?
        switch tokens[declarationKeywordIndex] {
        case .startOfScope("#if"):
            // For conditional compilation blocks, the `declarationKeyword` _is_ the `startOfScope`
            // so we can immediately skip to the corresponding #endif
            if let endOfConditionalCompilationScope = endOfScope(at: declarationKeywordIndex) {
                searchIndex = endOfConditionalCompilationScope
            }
        case .keyword("class") where declarationKeyword != "class":
            // Most declarations will include exactly one token that `isDeclarationTypeKeyword` in
            //  - `class func` methods will have two (and the first one will be incorrect!)
            searchIndex = index(of: .keyword(declarationKeyword), after: declarationKeywordIndex) ?? searchIndex
        case .keyword("import"):
            // Symbol imports (like `import class Module.Type`) will have an extra `isDeclarationTypeKeyword`
            // immediately following their `declarationKeyword`, so we need to skip them.
            if let symbolTypeKeywordIndex = index(of: .nonSpaceOrComment, after: declarationKeywordIndex),
               tokens[symbolTypeKeywordIndex].isDeclarationTypeKeyword
            {
                searchIndex = symbolTypeKeywordIndex
            }
        case .keyword("protocol"), .keyword("struct"), .keyword("actor"),
             .keyword("enum"), .keyword("extension"):
            if let scopeStart = index(of: .startOfScope("{"), after: declarationKeywordIndex) {
                searchIndex = endOfScope(at: scopeStart) ?? searchIndex
            }
        case .keyword("let"), .keyword("var"):
            if let propertyDeclaration = parsePropertyDeclaration(atIntroducerIndex: declarationKeywordIndex) {
                searchIndex = propertyDeclaration.range.upperBound
                endOfDeclaration = propertyDeclaration.range.upperBound
            }
        case let keyword where keyword.isFunctionDeclarationKeyword:
            if let functionDeclaration = parseFunctionDeclaration(keywordIndex: declarationKeywordIndex) {
                searchIndex = functionDeclaration.range.upperBound
                endOfDeclaration = functionDeclaration.range.upperBound
            }
        case let .keyword(keyword) where keyword.isMacro:
            if let expressionRange = parseExpressionRange(startingAt: declarationKeywordIndex) {
                searchIndex = expressionRange.upperBound
                endOfDeclaration = expressionRange.upperBound
            }
        default:
            break
        }

        let nextDeclarationKeywordIndex = indexOfNextDeclarationStart(after: searchIndex)

        // If this is the last declaration in the type body, return nil to ensure we include all remaining tokens in the type body.
        if nextDeclarationKeywordIndex == nil {
            return nil
        }

        // Search for the next declaration so we know where this declaration ends
        // (the token before the first token of the following declaration).
        if let nextDeclarationKeywordIndex,
           let lastSignificantIndexBeforeNextDeclaration = index(
               before: startOfModifiers(at: nextDeclarationKeywordIndex, includingAttributes: true),
               where: { !$0.isSpaceOrCommentOrLinebreak }
           )
        {
            let lastIndexBeforeNextDeclaration: Int
            if tokens[lastSignificantIndexBeforeNextDeclaration] == .delimiter(";") {
                lastIndexBeforeNextDeclaration = lastSignificantIndexBeforeNextDeclaration
            } else {
                lastIndexBeforeNextDeclaration = endOfLine(at: lastSignificantIndexBeforeNextDeclaration)
            }

            // If we have an existing `endOfDeclaration` index from a parsing implementation like
            // `parsePropertyDeclaration` or `parseFunctionDeclaration`, prefer that index.
            if let existingEndOfDeclarationValue = endOfDeclaration {
                endOfDeclaration = max(existingEndOfDeclarationValue, lastIndexBeforeNextDeclaration)
            } else {
                endOfDeclaration = lastIndexBeforeNextDeclaration
            }
        }

        // Prefer keeping linebreaks at the end of a declaration's tokens,
        // instead of the start of the next declaration's tokens.
        //  - This includes any spaces on blank lines, but doesn't include the
        //    indentation associated with the next declaration.
        while let linebreakSearchIndex = endOfDeclaration,
              token(at: linebreakSearchIndex + 1)?.isSpaceOrLinebreak == true
        {
            // Only spaces between linebreaks (e.g. spaces on blank lines) are included
            if token(at: linebreakSearchIndex + 1)?.isSpace == true {
                guard token(at: linebreakSearchIndex)?.isLinebreak == true,
                      token(at: linebreakSearchIndex + 2)?.isLinebreak == true
                else { break }
            }

            endOfDeclaration = linebreakSearchIndex + 1
        }

        return endOfDeclaration
    }

    /// Whether the token at the given index is a freestanding macro expansion
    /// that can appear as a declaration in a declaration body.
    func isFreestandingMacroExpansion(at index: Int, in range: Range<Int>) -> Bool {
        guard range.contains(index),
              tokens[index].string.isMacro
        else { return false }

        guard let previousIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              range.contains(previousIndex)
        else { return true }

        if token(at: previousIndex) == .delimiter(";") {
            return true
        }

        guard tokens[previousIndex ..< index].contains(where: \.isLinebreak),
              token(at: previousIndex)?.isOperator(ofType: .infix) != true,
              token(at: previousIndex) != .delimiter(",")
        else { return false }

        return true
    }

    /// Returns the next declaration start following the given index.
    func indexOfNextDeclarationStart(after index: Int) -> Int? {
        var searchIndex = index

        while let nextDeclarationIndex = self.index(after: searchIndex, where: {
            $0.isDeclarationTypeKeyword || $0 == .startOfScope("#if") || $0.string.isMacro
        }) {
            if tokens[nextDeclarationIndex].isDeclarationTypeKeyword
                || tokens[nextDeclarationIndex] == .startOfScope("#if")
                || isFreestandingMacroExpansion(at: nextDeclarationIndex, in: tokens.indices)
            {
                return nextDeclarationIndex
            }

            searchIndex = nextDeclarationIndex
        }

        return nil
    }

    /// Parses the inner-most type that contains the given index.
    func parseEnclosingType(containing index: Int, declarations: [Declaration]? = nil) -> TypeDeclaration? {
        guard let startOfScope = startOfScope(at: index) else { return nil }

        if let typeKeyword = indexOfLastSignificantKeyword(at: startOfScope, excluding: ["where"]),
           Token.swiftTypeKeywords.contains(tokens[typeKeyword].string),
           let bodyOpenBrace = self.index(of: .startOfScope("{"), after: typeKeyword),
           let endOfScope = endOfScope(at: bodyOpenBrace)
        {
            if let type = declarations?.declaration(containing: typeKeyword)?.asTypeDeclaration,
               type.keywordIndex == typeKeyword
            {
                return type
            }
            // When parsing the body, use `_useForEachToken: false` to enable
            // `parseEnclosingType` to be called from within `forEachToken` loops.
            return TypeDeclaration(
                keyword: tokens[typeKeyword].string,
                range: startOfModifiers(at: typeKeyword, includingAttributes: true) ... endOfScope,
                body: parseDeclarations(in: (bodyOpenBrace + 1) ..< endOfScope, _useForEachToken: false),
                formatter: self
            )
        }

        else {
            return parseEnclosingType(containing: startOfScope, declarations: declarations)
        }
    }

    /// Whether the given type conforms to View
    func isViewType(_ type: TypeDeclaration?) -> Bool {
        guard let type else { return false }
        return type.conformances.contains { conformance in
            conformance.conformance.string == "View"
        }
    }

    /// Whether the given type conforms to ViewModifier
    func isViewModifierType(_ type: TypeDeclaration?) -> Bool {
        guard let type else { return false }
        return type.conformances.contains { conformance in
            conformance.conformance.string == "ViewModifier"
        }
    }

    /// Finds the index of a @ViewBuilder (or equivalent @ContentBuilder) attribute for the given declaration, if present
    func indexOfViewBuilderAttribute(for declaration: Declaration) -> Int? {
        let startOfModifiers = declaration.startOfModifiersIndex(includingAttributes: true)
        let keywordIndex = declaration.keywordIndex

        var index = startOfModifiers
        while index < keywordIndex {
            if ["@ViewBuilder", "@ContentBuilder"].contains(tokens[index].string) {
                return index
            }
            index += 1
        }
        return nil
    }

    // MARK: - Result builders

    /// Keywords that can't appear in a result builder body. Result builders support `if` and
    /// `switch` statements, but have no equivalent for other control flow, and the result
    /// builder transform is skipped entirely for bodies with an explicit `return`.
    static let resultBuilderIncompatibleKeywords: Set<String> = [
        "return", "guard", "for", "while", "repeat", "do", "defer", "throw",
    ]

    /// The scope that a result builder attribute on the given declaration would apply to,
    /// along with the type that scope returns. A result builder can only be applied to a
    /// read-only `var`, `func` or `subscript`, so this is `nil` for any other declaration.
    func resultBuilderTarget(of declaration: Declaration) -> (returnType: TypeName, scopeRange: ClosedRange<Int>)? {
        let returnType: TypeName?
        let bodyScope: ClosedRange<Int>?

        switch declaration.keyword {
        case "var":
            let property = declaration.parsePropertyDeclaration()
            returnType = property?.type
            bodyScope = property?.body?.scopeRange
        case "func", "subscript":
            let function = parseFunctionDeclaration(keywordIndex: declaration.keywordIndex)
            returnType = function?.returnType
            bodyScope = function?.bodyRange
        default:
            return nil
        }

        guard let returnType, let bodyScope, let scopeRange = getterScope(inBodyScope: bodyScope) else {
            return nil
        }

        return (returnType, scopeRange)
    }

    /// The scope of the getter within the given declaration body, which is either the body
    /// itself or the body of an explicit `get` accessor. `nil` if the declaration is stored,
    /// or has any other accessor, since those can't have a result builder applied.
    func getterScope(inBodyScope bodyScope: ClosedRange<Int>) -> ClosedRange<Int>? {
        guard let firstIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: bodyScope.lowerBound),
              firstIndex != bodyScope.upperBound
        else { return nil }

        guard isAccessorKeyword(at: firstIndex) else { return bodyScope }

        guard tokens[firstIndex].string == "get",
              let startOfGetter = index(of: .nonSpaceOrCommentOrLinebreak, after: firstIndex),
              tokens[startOfGetter] == .startOfScope("{"),
              let endOfGetter = endOfScope(at: startOfGetter),
              index(of: .nonSpaceOrCommentOrLinebreak, after: endOfGetter) == bodyScope.upperBound
        else { return nil }

        return startOfGetter ... endOfGetter
    }

    /// Whether a scope body supports a result builder, ignoring nested closures and declarations.
    func scopeBodySupportsResultBuilder(
        at startOfScopeIndex: Int,
        incompatibleKeywords: Set<String> = Formatter.resultBuilderIncompatibleKeywords
    ) -> Bool {
        guard let endOfScopeIndex = endOfScope(at: startOfScopeIndex) else { return false }

        // `if` / `switch` branches are built by the result builder, so this walks into them,
        // but closures and nested declarations are their own scope and are stepped over.
        var index = startOfScopeIndex + 1
        while index < endOfScopeIndex {
            if tokens[index] == .startOfScope("{"),
               isStartOfClosure(at: index) || isStartOfDeclarationBody(at: index),
               let endOfNestedScope = endOfScope(at: index)
            {
                index = endOfNestedScope
            } else if case let .keyword(keyword) = tokens[index],
                      incompatibleKeywords.contains(keyword)
            {
                return false
            }
            index += 1
        }

        return true
    }

    /// Whether the given declaration already has a result builder attribute like `@ViewBuilder`.
    /// Result builder types conventionally have names ending in `Builder`.
    func hasResultBuilderAttribute(_ declaration: Declaration) -> Bool {
        let startOfModifiers = declaration.startOfModifiersIndex(includingAttributes: true)
        return (startOfModifiers ..< declaration.keywordIndex).contains(where: {
            tokens[$0].string.hasSuffix("Builder")
        })
    }

    /// Inserts a result builder attribute like `@ViewBuilder` on its own line at the given index,
    /// which must be the start of the declaration's modifiers.
    func insertResultBuilderAttribute(_ attribute: String, at index: Int) {
        // Any existing indentation before the insertion point now indents the attribute,
        // so the declaration that follows needs its own copy of the indentation.
        let currentIndent = currentIndentForLine(at: index)

        // Attributes are represented as `.keyword` tokens (e.g. `@objc`, `@main`). Inserting an
        // `.identifier` instead causes other rules like `organizeDeclarations` to misparse the
        // declaration and insert a spurious blank line after the attribute.
        var tokensToInsert: [Token] = [.keyword(attribute), linebreakToken(for: index)]
        if !currentIndent.isEmpty {
            tokensToInsert.append(.space(currentIndent))
        }
        insert(tokensToInsert, at: index)
    }

    // MARK: -

    /// Whether or not the comment starting at the given index is a doc comment
    func isDocComment(startOfComment: Int) -> Bool {
        let commentToken = tokens[startOfComment]
        guard commentToken == .startOfScope("//") || commentToken == .startOfScope("/*") else {
            return false
        }

        // Doc comment tokens like `///` and `/**` aren't parsed as a
        // single `.startOfScope` token -- they're parsed as:
        // `.startOfScope("//"), .commentBody("/ ...")` or
        // `.startOfScope("/*"), .commentBody("* ...")`
        let startOfDocCommentBody: String
        switch commentToken.string {
        case "//":
            startOfDocCommentBody = "/"
        case "/*":
            startOfDocCommentBody = "*"
        default:
            return false
        }

        guard let commentBody = token(at: startOfComment + 1),
              commentBody.isCommentBody
        else { return false }

        return commentBody.string.hasPrefix(startOfDocCommentBody)
    }

    struct ImportRange: Comparable {
        var module: String
        var range: Range<Int>
        var attributes: [String]
        var accessLevel: String?

        var isTestable: Bool {
            attributes.contains("@testable")
        }

        var isSPI: Bool {
            attributes.contains("@_spi")
        }

        var isAttributed: Bool {
            !attributes.isEmpty
        }

        var attributeSortKey: String {
            attributes.joined(separator: " ")
        }

        static func < (lhs: ImportRange, rhs: ImportRange) -> Bool {
            let la = lhs.module.lowercased()
            let lb = rhs.module.lowercased()
            return la == lb ? lhs.module < rhs.module : la < lb
        }
    }

    /// A property of the format `(let|var) identifier: Type = expression { ... }`.
    ///  - `: Type`, `= expression`, and the following `{ ... }` body are optional
    struct PropertyDeclaration {
        /// The start index for this property's list of modifiers.
        /// If there are no modifiers, `startOfModifiersIndex` is just `introducerIndex`.
        let startOfModifiersIndex: Int

        /// The index of the `let` or `var` keyword
        let introducerIndex: Int

        /// The identifier / name of this property.
        let identifier: String

        /// The index of this property's identifier / name.
        let identifierIndex: Int

        /// The colon that precedes the type, if present.
        let colonIndex: Int?

        /// Information about the property's type definition, if written explicitly.
        let type: TypeName?

        /// Auto-updating range for the property's type.
        let typeRange: AutoUpdatingRange?

        /// Information about the value following the property's `=` token, if present.
        let value: (assignmentIndex: Int, expressionRange: ClosedRange<Int>)?

        /// Information about the body following the property, which can include
        /// `get`, `set`, `willSet`, `didSet` blocks, or just a single getter.
        ///  - `scopeRange` is the range starting at the `{` token and ending at the `}` token.
        ///  - `range` is the range of tokens inside the body scope.
        let body: (scopeRange: ClosedRange<Int>, range: ClosedRange<Int>)?

        var range: ClosedRange<Int> {
            if let bodyScopeRange = body?.scopeRange {
                return startOfModifiersIndex ... bodyScopeRange.upperBound
            } else if let value {
                return startOfModifiersIndex ... value.expressionRange.upperBound
            } else if let typeRange {
                return startOfModifiersIndex ... typeRange.range.upperBound
            } else {
                return startOfModifiersIndex ... identifierIndex
            }
        }
    }

    /// Parses a property of the format `(let|var) identifier: Type = expression`
    /// starting at the given introducer index (the `let` / `var` keyword).
    ///
    /// Does not attempt to parse less-common property declarations that define multiple identifiers,
    /// like `let (foo, bar) = (1, 2)` or `let foo: Foo, bar: Bar`.
    func parsePropertyDeclaration(atIntroducerIndex introducerIndex: Int) -> PropertyDeclaration? {
        guard ["let", "var"].contains(tokens[introducerIndex].string),
              let propertyIdentifierIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: introducerIndex),
              let propertyIdentifier = token(at: propertyIdentifierIndex),
              propertyIdentifier.isIdentifier
        else { return nil }

        var typeInformation: (colonIndex: Int, type: TypeName, range: AutoUpdatingRange)?

        if let colonIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: propertyIdentifierIndex),
           tokens[colonIndex] == .delimiter(":"),
           let startOfTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
           let type = parseType(at: startOfTypeIndex)
        {
            typeInformation = (
                colonIndex: colonIndex,
                type: type,
                range: AutoUpdatingRange(range: type.range, formatter: self)
            )
        }

        let endOfTypeOrIdentifier = typeInformation?.range.upperBound ?? propertyIdentifierIndex
        var valueInformation: (assignmentIndex: Int, expressionRange: ClosedRange<Int>)?

        if let assignmentIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfTypeOrIdentifier),
           tokens[assignmentIndex] == .operator("=", .infix),
           let startOfExpression = index(of: .nonSpaceOrCommentOrLinebreak, after: assignmentIndex),
           let expressionRange = parseExpressionRange(startingAt: startOfExpression, allowConditionalExpressions: true)
        {
            valueInformation = (
                assignmentIndex: assignmentIndex,
                expressionRange: expressionRange
            )
        }

        let endOfTypeOrIdentifierOrValue = valueInformation?.expressionRange.upperBound ?? endOfTypeOrIdentifier
        var body: (scopeRange: ClosedRange<Int>, range: ClosedRange<Int>)?

        if let startOfBodyIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfTypeOrIdentifierOrValue),
           tokens[startOfBodyIndex] == .startOfScope("{"),
           let endOfScope = endOfScope(at: startOfBodyIndex)
        {
            let bodyRange = startOfBodyIndex ... endOfScope

            let rangeInsideBody: ClosedRange<Int>
            if startOfBodyIndex + 1 != endOfScope {
                if let firstTokenInBody = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfBodyIndex),
                   let lastTokenInBody = index(of: .nonSpaceOrCommentOrLinebreak, before: endOfScope),
                   firstTokenInBody <= lastTokenInBody
                {
                    rangeInsideBody = firstTokenInBody ... lastTokenInBody
                } else {
                    rangeInsideBody = startOfBodyIndex + 1 ... endOfScope - 1
                }
            } else {
                rangeInsideBody = bodyRange
            }

            body = (bodyRange, rangeInsideBody)
        }

        return PropertyDeclaration(
            startOfModifiersIndex: startOfModifiers(at: introducerIndex, includingAttributes: true),
            introducerIndex: introducerIndex,
            identifier: propertyIdentifier.string,
            identifierIndex: propertyIdentifierIndex,
            colonIndex: typeInformation?.colonIndex,
            type: typeInformation?.type,
            typeRange: typeInformation?.range,
            value: valueInformation,
            body: body
        )
    }

    /// Shared import rules implementation
    func parseImports() -> [[ImportRange]] {
        let cacheable = canCacheDeclarations
        if cacheable, let cached = derivedCaches.imports, cached.mutationCount == mutationCount {
            return cached.value
        }
        let imports = _parseImports()
        if cacheable {
            derivedCaches.imports = (mutationCount, imports)
        }
        return imports
    }

    private func _parseImports() -> [[ImportRange]] {
        var importStack = [[ImportRange]]()
        var importRanges = [ImportRange]()
        forEach(.keyword("import")) { i, _ in
            func pushStack() {
                importStack.append(importRanges)
                importRanges.removeAll()
            }
            // Get start of line
            var startIndex = index(of: .linebreak, before: i) ?? 0
            // Check for attributes
            var previousKeywordIndex = index(of: .keywordOrAttribute, before: i)
            while let previousIndex = previousKeywordIndex {
                var nextStart: Int? // workaround for Swift Linux bug
                if tokens[previousIndex].isAttribute {
                    if previousIndex < startIndex {
                        nextStart = index(of: .linebreak, before: previousIndex) ?? 0
                    }
                    previousKeywordIndex = index(of: .keywordOrAttribute, before: previousIndex)
                    startIndex = nextStart ?? startIndex
                } else if case let .keyword(kw) = tokens[previousIndex],
                          _FormatRules.aclModifiers.contains(kw)
                {
                    // Allow import access modifiers (Swift 6 SE-0409)
                    previousKeywordIndex = index(of: .keywordOrAttribute, before: previousIndex)
                } else if previousIndex >= startIndex {
                    return
                } else {
                    break
                }
            }
            // Gather comments
            let codeStartIndex = startIndex
            var prevIndex = index(of: .linebreak, before: startIndex) ?? 0
            while startIndex > 0,
                  next(.nonSpace, after: prevIndex)?.isComment == true,
                  next(.nonSpaceOrComment, after: prevIndex)?.isLinebreak == true
            {
                if prevIndex == 0, index(of: .startOfScope("#if"), before: startIndex) != nil {
                    break
                }
                startIndex = prevIndex
                prevIndex = index(of: .linebreak, before: startIndex) ?? 0
            }
            // Check if comment is potentially a file header
            if last(.nonSpaceOrCommentOrLinebreak, before: startIndex) == nil {
                for case let .commentBody(body) in tokens[startIndex ..< codeStartIndex] {
                    if body.contains("created") || body.contains("Created") ||
                        body.contains(options.fileInfo.fileName ?? ".swift") ||
                        body.commentDirective == "swift-tools-version"
                    {
                        startIndex = codeStartIndex
                        break
                    }
                }
            }
            // Get end of line
            let endIndex = index(of: .linebreak, after: i) ?? tokens.count
            // Get name
            if let firstPartIndex = index(of: .identifier, after: i) {
                var name = tokens[firstPartIndex].string
                var partIndex = firstPartIndex
                loop: while let nextPartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: partIndex) {
                    switch tokens[nextPartIndex] {
                    case .operator(".", .infix):
                        name += "."
                    case let .identifier(string) where name.hasSuffix("."):
                        name += string
                    default:
                        break loop
                    }
                    partIndex = nextPartIndex
                }
                let range = startIndex ..< endIndex as Range
                let accessLevel: String? = tokens[range].lazy.compactMap(\.importAccessLevel).first
                importRanges.append(ImportRange(
                    module: name,
                    range: range,
                    attributes: tokens[range].compactMap { $0.isAttribute ? $0.string : nil },
                    accessLevel: accessLevel
                ))
            } else {
                // Error
                pushStack()
                return
            }
            if next(.spaceOrCommentOrLinebreak, after: endIndex)?.isLinebreak == true {
                // Blank line after - consider this the end of a block
                pushStack()
                return
            }
            if var nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex) {
                while tokens[nextTokenIndex].isAttribute {
                    // Skip over any arguments to the attribute, e.g. `@_spi(Foo)`
                    guard let endOfAttribute = endOfAttribute(at: nextTokenIndex),
                          let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfAttribute)
                    else {
                        // End of imports
                        pushStack()
                        return
                    }
                    nextTokenIndex = nextIndex
                }
                let nextToken = tokens[nextTokenIndex]
                let isImportKeyword = nextToken == .keyword("import")
                // Access modifiers only continue the import block when they are immediately followed by import.
                let isAccessModifierBeforeImport = nextToken.importAccessLevel != nil &&
                    next(.nonSpaceOrComment, after: nextTokenIndex) == .keyword("import")
                if !isImportKeyword, !isAccessModifierBeforeImport {
                    // End of imports
                    pushStack()
                    return
                }
            }
        }
        // End of imports
        importStack.append(importRanges)
        return importStack
    }

    /// Removes the lines containing the given import group, plus the blank line
    /// that preceded it, if any.
    func removeImportGroupLines(_ group: [Formatter.ImportRange]) {
        // An import's range starts at the linebreak that ends the previous line,
        // so the group's lines start at the following token.
        let startOfLine = group.first!.range.lowerBound
        let endOfLastLine = min(group.last!.range.upperBound + 1, tokens.count)
        let precededByBlankLine = last(.nonSpace, before: startOfLine)?.isLinebreak == true
        removeTokens(in: (precededByBlankLine ? startOfLine : startOfLine + 1) ..< endOfLastLine)
    }

    /// Whether or not the given module is imported in this file
    func hasImport(_ moduleName: String) -> Bool {
        parseImports().contains(where: { importGroup in
            importGroup.contains(where: { importedModule in
                importedModule.module == moduleName
            })
        })
    }

    enum TestingFramework {
        case xcTest
        case swiftTesting
    }

    /// Detects which testing framework is being used in the file
    func detectTestingFramework() -> TestingFramework? {
        let hasTestingImport = hasImport("Testing")
        let hasXCTestImport = hasImport("XCTest")

        // If both frameworks are imported, return nil (ambiguous)
        if hasTestingImport, hasXCTestImport {
            return nil
        }

        if hasTestingImport {
            return .swiftTesting
        } else if hasXCTestImport {
            return .xcTest
        } else {
            return nil
        }
    }

    /// Is this a test function?
    func isTestCase(
        at funcKeywordIndex: Int,
        in functionDecl: FunctionDeclaration,
        for testingFramework: TestingFramework
    ) -> Bool {
        assert(token(at: funcKeywordIndex) == .keyword("func"))
        switch testingFramework {
        case .xcTest:
            guard functionDecl.name?.starts(with: "test") == true,
                  functionDecl.returnType == nil,
                  functionDecl.arguments.isEmpty
            else {
                return false
            }
            return true
        case .swiftTesting:
            return modifiersForDeclaration(at: funcKeywordIndex, contains: "@Test")
        }
    }

    /// Checks if a function name has a disabled test prefix.
    /// Matches patterns like: disable_foo, disableTestFoo, disabled_test_foo, x_test, XtestFoo, _test, etc.
    func hasDisabledPrefix(_ name: String) -> Bool {
        // Functions starting with underscore are considered disabled
        guard !name.hasPrefix("_") else { return true }

        let disabledTestPrefixBases = ["disable", "disabled", "skip", "skipped", "x"]
        let lowercasedName = name.lowercased()
        return disabledTestPrefixBases.contains {
            lowercasedName.hasPrefix($0 + "_") || lowercasedName.hasPrefix($0 + "test")
        }
    }

    /// Determines if a type declaration is likely a simple test case suite.
    func isSimpleTestSuite(_ typeDecl: TypeDeclaration, for testFramework: TestingFramework) -> Bool {
        guard let name = typeDecl.name else { return false }

        // Don't apply to classes likely to be subclassed, since these are unsafe to modify.
        if isLikelyToBeSubclassed(typeDecl) {
            return false
        }

        // A class that's subclassed in another file is a base class, and its members may be used by the subclasses.
        if typeDecl.keyword == "class",
           let typeName = typeDecl.fullyQualifiedName,
           let fileURL = currentFileURL,
           projectIndex(requiring: [.declarations])?.isClassSubclassed(
               named: typeName,
               visibility: effectiveVisibility(of: typeDecl),
               visibleFrom: fileURL
           ) == true
        {
            return false
        }

        // Don't apply to types with parameterized initializers (not test suites)
        let hasParameterizedInit = typeDecl.body.contains {
            $0.keyword == "init" &&
                parseFunctionDeclaration(keywordIndex: $0.keywordIndex)?.arguments.isEmpty == false
        }
        if hasParameterizedInit {
            return false
        }

        // Valid test suffixes for identifying test types
        let testSuffixes = ["Test", "Tests", "TestCase", "TestCases", "Suite"]

        // Checks if a type has at least one function that looks like a test (no arguments, no return type).
        lazy var hasTestLikeFunction = {
            for member in typeDecl.body where member.keyword == "func" {
                guard let functionDecl = parseFunctionDeclaration(keywordIndex: member.keywordIndex) else {
                    continue
                }

                // Check if it has test-like signature (no args, no return type)
                if functionDecl.arguments.isEmpty, functionDecl.returnType == nil {
                    return true
                }
            }
            return false
        }()

        switch testFramework {
        case .xcTest:
            // For XCTest, only process classes (not structs)
            guard typeDecl.keyword == "class" else { return false }

            let conformsToXCTestCase = typeDecl.conformances.contains { $0.conformance.string == "XCTestCase" }
            let hasTestSuffix = testSuffixes.contains { name.hasSuffix($0) }
            let hasOtherConformances = typeDecl.conformances.contains { $0.conformance.string != "XCTestCase" }

            // If it has conformances other than XCTestCase, skip it entirely
            // (methods could be protocol requirements)
            if hasOtherConformances {
                return false
            }

            // If it conforms to XCTestCase only, include it
            if conformsToXCTestCase {
                return true
            }

            // If it has a test suffix and no conformances, check if it has test-like functions
            if hasTestSuffix, typeDecl.conformances.isEmpty {
                return hasTestLikeFunction
            }

            // Otherwise, exclude it
            return false

        case .swiftTesting:
            // For Swift Testing, apply to classes/structs with specific test suffixes
            // but only if they have test-like functions
            if testSuffixes.contains(where: { name.hasSuffix($0) }) {
                return hasTestLikeFunction
            }
            return false
        }
    }

    /// Determines if a type is likely to be subclassed based on naming, documentation, and actual usage.
    /// Returns true if the type should not be marked as final or treated as a regular class/struct.
    func isLikelyToBeSubclassed(_ typeDecl: TypeDeclaration) -> Bool {
        guard let name = typeDecl.name else { return false }

        // An `open` class exists to be subclassed, often from other files or modules
        if typeDecl.modifiers.contains("open") {
            return true
        }

        // Check if name contains "Base" (common convention for base classes)
        if name.contains("Base") {
            return true
        }

        // Check if doc comment mentions base class or subclassing
        if let docCommentRange = typeDecl.docCommentRange {
            let subclassRelatedTerms = ["base", "subclass"]
            let docComment = tokens[docCommentRange].string.lowercased()
            for term in subclassRelatedTerms {
                if docComment.contains(term) {
                    return true
                }
            }
        }

        // Check if this class is actually subclassed in the file
        if typeDecl.keyword == "class" {
            let declarations = parseDeclarations()
            var isSubclassed = false
            declarations.forEachRecursiveDeclaration { declaration in
                guard declaration.keyword == "class" else { return }
                let conformances = parseConformancesOfType(atKeywordIndex: declaration.keywordIndex)
                for conformance in conformances {
                    // Extract base class name from generic types like "Container<String>" -> "Container"
                    let baseClassName = conformance.conformance.tokens.first?.string ?? conformance.conformance.string
                    if baseClassName == name {
                        isSubclassed = true
                    }
                }
            }
            if isSubclassed {
                return true
            }
        }

        return false
    }

    /// Adds imports for the given list of modules to this file if not already present
    func addImports(_ importsToAddIfNeeded: [String]) {
        // Don't add imports in fragments
        if options.fragment {
            return
        }

        let importRanges = parseImports()
        let currentImports = Set(importRanges.flatMap { $0.map(\.module) })

        for importToAddIfNeeded in importsToAddIfNeeded {
            guard !currentImports.contains(importToAddIfNeeded) else { continue }

            let newImport: [Token] = [.keyword("import"), .space(" "), .identifier(importToAddIfNeeded)]

            // If there are any existing imports, add the new import in the existing group
            if let firstImportIndex = index(of: .keyword("import"), after: -1) {
                let startOfFirstImport = startOfModifiers(at: firstImportIndex, includingAttributes: true)
                insert(newImport + [linebreakToken(for: firstImportIndex)], at: startOfFirstImport)
            }

            // Otherwise if there are no imports:
            //  - Make sure to insert the comment after any header comment if present
            //  - Include a blank line after the import
            else {
                let insertionIndex: Int
                if let headerCommentRange = headerCommentTokenRange(), !headerCommentRange.isEmpty {
                    insertionIndex = headerCommentRange.upperBound
                } else {
                    insertionIndex = 0
                }

                let newImportWithBlankLine = newImport + [
                    linebreakToken(for: insertionIndex),
                    linebreakToken(for: insertionIndex),
                ]

                insert(newImportWithBlankLine, at: insertionIndex)
            }
        }
    }

    /// Removes the import for the given module names if present
    func removeImports(_ moduleNames: Set<String>) {
        let imports = parseImports().flatMap { $0 }
        let importsToRemove = imports.filter { moduleNames.contains($0.module) }

        let importsToRemoveByFileOrder = importsToRemove.sorted(by: { lhs, rhs in
            lhs.range.lowerBound < rhs.range.lowerBound
        })

        for importToRemove in importsToRemoveByFileOrder.reversed() {
            removeTokens(in: importToRemove.range)
        }
    }

    /// A fully parsed closure arguments list
    struct ClosureArguments {
        /// The range of the capture list `[...]` if present
        let captureListRange: ClosedRange<Int>?
        /// The index of the last closure attribute, such as `@MainActor` or `@Sendable`
        let globalActorIndex: Int?
        /// The range of the parameters (either bare identifiers or parenthesized list)
        let parametersRange: ClosedRange<Int>?
        /// The indices of individual argument identifiers
        let argumentIndices: [Int]
        /// The range of the return type `-> Type` if present
        let returnTypeRange: ClosedRange<Int>?
        /// The index of the `in` keyword
        let inKeywordIndex: Int
    }

    /// A wildcard does not introduce a binding, but an escaped underscore does.
    func closureParameterNames(_ arguments: ClosureArguments?) -> [String] {
        (arguments?.argumentIndices ?? []).compactMap {
            tokens[$0].string == "_" ? nil : tokens[$0].unescaped()
        }
    }

    /// Parses closure arguments from the `{` start of closure through to the `in` keyword.
    /// Returns nil if the closure has no arguments or if parsing fails.
    func parseClosureArguments(at closureStartIndex: Int) -> ClosureArguments? {
        assert(tokens[closureStartIndex] == .startOfScope("{"))

        var currentIndex = closureStartIndex

        // Closure attributes can appear before the capture list.
        var globalActorIndex: Int?
        while let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              tokens[nextToken].isAttribute
        {
            globalActorIndex = nextToken
            currentIndex = nextToken
        }

        // Parse optional capture list [weak self, unowned bar]
        var captureListRange: ClosedRange<Int>?
        if let firstToken = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
           tokens[firstToken] == .startOfScope("["),
           let captureListEnd = endOfScope(at: firstToken)
        {
            captureListRange = firstToken ... captureListEnd
            currentIndex = captureListEnd
        }

        // Closure attributes can also appear after the capture list.
        while let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              tokens[nextToken].isAttribute
        {
            globalActorIndex = nextToken
            currentIndex = nextToken
        }

        // Now look for arguments - either bare identifiers or parenthesized list
        guard let firstParamToken = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex) else {
            return nil
        }

        var argumentIndices: [Int] = []
        var parametersRange: ClosedRange<Int>?
        var returnTypeRange: ClosedRange<Int>?

        // Case 1: Parenthesized parameters like { (foo: Int, bar: String) in }
        if tokens[firstParamToken] == .startOfScope("(") {
            guard let paramsEnd = endOfScope(at: firstParamToken) else {
                return nil
            }

            parametersRange = firstParamToken ... paramsEnd

            // Parse arguments inside parens
            var argIndex = firstParamToken + 1
            while argIndex < paramsEnd {
                if let nextNonSpace = index(of: .nonSpaceOrCommentOrLinebreak, in: argIndex ..< paramsEnd),
                   tokens[nextNonSpace].isIdentifierOrKeyword
                {
                    // In (_ value: Int), value is the local name. A standalone _: Int is a wildcard.
                    if tokens[nextNonSpace] == .identifier("_"),
                       let name = index(of: .nonSpaceOrCommentOrLinebreak, after: nextNonSpace),
                       tokens[name].isIdentifierOrKeyword
                    {
                        argumentIndices.append(name)
                    } else {
                        argumentIndices.append(nextNonSpace)
                    }

                    // Skip to next comma or end of scope
                    if let nextComma = index(of: .delimiter(","), in: nextNonSpace ..< paramsEnd) {
                        argIndex = nextComma + 1
                    } else {
                        break
                    }
                } else {
                    break
                }
            }

            currentIndex = paramsEnd

            // Skip past throws/rethrows/async keywords and return type
            if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex) {
                var idx = nextTokenIndex
                // Skip throws/rethrows/async (including typed throws like throws(Foo))
                while [.keyword("throws"), .keyword("rethrows"), .identifier("async")].contains(tokens[idx]) {
                    // Handle typed throws: throws(ErrorType)
                    if let parenStart = index(of: .nonSpaceOrCommentOrLinebreak, after: idx),
                       tokens[parenStart] == .startOfScope("("),
                       let parenEnd = endOfScope(at: parenStart),
                       let next = index(of: .nonSpaceOrCommentOrLinebreak, after: parenEnd)
                    {
                        idx = next
                    } else if let next = index(of: .nonSpaceOrCommentOrLinebreak, after: idx) {
                        idx = next
                    } else {
                        break
                    }
                }
                // Skip return type (-> Type)
                if tokens[idx] == .operator("->", .infix),
                   let returnTypeStart = index(of: .nonSpaceOrCommentOrLinebreak, after: idx),
                   let returnType = parseType(at: returnTypeStart)
                {
                    returnTypeRange = nextTokenIndex ... returnType.range.upperBound
                    currentIndex = returnType.range.upperBound
                } else if idx != nextTokenIndex {
                    // Had throws/rethrows/async keywords - advance past them
                    currentIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: idx) ?? currentIndex
                }
            }
        }
        // Case 2: Bare identifiers like { foo, bar in }
        else if tokens[firstParamToken].isIdentifier {
            let paramsStart = firstParamToken
            var paramsEnd = firstParamToken

            // Parse bare identifier list
            var argIndex = firstParamToken
            while argIndex < tokens.count {
                if tokens[argIndex].isIdentifier {
                    argumentIndices.append(argIndex)
                    paramsEnd = argIndex

                    // Check what comes after this identifier
                    if let nextNonSpace = index(of: .nonSpaceOrCommentOrLinebreak, after: argIndex) {
                        if tokens[nextNonSpace] == .delimiter(",") {
                            // Continue to next parameter
                            argIndex = nextNonSpace + 1
                            continue
                        } else if tokens[nextNonSpace] == .keyword("in")
                            || tokens[nextNonSpace] == .operator("->", .infix)
                            || tokens[nextNonSpace] == .keyword("throws")
                            || tokens[nextNonSpace] == .keyword("rethrows")
                            || tokens[nextNonSpace] == .identifier("async")
                        {
                            // Found the end of parameters
                            break
                        } else {
                            // Unexpected token
                            return nil
                        }
                    } else {
                        break
                    }
                } else if tokens[argIndex].isSpaceOrCommentOrLinebreak {
                    argIndex += 1
                } else {
                    // Unexpected token
                    return nil
                }
            }

            if !argumentIndices.isEmpty {
                parametersRange = paramsStart ... paramsEnd
            }

            currentIndex = paramsEnd

            // Skip past throws/rethrows/async keywords and return type
            if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex) {
                var idx = nextTokenIndex
                // Skip throws/rethrows/async (including typed throws like throws(Foo))
                while [.keyword("throws"), .keyword("rethrows"), .identifier("async")].contains(tokens[idx]) {
                    if let parenStart = index(of: .nonSpaceOrCommentOrLinebreak, after: idx),
                       tokens[parenStart] == .startOfScope("("),
                       let parenEnd = endOfScope(at: parenStart),
                       let next = index(of: .nonSpaceOrCommentOrLinebreak, after: parenEnd)
                    {
                        idx = next
                    } else if let next = index(of: .nonSpaceOrCommentOrLinebreak, after: idx) {
                        idx = next
                    } else {
                        break
                    }
                }
                // Skip return type (-> Type)
                if tokens[idx] == .operator("->", .infix),
                   let returnTypeStart = index(of: .nonSpaceOrCommentOrLinebreak, after: idx),
                   let returnType = parseType(at: returnTypeStart)
                {
                    returnTypeRange = nextTokenIndex ... returnType.range.upperBound
                    currentIndex = returnType.range.upperBound
                } else if idx != nextTokenIndex {
                    currentIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: idx) ?? currentIndex
                }
            }
        }

        // Must find 'in' keyword
        guard let inKeywordIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              tokens[inKeywordIndex] == .keyword("in")
        else {
            return nil
        }

        return ClosureArguments(
            captureListRange: captureListRange,
            globalActorIndex: globalActorIndex,
            parametersRange: parametersRange,
            argumentIndices: argumentIndices,
            returnTypeRange: returnTypeRange,
            inKeywordIndex: inKeywordIndex
        )
    }

    /// The names introduced by a capture list and the expressions evaluated in the outer scope.
    func parseClosureCaptures(in range: ClosedRange<Int>) -> [(name: String, referenceRange: Range<Int>)] {
        var captures: [(name: String, referenceRange: Range<Int>)] = []
        var start = range.lowerBound + 1
        while start < range.upperBound {
            let end = index(of: .delimiter(","), in: start ..< range.upperBound) ?? range.upperBound
            let assignment = index(of: .operator("=", .infix), in: start ..< end)
            if let name = lastIndex(in: start ..< (assignment ?? end), where: \.isIdentifier) {
                let referenceRange = assignment.map { $0 + 1 ..< end } ?? (name ..< name + 1)
                captures.append((tokens[name].unescaped(), referenceRange))
            }
            start = end + 1
        }
        return captures
    }

    /// Get the type of the declaration starting at the index of the declaration keyword
    func declarationType(at index: Int) -> String? {
        guard let token = token(at: index), token.isDeclarationTypeKeyword,
              case let .keyword(keyword) = token
        else {
            return nil
        }
        if keyword == "class" {
            var nextIndex = index
            while let i = self.index(of: .nonSpaceOrCommentOrLinebreak, after: nextIndex) {
                let nextToken = tokens[i]
                if nextToken.isDeclarationTypeKeyword {
                    return nextToken.string
                }
                guard nextToken.isModifierKeyword else {
                    break
                }
                nextIndex = i
            }
            return keyword
        }
        return keyword
    }

    /// Gather declared name(s), starting at the index of the declaration keyword
    func namesInDeclaration(at index: Int) -> Set<String>? {
        guard case let .keyword(keyword)? = token(at: index) else {
            return nil
        }
        switch keyword {
        case "let", "var":
            var index = index + 1
            var names = Set<String>()
            processDeclaredVariables(at: &index, names: &names)
            return names
        case "func", "class", "actor", "struct", "enum":
            guard let name = next(.identifier, after: index) else {
                return nil
            }
            return [name.string]
        default:
            return nil
        }
    }

    /// The indices of the `let`, `var` and `func` keywords declaring each name in the file, in source order.
    func variableAndFunctionIndicesByName() -> [String: [Int]] {
        if let cached = derivedCaches.variableAndFunctionIndices, cached.mutationCount == mutationCount {
            return cached.value
        }
        var indices = [String: [Int]]()
        for (index, token) in tokens.enumerated() {
            guard case let .keyword(keyword) = token, ["let", "var", "func"].contains(keyword) else { continue }
            for name in namesInDeclaration(at: index) ?? [] {
                indices[name, default: []].append(index)
            }
        }
        derivedCaches.variableAndFunctionIndices = (mutationCount, indices)
        return indices
    }

    /// The type of scope that a declaration is contained within
    enum DeclarationScope {
        /// The declaration is a top-level global
        case global

        /// The declaration is a member of some type
        case type

        /// The declaration is within some local scope,
        /// like a function body or closure.
        case local
    }

    /// Returns the index of the start of the declaration scope that the given token index is contained by,
    /// and the type (global, type, or local)
    func declarationIndexAndScope(at i: Int) -> (index: Int?, scope: DeclarationScope) {
        // Declarations which have `DeclarationScope.type`
        let typeDeclarations = Set(["class", "actor", "struct", "enum", "protocol", "extension"])

        // back track through tokens until we find a startOfScope("{") that isDeclarationTypeKeyword
        //  - we have to skip scopes that sit between this token and the its actual start of scope,
        //    so we have to keep track of the number of unpaired end scope tokens we have encountered
        var unpairedEndScopeCount = 0
        var currentIndex = i
        var startOfScope: Int?

        while startOfScope == nil, currentIndex > 0 {
            currentIndex -= 1

            if tokens[currentIndex] == .endOfScope("}") {
                unpairedEndScopeCount += 1
            } else if tokens[currentIndex] == .startOfScope("{") {
                if unpairedEndScopeCount == 0 {
                    startOfScope = currentIndex
                } else {
                    unpairedEndScopeCount -= 1
                }
            }
        }

        // If this declaration isn't within any scope, it must be a global.
        guard let startOfScopeIndex = startOfScope else {
            return (nil, isConditionalStatement(at: i) ? .local : .global)
        }

        // Code within closures and conditionals is always local
        if isStartOfClosureOrFunctionBody(at: startOfScopeIndex) || isConditionalStatement(at: startOfScopeIndex) {
            return (nil, .local)
        }

        guard let declarationKeywordIndex = indexOfLastSignificantKeyword(
            at: startOfScopeIndex, excluding: ["where"]
        ) else {
            // Probably a contextual keyword like get, set, didSet, willSet, etc
            return (nil, .local)
        }

        if typeDeclarations.contains(tokens[declarationKeywordIndex].string) {
            return (declarationKeywordIndex, .type)
        } else {
            return (declarationKeywordIndex, .local)
        }
    }

    /// Returns the declaration scope (global, type, or local) that the
    /// given token index is contained by.
    func declarationScope(at i: Int) -> DeclarationScope {
        declarationIndexAndScope(at: i).scope
    }

    /// Indent level to use for wrapped lines at the specified position (based on statement type)
    func linewrapIndent(at index: Int) -> String {
        guard let commaIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index + 1, if: {
                  $0 == .delimiter(",")
              }),
              case let firstToken = startOfLine(at: commaIndex, excludingIndent: true),
              let firstNonBrace = (firstToken ..< commaIndex).first(where: {
                  let token = self.tokens[$0]
                  return !token.isEndOfScope && !token.isSpaceOrComment
              })
        else {
            if next(.nonSpaceOrCommentOrLinebreak, after: index) == .operator(".", .infix),
               var prevIndex = self.index(of: .nonSpaceOrLinebreak, before: index)
            {
                if case .endOfScope = tokens[prevIndex] {
                    prevIndex = self.index(of: .startOfScope, before: index) ?? prevIndex
                }
                if case let lineStart = startOfLine(at: prevIndex, excludingIndent: true),
                   tokens[lineStart] == .operator(".", .infix),
                   self.index(of: .startOfScope, before: index) ?? -1 < lineStart
                {
                    return currentIndentForLine(at: lineStart)
                }
            }
            return options.indent
        }
        if case .endOfScope = tokens[firstToken],
           next(.nonSpaceOrCommentOrLinebreak, after: firstNonBrace - 1) == .delimiter(",")
        {
            return ""
        }
        guard let keywordIndex = lastIndex(in: firstNonBrace ..< commaIndex, where: {
            [.keyword("if"), .keyword("guard"), .keyword("while")].contains($0)
        }) ?? lastIndex(in: firstNonBrace ..< commaIndex, where: {
            [.keyword("let"), .keyword("var"), .keyword("case")].contains($0)
        }), let nextTokenIndex = self.index(of: .nonSpace, after: keywordIndex) else {
            return options.indent
        }
        return spaceEquivalentToTokens(from: firstToken, upTo: nextTokenIndex)
    }

    /// Returns end of last index of Void type declaration starting at specified index, or nil if not Void
    func endOfVoidType(at index: Int) -> Int? {
        switch tokens[index] {
        case .identifier("Void"):
            return index
        case .identifier("Swift"):
            guard let dotIndex = self.index(of: .nonSpaceOrLinebreak, after: index, if: {
                $0 == .operator(".", .infix)
            }), let voidIndex = self.index(of: .nonSpace, after: dotIndex, if: {
                $0 == .identifier("Void")
            }) else { return nil }
            return voidIndex
        case .startOfScope("("):
            guard let nextIndex = self.index(of: .nonSpace, after: index) else {
                return nil
            }
            switch tokens[nextIndex] {
            case .endOfScope(")"):
                return nextIndex
            case .identifier("Void"):
                guard let nextIndex = self.index(of: .nonSpace, after: nextIndex),
                      case .endOfScope(")") = tokens[nextIndex]
                else {
                    return nil
                }
                return nextIndex
            default:
                return nil
            }
        default:
            return nil
        }
    }

    /// Range of tokens forming file header comment
    func headerCommentTokenRange(includingDirectives directives: [String] = []) -> Range<Int>? {
        guard !options.fragment else {
            return nil
        }
        var start = 0
        var lastHeaderTokenIndex = -1
        if var startIndex = index(of: .nonSpaceOrLinebreak, after: -1) {
            if tokens[startIndex] == .startOfScope("#!") {
                guard let endIndex = index(of: .linebreak, after: startIndex) else {
                    return nil
                }
                startIndex = index(of: .nonSpaceOrLinebreak, after: endIndex) ?? endIndex
                start = startIndex
                lastHeaderTokenIndex = startIndex - 1
            }
            switch tokens[startIndex] {
            case .startOfScope("//"):
                if case let .commentBody(body)? = next(.nonSpace, after: startIndex) {
                    updateEnablement(at: startIndex)
                    if !isEnabled || (body.hasPrefix("/") && !body.hasPrefix("//")) ||
                        body.hasPrefix("swift-tools-version")
                    {
                        return nil
                    } else if let directive = body.commentDirective,
                              !directives.contains(directive),
                              directives != ["*"]
                    {
                        break
                    }
                }
                var lastIndex = startIndex
                while let index = index(of: .linebreak, after: lastIndex) {
                    switch token(at: index + 1) ?? .space("") {
                    case .startOfScope("//"):
                        if case let .commentBody(body)? = next(.nonSpace, after: index + 1),
                           let directive = body.commentDirective,
                           !directives.contains(directive),
                           directives != ["*"]
                        {
                            break
                        }
                        lastIndex = index
                        continue
                    case .linebreak:
                        lastHeaderTokenIndex = index + 1
                    case .space where token(at: index + 2)?.isLinebreak == true:
                        lastHeaderTokenIndex = index + 2
                    default:
                        break
                    }
                    break
                }
            case .startOfScope("/*"):
                if case let .commentBody(body)? = next(.nonSpace, after: startIndex) {
                    updateEnablement(at: startIndex)
                    if !isEnabled || (body.hasPrefix("*") && !body.hasPrefix("**")) {
                        return nil
                    } else if body.isCommentDirective {
                        break
                    }
                }
                while let endIndex = index(of: .endOfScope("*/"), after: startIndex) {
                    lastHeaderTokenIndex = endIndex
                    if let linebreakIndex = index(of: .linebreak, after: endIndex) {
                        lastHeaderTokenIndex = linebreakIndex
                    }
                    guard let nextIndex = index(of: .nonSpace, after: lastHeaderTokenIndex) else {
                        break
                    }
                    guard tokens[nextIndex] == .startOfScope("/*") else {
                        if let endIndex = index(of: .nonSpaceOrLinebreak, after: lastHeaderTokenIndex) {
                            lastHeaderTokenIndex = endIndex - 1
                        }
                        break
                    }
                    startIndex = nextIndex
                }
            case .endOfScope("*/"), .linebreak:
                updateEnablement(at: startIndex)
            default:
                break
            }
        }
        return start ..< lastHeaderTokenIndex + 1
    }

    /// Finds the set of single-line comments in the given range matching the given closure
    func singleLineComments(
        in range: Range<Int>,
        matching isMatch: (_ commentBody: String) -> Bool
    ) -> [ClosedRange<Int>] {
        var matches = [ClosedRange<Int>]()

        for commentStartIndex in range {
            guard tokens[commentStartIndex] == .startOfScope("//"),
                  let commentBodyIndex = index(after: commentStartIndex, where: \.isCommentBody)
            else { continue }

            if isMatch(tokens[commentBodyIndex].string) {
                matches.append(commentStartIndex ... commentBodyIndex)
            }
        }

        return matches
    }

    /// Parses the range of the doc comment or regular comment immediately preceding the declaration
    func parseDocCommentRange(forDeclarationAt keywordIndex: Int) -> ClosedRange<Int>? {
        let startOfModifiers = startOfModifiers(at: keywordIndex, includingAttributes: true)

        var parseIndex = startOfConditionalAttributeBlocks(before: startOfModifiers)
        var endOfComment: Int?

        while let endOfPreviousLine = index(of: .linebreak, before: parseIndex),
              let endOfPreviousLineContent = index(of: .nonSpace, before: endOfPreviousLine),
              tokens[endOfPreviousLineContent].isComment,
              let startOfScope = startOfScope(at: endOfPreviousLineContent)
        {
            parseIndex = startOfScope

            if endOfComment == nil {
                endOfComment = endOfPreviousLineContent
            }
        }

        guard let endOfComment else { return nil }
        return parseIndex ... endOfComment
    }

    /// Parses the prorocol composition typealias declaration starting at the given `typealias` keyword index.
    /// Returns `nil` if the given index isn't a protocol composition typealias.
    func parseProtocolCompositionTypealias(at typealiasIndex: Int)
        -> (equalsIndex: Int, andTokenIndices: [Int], endIndex: Int)?
    {
        guard let equalsIndex = index(of: .operator("=", .infix), after: typealiasIndex),
              let startOfType = index(of: .nonSpaceOrCommentOrLinebreak, after: equalsIndex),
              let fullProtocolCompositionType = parseType(at: startOfType)
        else { return nil }

        var andTokenIndices: [Int] = []
        var currentIndex = startOfType

        while let nextType = parseType(at: currentIndex, excludeProtocolCompositions: true),
              let nextAndToken = index(of: .nonSpaceOrCommentOrLinebreak, after: nextType.range.upperBound),
              tokens[nextAndToken] == .operator("&", .infix),
              let tokenAfterAndToken = index(of: .nonSpaceOrCommentOrLinebreak, after: nextAndToken)
        {
            andTokenIndices.append(nextAndToken)
            currentIndex = tokenAfterAndToken
        }

        // If we didn't find any `&` tokens then this isn't a protocol composition typealias.
        guard !andTokenIndices.isEmpty else { return nil }

        return (equalsIndex, andTokenIndices, fullProtocolCompositionType.range.upperBound)
    }

    /// A fully parsed function declaration
    struct FunctionDeclaration {
        /// The index of the `func`, `subscript`, or `init` keyword
        let keywordIndex: Int
        /// The name of the function
        let name: String?
        /// The index of the function name's `identifier` token
        let nameIndex: Int?
        /// The range of of the generic parameters clause (`<...>`) if present
        let genericParameterRange: ClosedRange<Int>?
        /// The range of the function arguments (`(...)`)
        let argumentsRange: ClosedRange<Int> // the range of (...)
        /// The parsed function arguments within `argumentsRange`
        let arguments: [FunctionArgument]
        /// The range of effects keywords (`async`, `throws`, `rethrows`)
        let effectsRange: ClosedRange<Int>?
        /// The effects applied to the function in `effectsRange`
        let effects: Set<String>
        /// The index of the `->` operator if present
        let returnOperatorIndex: Int?
        /// The parsed return type if present
        let returnType: TypeName?
        /// The range of the `where` clause if present
        let whereClauseRange: ClosedRange<Int>?
        /// The range of the function body (`{ ... }`) if present.
        /// A protocol method requirement, or a function with a `@_silgen` attribute, doesn't have a body.
        let bodyRange: ClosedRange<Int>?

        var returnsVoid: Bool {
            [nil, "Void", "Swift.Void", "()"].contains(returnType?.string)
        }

        /// The full range of this declaration
        var range: ClosedRange<Int> {
            let endIndex = bodyRange?.upperBound
                ?? whereClauseRange?.upperBound
                ?? returnType?.range.upperBound
                ?? effectsRange?.upperBound
                ?? argumentsRange.upperBound

            return keywordIndex ... endIndex
        }
    }

    /// A function argument like `with foo: Foo`.
    struct FunctionArgument: Equatable {
        /// The external label of this argument. `nil` if omitted with an `_`.
        let externalLabel: String?

        /// The internal label of this argument. `nil` if omitted with an `_`.
        let internalLabel: String?

        /// The index of the external argument label. If nil, the argument
        /// uses the same label both internally and externally.
        let externalLabelIndex: Int?

        /// The index of the internal argument name. Always present in the grammar.
        let internalLabelIndex: Int

        /// The type of the argument
        var type: TypeName

        /// Any attributes present before the argument, like `@ViewBuilder content: Content`
        var attributes: [String]
    }

    /// The function whose body starts at the given opening brace.
    func functionDeclaration(atBody body: Int) -> FunctionDeclaration? {
        guard let keyword = indexOfLastSignificantKeyword(at: body, excluding: ["throws", "rethrows", "where"]),
              tokens[keyword] == .keyword("func"),
              let function = parseFunctionDeclaration(keywordIndex: keyword),
              function.bodyRange?.lowerBound == body
        else { return nil }
        return function
    }

    /// Parses the function or function-like declaration (`func`, `subscript`, `init`) at the given keyword index
    func parseFunctionDeclaration(keywordIndex: Int) -> FunctionDeclaration? {
        assert(tokens[keywordIndex].isFunctionDeclarationKeyword)
        var currentIndex = keywordIndex

        var nameIndex: Int?
        var name: String?

        // Only function declarations (not subscripts / inits) have names
        if tokens[keywordIndex] == .keyword("func") {
            // The `func` / `subscript` keyword is always followed by the method name
            guard let funcNameIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: keywordIndex) else {
                return nil
            }

            nameIndex = funcNameIndex
            name = tokens[funcNameIndex].string
            currentIndex = funcNameIndex
        }

        // If this is a failable initializer (`init?` or `init!`), skip the unwrap token
        if tokens[keywordIndex] == .keyword("init"),
           let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: keywordIndex),
           tokens[nextToken].isUnwrapOperator
        {
            currentIndex = nextToken
        }

        // Parse the optional generic parameters in `<...>`
        var genericParameterRange: ClosedRange<Int>?
        if let startOfGenericParameters = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
           tokens[startOfGenericParameters] == .startOfScope("<"),
           let endOfGenericParameters = endOfScope(at: startOfGenericParameters)
        {
            genericParameterRange = startOfGenericParameters ... endOfGenericParameters
            currentIndex = endOfGenericParameters
        }

        // All functions have an arguments list, following the optional generic parameters
        guard let startOfArguments = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              tokens[startOfArguments] == .startOfScope("("),
              let endOfArguments = endOfScope(at: startOfArguments)
        else { return nil }

        let argumentsRange = startOfArguments ... endOfArguments
        currentIndex = endOfArguments

        let effects: Set<String>
        let effectsRange: ClosedRange<Int>?

        if let parsedEffects = parseFunctionDeclarationEffectsClause(at: currentIndex) {
            effects = parsedEffects.effects
            effectsRange = parsedEffects.range
            currentIndex = parsedEffects.range.upperBound
        } else {
            effects = []
            effectsRange = nil
        }

        // Parse the optional return type
        let returnOperatorIndex: Int?
        let returnType: TypeName?

        if let parsedReturnType = parseFunctionDeclarationReturnClause(at: currentIndex) {
            returnOperatorIndex = parsedReturnType.returnOperatorIndex
            returnType = parsedReturnType.returnType
            currentIndex = parsedReturnType.returnType.range.upperBound
        } else {
            returnOperatorIndex = nil
            returnType = nil
        }

        // Parse the optional where clause
        var whereClauseRange: ClosedRange<Int>?
        if let whereKeyword = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
           tokens[whereKeyword] == .keyword("where")
        {
            let parsedWhereClauseRange = parseGenericTypes(from: whereKeyword).range
            whereClauseRange = parsedWhereClauseRange
            currentIndex = parsedWhereClauseRange.upperBound
        }

        // Parse the optional body.
        // If this is a protocol declaration, there will be no body.
        var bodyRange: ClosedRange<Int>?
        if let bodyOpenBrace = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
           tokens[bodyOpenBrace] == .startOfScope("{"),
           let bodyClosingBrace = endOfScope(at: bodyOpenBrace)
        {
            bodyRange = bodyOpenBrace ... bodyClosingBrace
        }

        return FunctionDeclaration(
            keywordIndex: keywordIndex,
            name: name,
            nameIndex: nameIndex,
            genericParameterRange: genericParameterRange,
            argumentsRange: argumentsRange,
            arguments: parseFunctionDeclarationArguments(startOfScope: argumentsRange.lowerBound),
            effectsRange: effectsRange,
            effects: effects,
            returnOperatorIndex: returnOperatorIndex,
            returnType: returnType,
            whereClauseRange: whereClauseRange,
            bodyRange: bodyRange
        )
    }

    /// Parses the arguments of the function with its `(` start of scope token at the given index.
    func parseFunctionDeclarationArguments(startOfScope: Int) -> [FunctionArgument] {
        assert(tokens[startOfScope] == .startOfScope("("))
        guard let endOfScope = endOfScope(at: startOfScope) else { return [] }

        var arguments: [FunctionArgument] = []

        var currentIndex = startOfScope
        while let nextArgumentColon = index(of: .delimiter(":"), in: (currentIndex + 1) ..< endOfScope) {
            let colonIndex = nextArgumentColon
            currentIndex = nextArgumentColon

            // If there is only one label, the param has the same internal and external label.
            // If there are two labels, the first one is the external label.
            // We need to exclude attributes from being treated as labels
            guard let internalLabelIndex = index(of: .nonSpaceOrComment, before: colonIndex),
                  tokens[internalLabelIndex].isIdentifier || tokens[internalLabelIndex].string == "_",
                  !tokens[internalLabelIndex].isAttribute
            else { continue }

            var externalLabelIndex = internalLabelIndex
            var hasExplicitExternalLabel = false

            // The labels can be on separate lines
            if let possibleExternalLabelIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: internalLabelIndex),
               tokens[possibleExternalLabelIndex].isIdentifier || tokens[possibleExternalLabelIndex].string == "_",
               // Exclude attributes, including the end of a qualified name like `@Foo.Builder content: Content`
               startOfAttribute(at: possibleExternalLabelIndex) == nil
            {
                externalLabelIndex = possibleExternalLabelIndex
                hasExplicitExternalLabel = true
            }

            // Collect any attributes before the external label, like `@ViewBuilder`.
            var attributes = [String]()
            _ = modifiersForDeclaration(at: externalLabelIndex, contains: { _, modifier in
                if modifier.isAttribute {
                    attributes.append(modifier)
                }
                return false
            })

            guard let startOfType = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
                  let type = parseType(at: startOfType)
            else { continue }

            let identifierString: (Token) -> String? = { token in
                if token.string == "_" {
                    return nil
                } else {
                    return token.unescaped()
                }
            }

            arguments.append(FunctionArgument(
                externalLabel: identifierString(tokens[externalLabelIndex]),
                internalLabel: identifierString(tokens[internalLabelIndex]),
                externalLabelIndex: hasExplicitExternalLabel ? externalLabelIndex : nil,
                internalLabelIndex: internalLabelIndex,
                type: type,
                attributes: attributes
            ))
        }

        return arguments
    }

    func parseFunctionDeclarationEffectsClause(at startIndex: Int) -> (effects: Set<String>, range: ClosedRange<Int>)? {
        // Parse optional `async`, `throws`, `rethrows`, and typed throws `throws(...)` effects.
        var effects = Set<String>()
        var effectsRange: ClosedRange<Int>?

        var currentIndex = startIndex
        let firstIndexAfterArguments = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex)
        while let effectIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              let effect = token(at: effectIndex)?.string,
              ["async", "throws", "rethrows"].contains(effect),
              let firstIndexAfterArguments
        {
            // `throws` can optionally be typed throws with a `(Type)` component
            if effect == "throws",
               let startOfTypedThrows = index(of: .nonSpaceOrCommentOrLinebreak, after: effectIndex),
               tokens[startOfTypedThrows] == .startOfScope("("),
               let endOfTypedThrows = endOfScope(at: startOfTypedThrows)
            {
                effects.insert(tokens[effectIndex ... endOfTypedThrows].string)
                effectsRange = firstIndexAfterArguments ... endOfTypedThrows
                currentIndex = endOfTypedThrows
                continue
            }

            // If an `async` keyword is immediately followed by `let` on the same line, this is probably an `async let` property.
            // It's possible an `async` keyword to be followed by a `let` keyword without being an `async let` property
            // (e.g. if the attached function doesn't have a body), so this seems fundamentally ambiguous in the grammar.
            if effect == "async",
               let nextToken = index(of: .nonSpaceOrComment, after: effectIndex),
               tokens[nextToken] == .keyword("let")
            {
                break
            }

            effects.insert(effect)
            effectsRange = firstIndexAfterArguments ... effectIndex
            currentIndex = effectIndex
        }

        if let effectsRange {
            return (effects: effects, range: effectsRange)
        } else {
            return nil
        }
    }

    func parseFunctionDeclarationReturnClause(at startIndex: Int) -> (returnOperatorIndex: Int, returnType: TypeName)? {
        guard let returnIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startIndex),
              tokens[returnIndex] == .operator("->", .infix),
              let indexAfterReturnOperator = index(of: .nonSpaceOrCommentOrLinebreak, after: returnIndex),
              let parsedReturnType = parseType(at: indexAfterReturnOperator) else { return nil }

        return (returnOperatorIndex: returnIndex, returnType: parsedReturnType)
    }

    struct FunctionCallArgument {
        /// The label of the argument. `nil` if unlabeled.
        let label: String?
        /// The index of the optional label
        let labelIndex: Int?
        /// The value of the argument
        let value: String
        /// The index of the value
        let valueRange: ClosedRange<Int>
    }

    /// Parses the arguments of a function call starting at the given `(` or `{`
    /// start-of-scope index. Pass `includeTrailingClosures: false` to parse
    /// only parenthesized arguments.
    ///
    /// - When `startOfScope` is a `{`, the entire brace scope is returned as a
    ///   single unlabeled argument (a trailing closure with no parentheses),
    ///   followed by any additional labeled trailing closures.
    /// - When `startOfScope` is a `(`, the parenthesized arguments are parsed
    ///   and any trailing closures that immediately follow the `)` are appended
    ///   as additional arguments.
    func parseFunctionCallArguments(startOfScope: Int, preserveWhitespace: Bool = false,
                                    includeTrailingClosures: Bool = true) -> [FunctionCallArgument]
    {
        // Handle calls that are solely a trailing closure with no parentheses,
        // e.g. `filter { $0.isActive }` or `animate { } completion: { }`.
        if tokens[startOfScope] == .startOfScope("{") {
            guard includeTrailingClosures, let endOfClosure = endOfScope(at: startOfScope) else { return [] }
            let valueRange = startOfScope ... endOfClosure
            var arguments = [FunctionCallArgument(
                label: nil,
                labelIndex: nil,
                value: tokens[valueRange].string,
                valueRange: valueRange
            )]
            arguments += parseAdditionalTrailingClosures(after: endOfClosure)
            return arguments
        }

        assert(tokens[startOfScope] == .startOfScope("("))
        guard let endOfScope = endOfScope(at: startOfScope) else { return [] }

        var argumentLabels: [FunctionCallArgument] = []

        if index(of: .nonSpaceOrCommentOrLinebreak, after: startOfScope) != endOfScope {
            var currentIndex = startOfScope
            while currentIndex < endOfScope {
                let endOfPreviousArgument = currentIndex
                let endOfCurrentArgument = index(of: .delimiter(","), in: endOfPreviousArgument + 1 ..< endOfScope) ?? endOfScope

                // If we find a trailing comma, then there's nothing else to parse
                if index(of: .nonSpaceOrCommentOrLinebreak, after: endOfPreviousArgument) == endOfScope {
                    break
                }

                if let colonIndex = index(of: .delimiter(":"), in: (endOfPreviousArgument + 1) ..< endOfCurrentArgument),
                   let argumentLabelIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: colonIndex),
                   tokens[argumentLabelIndex].isIdentifier
                {
                    // Conditionally trim whitespace and newlines from the value range
                    var valueStart = colonIndex + 1
                    var valueEnd = endOfCurrentArgument - 1

                    if !preserveWhitespace {
                        while valueStart <= valueEnd, tokens[valueStart].isSpaceOrLinebreak {
                            valueStart += 1
                        }
                        while valueEnd >= valueStart, tokens[valueEnd].isSpaceOrLinebreak {
                            valueEnd -= 1
                        }
                    }

                    // Ensure we have a valid range
                    guard valueStart <= valueEnd else {
                        currentIndex = endOfCurrentArgument
                        continue
                    }

                    let valueRange = valueStart ... valueEnd
                    argumentLabels.append(FunctionCallArgument(
                        label: tokens[argumentLabelIndex].string,
                        labelIndex: argumentLabelIndex,
                        value: tokens[valueRange].string,
                        valueRange: valueRange
                    ))
                } else {
                    // Conditionally trim whitespace and newlines from the value range
                    var valueStart = endOfPreviousArgument + 1
                    var valueEnd = endOfCurrentArgument - 1

                    if !preserveWhitespace {
                        while valueStart <= valueEnd, tokens[valueStart].isSpaceOrLinebreak {
                            valueStart += 1
                        }
                        while valueEnd >= valueStart, tokens[valueEnd].isSpaceOrLinebreak {
                            valueEnd -= 1
                        }
                    }

                    // Ensure we have a valid range
                    guard valueStart <= valueEnd else {
                        currentIndex = endOfCurrentArgument
                        continue
                    }

                    let valueRange = valueStart ... valueEnd
                    argumentLabels.append(FunctionCallArgument(
                        label: nil,
                        labelIndex: nil,
                        value: tokens[valueRange].string,
                        valueRange: valueRange
                    ))
                }

                if endOfCurrentArgument >= endOfScope {
                    break
                } else {
                    currentIndex = endOfCurrentArgument
                }
            }
        }

        // Append any trailing closures that immediately follow the closing paren.
        // A `{` followed by `willSet` or `didSet` is a property observer block, not a closure.
        if includeTrailingClosures,
           let openBraceIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfScope),
           tokens[openBraceIndex] == .startOfScope("{"),
           !isPropertyObserverBlock(at: openBraceIndex),
           let endOfClosure = self.endOfScope(at: openBraceIndex)
        {
            let valueRange = openBraceIndex ... endOfClosure
            argumentLabels.append(FunctionCallArgument(
                label: nil,
                labelIndex: nil,
                value: tokens[valueRange].string,
                valueRange: valueRange
            ))
            argumentLabels += parseAdditionalTrailingClosures(after: endOfClosure)
        }

        return argumentLabels
    }

    /// Whether the `{` at the given index starts a `willSet` / `didSet` property observer block.
    func isPropertyObserverBlock(at startOfScopeIndex: Int) -> Bool {
        guard tokens[startOfScopeIndex] == .startOfScope("{"),
              let firstTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfScopeIndex)
        else { return false }
        return [.identifier("willSet"), .identifier("didSet")].contains(tokens[firstTokenIndex])
    }

    /// Parses the arguments of a function call where the next non-space/comment
    /// token after `index` is either a `(` or `{`.
    func parseFunctionCallArguments(after index: Int, preserveWhitespace: Bool = false) -> [FunctionCallArgument]? {
        guard let scopeIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              tokens[scopeIndex] == .startOfScope("(") || tokens[scopeIndex] == .startOfScope("{")
        else { return nil }
        return parseFunctionCallArguments(startOfScope: scopeIndex, preserveWhitespace: preserveWhitespace)
    }

    /// Parses additional labeled trailing closures after the end of a trailing
    /// closure body (multiple trailing closure syntax), e.g. `onFailure: { }`.
    private func parseAdditionalTrailingClosures(after endOfClosure: Int) -> [FunctionCallArgument] {
        var arguments: [FunctionCallArgument] = []
        var currentIndex = endOfClosure
        while let labelIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: currentIndex),
              isTrailingClosureLabel(at: labelIndex),
              let colonIndex = index(of: .nonSpaceOrComment, after: labelIndex, if: { $0 == .delimiter(":") }),
              let openBraceIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
              tokens[openBraceIndex] == .startOfScope("{"),
              let endOfBrace = endOfScope(at: openBraceIndex)
        {
            let valueRange = openBraceIndex ... endOfBrace
            arguments.append(FunctionCallArgument(
                label: tokens[labelIndex].string,
                labelIndex: labelIndex,
                value: tokens[valueRange].string,
                valueRange: valueRange
            ))
            currentIndex = endOfBrace
        }
        return arguments
    }

    /// Parses the parameter labels of the tuple type or value with its `(` start of scope
    /// token at the given index.
    func parseTupleArguments(startOfScope: Int) -> [FunctionCallArgument] {
        parseFunctionCallArguments(startOfScope: startOfScope)
    }

    /// Returns the range of each comma-separated element in the given range
    func commaSeparatedElementsInScope(startOfScope: Int) -> [ClosedRange<Int>] {
        guard let endOfScope = endOfScope(at: startOfScope),
              let firstTokenInScope = index(of: .nonSpaceOrLinebreak, after: startOfScope),
              let lastTokenInScope = index(of: .nonSpaceOrLinebreak, before: endOfScope),
              firstTokenInScope != endOfScope,
              firstTokenInScope < lastTokenInScope
        else { return [] }

        var currentIndex = firstTokenInScope
        var commasSeparatedElements = [ClosedRange<Int>]()

        while let nextCommaIndex = index(of: .delimiter(","), in: currentIndex ..< endOfScope),
              let tokenBeforeComma = index(of: .nonSpaceOrLinebreak, before: nextCommaIndex),
              let tokenAfterComma = index(of: .nonSpaceOrCommentOrLinebreak, after: nextCommaIndex)
        {
            commasSeparatedElements.append(currentIndex ... tokenBeforeComma)
            currentIndex = tokenAfterComma
        }

        // Add the final element, unless the final comma was a trailing comma
        if currentIndex < endOfScope, currentIndex <= lastTokenInScope {
            commasSeparatedElements.append(currentIndex ... lastTokenInScope)
        }

        return commasSeparatedElements
    }

    /// Parses the list of conformances on this type, starting at
    /// the index of the type keyword (`struct`, `class`, `extension`, etc).
    func parseConformancesOfType(atKeywordIndex keywordIndex: Int) -> [(conformance: TypeName, index: Int)] {
        assert(Token.swiftTypeKeywords.contains(tokens[keywordIndex].string))

        guard let startOfType = index(of: .nonSpaceOrCommentOrLinebreak, after: keywordIndex),
              let typeName = parseType(at: startOfType),
              let indexAfterType = index(of: .nonSpaceOrCommentOrLinebreak, after: typeName.range.upperBound),
              tokens[indexAfterType] == .delimiter(":"),
              let firstConformanceIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: indexAfterType)
        else { return [] }

        var conformances = [(conformance: TypeName, index: Int)]()
        var nextConformanceIndex = firstConformanceIndex

        while let type = parseType(at: nextConformanceIndex) {
            conformances.append((conformance: type, index: nextConformanceIndex))

            if let nextTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: type.range.upperBound) {
                nextConformanceIndex = nextTokenIndex

                // Skip over any comma tokens that separate conformances.
                // If we find something other than a comma, like a `where` or `{`,
                // then we reached the end of the conformance list.
                guard tokens[nextTokenIndex] == .delimiter(","),
                      let followingConformanceIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: nextTokenIndex)
                else {
                    return conformances
                }

                nextConformanceIndex = followingConformanceIndex
            }
        }

        return conformances
    }

    /// Removes the protocol conformance at the given index.
    /// e.g. can remove `Foo` from `Type: Foo, Bar {` (becomes `Type: Bar {`).
    func removeConformance(at conformanceIndex: Int) {
        guard let previousToken = index(of: .nonSpaceOrCommentOrLinebreak, before: conformanceIndex),
              let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: conformanceIndex)
        else { return }

        // The first conformance will be preceded by a colon.
        // Every conformance but the last one will be followed by a comma.
        //  - for example: `Type: Foo, Bar, Baaz {`
        let isFirstConformance = tokens[previousToken] == .delimiter(":")
        let isLastConformance = tokens[nextToken] != .delimiter(",")
        let isOnlyConformance = isFirstConformance && isLastConformance

        if isLastConformance || isOnlyConformance {
            removeTokens(in: previousToken ... conformanceIndex)
        } else {
            // When changing `Foo, Bar` to just `Bar`, also remove the space between them
            if token(at: nextToken + 1)?.isSpace == true {
                removeTokens(in: conformanceIndex ... (nextToken + 1))
            } else {
                removeTokens(in: conformanceIndex ... (nextToken + 1))
            }
        }
    }

    /// The explicit `Visibility` of the `Declaration` with its keyword at the given index
    func declarationVisibility(keywordIndex: Int) -> Visibility? {
        // Search for a visibility keyword in the tokens before the primary keyword,
        // making sure we exclude groups like private(set).
        var searchIndex = startOfModifiers(at: keywordIndex, includingAttributes: false)
        while searchIndex < keywordIndex {
            if let visibility = Visibility(rawValue: tokens[searchIndex].string),
               next(.nonSpaceOrComment, after: searchIndex) != .startOfScope("(")
            {
                return visibility
            }

            searchIndex += 1
        }

        return nil
    }

    /// Adds the given visibility keyword to the given declaration,
    /// replacing any existing visibility keyword.
    func addDeclarationVisibility(_ visibilityKeyword: Visibility, declarationKeywordIndex: Int) {
        var declarationKeywordIndex = declarationKeywordIndex

        if let existingVisibility = declarationVisibility(keywordIndex: declarationKeywordIndex),
           let visibilityKeywordIndex = indexOfModifier(existingVisibility.rawValue, forDeclarationAt: declarationKeywordIndex)
        {
            removeToken(at: visibilityKeywordIndex)
            declarationKeywordIndex -= 1

            while token(at: visibilityKeywordIndex)?.isSpace == true {
                removeToken(at: visibilityKeywordIndex)
                declarationKeywordIndex -= 1
            }
        }

        insert(
            [.keyword(visibilityKeyword.rawValue), .space(" ")],
            at: startOfModifiers(at: declarationKeywordIndex, includingAttributes: false)
        )
    }

    /// Removes the given visibility keyword from the given declaration
    func removeDeclarationVisibility(_ visibilityKeyword: Visibility, declarationKeywordIndex: Int) {
        guard let visibilityKeywordIndex = indexOfModifier(visibilityKeyword.rawValue, forDeclarationAt: declarationKeywordIndex) else { return }

        removeToken(at: visibilityKeywordIndex)

        while token(at: visibilityKeywordIndex)?.isSpace == true {
            removeToken(at: visibilityKeywordIndex)
        }
    }

    /// The name of the declaration defined at the given index
    func declarationName(keywordIndex: Int) -> String? {
        // Conditional compilation blocks don't have a "name"
        guard tokens[keywordIndex].string != "#if",
              let nameIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: keywordIndex)
        else {
            return nil
        }

        // An extension can refer to complicated types like `Foo.Bar`, `[Foo]`, `Collection<Foo>`, etc.
        // Every other declaration type just uses a simple identifier.
        if tokens[keywordIndex].string == "extension" {
            return parseType(at: nameIndex)?.string
        } else {
            return tokens[nameIndex].string
        }
    }

    /// Represents a condition in a guard or if statement
    enum ConditionalStatementElement {
        /// A boolean expression like `foo == bar`
        case booleanExpression(range: ClosedRange<Int>)
        /// An optional binding / unwrap condition like `let foo` or `let foo = foo`
        case optionalBinding(range: ClosedRange<Int>, property: PropertyDeclaration)
        /// A pattern matching condition like `case .foo(let bar) = baaz`
        case patternMatching(range: ClosedRange<Int>)
        /// An availability condition like `#available(iOS 26.0, *)` or `#unavailable(iOS 26.0)`
        case availabilityCondition(range: ClosedRange<Int>)

        var range: ClosedRange<Int> {
            switch self {
            case let .booleanExpression(range), let .optionalBinding(range, _),
                 let .patternMatching(range), let .availabilityCondition(range):
                return range
            }
        }
    }

    /// Whether the token binds less tightly than `&&` (`||`, a ternary or an assignment),
    /// so an `&&` in the same condition can't be swapped with a comma, and the condition
    /// can't be joined to another one with `&&`, without changing its meaning.
    func hasLowerPrecedenceThanAnd(at index: Int) -> Bool {
        switch tokens[index] {
        case .operator("||", .infix), .operator("?", .infix), .operator("=", .infix):
            return true
        default:
            return false
        }
    }

    /// Whether the condition in the given range contains a top-level operator that binds
    /// less tightly than `&&`. Shared by the `andOperator` and `forWhere` rules.
    func conditionHasLowerPrecedenceThanAnd(in range: Range<Int>) -> Bool {
        var index = range.lowerBound
        while index < range.upperBound {
            if hasLowerPrecedenceThanAnd(at: index) {
                return true
            }
            if tokens[index].isStartOfScope {
                guard let endIndex = endOfScope(at: index) else { return true }
                index = endIndex
            }
            index += 1
        }
        return false
    }

    /// Parse conditions in a guard or if statement
    func parseConditionalStatement(at guardOrIfIndex: Int) -> [ConditionalStatementElement] {
        assert(tokens[guardOrIfIndex] == .keyword("guard") || tokens[guardOrIfIndex] == .keyword("if"))

        // Find the else keyword (or opening brace for if)
        var endIndex: Int?

        // Skip any trailing closures within the conditions
        var braceIndex = index(of: .startOfScope("{"), after: guardOrIfIndex)
        while let closureIndex = braceIndex, isStartOfClosure(at: closureIndex),
              let endOfClosure = endOfScope(at: closureIndex)
        {
            braceIndex = index(of: .startOfScope("{"), after: endOfClosure)
        }

        if let braceIndex {
            if tokens[guardOrIfIndex] == .keyword("if") {
                // For if statements without else
                endIndex = braceIndex
            } else if let prevTokenIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: braceIndex),
                      tokens[prevTokenIndex] == .keyword("else")
            {
                // For guard statements with else
                endIndex = prevTokenIndex
            }
        }

        guard let endIndex else { return [] }

        var conditions: [ConditionalStatementElement] = []
        var currentPos = guardOrIfIndex + 1

        while currentPos < endIndex {
            // Skip whitespace and comments
            guard let conditionStart = index(of: .nonSpaceOrCommentOrLinebreak, after: currentPos - 1),
                  conditionStart < endIndex
            else {
                break
            }

            let conditionEnd: Int
            // Search from before the condition, so a condition that starts with `(`
            // is skipped as a scope rather than searched inside
            if let commaIndex = index(of: .delimiter(","), after: conditionStart - 1),
               commaIndex < endIndex
            {
                conditionEnd = index(of: .nonSpaceOrCommentOrLinebreak, before: commaIndex) ?? conditionStart
            } else {
                conditionEnd = index(of: .nonSpaceOrCommentOrLinebreak, before: endIndex) ?? conditionStart
            }

            let element: ConditionalStatementElement
            if tokens[conditionStart] == .keyword("case") {
                element = .patternMatching(range: conditionStart ... conditionEnd)
            } else if tokens[conditionStart] == .keyword("let") || tokens[conditionStart] == .keyword("var") {
                guard let property = parsePropertyDeclaration(atIntroducerIndex: conditionStart) else {
                    return []
                }

                element = .optionalBinding(range: conditionStart ... conditionEnd, property: property)
            } else if tokens[conditionStart] == .keyword("#available") || tokens[conditionStart] == .keyword("#unavailable") {
                element = .availabilityCondition(range: conditionStart ... conditionEnd)
            } else {
                element = .booleanExpression(range: conditionStart ... conditionEnd)
            }

            conditions.append(element)

            // Find next condition (after comma)
            if let commaIndex = index(of: .delimiter(","), after: conditionEnd),
               commaIndex < endIndex
            {
                currentPos = commaIndex + 1
            } else {
                break
            }
        }

        return conditions
    }

    /// Parses the nonempty label list in a function reference such as `transform(_:)`.
    /// Calls, including empty argument lists, aren't function references.
    func parseFunctionReferenceLabels(at openParen: Int) -> [String?]? {
        guard tokens[openParen] == .startOfScope("("),
              let closeParen = endOfScope(at: openParen)
        else { return nil }
        let significantTokens = tokens[(openParen + 1) ..< closeParen]
            .filter { !$0.isSpaceOrCommentOrLinebreak }
        var labels = [String?]()
        var pendingLabel: Token?
        for token in significantTokens {
            if let labelToken = pendingLabel {
                guard token == .delimiter(":") else { return nil }
                labels.append(labelToken.string == "_" ? nil : labelToken.string)
                pendingLabel = nil
            } else {
                guard token.isIdentifier || token.isKeyword else { return nil }
                pendingLabel = token
            }
        }
        return !labels.isEmpty && pendingLabel == nil ? labels : nil
    }

    /// Parses the function identifier before the `(` start of scope token.
    /// Handles `foo(`, `foo?(`, and `foo!(`.
    func parseFunctionIdentifier(beforeStartOfScope startOfScope: Int) -> Int? {
        assert(tokens[startOfScope] == .startOfScope("("))
        guard let previousToken = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfScope) else { return nil }

        // `foo()`, `@foo()`, or `#foo()`
        // Exclude keywords to avoid confusing `return (...)`, `as? (...)`, `{ _ in (...) }`, etc.
        let isFunctionIdentifier = { (token: Token) in
            token.isIdentifier || token.isAttribute || token.isMacro || token.string == "init"
        }

        if isFunctionIdentifier(tokens[previousToken]) {
            return previousToken
        }

        if [.operator("?", .postfix), .operator("!", .postfix)].contains(tokens[previousToken]),
           let tokenBeforeOperator = index(of: .nonSpaceOrCommentOrLinebreak, before: previousToken),
           isFunctionIdentifier(tokens[tokenBeforeOperator])
        {
            return tokenBeforeOperator
        }

        return nil
    }
}

extension _FormatRules {
    /// Swiftlint semantic modifier groups
    static let semanticModifierGroups = ["acl", "setteracl", "mutators", "typemethods", "owned"]

    /// All modifiers
    static let allModifiers = Set(defaultModifierOrder.flatMap { $0 })

    /// ACL modifiers
    static let aclModifiers = ["private", "fileprivate", "internal", "package", "public", "open"]

    /// ACL setter modifiers
    static let aclSetterModifiers = aclModifiers.map { "\($0)(set)" }

    /// Mutating modifiers
    static let mutatingModifiers = ["borrowing", "consuming", "__consuming", "mutating", "nonmutating"]

    /// Ownership modifiers
    static let ownershipModifiers = ["weak", "unowned", "unowned(safe)", "unowned(unsafe)"]

    /// Modifier mapping (designed to match SwiftLint)
    static func mapModifiers(_ input: String) -> [String]? {
        switch input.lowercased() {
        case "acl":
            return aclModifiers
        case "setteracl":
            return aclSetterModifiers
        case "mutators":
            return mutatingModifiers
        case "typemethods":
            return [] // Not clear what this is for - legacy?
        case "owned":
            return ownershipModifiers
        case let input:
            if allModifiers.contains(input) {
                return [input]
            }
            guard let index = input.firstIndex(of: "(") else {
                return nil
            }
            let input = String(input[..<index])
            return allModifiers.contains(input) ? [input] : nil
        }
    }

    /// Swift modifier keywords, in default order
    static let defaultModifierOrder = [
        ["override"],
        aclModifiers,
        aclSetterModifiers,
        ["final", "dynamic"],
        ["optional", "required"],
        ["indirect"],
        ["isolated", "nonisolated", "nonisolated(unsafe)"],
        ["lazy"],
        ownershipModifiers,
        ["static", "class"],
        mutatingModifiers,
        ["prefix", "infix", "postfix"],
        ["async"],
        ["convenience"],
    ]

    /// Global swift functions
    static let globalSwiftFunctions = [
        "min", "max", "abs", "print", "stride", "zip",
    ]
}

extension Token {
    /// Whether this token is a property accessor or observer keyword.
    var isPropertyAccessorKeyword: Bool {
        if isSubscriptAccessorKeyword {
            return true
        }
        guard isIdentifierOrKeyword else { return false }
        switch string {
        case "willSet", "didSet", "init":
            return true
        default:
            return false
        }
    }

    /// Whether this token is a subscript accessor keyword.
    var isSubscriptAccessorKeyword: Bool {
        guard isIdentifierOrKeyword else { return false }
        switch string {
        case "get", "set", "_read", "_modify":
            return true
        default:
            return false
        }
    }

    /// Whether this token is the keyword for a function or function-like declaration.
    var isFunctionDeclarationKeyword: Bool {
        guard case let .keyword(keyword) = self else { return false }
        return keyword.isFunctionDeclarationKeyword
    }

    /// Whether or not this token "defines" the specific type of declaration
    ///  - A valid declaration will usually include exactly one of these keywords in its outermost scope.
    ///  - Notable exceptions are `class func` and symbol imports (like `import class Module.Type`)
    ///    which will include two of these keywords.
    var isDeclarationTypeKeyword: Bool {
        isDeclarationTypeKeyword(excluding: [])
    }

    /// All of the keywords defining top-level entity
    /// https://docs.swift.org/swift-book/ReferenceManual/Declarations.html#grammar_declaration
    static let swiftTypeKeywords: Set<String> = ["struct", "class", "actor", "protocol", "enum", "extension"]

    /// All of the keywords that map to individual Declaration grammars
    /// https://docs.swift.org/swift-book/ReferenceManual/Declarations.html#grammar_declaration
    static let declarationTypeKeywords: Set<String> = swiftTypeKeywords.union([
        "import", "let", "var", "typealias", "func", "enum", "case",
        "struct", "class", "actor", "protocol", "init", "deinit",
        "extension", "subscript", "operator", "precedencegroup",
        "associatedtype", "macro",
    ])

    /// Whether or not this token "defines" the specific type of declaration
    ///  - A valid declaration will usually include exactly one of these keywords in its outermost scope.
    ///  - Notable exceptions are `class func` and symbol imports (like `import class Module.Type`)
    ///    which will include two of these keywords.
    func isDeclarationTypeKeyword(excluding keywordsToExclude: [String]) -> Bool {
        guard case let .keyword(keyword) = self else {
            return false
        }

        return Self.declarationTypeKeywords.contains(keyword)
            && !keywordsToExclude.contains(keyword)
    }

    /// Whether or not this token "defines" the specific type of declaration
    ///  - A valid declaration will usually include exactly one of these keywords in its outermost scope.
    ///  - Notable exceptions are `class func` and symbol imports (like `import class Module.Type`)
    ///    which will include two of these keywords.
    func isDeclarationTypeKeyword(including keywordsToInclude: [String]) -> Bool {
        guard case let .keyword(keyword) = self else {
            return false
        }

        return Self.declarationTypeKeywords.contains(keyword)
            && keywordsToInclude.contains(keyword)
    }

    /// Whether or not this token represents a potential modifier keyword.
    /// This doesn't necessarily mean that the keyword is a modifier: some modifiers
    /// like `class` and `async` are contextual.
    /// In rule implementations, prefer using the `Formatter.isModifier(at:)` helper.
    var isModifierKeyword: Bool {
        switch self {
        case let .keyword(keyword), let .identifier(keyword):
            return _FormatRules.allModifiers.contains(keyword)
        default:
            return false
        }
    }

    /// These identifiers are treated as keywords when used in a type position
    var isKeywordInTypeContext: Bool {
        switch self {
        case let .keyword(keyword), let .identifier(keyword):
            return keyword.isKeywordInTypeContext
        default:
            return false
        }
    }

    /// The access level this token sets on an `import` (SE-0409); `package` is tokenized as an identifier, not a keyword
    var importAccessLevel: String? {
        guard isKeyword || isIdentifier, _FormatRules.aclModifiers.contains(string) else {
            return nil
        }
        return string
    }
}

extension String {
    /// Whether this string is the keyword for a function or function-like declaration.
    var isFunctionDeclarationKeyword: Bool {
        self == "func" || self == "init" || self == "subscript"
    }
}

extension Formatter {
    func removeUsed(from argNames: inout [String], with associatedData: inout [some Any],
                    locals: Set<String> = [], respectingClosureParameterShadowing: Bool = false,
                    in range: CountableRange<Int>)
    {
        var isDeclaration = false
        var wasDeclaration = false
        // For an inline `let` like `.foo(let bar, baz)`, the end of the element it applies to
        var inlineBindingEnd: Int?
        // Whether the declaration is a pattern like `case .foo(let bar)` or `case let .foo(bar)`
        var isPattern = false
        var isConditional = false
        var isGuard = false
        var locals = locals
        var tempLocals = Set<String>()
        // Locals before the conditions or pattern of a statement, restored after its body
        var localsBeforeConditions: Set<String>?
        // Locals at the start of the current `guard`. Its own bindings aren't visible in its `else` block.
        var localsBeforeGuard = Set<String>()
        // Locals at the start of each enclosing `#if` block. A declaration in one branch
        // isn't visible in the other branches, and may not be visible after the `#endif`.
        var conditionalCompilationLocals = [Set<String>]()
        func pushLocals() {
            if isDeclaration, isConditional {
                for name in tempLocals {
                    if let index = argNames.firstIndex(of: name),
                       !locals.contains(name)
                    {
                        argNames.remove(at: index)
                        associatedData.remove(at: index)
                    }
                }
            }
            wasDeclaration = isDeclaration
            isDeclaration = false
            locals.formUnion(tempLocals)
            tempLocals.removeAll()
        }
        var i = range.lowerBound
        while i < range.upperBound {
            if isStartOfStatement(at: i, treatingCollectionKeysAsStart: false),
               // An inline `let` or `var` inside a pattern isn't a new statement
               ![.keyword("let"), .keyword("var")].contains(tokens[i]) || currentScope(at: i) != .startOfScope("("),
               // Immediately following an `=` operator, if or switch keywords
               // are expressions rather than statements.
               lastToken(before: i, where: { !$0.isSpaceOrCommentOrLinebreak })?.isOperator("=") != true,
               // The operand of an `unsafe` expression isn't a new statement either.
               index(of: .nonSpaceOrCommentOrLinebreak, before: i).map({ !isUnsafeExpression(at: $0) }) ?? true
            {
                if let start = startOfConditionalStatement(at: i), start != i,
                   tokens[start] != .keyword("guard"), !isRepeatWhileCondition(at: start)
                {
                    localsBeforeConditions = localsBeforeConditions ?? locals
                } else {
                    localsBeforeConditions = nil
                }
                pushLocals()
                wasDeclaration = false
            }
            let token = tokens[i]
            outer: switch token {
            case .keyword("guard"):
                isGuard = true
                localsBeforeGuard = locals
            case .keyword("let"), .keyword("var"), .keyword("func"), .keyword("for"):
                isDeclaration = true
                inlineBindingEnd = currentScope(at: i) == .startOfScope("(")
                    ? index(after: i) { $0 == .delimiter(",") || $0.isEndOfScope }
                    : nil
                isPattern = inlineBindingEnd != nil || [.keyword("case"), .endOfScope("case")]
                    .contains(last(.nonSpaceOrCommentOrLinebreak, before: i))
                var i = i
                while let scopeStart = index(of: .startOfScope("("), before: i) {
                    i = scopeStart
                }
                isConditional = isConditionalStatement(at: i)
            case .identifier:
                let name = token.unescaped()
                guard let index = argNames.firstIndex(of: name), !locals.contains(name) else {
                    break
                }
                if last(.nonSpaceOrCommentOrLinebreak, before: i)?.isOperator(".") == false,
                   next(.nonSpaceOrCommentOrLinebreak, after: i) != .delimiter(":") || startOfScope(at: i).map({
                       scopeType(at: $0) == .dictionary
                   }) ?? false
                {
                    if isDeclaration, i < inlineBindingEnd ?? range.upperBound {
                        switch next(.nonSpaceOrCommentOrLinebreak, after: i) {
                        case .delimiter(",")? where !isConditional || isPattern, .endOfScope(")")?, .operator("=", .infix)?:
                            tempLocals.insert(name)
                            break outer
                        default:
                            break
                        }
                    }
                    argNames.remove(at: index)
                    associatedData.remove(at: index)
                    if argNames.isEmpty {
                        return
                    }
                }
            case .keyword("if"), .keyword("switch"):
                guard isConditionalAssignment(at: i),
                      let conditinalBranches = conditionalBranches(at: i),
                      let endIndex = conditinalBranches.last?.endOfBranch
                else { fallthrough }

                removeUsed(from: &argNames, with: &associatedData,
                           locals: locals, respectingClosureParameterShadowing: respectingClosureParameterShadowing,
                           in: i + 1 ..< endIndex)
            case .startOfScope("{"):
                guard let endIndex = endOfScope(at: i) else {
                    return fatalError("Expected }", at: i)
                }
                if isStartOfClosure(at: i) {
                    if respectingClosureParameterShadowing, let arguments = parseClosureArguments(at: i) {
                        // Capture initializers can reference outer bindings before the parameters
                        // introduce local names inside the closure body.
                        let captures = arguments.captureListRange.map { parseClosureCaptures(in: $0) } ?? []
                        for capture in captures {
                            removeUsed(from: &argNames, with: &associatedData,
                                       locals: locals, respectingClosureParameterShadowing: true,
                                       in: capture.referenceRange)
                        }
                        let localNames = closureParameterNames(arguments) + captures.map(\.name)
                        removeUsed(from: &argNames, with: &associatedData,
                                   locals: locals.union(localNames), respectingClosureParameterShadowing: true,
                                   in: arguments.inKeywordIndex + 1 ..< endIndex)
                    } else {
                        removeUsed(from: &argNames, with: &associatedData,
                                   locals: locals, respectingClosureParameterShadowing: respectingClosureParameterShadowing,
                                   in: i + 1 ..< endIndex)
                    }
                } else if isGuard {
                    removeUsed(from: &argNames, with: &associatedData,
                               locals: localsBeforeGuard, respectingClosureParameterShadowing: respectingClosureParameterShadowing,
                               in: i + 1 ..< endIndex)
                    pushLocals()
                    isGuard = false
                } else {
                    let prevLocals = localsBeforeConditions ?? locals
                    localsBeforeConditions = nil
                    pushLocals()
                    removeUsed(from: &argNames, with: &associatedData,
                               locals: locals, respectingClosureParameterShadowing: respectingClosureParameterShadowing,
                               in: i + 1 ..< endIndex)
                    locals = prevLocals
                }

                i = endIndex
            case .endOfScope("case"), .endOfScope("default"):
                pushLocals()
                guard let colonIndex = index(of: .startOfScope(":"), after: i) else {
                    return fatalError("Expected :", at: i)
                }
                guard let endIndex = endOfScope(at: colonIndex) else {
                    return fatalError("Expected end of case statement",
                                      at: colonIndex)
                }
                removeUsed(from: &argNames, with: &associatedData,
                           locals: locals, respectingClosureParameterShadowing: respectingClosureParameterShadowing,
                           in: i + 1 ..< endIndex)
                i = endIndex - 1
            case .operator("=", .infix), .delimiter(":"), .startOfScope(":"),
                 .keyword("in"), .keyword("where"):
                if token == .keyword("where"), isPattern {
                    // Names bound by the pattern are visible in its `where` clause
                    localsBeforeConditions = localsBeforeConditions ?? locals
                    locals.formUnion(tempLocals)
                }
                wasDeclaration = isDeclaration
                isDeclaration = false
            case .delimiter(","):
                if let scope = currentScope(at: i), [
                    .startOfScope("("), .startOfScope("["), .startOfScope("<"),
                ].contains(scope) {
                    break
                }
                if isConditional {
                    if isGuard, wasDeclaration {
                        pushLocals()
                    }
                    wasDeclaration = false
                } else {
                    let _wasDeclaration = wasDeclaration
                    pushLocals()
                    isDeclaration = _wasDeclaration
                }
            case .delimiter(";"):
                pushLocals()
                wasDeclaration = false
            case .startOfScope("#if"):
                pushLocals()
                conditionalCompilationLocals.append(locals)
            case .keyword("#elseif"), .keyword("#else"):
                pushLocals()
                locals = conditionalCompilationLocals.last ?? locals
            case .endOfScope("#endif"):
                pushLocals()
                locals = conditionalCompilationLocals.popLast() ?? locals
            default:
                break
            }
            i += 1
        }
    }
}

extension Formatter {
    /// The trailing while of a repeat loop has no body of its own.
    func isRepeatWhileCondition(at index: Int) -> Bool {
        guard tokens[index] == .keyword("while"),
              let end = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              tokens[end] == .endOfScope("}"),
              let start = startOfScope(at: end)
        else { return false }
        return last(.nonSpaceOrCommentOrLinebreak, before: start) == .keyword("repeat")
    }

    /// Returns the first token of a for loop pattern, skipping iteration effects.
    func startOfForLoopPattern(after index: Int) -> Int? {
        guard let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index) else {
            return nil
        }
        switch tokens[nextIndex] {
        case .keyword("try"), .keyword("await"):
            return startOfForLoopPattern(after: nextIndex)
        case .identifier("unsafe") where next(.nonSpaceOrCommentOrLinebreak, after: nextIndex).map {
            $0.isIdentifier || $0 == .startOfScope("(") || $0 == .keyword("case")
        } == true:
            return startOfForLoopPattern(after: nextIndex)
        default:
            return nextIndex
        }
    }

    /// Returns the opening brace of the for loop body, skipping closures in the sequence expression.
    func startOfForLoopBody(after index: Int) -> Int? {
        guard let startOfBody = self.index(of: .startOfScope("{"), after: index) else {
            return nil
        }
        if isStartOfClosure(at: startOfBody), let endOfClosure = endOfScope(at: startOfBody) {
            return startOfForLoopBody(after: endOfClosure)
        }
        return startOfBody
    }
}

extension Formatter {
    struct ExplicitBindingType {
        var type: String
        var scope: AutoUpdatingRange?
        var declarationRange: AutoUpdatingRange?
        var isLocal: Bool = false
    }

    /// Only use unambiguous, explicitly typed bindings. Unknown and shadowed names
    /// are deliberately left alone rather than guessing their types.
    func explicitBindingTypes() -> [String: [ExplicitBindingType]] {
        let cacheable = canCacheDeclarations
        if cacheable, let cached = derivedCaches.explicitBindingTypes, cached.mutationCount == mutationCount {
            return cached.value
        }
        let types = parseExplicitBindingTypes()
        if cacheable {
            derivedCaches.explicitBindingTypes = (mutationCount, types)
        }
        return types
    }

    private func parseExplicitBindingTypes() -> [String: [ExplicitBindingType]] {
        var types = [String: [ExplicitBindingType]]()
        var genericNames = Set<String>()
        parseDeclarations().forEachRecursiveDeclaration { declaration in
            if let range = declaration.asTypeDeclaration?.genericParameters?.range {
                genericNames.formUnion(tokens[range].filter(\.isIdentifier).map(\.string))
            }
        }
        forEachToken { i, token in
            if token == .keyword("let") || token == .keyword("var") {
                let property = parsePropertyDeclaration(atIntroducerIndex: i)
                let names = namesInDeclaration(at: i) ?? []
                let scope = startOfScope(at: i).flatMap { start in
                    endOfScope(at: start).map { AutoUpdatingRange(range: start ... $0, formatter: self) }
                }
                let declarationRange = AutoUpdatingRange(range: i ... i, formatter: self)
                let isLocal = declarationScope(at: i) == .local
                for name in names {
                    types[name, default: []].append(.init(
                        type: names.count == 1 ? property?.type?.string ?? "" : "",
                        scope: scope,
                        declarationRange: declarationRange,
                        isLocal: isLocal
                    ))
                }
            } else if token.isFunctionDeclarationKeyword,
                      let function = parseFunctionDeclaration(keywordIndex: i)
            {
                if let range = function.genericParameterRange {
                    genericNames.formUnion(tokens[range].filter(\.isIdentifier).map(\.string))
                }
                let declarationRange = AutoUpdatingRange(range: i ... i, formatter: self)
                for argument in function.arguments {
                    if let name = argument.internalLabel {
                        // A variadic parameter `T...` has array type `[T]`, not `T`.
                        let isVariadic = argument.type.string.hasSuffix("...") ||
                            next(.nonSpaceOrCommentOrLinebreak, after: argument.type.range.upperBound) == .operator("...", .postfix)
                        types[name, default: []].append(.init(
                            type: function.genericParameterRange == nil && function.bodyRange != nil && !isVariadic ? argument.type.string : "",
                            scope: function.bodyRange.map { AutoUpdatingRange(range: $0, formatter: self) },
                            declarationRange: declarationRange,
                            isLocal: true
                        ))
                    }
                }
            } else if token == .keyword("for"),
                      let patternStart = startOfForLoopPattern(after: i),
                      let end = index(of: .keyword("in"), after: i)
            {
                for token in tokens[patternStart ..< end] where token.isIdentifier {
                    types[token.string, default: []].append(.init(type: ""))
                }
            } else if token == .startOfScope("{"), isStartOfClosure(at: i),
                      let arguments = parseClosureArguments(at: i)
            {
                for argument in arguments.argumentIndices {
                    types[tokens[argument].string, default: []].append(.init(type: ""))
                }
                if let captures = arguments.captureListRange {
                    for token in tokens[captures] where token.isIdentifier {
                        types[token.string, default: []].append(.init(type: ""))
                    }
                }
            }
        }
        guard !genericNames.isEmpty else { return types }
        return types.mapValues { values in
            values.map { value in
                var value = value
                if tokenize(value.type).contains(where: { $0.isIdentifier && genericNames.contains($0.string) }) {
                    value.type = ""
                }
                return value
            }
        }
    }

    /// The type name without ownership modifiers, generic arguments and optionality,
    /// like `Pool` for `inout Pool<Int>?`
    func baseTypeName(of type: String) -> String {
        tokenize(type)
            .drop(while: { $0.isSpace || ["inout", "borrowing", "consuming", "sending", "any", "some"].contains($0.string) })
            .prefix(while: { $0.isIdentifier || $0.isOperator(".") })
            .string
    }
}

extension Formatter {
    /// Visits expressions whose expected type can be resolved without compiler type checking.
    func forEachContextualType(allowInferredTypes: Bool, includingInitializers: Bool, includingShorthand: Bool, _ body: (Int, String) -> Void) {
        let bindings = explicitBindingTypes()
        var shadowedFunctions = Set(bindings.keys)
        var genericNames = Set<String>()
        // The project index excludes private declarations; they may still affect overload resolution here.
        parseDeclarations().forEachRecursiveDeclaration { declaration in
            if let range = declaration.asTypeDeclaration?.genericParameters?.range {
                genericNames.formUnion(tokens[range].filter(\.isIdentifier).map(\.string))
            }
            if allowInferredTypes, declaration.keyword == "func",
               ([declaration] + declaration.parentDeclarations).contains(where: {
                   $0.visibility() == .private || $0.visibility() == .fileprivate
               }),
               let name = declaration.name
            {
                shadowedFunctions.insert(name)
            }
        }
        if allowInferredTypes {
            forEach(.keyword("func")) { i, _ in
                if declarationScope(at: i) == .local,
                   let name = parseFunctionDeclaration(keywordIndex: i)?.name
                {
                    shadowedFunctions.insert(name)
                }
            }
        }
        let fileURL = currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")
        lazy var project: ProjectIndex = projectIndexOrCurrentFile()
        forEachToken(where: {
            $0.isIdentifier || (includingShorthand && $0.isOperator(".", .prefix)) ||
                (includingInitializers && $0 == .startOfScope("["))
        }) { i, token in
            guard !token.isIdentifier || bindings[token.string] == nil,
                  token.isOperator(".", .prefix) || token == .startOfScope("[") ||
                  next(.nonSpace, after: i)?.isOperator(".") == true ||
                  (includingInitializers && [Token.startOfScope("("), .startOfScope("<")].contains(next(.nonSpace, after: i) ?? .space(""))),
                  let previous = self.index(of: .nonSpaceOrCommentOrLinebreak, before: i)
            else { return }
            let expectedType: String?
            switch tokens[previous] {
            case .keyword("return"):
                expectedType = staticMemberReturnType(at: i, implicit: false)
            case .startOfScope("{"):
                expectedType = staticMemberReturnType(at: i, implicit: true)
            case .operator("=", .infix):
                if let keyword = indexOfLastSignificantKeyword(at: previous),
                   ["let", "var"].contains(tokens[keyword].string),
                   let property = parsePropertyDeclaration(atIntroducerIndex: keyword),
                   property.value?.expressionRange.lowerBound == i
                {
                    if let declaration = declarationIndexAndScope(at: previous).index,
                       modifiersForDeclaration(at: declaration, contains: "@Model")
                    {
                        return
                    }
                    expectedType = property.type?.string
                } else {
                    guard allowInferredTypes else { return }
                    expectedType = staticMemberAssignmentType(
                        before: previous, bindings: bindings, project: { project }, fileURL: fileURL
                    )
                }
            case .startOfScope("("), .delimiter(","), .delimiter(":"):
                guard allowInferredTypes else { return }
                expectedType = staticMemberArgumentType(
                    at: i, project: project, fileURL: fileURL, shadowedFunctions: shadowedFunctions
                )
            default:
                return
            }
            guard let expectedType,
                  tokenize(expectedType).first.map({ bindings[$0.string] == nil }) == true,
                  !tokenize(expectedType).contains(where: { $0.isIdentifier && genericNames.contains($0.string) })
            else { return }
            body(i, expectedType)
        }
    }

    func staticMemberReturnType(at expression: Int, implicit: Bool) -> String? {
        var cursor = expression
        while let scope = startOfScope(at: cursor) {
            guard !isStartOfClosure(at: scope),
                  let keyword = indexOfLastSignificantKeyword(at: scope, excluding: ["where", "throws"])
            else { return nil }
            if implicit {
                guard index(of: .nonSpaceOrCommentOrLinebreak, after: scope) == expression,
                      scopeBodyIsSingleExpression(at: scope)
                else { return nil }
            }
            if tokens[keyword].isFunctionDeclarationKeyword,
               let function = parseFunctionDeclaration(keywordIndex: keyword),
               function.bodyRange?.lowerBound == scope
            {
                guard function.genericParameterRange == nil,
                      !modifiersForDeclaration(at: keyword, contains: { _, modifier in modifier.hasPrefix("@") })
                else { return nil }
                return function.returnType?.string
            }
            if tokens[keyword] == .keyword("var") || tokens[keyword] == .keyword("let"),
               let property = parsePropertyDeclaration(atIntroducerIndex: keyword),
               property.body?.scopeRange.lowerBound == scope
            {
                guard !modifiersForDeclaration(at: keyword, contains: { _, modifier in modifier.hasPrefix("@") }) else {
                    return nil
                }
                return property.type?.string
            }
            // Implicit returns only apply to the immediately enclosing body.
            // Observers and setters never inherit their enclosing function's result type.
            if implicit || ["set", "willSet", "didSet"].contains(tokens[keyword].string) {
                return nil
            }
            cursor = scope
        }
        return nil
    }

    func bindingType(
        named name: String, at index: Int,
        excludingDeclarationAt introducerIndex: Int? = nil,
        bindings: [String: [ExplicitBindingType]]
    ) -> (type: String, scope: AutoUpdatingRange?)? {
        guard let matches = bindings[name], matches.count == 1, let binding = matches.first,
              !binding.type.isEmpty,
              binding.scope?.range.contains(index) != false,
              binding.declarationRange?.range.lowerBound != introducerIndex,
              !binding.isLocal || binding.declarationRange.map({ $0.range.lowerBound < index }) == true
        else { return nil }
        let normalizedType = tokenize(binding.type).drop(while: {
            $0.isSpace || ["inout", "borrowing", "consuming", "sending"].contains($0.string)
        }).string
        return (normalizedType, binding.scope)
    }

    func staticMemberBindingType(
        named name: String, at index: Int, bindings: [String: [ExplicitBindingType]]
    ) -> String? {
        bindingType(named: name, at: index, bindings: bindings)?.type
    }

    func staticMemberAssignmentType(
        before equals: Int, bindings: [String: [ExplicitBindingType]],
        project: () -> ProjectIndex, fileURL: URL
    ) -> String? {
        guard let name = index(of: .nonSpaceOrCommentOrLinebreak, before: equals), tokens[name].isIdentifier else {
            return nil
        }
        if let dot = index(of: .nonSpaceOrCommentOrLinebreak, before: name), tokens[dot].isOperator(".") {
            guard let receiver = index(of: .nonSpaceOrCommentOrLinebreak, before: dot),
                  last(.nonSpaceOrCommentOrLinebreak, before: receiver)?.isOperator(".") != true
            else { return nil }
            let owner = tokens[receiver] == .identifier("self")
                ? parseEnclosingType(containing: equals)?.fullyQualifiedName
                : staticMemberBindingType(named: tokens[receiver].string, at: equals, bindings: bindings)
            guard let owner else { return nil }
            let project = project()
            let properties = project.propertyDeclarations(visibleFrom: fileURL).filter { !$0.isStatic && $0.declaringType == owner && $0.name == tokens[name].string }
            guard properties.count == 1 else { return nil }
            return properties.first?.type
        }
        // Declarations belong to redundantType / propertyTypes, not this rule.
        guard let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: name),
              ![Token.keyword("let"), .keyword("var"), .delimiter(":"), .operator("=", .infix)].contains(tokens[previous])
        else { return nil }
        return staticMemberBindingType(named: tokens[name].string, at: equals, bindings: bindings)
    }

    func staticMemberArgumentType(
        at expression: Int, project: ProjectIndex, fileURL: URL, shadowedFunctions: Set<String>
    ) -> String? {
        guard let scope = startOfScope(at: expression), tokens[scope] == .startOfScope("("),
              let function = parseFunctionIdentifier(beforeStartOfScope: scope),
              !shadowedFunctions.contains(tokens[function].string),
              let receiver = project.functionCallReceiver(at: function, in: self, visibleFrom: fileURL)
        else { return nil }
        let arguments = parseFunctionCallArguments(startOfScope: scope)
        guard let argument = arguments.firstIndex(where: { $0.valueRange.lowerBound == expression }),
              let resolved = project.resolveFunctionCall(
                  named: tokens[function].string, receiver: receiver,
                  argumentLabels: arguments.map(\.label), visibleFrom: fileURL
              )
        else { return nil }
        let types = resolved.matches.compactMap { match -> String? in
            let parameter = match.parameterIndices[argument]
            guard let types = match.declaration.argumentTypes, types.indices.contains(parameter) else { return nil }
            return types[parameter]
        }
        guard types.count == resolved.matches.count, Set(types).count == 1 else { return nil }
        return types.first
    }
}

extension Formatter {
    /// Compares whether or not two types are equivalent
    func compare(typeStartingAfter j: Int, withTypeStartingAfter i: Int, typeEndIndex: Int)
        -> (matches: Bool, i: Int, j: Int, wasValue: Bool)
    {
        var i = i, j = j, wasValue = false

        while let typeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i),
              typeIndex <= typeEndIndex,
              let valueIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: j)
        {
            let typeToken = tokens[typeIndex]
            let valueToken = tokens[valueIndex]
            if !wasValue {
                switch valueToken {
                case _ where valueToken.isStringDelimiter, .number,
                     .identifier("true"), .identifier("false"):
                    if options.propertyTypes == .explicit {
                        // We never remove the value in this case, so exit early
                        return (false, i, j, wasValue)
                    }
                    wasValue = true
                default:
                    break
                }
            }
            guard typeToken == self.typeToken(forValueToken: valueToken) else {
                return (false, i, j, wasValue)
            }
            // Avoid introducing "inferred to have type 'Void'" warning
            if options.propertyTypes == .inferred, typeToken == .identifier("Void") ||
                typeToken == .endOfScope(")") && tokens[i] == .startOfScope("(")
            {
                return (false, i, j, wasValue)
            }
            i = typeIndex
            j = valueIndex
            if tokens[j].isStringDelimiter, let next = endOfScope(at: j) {
                j = next
            }
        }
        guard i == typeEndIndex else {
            return (false, i, j, wasValue)
        }

        // Check for ternary
        if let endOfExpression = endOfExpression(at: j, upTo: [.operator("?", .infix)]),
           next(.nonSpaceOrCommentOrLinebreak, after: endOfExpression) == .operator("?", .infix)
        {
            return (false, i, j, wasValue)
        }

        return (true, i, j, wasValue)
    }

    /// For a type annotation of the form `TypeName<SingleArg>`, returns the indices of
    /// the base type, the opening `<`, and the generic argument token.
    /// Returns nil if the type has multiple generic arguments, a complex argument type,
    /// or no generic argument at all.
    func singleGenericArgType(afterColon colonIndex: Int, typeEndIndex: Int)
        -> (baseTypeIndex: Int, openAngle: Int, argTypeIndex: Int)?
    {
        guard let baseTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
              case .identifier = tokens[baseTypeIndex],
              let openAngle = index(of: .nonSpaceOrCommentOrLinebreak, after: baseTypeIndex),
              tokens[openAngle] == .startOfScope("<"),
              let argTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: openAngle),
              case .identifier = tokens[argTypeIndex],
              let closeAngle = index(of: .nonSpaceOrCommentOrLinebreak, after: argTypeIndex),
              closeAngle == typeEndIndex,
              tokens[closeAngle] == .endOfScope(">")
        else {
            return nil
        }
        return (baseTypeIndex, openAngle, argTypeIndex)
    }

    /// Returns the inferred element type for a homogeneous array literal, or nil if the
    /// array is empty, contains non-literal elements, or has mixed element types.
    func inferredArrayLiteralElementType(at index: Int) -> Token? {
        guard tokens[index] == .startOfScope("["),
              let endIndex = endOfScope(at: index)
        else { return nil }

        var elementType: Token? = nil
        var i = index

        while let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: i),
              nextIndex < endIndex
        {
            let token = tokens[nextIndex]

            if token == .delimiter(",") {
                i = nextIndex
                continue
            }

            let inferred = typeToken(forValueToken: token)
            // typeToken returns the token unchanged for non-literals; skip those
            guard inferred != token else { return nil }

            if let existing = elementType {
                if existing != inferred {
                    return nil
                }
            } else {
                elementType = inferred
            }
            i = token.isStringDelimiter ? (endOfScope(at: nextIndex) ?? nextIndex) : nextIndex
        }

        return elementType
    }

    /// Returns the equivalent type token for a given value token
    func typeToken(forValueToken token: Token) -> Token {
        switch token {
        case let .number(_, type):
            switch type {
            case .decimal:
                return .identifier("Double")
            default:
                return .identifier("Int")
            }
        case let .identifier(name):
            return ["true", "false"].contains(name) ? .identifier("Bool") : .identifier(name)
        case let token:
            return token.isStringDelimiter ? .identifier("String") : token
        }
    }

    // MARK: - Literal-expressible types

    /// Standard library types known to conform to `ExpressibleByIntegerLiteral`
    static let integerLiteralTypes: Set<String> = [
        "Int", "Int8", "Int16", "Int32", "Int64", "Int128",
        "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "UInt128",
        "Double", "Float", "Float16", "Float80",
        "StaticBigInt",
    ]

    /// Standard library types known to conform to `ExpressibleByFloatLiteral`
    static let floatLiteralTypes: Set<String> = [
        "Double", "Float", "Float16", "Float80",
    ]

    /// Standard library types known to conform to `ExpressibleByStringLiteral`
    static let stringLiteralTypes: Set<String> = [
        "String", "Substring", "StaticString",
    ]

    /// Standard library types known to conform to `ExpressibleByArrayLiteral`
    static let arrayLiteralTypes: Set<String> = [
        "ArraySlice", "ContiguousArray", "Set",
        "SIMD2", "SIMD3", "SIMD4", "SIMD8", "SIMD16", "SIMD32", "SIMD64",
        "SIMDMask",
    ]

    /// For an init call like `TypeName(singleLiteral)`, checks if the type is known
    /// to conform to the corresponding `ExpressibleBy...Literal` protocol and the init
    /// call can be simplified to just the literal value.
    /// Returns the range of the literal tokens if simplification is possible, nil otherwise.
    func simplifiableLiteralRange(
        forTypeName typeName: String,
        initOpenParen parenIndex: Int
    ) -> ClosedRange<Int>? {
        guard let closeParen = endOfScope(at: parenIndex),
              let argStart = index(of: .nonSpaceOrCommentOrLinebreak, after: parenIndex),
              argStart < closeParen
        else { return nil }

        let argToken = tokens[argStart]

        // Determine the end of the single argument
        let argEnd: Int
        switch argToken {
        case .number:
            argEnd = argStart
        case .identifier("true"), .identifier("false"):
            argEnd = argStart
        case _ where argToken.isStringDelimiter:
            guard let end = endOfScope(at: argStart) else { return nil }
            argEnd = end
        case .startOfScope("["):
            guard let end = endOfScope(at: argStart) else { return nil }
            argEnd = end
        default:
            return nil
        }

        // Ensure the literal is the only argument (no trailing comma, label, or extra args)
        guard let afterArg = index(of: .nonSpaceOrCommentOrLinebreak, after: argEnd),
              afterArg == closeParen
        else { return nil }

        // Check if the type conforms to the matching ExpressibleBy...Literal protocol
        switch argToken {
        case let .number(_, numType):
            switch numType {
            case .decimal:
                guard Formatter.floatLiteralTypes.contains(typeName) else { return nil }
            default:
                guard Formatter.integerLiteralTypes.contains(typeName) else { return nil }
            }
        case _ where argToken.isStringDelimiter:
            guard Formatter.stringLiteralTypes.contains(typeName) else { return nil }
        case .identifier("true"), .identifier("false"):
            guard typeName == "Bool" else { return nil }
        case .startOfScope("["):
            guard Formatter.arrayLiteralTypes.contains(typeName) else { return nil }
        default:
            return nil
        }

        return argStart ... argEnd
    }
}

extension Formatter {
    /// Whether two tokens separated by whitespace belong to tightly connected syntax.
    /// Comments and conditional compilation boundaries deliberately prevent matching.
    func blankLineSeparatesConnectedSyntax(_ previous: Int, _ next: Int) -> Bool {
        let left = tokens[previous]
        let right = tokens[next]
        guard !left.isComment, !right.isComment,
              currentScope(at: previous)?.isMultilineStringDelimiter != true
        else { return false }

        // Declaration modifiers, including parenthesized modifiers such as private(set).
        // A standalone async may belong to a preceding bodyless function, not the following let.
        if left.isModifierKeyword || left == .endOfScope(")") || left.isAttribute,
           left.string != "async",
           right.isModifierKeyword || right.isDeclarationTypeKeyword || right.isAttribute,
           let keyword = index(after: previous, where: \.isDeclarationTypeKeyword),
           startOfModifiers(at: keyword, includingAttributes: true) <= previous,
           startOfScope(at: next) == startOfScope(at: keyword)
        {
            return true
        }

        // A declaration keyword and its name (not its body or argument list).
        if left.isDeclarationTypeKeyword,
           right.isIdentifier || (left == .keyword("func") || left == .keyword("operator")) && right.isOperator
        {
            return true
        }

        if [.keyword("let"), .keyword("var")].contains(left), right == .startOfScope("(") {
            return true
        }

        // Require a parsed operand rather than treating every occurrence of await as a prefix.
        var prefix = previous
        if left.isUnwrapOperator,
           let tryIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: previous),
           tokens[tryIndex] == .keyword("try")
        {
            prefix = tryIndex
        }
        if [Token.keyword("try"), .keyword("await")].contains(tokens[prefix]),
           let expression = parseExpressionRange(startingAt: prefix), expression.upperBound >= next
        {
            return true
        }

        if right.isPropertyAccessorKeyword, left.isModifierKeyword,
           isAccessorKeyword(at: startOfModifiers(at: next, includingAttributes: true), checkKeyword: false)
        {
            return true
        }
        if left == .identifier("async"), right == .keyword("let") {
            // A bodyless function can end in async immediately before a new declaration.
            if let functionKeyword = index(before: previous, where: \.isFunctionDeclarationKeyword),
               let function = parseFunctionDeclaration(keywordIndex: functionKeyword),
               function.effectsRange?.contains(previous) == true
            {
                return false
            }
            return true
        }
        if [.keyword("if"), .keyword("guard"), .keyword("while"), .keyword("switch"), .keyword("throw")].contains(left),
           parseExpressionRange(startingAt: next) != nil || [.keyword("let"), .keyword("var"), .keyword("case")].contains(right)
        {
            return true
        }
        if left == .keyword("catch"), right == .keyword("let") || parseExpressionRange(startingAt: next) != nil {
            return true
        }
        if left == .delimiter(":"), ["for", "while", "repeat", "if", "switch", "do"].contains(right.string),
           let label = index(of: .nonSpaceOrCommentOrLinebreak, before: previous), tokens[label].isIdentifier
        {
            return true
        }
        if left == .keyword("else"), right == .keyword("if") {
            return true
        }
        if left == .keyword("in"), lastSignificantKeyword(at: previous, excluding: ["in"]) == "for",
           parseExpressionRange(startingAt: next) != nil
        {
            return true
        }
        if right == .keyword("in"), lastSignificantKeyword(at: previous, excluding: ["let", "var", "case"]) == "for" {
            return true
        }
        if left == .keyword("let") || left == .keyword("var"), right == .operator(".", .prefix),
           isConditionalStatement(at: previous) || last(.nonSpaceOrCommentOrLinebreak, before: previous) == .endOfScope("case")
        {
            return true
        }
        return blankLineIsInDeclarationHeader(previous, next)
    }

    /// Classify gaps using parsed headers, never an entire declaration (which can include
    /// grouped initializer expressions, trailing comments, or unrelated local statements).
    func blankLineIsInDeclarationHeader(_ previous: Int, _ next: Int) -> Bool {
        let left = tokens[previous]
        let right = tokens[next]
        // Scope padding and comma-separated grouping belong to independent rules.
        guard !left.isStartOfScope, !right.isEndOfScope, left != .delimiter(","),
              right != .startOfScope("{"), right != .keyword("else"),
              !left.isComment, !right.isComment
        else { return false }

        // Avoid parsing declarations for ordinary gaps between statements or expressions.
        let headerSyntax: Set = [
            ":", "=", "->", "where", "in", "...", "async", "throws", "rethrows",
            "some", "any", "inout", "borrowing", "consuming", "sending", "repeat", "each",
        ]
        guard left.isIdentifier && right.isIdentifier || left.isAttribute || left.isModifierKeyword
            || headerSyntax.contains(left.string) || headerSyntax.contains(right.string)
            || right == .startOfScope("(") || right == .startOfScope("<")
        else { return false }

        // Property annotations and the edges of their initializer, not its interior.
        if let keyword = index(before: next, where: { [.keyword("let"), .keyword("var")].contains($0) }),
           let property = parsePropertyDeclaration(atIntroducerIndex: keyword),
           let end = property.value?.expressionRange.lowerBound ?? property.type?.range.upperBound,
           previous >= keyword, next <= end
        {
            return true
        }

        if let keyword = index(before: next, where: \.isFunctionDeclarationKeyword),
           let function = parseFunctionDeclaration(keywordIndex: keyword)
        {
            if previous >= keyword, next <= function.argumentsRange.lowerBound {
                return true
            }
            let end = function.whereClauseRange?.upperBound ?? function.returnType?.range.upperBound
                ?? function.effectsRange?.upperBound ?? function.argumentsRange.upperBound
            if previous >= function.argumentsRange.upperBound, next <= end {
                return true
            }
        }

        // Each parameter has its own header. Stop at the first token of its default value.
        if let scope = startOfScope(at: next), tokens[scope] == .startOfScope("("),
           isBlankLineParameterScope(scope),
           let parameter = commaSeparatedElementsInScope(startOfScope: scope).first(where: {
               $0.contains(previous) && $0.contains(next)
           }),
           let colon = index(of: .delimiter(":"), in: parameter),
           let typeStart = index(of: .nonSpaceOrCommentOrLinebreak, after: colon),
           let type = parseType(at: typeStart)
        {
            var end = type.range.upperBound
            if let suffix = index(of: .nonSpaceOrCommentOrLinebreak, after: end), tokens[suffix].string == "..." {
                end = suffix
            }
            if let equals = index(of: .nonSpaceOrCommentOrLinebreak, after: end),
               tokens[equals] == .operator("=", .infix),
               let value = index(of: .nonSpaceOrCommentOrLinebreak, after: equals),
               parseExpressionRange(startingAt: value) != nil
            {
                end = value
            }
            if next <= end {
                return true
            }
        }

        // Type inheritance and where clauses, including generic constraints.
        if let keyword = index(before: next, where: { $0.isKeyword && Token.swiftTypeKeywords.contains($0.string) }),
           // `import struct Foo.Bar` has no body, so it has no header to continue.
           last(.nonSpaceOrCommentOrLinebreak, before: keyword) != .keyword("import"),
           let name = index(of: .nonSpaceOrCommentOrLinebreak, after: keyword),
           let type = parseType(at: name),
           let body = index(of: .startOfScope("{"), after: type.range.upperBound),
           previous >= keyword, next < body,
           startOfScope(at: next) == startOfScope(at: keyword)
        {
            return true
        }
        if currentScope(at: next) == .startOfScope("<"), left == .delimiter(":") || right == .delimiter(":") {
            return true
        }

        // Type aliases, associated types, and enum raw values.
        if let keyword = indexOfLastSignificantKeyword(at: previous),
           ["typealias", "associatedtype", "case"].contains(tokens[keyword].string),
           let name = index(of: .nonSpaceOrCommentOrLinebreak, after: keyword), tokens[name].isIdentifier,
           let separator = index(of: .nonSpaceOrCommentOrLinebreak, after: name),
           [.operator("=", .infix), .delimiter(":")].contains(tokens[separator]),
           let value = index(of: .nonSpaceOrCommentOrLinebreak, after: separator),
           let end = tokens[keyword] == .keyword("case") ? value : parseType(at: value)?.range.upperBound,
           previous >= keyword, next <= end
        {
            return true
        }

        // A closure's signature is separate from its body, even though both use the same braces.
        if let scope = startOfScope(at: next), tokens[scope] == .startOfScope("{"),
           isStartOfClosure(at: scope), let closure = parseClosureArguments(at: scope),
           let parameters = closure.parametersRange,
           previous >= parameters.upperBound, next <= closure.inKeywordIndex
        {
            return true
        }

        // Accessor effects are not declarations in the declaration tree.
        if let accessor = index(before: next, where: \.isPropertyAccessorKeyword),
           isAccessorKeyword(at: accessor),
           let effects = parseFunctionDeclarationEffectsClause(at: accessor),
           previous >= accessor, next <= effects.range.upperBound
        {
            return true
        }
        return false
    }

    /// Parameters in declarations and closure signatures, excluding calls and tuple values.
    func isBlankLineParameterScope(_ scope: Int) -> Bool {
        if isInClosureArguments(at: scope) {
            return true
        }
        guard let keyword = index(before: scope, where: \.isFunctionDeclarationKeyword) else { return false }
        return parseFunctionDeclaration(keywordIndex: keyword)?.argumentsRange.lowerBound == scope
    }
}

extension Formatter {
    /// A let/var declaration that defines multiple properties
    struct MultiplePropertyDeclaration {
        struct Property {
            let identifier: String
            let identifierIndex: Int
            let typeRange: ClosedRange<Int>?
            let valueRange: ClosedRange<Int>?
            let trailingCommaIndex: Int?
        }

        let introducerIndex: Int
        let properties: [Property]

        /// The range of this declaration
        var range: ClosedRange<Int> {
            guard let finalProperty = properties.last else {
                return introducerIndex ... introducerIndex
            }
            let endIndex = finalProperty.valueRange?.upperBound ?? finalProperty.typeRange?.upperBound ?? finalProperty.identifierIndex
            return introducerIndex ... endIndex
        }
    }

    /// Parses a property declaration that contains multiple properties, like:
    /// ```
    /// let foo, bar: Bool
    /// let foo = true, bar = false
    /// let foo: Foo, bar: Bar
    /// let foo: Foo, bar = false
    /// ```
    func parseMultiplePropertyDeclaration(at introducerIndex: Int) -> MultiplePropertyDeclaration? {
        guard ["let", "var"].contains(tokens[introducerIndex].string) else { return nil }

        var properties = [MultiplePropertyDeclaration.Property]()
        guard var searchIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: introducerIndex) else {
            return nil
        }

        while tokens[searchIndex].isIdentifier {
            let propertyIdentifierIndex = searchIndex
            var typeInformation: (colonIndex: Int, type: TypeName)?

            if let colonIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: propertyIdentifierIndex),
               tokens[colonIndex] == .delimiter(":"),
               let startOfTypeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex),
               let type = parseType(at: startOfTypeIndex)
            {
                typeInformation = (
                    colonIndex: colonIndex,
                    type: type
                )
            }

            let endOfTypeOrIdentifier = typeInformation?.type.range.upperBound ?? propertyIdentifierIndex
            var valueInformation: (assignmentIndex: Int, expressionRange: ClosedRange<Int>)?

            if let assignmentIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfTypeOrIdentifier),
               tokens[assignmentIndex] == .operator("=", .infix),
               let startOfExpression = index(of: .nonSpaceOrCommentOrLinebreak, after: assignmentIndex),
               let expressionRange = parseExpressionRange(startingAt: startOfExpression, allowConditionalExpressions: true)
            {
                valueInformation = (
                    assignmentIndex: assignmentIndex,
                    expressionRange: expressionRange
                )
            }

            var trailingCommaIndex: Int?
            let lastTokenInProperty = valueInformation?.expressionRange.last ?? typeInformation?.type.range.upperBound ?? propertyIdentifierIndex
            if let nextToken = index(of: .nonSpaceOrCommentOrLinebreak, after: lastTokenInProperty),
               tokens[nextToken] == .delimiter(",")
            {
                trailingCommaIndex = nextToken
            }

            properties.append(MultiplePropertyDeclaration.Property(
                identifier: tokens[propertyIdentifierIndex].string,
                identifierIndex: propertyIdentifierIndex,
                typeRange: typeInformation?.type.range.range,
                valueRange: valueInformation?.expressionRange,
                trailingCommaIndex: trailingCommaIndex
            ))

            guard let trailingCommaIndex, let followingIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: trailingCommaIndex) else {
                break
            }

            searchIndex = followingIndex
        }

        // Only return if we found multiple properties
        guard properties.count > 1 else { return nil }

        return MultiplePropertyDeclaration(
            introducerIndex: introducerIndex,
            properties: properties
        )
    }

    /// A tuple destructuring property declaration
    struct TuplePropertyDeclaration {
        let introducerIndex: Int
        let identifiers: [(name: String, range: ClosedRange<Int>)]
        let type: (range: ClosedRange<Int>, tupleTypes: [(name: String, range: ClosedRange<Int>)]?)?
        let value: (range: ClosedRange<Int>, tupleValueRanges: [ClosedRange<Int>]?)?

        /// The range of this property
        var range: ClosedRange<Int> {
            if let value {
                return introducerIndex ... value.range.upperBound
            } else if let type {
                return introducerIndex ... type.range.upperBound
            } else {
                return introducerIndex ... ((identifiers.last?.range.upperBound) ?? introducerIndex)
            }
        }
    }

    /// Parses tuple destructuring property declaration like:
    /// ````
    /// let (a, b, c) = (1, 2, 3)
    /// let (a, b): (Int, Bool)
    /// let (a, b) = foo.bar
    /// let (a, (b, c)) = (1, (2, 3))
    /// ```
    func parseTuplePropertyDeclaration(at introducerIndex: Int) -> TuplePropertyDeclaration? {
        guard ["let", "var"].contains(tokens[introducerIndex].string) else { return nil }

        // Look for opening parenthesis after let/var
        guard let parenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: introducerIndex),
              tokens[parenIndex] == .startOfScope("("),
              let endOfTuple = endOfScope(at: parenIndex)
        else { return nil }

        // Parse identifiers from the pattern tuple
        let identifiers: [(name: String, range: ClosedRange<Int>)] = parseTupleArguments(startOfScope: parenIndex).map { argument in
            (name: argument.value, range: argument.valueRange)
        }

        guard identifiers.count > 1, var parseIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfTuple) else { return nil }

        var propertyType: (range: ClosedRange<Int>, tupleTypes: [(name: String, range: ClosedRange<Int>)]?)?
        var propertyValue: (range: ClosedRange<Int>, tupleValueRanges: [ClosedRange<Int>]?)?

        // Parse the optional type, which can be a tuple or non-tuple
        if tokens[parseIndex] == .delimiter(":") {
            guard let typeStart = index(of: .nonSpaceOrCommentOrLinebreak, after: parseIndex),
                  let type = parseType(at: typeStart)
            else { return nil }

            // If the type is a tuple, parse the individual tuple types
            if tokens[typeStart] == .startOfScope("("), type.range.upperBound == endOfScope(at: typeStart) {
                let parsedTypes = parseTupleArguments(startOfScope: typeStart)
                propertyType = (range: type.range.range, tupleTypes: parsedTypes.map { type in
                    (name: type.value, range: type.valueRange)
                })
            } else {
                propertyType = (range: type.range.range, tupleTypes: nil)
            }

            if let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: type.range.upperBound) {
                parseIndex = nextIndex
            } else {
                parseIndex = type.range.upperBound
            }
        }

        if tokens[parseIndex] == .operator("=", .infix) {
            guard let valueStart = index(of: .nonSpaceOrCommentOrLinebreak, after: parseIndex),
                  let expressionRange = parseExpressionRange(startingAt: valueStart, allowConditionalExpressions: true)
            else { return nil }

            // If the value is a tuple, parse the individual tuple values
            if tokens[valueStart] == .startOfScope("("), expressionRange.upperBound == endOfScope(at: valueStart) {
                let parsedValues = parseTupleArguments(startOfScope: valueStart)
                propertyValue = (range: expressionRange, tupleValueRanges: parsedValues.map { value in
                    value.valueRange
                })
            } else {
                propertyValue = (range: expressionRange, tupleValueRanges: nil)
            }
        }

        return TuplePropertyDeclaration(
            introducerIndex: introducerIndex,
            identifiers: identifiers,
            type: propertyType,
            value: propertyValue
        )
    }
}
