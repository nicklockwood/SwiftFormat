//
//  IfExpressions.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 7/31/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Convert ternary expressions to if expressions where the result type is known,
    /// and `optional.map { ... } ?? fallback` to if let expressions.
    static let ifExpressions = FormatRule(
        help: "Prefer if expressions over ternary operators where the result type is known, and over `Optional.map` with a `??` default value.",
        disabledByDefault: true,
        orderAfter: [.nestedIf, .redundantReturn],
        options: ["single-line-ternary"],
        sharedOptions: ["linebreaks", "indent"]
    ) { formatter in
        // If / switch expressions were added in Swift 5.9 (SE-0380)
        guard formatter.options.swiftVersion >= "5.9" else {
            return
        }

        formatter.forEach(.startOfScope("{")) { startOfScopeIndex, _ in
            // We only convert body expressions in functions, computed vars, subscripts, and inits
            // (not closures) because if expressions have different type inference than
            // ternaries. In functions and computed vars the return type is always explicit,
            // so this difference doesn't matter.
            let isClosure = formatter.isStartOfClosure(at: startOfScopeIndex)
            guard !isClosure else { return }

            let lastKeyword = formatter.lastSignificantKeyword(
                at: startOfScopeIndex,
                excluding: ["throws", "where"]
            )

            guard ["func", "var", "subscript", "init"].contains(lastKeyword ?? "") else {
                return
            }

            // For func/subscript/init, verify there's a return type (-> before the body).
            // Void functions can't use if expressions as their body value.
            if lastKeyword?.isFunctionDeclarationKeyword == true {
                guard let arrowIndex = formatter.index(of: .operator("->", .infix), before: startOfScopeIndex) else {
                    return
                }

                // Don't apply to opaque return types (`some X`), which have
                // different type inference behavior with if expressions vs ternaries.
                if formatter.tokens[arrowIndex ..< startOfScopeIndex].contains(.identifier("some")) {
                    return
                }
            }

            // For computed vars, don't apply if the type annotation is an opaque type (`some X`)
            if lastKeyword == "var" {
                if let colonIndex = formatter.index(of: .delimiter(":"), before: startOfScopeIndex),
                   formatter.tokens[colonIndex ..< startOfScopeIndex].contains(.identifier("some"))
                {
                    return
                }
            }

            // Make sure the body is a single statement (the same check redundantReturn uses)
            guard formatter.scopeBodyIsSingleExpression(
                at: startOfScopeIndex,
                allowing: [.returnStatement, .conditionalExpressions, .returnStatementsInConditionalBranches]
            ) else {
                return
            }

            // Find the first token in the body
            let startOfBody = formatter.startOfBody(atStartOfScope: startOfScopeIndex)
            guard var firstTokenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: startOfBody) else {
                return
            }

            // Skip optional `return` keyword
            let hasReturnKeyword: Bool
            if formatter.tokens[firstTokenIndex] == .keyword("return") {
                hasReturnKeyword = true
                guard let nextIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: firstTokenIndex) else {
                    return
                }
                firstTokenIndex = nextIndex
            } else {
                hasReturnKeyword = false
            }

            // Check if the expression is a ternary
            if let ternary = formatter.parseTernaryExpression(startingAt: firstTokenIndex) {
                formatter.convertTernaryToIfExpression(ternary, hasReturnKeyword: hasReturnKeyword)
            } else if formatter.tokens[firstTokenIndex] == .keyword("if") {
                // The body is already an if expression. Look for ternaries inside its branches
                // and convert them, regardless of the single-line-ternary option.
                formatter.convertTernariesInIfExpressionBranches(ifKeywordIndex: firstTokenIndex)
            }
        }

        formatter.forEach(.operator("=", .infix)) { assignmentIndex, _ in
            guard let valueIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: assignmentIndex),
                  let ternary = formatter.parseTernaryExpression(startingAt: valueIndex)
            else { return }

            let expressionRange = valueIndex ... formatter.falseBranchEnd(of: ternary)
            guard formatter.hasContextualType(in: expressionRange) else { return }

            formatter.convertTernaryToIfExpression(ternary)
        }

        // Convert `optional.map { ... } ?? fallback` to an if let expression. As with ternaries,
        // this only applies where the if expression has an explicit type.
        formatter.forEach(.identifier("map")) { mapIndex, _ in
            guard let optionalMap = formatter.parseOptionalMapWithDefault(mapIndex: mapIndex),
                  formatter.hasContextualType(in: optionalMap.expressionRange)
            else { return }

            formatter.convertToIfLetExpression(optionalMap)
        }
    } examples: {
        """
        ```diff
          func foo(_ condition: Bool) -> String {
        -     condition ? "foo" : "bar"
        +     if condition {
        +         "foo"
        +     } else {
        +         "bar"
        +     }
          }
        ```

        ```diff
        - let width: Double = isExpanded ? 20 : 10
        + let width: Double = if isExpanded { 20 } else { 10 }
        ```

        ```diff
          func label(for count: Int?) -> String {
        -     count.map { "\\($0) items" } ?? "No items"
        +     if let count { "\\(count) items" } else { "No items" }
          }
        ```

        ```diff
        - let width: Double = size.map { $0.width * scale } ?? 0
        + let width: Double = if let size { size.width * scale } else { 0 }
        ```
        """
    }
}

// MARK: - Ternary Parsing

extension Formatter {
    /// A parsed representation of a ternary expression, possibly with nested ternaries.
    struct TernaryExpression {
        /// The range of the condition tokens
        var conditionRange: Range<Int>
        /// The true branch, which may itself be a nested ternary
        var trueBranch: TernaryBranch
        /// The false branch, which may itself be a nested ternary
        var falseBranch: TernaryBranch
    }

    indirect enum TernaryBranch {
        case expression(Range<Int>)
        case nestedTernary(TernaryExpression, range: Range<Int>)

        var range: Range<Int> {
            switch self {
            case let .expression(range), let .nestedTernary(_, range):
                return range
            }
        }
    }

    /// Parses a ternary expression starting at the given index.
    /// Returns nil if the expression starting at `index` is not a ternary.
    func parseTernaryExpression(startingAt index: Int) -> TernaryExpression? {
        // Find the first infix ? at the same scope level, within this expression.
        guard let expressionRange = parseExpressionRange(startingAt: index),
              let questionMarkIndex = self.index(of: .operator("?", .infix), in: expressionRange),
              questionMarkIndex + 1 < expressionRange.upperBound,
              let colonIndex = findTernaryColon(in: questionMarkIndex + 1 ..< expressionRange.upperBound)
        else {
            return nil
        }

        // Keep the comments on either side of each delimiter with their condition or branch.
        return TernaryExpression(
            conditionRange: index ..< questionMarkIndex,
            trueBranch: parseTernaryBranch(in: questionMarkIndex + 1 ..< colonIndex),
            falseBranch: parseTernaryBranch(in: colonIndex + 1 ..< expressionRange.upperBound + 1)
        )
    }

    func parseTernaryBranch(in range: Range<Int>) -> TernaryBranch {
        if let start = index(in: range, where: { !$0.isSpaceOrCommentOrLinebreak }),
           let ternary = parseTernaryExpression(startingAt: start),
           falseBranchEnd(of: ternary) < range.upperBound
        {
            return .nestedTernary(ternary, range: range)
        }

        return .expression(range)
    }

    func falseBranchEnd(of ternary: TernaryExpression) -> Int {
        ternary.falseBranch.range.upperBound - 1
    }

    /// Finds the matching `:` for a ternary `?` operator.
    /// Handles nested ternaries by tracking `?`/`:` depth.
    func findTernaryColon(in range: Range<Int>) -> Int? {
        var ternaryDepth = 1
        var searchStart = range.lowerBound

        while let index = index(in: searchStart ..< range.upperBound, where: {
            $0 == .operator("?", .infix) || $0 == .operator(":", .infix)
        }) {
            if tokens[index] == .operator("?", .infix) {
                ternaryDepth += 1
            } else {
                ternaryDepth -= 1
                if ternaryDepth == 0 {
                    return index
                }
            }
            searchStart = index + 1
        }
        return nil
    }

    /// Converts a parsed ternary expression to an if expression.
    func convertTernaryToIfExpression(_ ternary: TernaryExpression, hasReturnKeyword: Bool = false) {
        guard canConvertToIfExpression(ternary) else { return }

        let firstTokenIndex = ternary.conditionRange.lowerBound
        let isSingleLine = !tokens[firstTokenIndex ... falseBranchEnd(of: ternary)].contains(where: \.isLinebreak)
        if isSingleLine, options.singleLineTernary == .preserve {
            return
        }

        convertTernaryToIfExpression(
            ternary: ternary,
            hasReturnKeyword: hasReturnKeyword,
            isSingleLine: isSingleLine
        )
    }

    /// Replaces the ternary expression with an if expression using the given layout.
    func convertTernaryToIfExpression(
        ternary: TernaryExpression,
        hasReturnKeyword: Bool,
        isSingleLine: Bool
    ) {
        let firstTokenIndex = ternary.conditionRange.lowerBound
        let ternaryEnd = falseBranchEnd(of: ternary)
        let replaceStart = hasReturnKeyword
            ? index(of: .keyword("return"), before: firstTokenIndex) ?? firstTokenIndex
            : firstTokenIndex

        // Keep any comments between an explicit return and the condition.
        var replacementTokens = [Token]()
        if replaceStart < firstTokenIndex {
            replacementTokens.append(contentsOf: tokens[replaceStart + 1 ..< firstTokenIndex].drop(while: \.isSpaceOrLinebreak))
        }

        buildIfExpression(
            from: ternary,
            into: &replacementTokens,
            indent: currentIndentForLine(at: firstTokenIndex),
            isSingleLine: isSingleLine
        )
        replaceTokens(in: replaceStart ... ternaryEnd, with: replacementTokens)
    }

    func buildIfExpression(
        from ternary: TernaryExpression,
        into output: inout [Token],
        indent: String,
        isSingleLine: Bool
    ) {
        let bodyIndent = indent + options.indent
        let linebreak = Token.linebreak(options.linebreak, 0)
        let beforeBranch: [Token] = isSingleLine ? [.space(" ")] : [linebreak, .space(bodyIndent)]
        let afterBranch: [Token] = isSingleLine ? [.space(" ")] : [linebreak, .space(indent)]

        output += [.keyword("if"), .space(" ")]
        let condition = tokens[ternary.conditionRange]
        let conditionEnd = condition.lastIndex { !$0.isSpaceOrLinebreak } ?? ternary.conditionRange.lowerBound
        output.append(contentsOf: condition[...conditionEnd])

        // Put the opening brace on its own line when the condition ends with a line comment.
        let endsInLineComment = tokens[conditionEnd].isComment
            && (tokens[conditionEnd] == .startOfScope("//") || currentScope(at: conditionEnd) == .startOfScope("//"))
        if endsInLineComment {
            output += [linebreak, .space(indent)]
        } else {
            output.append(.space(" "))
        }

        func appendBranch(_ branch: TernaryBranch) {
            output.append(.startOfScope("{"))
            output.append(contentsOf: beforeBranch)

            switch branch {
            case let .expression(range):
                let trimmedStart = tokens[range].drop(while: \.isSpaceOrLinebreak)
                output.append(contentsOf: trimmedStart.reversed().drop(while: \.isSpaceOrLinebreak).reversed())

            case let .nestedTernary(nested, range):
                let prefix = tokens[range.lowerBound ..< nested.conditionRange.lowerBound]
                output.append(contentsOf: prefix.drop(while: \.isSpaceOrLinebreak))
                buildIfExpression(from: nested, into: &output, indent: bodyIndent, isSingleLine: isSingleLine)
                let suffix = tokens[falseBranchEnd(of: nested) + 1 ..< range.upperBound]
                output.append(contentsOf: suffix.reversed().drop(while: \.isSpaceOrLinebreak).reversed())
            }

            output.append(contentsOf: afterBranch)
            output.append(.endOfScope("}"))
        }

        appendBranch(ternary.trueBranch)
        output += [.space(" "), .keyword("else"), .space(" ")]
        appendBranch(ternary.falseBranch)
    }

    /// Checks whether the ternary and its nested ternaries can be converted to if expressions.
    func canConvertToIfExpression(_ ternary: TernaryExpression) -> Bool {
        // A leading try or await can apply to both branches of the ternary.
        // In an if expression, try and await in the condition only apply to the condition.
        let firstToken = tokens[ternary.conditionRange.lowerBound]
        if firstToken == .keyword("try") || firstToken == .keyword("await") {
            return false
        }

        // A trailing closure in the condition is ambiguous before the opening brace of the if body.
        if index(of: .startOfScope("{"), in: ternary.conditionRange) != nil {
            return false
        }

        for branch in [ternary.trueBranch, ternary.falseBranch] {
            switch branch {
            case let .expression(range) where conditionalBranchHasUnsupportedCastOperator(in: range):
                return false
            case let .nestedTernary(nested, _) where !canConvertToIfExpression(nested):
                return false
            default:
                break
            }
        }

        return true
    }

    /// Finds ternary expressions inside the branches of an if expression and converts them
    /// to if expressions. This handles cases like:
    ///
    ///     if condition {
    ///         1.0
    ///     } else {
    ///         isMinimized ? 0.0 : 1.0
    ///     }
    ///
    /// The `--single-line-ternary` option is not considered here because these ternaries
    /// are nested inside an already multi-line if expression.
    func convertTernariesInIfExpressionBranches(ifKeywordIndex: Int) {
        let branches = ifStatementBranches(at: ifKeywordIndex)

        // Process branches from last to first so token indices remain valid
        for branch in branches.reversed() {
            let startOfBranch = branch.startOfBranch
            let endOfBranch = branch.endOfBranch

            // Check that the branch body is a single statement
            guard scopeBodyIsSingleExpression(at: startOfBranch) else {
                continue
            }

            // Find the first significant token in the branch body
            guard let firstTokenInBranch = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfBranch),
                  firstTokenInBranch < endOfBranch
            else {
                continue
            }

            // If the branch itself contains a nested if expression, recurse into it
            if tokens[firstTokenInBranch] == .keyword("if") {
                convertTernariesInIfExpressionBranches(ifKeywordIndex: firstTokenInBranch)
                continue
            }

            guard let ternary = parseTernaryExpression(startingAt: firstTokenInBranch),
                  canConvertToIfExpression(ternary)
            else {
                continue
            }

            // Convert the ternary (always multi-line, since we're inside a multi-line if expression)
            convertTernaryToIfExpression(
                ternary: ternary,
                hasReturnKeyword: false,
                isSingleLine: false
            )
        }
    }
}

// MARK: - Optional Map

extension Formatter {
    /// A parsed `receiver.map { body } ?? fallback` expression
    struct OptionalMapWithDefault {
        /// The index of the `receiver` identifier
        var receiverIndex: Int
        /// The index of the closure's `{`, or of the `in` keyword after its parameter
        var closureHeaderEndIndex: Int
        /// The name bound by the `if let`, which is the closure parameter if there is one
        var bindingName: String
        /// The indices of the `$0` arguments in the closure body
        var anonymousArgumentIndices: [Int]
        /// The index of a `return` keyword before the expression in the closure body
        var returnIndex: Int?
        /// The single expression in the closure body
        var bodyRange: ClosedRange<Int>
        /// The index of the closure's `}`
        var closureEndIndex: Int
        /// The expression after the `??`
        var fallbackRange: ClosedRange<Int>

        var expressionRange: ClosedRange<Int> {
            receiverIndex ... fallbackRange.upperBound
        }
    }

    /// Parses `receiver.map { body } ?? fallback` given the index of the `map` identifier.
    /// The receiver must be a plain identifier and the closure must be a single expression
    /// that either uses `$0` or a single named parameter.
    func parseOptionalMapWithDefault(mapIndex: Int) -> OptionalMapWithDefault? {
        // `receiver.map`, where the receiver isn't a member, an optional chain or a type
        guard let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: mapIndex),
              tokens[dotIndex] == .operator(".", .infix),
              let receiverIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex),
              case let .identifier(receiverName) = tokens[receiverIndex],
              !receiverName.hasPrefix("$"),
              receiverName.first?.isUppercase != true,
              last(.nonSpaceOrCommentOrLinebreak, before: receiverIndex)?.isOperator(".") != true
        else { return nil }

        // A trailing closure followed by `?? fallback`, where `??` is the operator that binds
        // last, so the fallback can't contain an operator like `==`, `&&` or a ternary.
        guard let closureStartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: mapIndex),
              tokens[closureStartIndex] == .startOfScope("{"),
              let closureEndIndex = endOfScope(at: closureStartIndex),
              let coalescingIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: closureEndIndex),
              tokens[coalescingIndex] == .operator("??", .infix),
              let fallbackStartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: coalescingIndex),
              let expressionRange = parseExpressionRange(startingAt: receiverIndex),
              expressionRange.upperBound >= fallbackStartIndex,
              !tokens[expressionRange].contains(where: \.isComment)
        else { return nil }

        let fallbackRange = fallbackStartIndex ... expressionRange.upperBound
        guard fallbackOperatorsBindTighterThanNilCoalescing(in: fallbackRange) else { return nil }

        // The closure is either `{ name in ... }` or uses `$0`
        var closureHeaderEndIndex = closureStartIndex
        var parameterName: String?
        if let arguments = parseClosureArguments(at: closureStartIndex) {
            let signature = tokens[closureStartIndex + 1 ..< arguments.inKeywordIndex]
                .filter { !$0.isSpaceOrCommentOrLinebreak }
            guard signature.count == 1,
                  case let .identifier(name) = signature[0],
                  name != "_"
            else { return nil }

            parameterName = name
            closureHeaderEndIndex = arguments.inKeywordIndex
        }

        guard isSingleExpression(in: closureHeaderEndIndex + 1 ..< closureEndIndex, allowing: .returnStatement),
              var bodyStartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: closureHeaderEndIndex),
              let bodyEndIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: closureEndIndex)
        else { return nil }

        var returnIndex: Int?
        if tokens[bodyStartIndex] == .keyword("return") {
            returnIndex = bodyStartIndex
            bodyStartIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: bodyStartIndex) ?? closureEndIndex
        }

        guard bodyStartIndex <= bodyEndIndex else { return nil }
        let bodyRange = bodyStartIndex ... bodyEndIndex
        let anonymousArgumentIndices = anonymousArgumentIndices(inClosureAt: closureStartIndex)

        // With `$0`, the unwrapped value is bound to the receiver's name. That would change
        // the meaning of any other reference to the receiver in the body.
        if parameterName == nil {
            guard anonymousArgumentIndices.allSatisfy({ tokens[$0] == .identifier("$0") }),
                  !bodyRange.contains(where: { isReference(to: receiverName, at: $0) })
            else { return nil }
        }

        return OptionalMapWithDefault(
            receiverIndex: receiverIndex,
            closureHeaderEndIndex: closureHeaderEndIndex,
            bindingName: parameterName ?? receiverName,
            anonymousArgumentIndices: anonymousArgumentIndices,
            returnIndex: returnIndex,
            bodyRange: bodyRange,
            closureEndIndex: closureEndIndex,
            fallbackRange: fallbackRange
        )
    }

    /// The indices of the `$0`, `$1`, etc. arguments of the closure starting at the given index,
    /// excluding the arguments of any nested closures.
    func anonymousArgumentIndices(inClosureAt startOfScopeIndex: Int) -> [Int] {
        guard let endOfScopeIndex = endOfScope(at: startOfScopeIndex) else { return [] }
        return (startOfScopeIndex + 1 ..< endOfScopeIndex).filter { index in
            guard case let .identifier(name) = tokens[index], name.hasPrefix("$"), Int(name.dropFirst()) != nil else {
                return false
            }
            return !indexIsWithinNestedClosure(index, startOfScopeIndex: startOfScopeIndex)
        }
    }

    /// Whether the token at the given index refers to a variable with the given name,
    /// rather than being a member like `.name` or an argument label like `name:`
    func isReference(to name: String, at index: Int) -> Bool {
        guard tokens[index] == .identifier(name),
              last(.nonSpaceOrCommentOrLinebreak, before: index)?.isOperator(".") != true
        else { return false }

        return !isLabel(at: index) || startOfScope(at: index).map { tokens[$0] } != .startOfScope("(")
    }

    /// Whether all of the infix operators at the root of the given fallback expression
    /// have a higher precedence than `??`, or are another `??`, which is right associative.
    func fallbackOperatorsBindTighterThanNilCoalescing(in range: ClosedRange<Int>) -> Bool {
        let allowedOperators: Set = [
            ".", "??", "+", "-", "*", "/", "%", "&+", "&-", "&*",
            "<<", ">>", "&", "|", "^", "...", "..<",
        ]

        return index(in: Range(range), where: { token in
            guard case let .operator(string, .infix) = token else { return false }
            return !allowedOperators.contains(string)
        }) == nil
    }

    /// Whether the expression is a whole statement in a position that gives an if expression
    /// an explicit type, like `let foo: Foo = ...`, `foo = ...`, or the return value of a function
    /// with an explicit return type. Without one, each branch of an if expression is type checked
    /// on its own, so a literal like `0`, `""`, `nil` or `.member` could get a different type
    /// than it had in the original expression.
    func hasContextualType(in expressionRange: ClosedRange<Int>) -> Bool {
        // The expression has to be the end of the statement
        if let nextIndex = index(of: .nonSpaceOrComment, after: expressionRange.upperBound),
           !tokens[nextIndex].isLinebreak,
           tokens[nextIndex] != .delimiter(";"),
           tokens[nextIndex] != .endOfScope("}")
        {
            return false
        }

        guard let previousIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: expressionRange.lowerBound) else {
            return false
        }

        switch tokens[previousIndex] {
        case .operator("=", .infix):
            return assignmentHasContextualType(assignmentIndex: previousIndex, expressionRange: expressionRange)

        case .keyword("return"):
            return returnsFromBodyWithExplicitReturnType(returnIndex: previousIndex)

        case .startOfScope("{"):
            // The single expression body of a function or computed property
            return isBodyWithExplicitReturnType(at: previousIndex)
                && index(of: .nonSpaceOrCommentOrLinebreak, after: expressionRange.upperBound) == endOfScope(at: previousIndex)

        default:
            return false
        }
    }

    /// Whether the expression after the `=` at the given index has the type of the
    /// property or variable it is assigned to.
    func assignmentHasContextualType(assignmentIndex: Int, expressionRange: ClosedRange<Int>) -> Bool {
        guard !isConditionalStatement(at: assignmentIndex) else { return false }

        // A property declaration like `let foo: Foo = ...`
        if let introducerIndex = index(of: .keyword, before: assignmentIndex, if: { ["let", "var"].contains($0.string) }),
           let property = parsePropertyDeclaration(atIntroducerIndex: introducerIndex),
           property.value?.assignmentIndex == assignmentIndex
        {
            guard property.value?.expressionRange.upperBound == expressionRange.upperBound,
                  property.body == nil,
                  let type = property.type
            else { return false }

            // An opaque type doesn't give the branches a single contextual type
            return !type.tokens.contains(.identifier("some"))
        }

        // An assignment statement like `foo = ...`, `self.foo = ...` or `foo[0] = ...`,
        // A discard pattern like `_` or `(foo, _)` leaves part of the value without a type.
        guard let assigneeEndIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: assignmentIndex),
              let assigneeRange = parseExpressionRange(endingAt: assigneeEndIndex),
              !tokens[assigneeRange].contains(.identifier("_"))
        else { return false }

        return isStartOfStatement(at: assigneeRange.lowerBound)
    }

    /// Whether the `return` at the given index returns from a function, subscript or computed property
    /// with an explicit return type, either directly or from within statements like `if`, `for` or `switch`,
    /// or from within an `#if` block.
    func returnsFromBodyWithExplicitReturnType(returnIndex: Int) -> Bool {
        var scopeIndex = startOfScope(at: returnIndex)
        while let index = scopeIndex,
              [.startOfScope("{"), .startOfScope(":"), .startOfScope("#if")].contains(tokens[index])
        {
            if tokens[index] == .startOfScope("{") {
                if isBodyWithExplicitReturnType(at: index) {
                    return true
                }

                // A closure, or any other declaration body like a function without a return type
                if isStartOfClosure(at: index) || isStartOfDeclarationBody(at: index) {
                    return false
                }
            }

            scopeIndex = startOfScope(at: index)
        }
        return false
    }

    /// Whether the scope at the given index is the body of a function, subscript or computed property
    /// with an explicit return type that isn't opaque.
    func isBodyWithExplicitReturnType(at startOfScopeIndex: Int) -> Bool {
        guard let keywordIndex = indexOfLastSignificantKeyword(
            at: startOfScopeIndex,
            excluding: ["throws", "rethrows", "where"]
        ) else { return false }

        let name: String?
        let returnType: TypeName?
        let bodyRange: ClosedRange<Int>?
        switch tokens[keywordIndex] {
        case .keyword("func"), .keyword("subscript"):
            let function = parseFunctionDeclaration(keywordIndex: keywordIndex)
            name = function?.name
            returnType = function?.returnType
            bodyRange = function?.bodyRange
        case .keyword("var"):
            let property = parsePropertyDeclaration(atIntroducerIndex: keywordIndex)
            name = property?.identifier
            returnType = property?.value == nil ? property?.type : nil
            bodyRange = property?.body?.scopeRange
        default:
            return false
        }

        guard let returnType,
              let bodyRange,
              getterScope(inBodyScope: bodyRange)?.lowerBound == startOfScopeIndex,
              !returnType.tokens.contains(.identifier("some"))
        else { return false }

        // In a result builder, an if expression would be a component of the result builder instead.
        // Result builder types conventionally have names ending in `Builder`, and the `body` of
        // a SwiftUI `View` or `ViewModifier` is implicitly a `@ViewBuilder`.
        if modifiersForDeclaration(at: keywordIndex, contains: { _, modifier in modifier.hasSuffix("Builder") }) {
            return false
        }
        if name == "body" {
            let enclosingType = parseEnclosingType(containing: keywordIndex)
            return !isViewType(enclosingType) && !isViewModifierType(enclosingType)
        }
        return true
    }

    /// Replaces `receiver.map { body } ?? fallback` with `if let receiver { body } else { fallback }`
    func convertToIfLetExpression(_ optionalMap: OptionalMapWithDefault) {
        let receiverName = tokens[optionalMap.receiverIndex].string
        let isMultiline = tokens[optionalMap.closureHeaderEndIndex ... optionalMap.closureEndIndex]
            .contains(where: \.isLinebreak)

        // Working backwards so the earlier indices stay valid.
        // `?? fallback` becomes `else { fallback }`.
        if isMultiline {
            let indent = currentIndentForLine(at: optionalMap.closureEndIndex)
            let linebreak = linebreakToken(for: optionalMap.closureEndIndex)
            insert([linebreak, .space(indent), .endOfScope("}")], at: optionalMap.fallbackRange.upperBound + 1)
            replaceTokens(
                in: optionalMap.closureEndIndex + 1 ..< optionalMap.fallbackRange.lowerBound,
                with: [.space(" "), .keyword("else"), .space(" "), .startOfScope("{"), linebreak, .space(indent + options.indent)]
            )
        } else {
            insert([.space(" "), .endOfScope("}")], at: optionalMap.fallbackRange.upperBound + 1)
            replaceTokens(
                in: optionalMap.closureEndIndex + 1 ..< optionalMap.fallbackRange.lowerBound,
                with: [.space(" "), .keyword("else"), .space(" "), .startOfScope("{"), .space(" ")]
            )
        }

        // The body keeps its formatting, with `$0` replaced by the bound name
        for index in optionalMap.anonymousArgumentIndices {
            replaceToken(at: index, with: .identifier(optionalMap.bindingName))
        }
        if let returnIndex = optionalMap.returnIndex {
            removeTokens(in: returnIndex ..< optionalMap.bodyRange.lowerBound)
        }

        // `receiver.map { name in` becomes `if let name = receiver {`
        var header: [Token] = [.keyword("if"), .space(" "), .keyword("let"), .space(" "), .identifier(optionalMap.bindingName)]
        if optionalMap.bindingName != receiverName {
            header += [.space(" "), .operator("=", .infix), .space(" "), .identifier(receiverName)]
        }
        header += [.space(" "), .startOfScope("{")]
        replaceTokens(in: optionalMap.receiverIndex ... optionalMap.closureHeaderEndIndex, with: header)
    }
}
