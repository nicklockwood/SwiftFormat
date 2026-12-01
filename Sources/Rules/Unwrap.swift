//
//  Unwrap.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 12/1/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let unwrap = FormatRule(
        help: "Avoid wrapping within simple expressions and declaration signatures that fit within a single line.",
        disabledByDefault: true,
        orderAfter: [.wrapArguments, .trailingCommas],
        sharedOptions: ["max-width", "indent", "tab-width", "asset-literals", "linebreaks", "type-delimiter", "allman"]
    ) { formatter in
        var attributeEnd = -1
        var protectedWhereClause: AutoUpdatingRange?
        formatter.forEachToken(onlyWhereEnabled: false) { i, token in
            guard i > attributeEnd, protectedWhereClause?.range.contains(i) != true else { return }
            if token.isAttribute {
                attributeEnd = formatter.endOfAttribute(at: i) ?? i
                return
            }
            guard formatter.isEnabled else { return }

            switch token {
            case .keyword where token.isFunctionDeclarationKeyword:
                protectedWhereClause = formatter.unwrapFunctionDeclaration(at: i) ?? protectedWhereClause
            case .keyword where Token.swiftTypeKeywords.contains(token.string):
                protectedWhereClause = formatter.unwrapTypeDeclaration(at: i) ?? protectedWhereClause
            case .startOfScope("("), .startOfScope("["):
                formatter.unwrapList(at: i)
                formatter.unwrapType(at: i)
            case .operator(_, .infix):
                formatter.unwrapInfixOperator(at: i)
            case .identifier, .keyword:
                formatter.unwrapType(at: i)
            default:
                break
            }
        }
    } examples: {
        """
        ```diff
        - func greet(
        -     name: String
        - ) -> String {
        -     greeting(
        -         for: name
        -     )
        + func greet(name: String) -> String {
        +     greeting(for: name)
          }
        ```

        ```diff
        - extension Array
        -     where Element: Equatable {
        + extension Array where Element: Equatable {
              var hasEqualEndpoints: Bool {
                  first == last
              }
          }
        ```
        """
    }
}

extension Formatter {
    func unwrapTypeDeclaration(at keyword: Int) -> AutoUpdatingRange? {
        let excludedKeywords: Set<String> = tokens[keyword] == .keyword("protocol") ? ["where", "class"] : ["where"]
        guard !isModifier(at: keyword), !isInClosure(at: keyword),
              last(.nonSpaceOrCommentOrLinebreak, before: keyword) != .keyword("import"),
              let name = index(of: .nonSpaceOrCommentOrLinebreak, after: keyword), tokens[name].isIdentifier,
              let body = index(of: .startOfScope("{"), after: name),
              indexOfLastSignificantKeyword(at: body, excluding: excludedKeywords) == keyword,
              let endOfSignature = index(of: .nonSpaceOrCommentOrLinebreak, before: body)
        else { return nil }

        let startOfSignature = startOfModifiers(at: keyword, includingAttributes: false)
        let signature = startOfSignature ... endOfSignature
        if let whereClause = wrappedMultiRequirementWhereClause(in: signature) {
            return whereClause
        }
        unwrapDeclarationSignature(in: signature, body: body)
        return nil
    }

    func unwrapFunctionDeclaration(at keyword: Int) -> AutoUpdatingRange? {
        guard !isInClosure(at: keyword),
              last(.nonSpaceOrCommentOrLinebreak, before: keyword)?.isOperator(".") != true,
              let function = parseFunctionDeclaration(keywordIndex: keyword)
        else { return nil }

        let arguments = function.argumentsRange
        let endOfSignature = function.whereClauseRange?.upperBound ?? function.returnType?.range.upperBound
            ?? function.effectsRange?.upperBound ?? arguments.upperBound
        let whereClause = function.whereClauseRange.flatMap { wrappedMultiRequirementWhereClause(in: $0) }
        let elements = commaSeparatedElementsInScope(startOfScope: arguments.lowerBound)
        if elements.count <= 1, whereClause == nil,
           unwrapDeclarationSignature(in: keyword ... endOfSignature, body: function.bodyRange?.lowerBound,
                                      unwrappingArgumentsAt: arguments.lowerBound)
        {
            return nil
        }

        for parameter in elements.reversed() {
            guard let equals = index(of: .operator("=", .infix), in: parameter),
                  let start = index(of: .nonSpaceOrCommentOrLinebreak, after: equals),
                  let value = parseExpressionRange(startingAt: start, allowConditionalExpressions: true),
                  parameter.contains(value.upperBound)
            else { continue }

            unwrapLines(in: equals ... value.upperBound)
        }
        return whereClause
    }

    @discardableResult
    func unwrapDeclarationSignature(in range: ClosedRange<Int>, body: Int?, unwrappingArgumentsAt arguments: Int? = nil) -> Bool {
        if !options.allmanBraces, let body, !onSameLine(range.upperBound, body),
           unwrapLines(in: range.lowerBound ... body, unwrappingArgumentsAt: arguments)
        {
            return true
        }
        return unwrapLines(in: range, unwrappingArgumentsAt: arguments)
    }

    func wrappedMultiRequirementWhereClause(in range: ClosedRange<Int>) -> AutoUpdatingRange? {
        guard let keyword = index(of: .keyword("where"), in: range),
              let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: keyword),
              !onSameLine(previous, range.upperBound),
              let comma = index(of: .delimiter(","), in: keyword + 1 ..< range.upperBound),
              index(of: .nonSpaceOrCommentOrLinebreak, in: comma + 1 ..< range.upperBound + 1) != nil
        else { return nil }
        return (keyword ... range.upperBound).autoUpdating(in: self)
    }

    func unwrapList(at open: Int) {
        guard let close = endOfScope(at: open), !onSameLine(open, close),
              !isInClosure(at: open)
        else { return }

        var arguments = [FunctionCallArgument]()
        if tokens[open] == .startOfScope("(") {
            guard !isBlankLineParameterScope(open), !isStartOfClosureType(at: open) else { return }
            if isSubscriptOrFunctionCall(at: open) {
                arguments = parseFunctionCallArguments(startOfScope: open)
            }
        }

        // A trailing closure can keep its own layout when the parenthesized
        // argument fits on one line with a previously wrapped collection.
        let wrappedCollection = arguments.isEmpty ? nil : index(of: .startOfScope("["), in: open + 1 ..< close)
        let hasWrappedCollection = wrappedCollection.map { collection in
            isCollectionLiteral(at: collection) &&
                !onSameLine(collection, endOfScope(at: collection) ?? collection)
        } ?? false
        if arguments.count <= 1 || hasWrappedCollection,
           index(of: .nonSpaceOrCommentOrLinebreak, in: open + 1 ..< close) != nil,
           hasWrappedCollection || index(of: .linebreak, in: open + 1 ..< close) != nil,
           commaSeparatedElementsInScope(startOfScope: open).count <= 1,
           !tokens[open ..< close].contains(.startOfScope("{")),
           !isInMultipleElementList(at: open),
           unwrapLines(in: open ... close, unwrappingArgumentsAt: arguments.isEmpty ? nil : open)
        {
            return
        }

        guard !isInMultipleElementList(at: open, includingArguments: false) else { return }
        for argument in arguments.reversed() where argument.valueRange.upperBound < close {
            let range = (argument.labelIndex ?? argument.valueRange.lowerBound) ... argument.valueRange.upperBound
            guard !tokens[range].contains(.startOfScope("{")) else { continue }
            unwrapLines(in: range)
        }
    }

    func unwrapType(at start: Int) {
        let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: start)
        let followsTypeDelimiter = previous.map { index in
            switch tokens[index] {
            case .delimiter(":"), .operator("->", .infix), .keyword("as"), .keyword("is"):
                return true
            case .operator("=", .infix):
                return lastSignificantKeyword(at: index) == "typealias"
            case let token where token.isUnwrapOperator:
                return last(.nonSpaceOrCommentOrLinebreak, before: index) == .keyword("as")
            default:
                return false
            }
        } ?? false
        let startsTypeScope = [.startOfScope("("), .startOfScope("[")].contains(tokens[start])
        guard followsTypeDelimiter || startsTypeScope || [
            .startOfScope("<"), .operator(".", .infix), .operator("&", .infix),
        ].contains(next(.nonSpaceOrCommentOrLinebreak, after: start)) else { return }

        let previousToken = previous.map { tokens[$0] }
        let isTypePosition = (followsTypeDelimiter && previousToken != .delimiter(":")) ||
            isTypePosition(at: start) || (previousToken == .delimiter(":") &&
                startOfScope(at: start).map(isBlankLineParameterScope) == true)
        guard !startsTypeScope || isTypePosition,
              let type = parseType(at: start, excludeLowercaseIdentifiers: true, excludeProtocolCompositions: !isTypePosition)
        else { return }

        let rangeStart = followsTypeDelimiter && isTypePosition ? previous ?? start : start
        guard !onSameLine(rangeStart, type.range.upperBound),
              !isInClosure(at: start),
              !isInMultipleElementList(at: start)
        else { return }

        unwrapLines(in: rangeStart ... type.range.upperBound)
    }

    func unwrapInfixOperator(at operation: Int) {
        guard ![".", "::", "->", "?", ":"].contains(tokens[operation].string),
              !(tokens[operation].string == "=" && lastSignificantKeyword(at: operation) == "typealias"),
              let left = index(of: .nonSpaceOrCommentOrLinebreak, before: operation),
              let right = index(of: .nonSpaceOrCommentOrLinebreak, after: operation),
              !onSameLine(operation, right) ||
              (options.maxWidth > 0 && lineLength(at: operation) > options.maxWidth),
              !isInClosure(at: operation),
              !isInMultipleElementList(at: operation, includingArguments: false),
              let rhs = parseExpressionRange(startingAt: right, allowConditionalExpressions: true),
              !isInCollectionLiteral(at: operation),
              !isInWrappedInfixChain(at: operation, left: left, right: rhs)
        else { return }

        let lineStart = startOfLine(at: operation, excludingIndent: true)
        // Move the left operand up when its line already continues an expression.
        if onSameLine(right, rhs.upperBound), lineStart <= left, onSameLine(lineStart, left),
           let previous = index(of: .nonSpaceOrLinebreak, before: lineStart),
           tokens[previous].isOperator(ofType: .infix),
           ![".", "::", "?", ":"].contains(tokens[previous].string),
           startOfScope(at: lineStart) == startOfScope(at: operation),
           endOfLine(at: previous) + 1 == startOfLine(at: operation),
           tokens[previous + 1 ..< lineStart].allSatisfy(\.isSpaceOrLinebreak),
           tokens[left + 1 ..< operation].allSatisfy(\.isSpace),
           tokens[operation + 1 ..< right].allSatisfy(\.isSpaceOrLinebreak),
           isEnabled(at: previous), isEnabled(at: rhs.upperBound)
        {
            let leftWidth = lineLength(upTo: previous + 1) + 1 + lineLength(from: lineStart, upTo: left + 1)
            let indent = currentIndentForLine(at: operation)
            let rightWidth = tokenLength(.space(indent)) + tokenLength(tokens[operation]) + 1 +
                lineLength(from: right, upTo: endOfLine(at: rhs.upperBound))
            if options.maxWidth == 0 || max(leftWidth, rightWidth) <= options.maxWidth {
                replaceTokens(in: operation + 1 ..< right, with: .space(" "))
                let linebreak = linebreakToken(for: left + 1)
                let leadingWhitespace = indent.isEmpty ? [linebreak] : [linebreak, .space(indent)]
                replaceTokens(in: left + 1 ..< operation, with: leadingWhitespace)
                replaceTokens(in: previous + 1 ..< lineStart, with: .space(" "))
                return
            }
        }

        // Let nested infix expressions handle their own breaks first.
        if onSameLine(right, rhs.upperBound) || index(in: right ..< rhs.upperBound, where: {
            $0.isOperator(ofType: .infix) && !$0.isOperator(".")
        }) == nil {
            unwrapLines(in: operation ... rhs.upperBound)
        }
    }

    func isInWrappedInfixChain(at operation: Int, left: Int, right: ClosedRange<Int>) -> Bool {
        guard !onSameLine(left, right.lowerBound) else { return false }

        if tokens[operation] == .operator("&", .infix),
           let keyword = indexOfLastSignificantKeyword(at: operation),
           tokens[keyword] == .keyword("typealias"),
           parseProtocolCompositionTypealias(at: keyword)?.andTokenIndices.contains(operation) == true
        {
            return true
        }

        // Preserve chains with multiple breaks around the same operator.
        var start = parseExpressionRange(endingAt: left)?.lowerBound ?? left
        while let other = index(of: tokens[operation], in: start ..< right.upperBound) {
            if other != operation,
               let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: other),
               let next = index(of: .nonSpaceOrCommentOrLinebreak, after: other),
               !onSameLine(previous, next)
            {
                return true
            }
            start = other + 1
        }
        return false
    }

    /// Joins a range of code only when its complete line fits and every break can be removed safely.
    @discardableResult
    func unwrapLines(in range: ClosedRange<Int>, unwrappingArgumentsAt arguments: Int? = nil) -> Bool {
        guard !onSameLine(range.lowerBound, range.upperBound),
              isEnabled(at: range.lowerBound), isEnabled(at: range.upperBound),
              !tokens[range].contains(where: {
                  $0.isComment || $0.isMultilineStringDelimiter ||
                      ["#if", "#elseif", "#else", "#endif"].contains($0.string)
              })
        else { return false }

        let lines = tokens[range].lineRanges.compactMap { line -> ClosedRange<Int>? in
            let content = tokens[line]
            guard let first = content.firstIndex(where: { !$0.isSpaceOrLinebreak }),
                  let last = content.lastIndex(where: { !$0.isSpaceOrLinebreak })
            else { return nil }
            return first ... last
        }
        var width = lineLength(upTo: range.lowerBound) +
            lineLength(from: range.upperBound + 1, upTo: endOfLine(at: range.upperBound))
        width += lines.reduce(0) { $0 + lineLength(from: $1.lowerBound, upTo: $1.upperBound + 1) }

        let attributes = zip(range, tokens[range]).compactMap { index, token -> ClosedRange<Int>? in
            guard token.isAttribute else { return nil }
            return index ... (endOfAttribute(at: index) ?? index)
        }
        var edits = [(range: Range<Int>, space: Bool)]()
        let ternaryOperators: Set<Token> = [.operator("?", .infix), .operator(":", .infix)]
        for (line, nextLine) in zip(lines, lines.dropFirst()) {
            let left = line.upperBound
            let right = nextLine.lowerBound
            guard !attributes.contains(where: { $0.contains(left) || $0.contains(right) }),
                  !ternaryOperators.contains(tokens[left]), !ternaryOperators.contains(tokens[right]),
                  !isInClosure(at: right), !isInMultipleElementList(at: right, startingAt: range.lowerBound),
                  !isInsideBlock(at: right, startingAt: range.lowerBound),
                  !isInCollectionLiteral(at: right, outsideArgumentsAt: arguments),
                  !isWrappedProtocolComposition(between: left, and: right),
                  !isWrappedMethodChain(between: left, and: right)
            else { return false }

            let space = spaceWhenUnwrapping(between: left, and: right)
            width += space ? 1 : 0
            edits.append((left + 1 ..< right, space))
        }

        guard options.maxWidth == 0 || width <= options.maxWidth else { return false }
        for edit in edits.reversed() {
            if edit.space {
                replaceTokens(in: edit.range, with: .space(" "))
            } else {
                removeTokens(in: edit.range)
            }
        }
        return true
    }

    func isInCollectionLiteral(at index: Int, outsideArgumentsAt arguments: Int? = nil) -> Bool {
        var scope = tokens[index] == .startOfScope("[") ? index : startOfScope(at: index)
        var isInCollection = false
        while let current = scope {
            if current == arguments {
                return false
            }
            if tokens[current] == .startOfScope("["), isCollectionLiteral(at: current) {
                isInCollection = true
                if arguments == nil {
                    return true
                }
            }
            scope = startOfScope(at: current)
        }
        return isInCollection
    }

    func isCollectionLiteral(at index: Int) -> Bool {
        switch scopeType(at: index) {
        case .array, .dictionary:
            return true
        default:
            return false
        }
    }

    func isWrappedProtocolComposition(between left: Int, and right: Int) -> Bool {
        let ampersand = Token.operator("&", .infix)
        let operation = tokens[left] == ampersand ? left : right
        guard tokens[operation] == ampersand,
              let operandBefore = index(of: .nonSpaceOrCommentOrLinebreak, before: operation),
              let operandAfter = index(of: .nonSpaceOrCommentOrLinebreak, after: operation),
              let expression = parseExpressionRange(startingAt: operandAfter)
        else { return false }
        return isInWrappedInfixChain(at: operation, left: operandBefore, right: expression)
    }

    func isWrappedMethodChain(between left: Int, and right: Int) -> Bool {
        var firstDot: Int
        if tokens[left].isOperator(".", .infix) {
            firstDot = left
        } else if tokens[right].isOperator(".", .infix) {
            firstDot = right
        } else {
            return false
        }

        // Find the first member access, skipping call arguments, subscripts, and generics.
        var cursor = firstDot
        while let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: cursor) {
            if tokens[previous].isUnwrapOperator {
                cursor = previous
            } else if tokens[previous].isEndOfScope, let open = startOfScope(at: previous),
                      ["(", "[", "<", "{"].contains(tokens[open].string)
            {
                cursor = open
            } else if tokens[previous].isIdentifier,
                      let dot = index(of: .nonSpaceOrCommentOrLinebreak, before: previous),
                      tokens[dot].isOperator(".")
            {
                cursor = dot
                firstDot = dot
            } else {
                break
            }
        }

        var methodCount = 0
        var dot = firstDot
        while let member = index(of: .nonSpaceOrCommentOrLinebreak, after: dot),
              tokens[member].isIdentifier
        {
            var end = member
            var isMethodCall = false
            while let suffix = index(of: .nonSpaceOrCommentOrLinebreak, after: end) {
                let token = tokens[suffix]
                if token.isUnwrapOperator {
                    end = suffix
                    continue
                }

                let isClosure = token == .startOfScope("{") && isStartOfClosure(at: suffix)
                guard isClosure || ([.startOfScope("("), .startOfScope("["), .startOfScope("<")].contains(token) &&
                    onSameLine(end, suffix)),
                    let close = endOfScope(at: suffix)
                else { break }
                isMethodCall = isMethodCall || isClosure || token == .startOfScope("(")
                end = close
            }

            if isMethodCall {
                methodCount += 1
                if methodCount == 2 {
                    return true
                }
            }
            guard let nextDot = index(of: .nonSpaceOrCommentOrLinebreak, after: end),
                  tokens[nextDot].isOperator(".", .infix)
            else { break }
            dot = nextDot
        }
        return false
    }

    func isInsideBlock(at index: Int, startingAt lowerBound: Int) -> Bool {
        let brace = self.index(of: .startOfScope("{"), before: index)
        return brace.map { $0 >= lowerBound } ?? false
    }

    func spaceWhenUnwrapping(between left: Int, and right: Int) -> Bool {
        switch (tokens[left], tokens[right]) {
        case (.startOfScope("("), _), (.startOfScope("["), _), (.startOfScope("<"), _),
             (_, .endOfScope(")")), (_, .endOfScope("]")), (_, .endOfScope(">")),
             (_, .delimiter(",")), (.operator(".", _), _), (_, .operator(".", .infix)),
             (.operator("::", _), _), (_, .operator("::", _)),
             (_, .startOfScope("<")):
            return false
        case (_, .delimiter(":")):
            return options.typeDelimiterSpacing == .spaced
        case (_, .startOfScope("(")):
            if isBlankLineParameterScope(right), !isStartOfClosureType(at: right) {
                return tokens[left].isOperator && !tokens[left].isUnwrapOperator
            }
            fallthrough
        default:
            return true
        }
    }

    func isInMultipleElementList(at index: Int, startingAt lowerBound: Int = 0, includingArguments: Bool = true) -> Bool {
        var currentScope = tokens[index] == .startOfScope("<") ? index : startOfScope(at: index)
        while let scope = currentScope, scope >= lowerBound {
            if [.startOfScope("("), .startOfScope("["), .startOfScope("<")].contains(tokens[scope]),
               commaSeparatedElementsInScope(startOfScope: scope).count > 1,
               includingArguments || tokens[scope] != .startOfScope("(") ||
               !(isSubscriptOrFunctionCall(at: scope) || isBlankLineParameterScope(scope))
            {
                return true
            }
            currentScope = startOfScope(at: scope)
        }
        return false
    }
}
