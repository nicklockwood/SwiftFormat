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
        help: "Avoid wrapping simple expressions and declaration signatures that fit on a single line.",
        disabledByDefault: true,
        orderAfter: [.wrapArguments, .trailingCommas],
        sharedOptions: ["max-width", "list-wrap-threshold", "indent", "tab-width", "asset-literals", "type-delimiter", "allman"]
    ) { formatter in
        var attributeEnd = -1
        var protectedSignatureRange: AutoUpdatingRange?
        formatter.forEachToken(onlyWhereEnabled: false) { i, token in
            guard i > attributeEnd, protectedSignatureRange?.range.contains(i) != true else { return }
            if token.isAttribute {
                attributeEnd = formatter.endOfAttribute(at: i) ?? i
                return
            }
            guard formatter.isEnabled else { return }

            switch token {
            case .keyword where token.isFunctionDeclarationKeyword:
                protectedSignatureRange = formatter.unwrapFunctionDeclaration(at: i) ?? protectedSignatureRange
            case .keyword where Token.swiftTypeKeywords.contains(token.string):
                protectedSignatureRange = formatter.unwrapTypeDeclaration(at: i) ?? protectedSignatureRange
            case .startOfScope("("), .startOfScope("["):
                formatter.unwrapCall(at: i)
                formatter.unwrapType(at: i)
            case .endOfScope("]"):
                // Process nested collections before their enclosing collection.
                if let open = formatter.startOfScope(at: i) {
                    formatter.unwrapCollection(at: open)
                }
            case .operator("=", .infix):
                formatter.unwrapAssignment(at: i)
            case .keyword("if"), .keyword("guard"), .keyword("while"):
                formatter.unwrapCondition(at: i)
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

        ```diff
        - func distance(
        -     to planet: Planet
        - ) -> Planet {
        + func distance(to planet: Planet) -> Planet {
              ...
          }
        ```

        ```diff
        - func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.
        -     Distance
        - {
        + func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.Distance {
              ...
          }
        ```

        ```diff
        - func explore(
        -     planet: Planet =
        -         .earth
        - ) {
        + func explore(planet: Planet = .earth) {
              ...
          }
        ```

        ```diff
        - struct SpaceshipView<
        -     Content: View
        - >: View {
        + struct SpaceshipView<Content: View>: View {
              ...
          }
        ```

        ```diff
        - solarSystem =
        -     SolarSystem(star: sun)
        + solarSystem = SolarSystem(star: sun)
        ```

        ```diff
        - let distance = planet.distance(
        -     to: sun
        - )
        + let distance = planet.distance(to: sun)
        ```

        ```diff
        - let color = [
        -     1, 1, 1,
        - ]
        + let color = [1, 1, 1]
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
        let conformances = parseConformancesOfType(atKeywordIndex: keyword)
        // Preserve the list when the wrap involves more than its final conformance.
        if let first = conformances.first?.index,
           let penultimate = conformances.dropLast().last?.conformance.range.upperBound,
           let colon = index(of: .nonSpaceOrCommentOrLinebreak, before: first),
           !onSameLine(colon, penultimate)
        {
            return (first ... endOfSignature).autoUpdating(in: self)
        }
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
           unwrapDeclarationSignature(in: keyword ... endOfSignature, body: function.bodyRange?.lowerBound)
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
    func unwrapDeclarationSignature(in range: ClosedRange<Int>, body: Int?) -> Bool {
        if !options.allmanBraces, let body, !onSameLine(range.upperBound, body),
           unwrapLines(in: range.lowerBound ... body)
        {
            return true
        }
        return unwrapLines(in: range)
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

    func unwrapCall(at open: Int) {
        guard let close = endOfScope(at: open), !onSameLine(open, close),
              !isInClosure(at: open), isSubscriptOrFunctionCall(at: open)
        else { return }

        var arguments = [FunctionCallArgument]()
        if tokens[open] == .startOfScope("(") {
            guard !isBlankLineParameterScope(open), !isStartOfClosureType(at: open) else { return }
            arguments = parseFunctionCallArguments(startOfScope: open, includeTrailingClosures: false)
        }
        guard !hasSingleArgumentWithWrappedMethodChain(arguments) else { return }

        if arguments.count <= 1,
           index(of: .nonSpaceOrCommentOrLinebreak, in: open + 1 ..< close) != nil,
           commaSeparatedElementsInScope(startOfScope: open).count <= 1,
           !tokens[open ..< close].contains(.startOfScope("{")),
           !isInMultipleElementList(at: open, includingArguments: arguments.isEmpty),
           unwrapLines(in: open ... close)
        {
            return
        }

        guard !isInMultipleElementList(at: open, includingArguments: false) else { return }
        for argument in arguments.reversed() {
            let range = (argument.labelIndex ?? argument.valueRange.lowerBound) ... argument.valueRange.upperBound
            guard !tokens[range].contains(.startOfScope("{")) else { continue }
            unwrapLines(in: range)
        }
    }

    func unwrapCollection(at open: Int) {
        guard isCollectionLiteral(at: open),
              let close = endOfScope(at: open),
              !onSameLine(open, close)
        else { return }

        unwrapLines(in: open ... close, unwrappingCollection: true)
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

        unwrapLines(in: rangeStart ... type.range.upperBound, unwrappingType: true)
    }

    func unwrapAssignment(at equals: Int) {
        guard lastSignificantKeyword(at: equals) != "typealias",
              let target = index(of: .nonSpaceOrCommentOrLinebreak, before: equals),
              let value = index(of: .nonSpaceOrCommentOrLinebreak, after: equals)
        else { return }

        let targetStart = parseExpressionRange(endingAt: target)?.lowerBound ?? target
        let valueIsOnSameLine = onSameLine(equals, value)
        // Nothing below can unwrap an assignment that's already on one line. Checking that first
        // skips the scope checks, which scan back through every enclosing scope.
        if valueIsOnSameLine, onSameLine(targetStart, equals) {
            return
        }
        guard !isInClosure(at: equals),
              !isInMultipleElementList(at: equals, includingArguments: false),
              !isInCollectionLiteral(at: equals)
        else { return }

        let wrappedValue = valueIsOnSameLine ? nil :
            parseExpressionRange(startingAt: value, allowConditionalExpressions: true)
        if !onSameLine(targetStart, equals) {
            if let wrappedValue, unwrapLines(in: targetStart ... wrappedValue.upperBound) {
                return
            }
            if unwrapLines(in: targetStart ... equals) {
                return
            }
        }
        if let wrappedValue, !unwrapLines(in: equals ... wrappedValue.upperBound),
           let endOfFirstLine = index(of: .nonSpaceOrComment, before: endOfLine(at: value)),
           [.startOfScope("["), .startOfScope("(")].contains(tokens[endOfFirstLine]),
           let endOfScope = endOfScope(at: endOfFirstLine),
           wrappedValue.contains(endOfScope),
           !onSameLine(endOfFirstLine, endOfScope),
           !containsCallWithWrappedArgumentChain(in: wrappedValue)
        {
            // The opening delimiter of a multiline value can fit on the assignment line
            // even when the contents of the scope need to remain wrapped.
            unwrapLines(in: equals ... endOfFirstLine)
        }
    }

    func unwrapCondition(at keyword: Int) {
        guard !isRepeatWhileCondition(at: keyword),
              let start = index(of: .nonSpaceOrCommentOrLinebreak, after: keyword),
              let body = startOfConditionalBranchBody(after: keyword),
              let headerEnd = index(of: .nonSpaceOrCommentOrLinebreak, before: body)
        else { return }

        var conditionEnd = headerEnd
        if tokens[keyword] == .keyword("guard") {
            guard tokens[headerEnd] == .keyword("else"),
                  let end = index(of: .nonSpaceOrCommentOrLinebreak, before: headerEnd)
            else { return }
            conditionEnd = end
        }

        // Only unwrap a single boolean expression, preserving condition lists and bindings.
        guard !onSameLine(keyword, conditionEnd),
              parseExpressionRange(startingAt: start)?.upperBound == conditionEnd
        else { return }

        if !options.allmanBraces, unwrapLines(in: keyword ... body, unwrappingCondition: true) {
            return
        }
        unwrapLines(in: keyword ... headerEnd, unwrappingCondition: true)
    }

    func containsWrappedOperatorExpression(in range: ClosedRange<Int>, unwrappingType: Bool,
                                           unwrappingCondition: Bool, unwrappingCollection: Bool) -> Bool
    {
        zip(range, tokens[range]).contains { operation, token in
            guard case let .operator(name, .infix) = token,
                  !["=", ".", "::", "->"].contains(name),
                  name != "&" || !unwrappingType,
                  let left = index(of: .nonSpaceOrCommentOrLinebreak, before: operation),
                  let right = index(of: .nonSpaceOrCommentOrLinebreak, after: operation)
            else { return false }

            if unwrappingCondition, startOfScope(at: operation).map({ $0 < range.lowerBound }) ?? true {
                return false
            }
            if unwrappingCollection, startOfScope(at: operation) == range.lowerBound {
                return false
            }

            let start = parseExpressionRange(endingAt: left)?.lowerBound ?? left
            let end = parseExpressionRange(startingAt: right)?.upperBound ?? right
            return !onSameLine(max(start, range.lowerBound), min(end, range.upperBound))
        }
    }

    func hasSingleArgumentWithWrappedMethodChain(_ arguments: [FunctionCallArgument]) -> Bool {
        guard arguments.count == 1, let range = arguments.first?.valueRange else { return false }

        return zip(range, tokens[range]).contains { dot, token in
            guard token == .operator(".", .infix),
                  let left = index(of: .nonSpaceOrCommentOrLinebreak, before: dot),
                  let right = index(of: .nonSpaceOrCommentOrLinebreak, after: dot),
                  range.contains(left), range.contains(right), !onSameLine(left, right)
            else { return false }

            return shouldPreserveChain(at: dot, in: range, minimumMethodCount: 1)
        }
    }

    /// Preserve the call's layout even when unwrapping an enclosing expression.
    func containsCallWithWrappedArgumentChain(in range: ClosedRange<Int>) -> Bool {
        zip(range, tokens[range]).contains { open, token in
            guard token == .startOfScope("("), let close = endOfScope(at: open),
                  close <= range.upperBound, !onSameLine(open, close),
                  isSubscriptOrFunctionCall(at: open), !isBlankLineParameterScope(open)
            else { return false }

            let arguments = parseFunctionCallArguments(startOfScope: open, includeTrailingClosures: false)
            return hasSingleArgumentWithWrappedMethodChain(arguments)
        }
    }

    /// Joins a range of code only when its complete line fits and every break can be removed safely.
    @discardableResult
    func unwrapLines(in range: ClosedRange<Int>, unwrappingType: Bool = false,
                     unwrappingCondition: Bool = false, unwrappingCollection: Bool = false) -> Bool
    {
        guard !onSameLine(range.lowerBound, range.upperBound),
              isEnabled(at: range.lowerBound), isEnabled(at: range.upperBound),
              !tokens[range].contains(where: {
                  $0.isComment || $0.isMultilineStringDelimiter ||
                      ["#if", "#elseif", "#else", "#endif"].contains($0.string)
              }),
              !containsWrappedOperatorExpression(in: range, unwrappingType: unwrappingType,
                                                 unwrappingCondition: unwrappingCondition, unwrappingCollection: unwrappingCollection),
              !containsCallWithWrappedArgumentChain(in: range)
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

        let trailingComma = unwrappingCollection
            ? index(of: .nonSpaceOrCommentOrLinebreak, before: range.upperBound, if: { $0 == .delimiter(",") })
            : nil
        if let trailingComma {
            width -= tokenLength(tokens[trailingComma])
        }
        let collectionScopeStart = unwrappingCollection ? range.lowerBound + 1 : 0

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
                  unwrappingCollection || !isInClosure(at: right),
                  !isInMultipleElementList(at: right, startingAt: max(range.lowerBound, collectionScopeStart)),
                  !isInsideBlock(at: right, startingAt: range.lowerBound),
                  !isInCollectionLiteral(at: left + 1, startingAt: collectionScopeStart),
                  unwrappingType || !isInParenthesizedExpression(at: left + 1, startingAt: range.lowerBound),
                  !unwrappingType || !isWrappedProtocolComposition(between: left, and: right),
                  !isWrappedChain(between: left, and: right, unwrappingType: unwrappingType)
            else { return false }

            let space = spaceWhenUnwrapping(between: left, and: right)
            width += space ? 1 : 0
            edits.append((left + 1 ..< right, space))
        }

        guard options.maxWidth == 0 || width <= options.maxWidth else { return false }
        if let threshold = options.listWrapThreshold, width > threshold,
           containsWrappableList(in: startOfLine(at: range.lowerBound) ..< endOfLine(at: range.upperBound))
        {
            return false
        }
        let trailingCommaIndex = trailingComma?.autoUpdating(in: self)
        for edit in edits.reversed() {
            if edit.space {
                replaceTokens(in: edit.range, with: .space(" "))
            } else {
                removeTokens(in: edit.range)
            }
        }
        if let trailingCommaIndex {
            removeToken(at: trailingCommaIndex)
        }
        return true
    }

    /// Whether the resulting line contains a nonempty list that is subject to the list wrap threshold.
    func containsWrappableList(in range: Range<Int>) -> Bool {
        range.contains { index in
            switch tokens[index] {
            case .startOfScope("("), .startOfScope("["), .startOfScope("<"):
                guard !isStartOfModifierArgument(at: index),
                      let first = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
                      first < range.upperBound, !tokens[first].isEndOfScope
                else { return false }

                // An empty dictionary has a colon but no elements.
                return tokens[index] != .startOfScope("[") || tokens[first] != .delimiter(":")
                    || next(.nonSpaceOrCommentOrLinebreak, after: first) != .endOfScope("]")
            case .keyword("where"):
                guard let keyword = indexOfLastSignificantKeyword(at: index, excluding: ["where"]) else { return false }
                let token = tokens[keyword]
                return token.isFunctionDeclarationKeyword || Token.swiftTypeKeywords.contains(token.string) || token == .keyword("associatedtype")
            default:
                return false
            }
        }
    }

    func isInParenthesizedExpression(at index: Int, startingAt lowerBound: Int) -> Bool {
        var scope = startOfScope(at: index)
        while let open = scope, open >= lowerBound {
            if tokens[open] == .startOfScope("("), !isSubscriptOrFunctionCall(at: open),
               !isBlankLineParameterScope(open), !isStartOfClosureType(at: open), scopeType(at: open) == .tuple
            {
                return true
            }
            scope = startOfScope(at: open)
        }
        return false
    }

    func isInCollectionLiteral(at index: Int, startingAt lowerBound: Int = 0) -> Bool {
        var scope = startOfScope(at: index)
        while let current = scope, current >= lowerBound {
            if tokens[current] == .startOfScope("["), isCollectionLiteral(at: current) {
                return true
            }
            scope = startOfScope(at: current)
        }
        return false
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

        if let keyword = indexOfLastSignificantKeyword(at: operation),
           tokens[keyword] == .keyword("typealias"),
           parseProtocolCompositionTypealias(at: keyword)?.andTokenIndices.contains(operation) == true
        {
            return true
        }

        var start = parseExpressionRange(endingAt: operandBefore)?.lowerBound ?? operandBefore
        while let other = index(of: ampersand, in: start ..< expression.upperBound) {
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

    func isWrappedChain(between left: Int, and right: Int, unwrappingType: Bool) -> Bool {
        let dot = tokens[left].isOperator(".", .infix) ? left : right
        return tokens[dot].isOperator(".", .infix) &&
            shouldPreserveChain(at: dot, in: 0 ... tokens.count - 1, minimumMethodCount: 2,
                                countWrappedAccesses: !unwrappingType)
    }

    func shouldPreserveChain(at dot: Int, in range: ClosedRange<Int>, minimumMethodCount: Int,
                             countWrappedAccesses: Bool = false) -> Bool
    {
        var firstDot = dot

        // Find the first member access, skipping call arguments, subscripts, and generics.
        var cursor = firstDot
        while let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: cursor), range.contains(previous) {
            if tokens[previous].isUnwrapOperator {
                cursor = previous
            } else if tokens[previous].isEndOfScope, let open = startOfScope(at: previous),
                      range.contains(open), ["(", "[", "<", "{"].contains(tokens[open].string)
            {
                cursor = open
            } else if tokens[previous].isIdentifier,
                      let dot = index(of: .nonSpaceOrCommentOrLinebreak, before: previous),
                      range.contains(dot), tokens[dot].isOperator(".")
            {
                cursor = dot
                firstDot = dot
            } else {
                break
            }
        }

        var methodCount = 0
        var wrappedAccessCount = 0
        var dot = firstDot
        while let member = index(of: .nonSpaceOrCommentOrLinebreak, after: dot),
              range.contains(member), tokens[member].isIdentifier
        {
            if countWrappedAccesses, tokens[dot].isOperator(".", .infix),
               let base = index(of: .nonSpaceOrCommentOrLinebreak, before: dot),
               range.contains(base), !onSameLine(base, member)
            {
                wrappedAccessCount += 1
                if wrappedAccessCount == 2 {
                    return true
                }
            }
            let (end, isMethodCall) = parseMemberSuffix(after: member)
            guard range.contains(end) else { return false }
            if isMethodCall {
                methodCount += 1
                if methodCount == minimumMethodCount {
                    return true
                }
            }
            guard let nextDot = index(of: .nonSpaceOrCommentOrLinebreak, after: end),
                  range.contains(nextDot), tokens[nextDot].isOperator(".", .infix)
            else { break }
            dot = nextDot
        }
        return false
    }

    func parseMemberSuffix(after member: Int) -> (end: Int, isMethodCall: Bool) {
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
        return (end, isMethodCall)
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
