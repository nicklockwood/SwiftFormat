//
//  IfExpressions.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 7/31/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Convert ternary expressions to if expressions in functions and computed properties,
    /// and `optional.map { ... } ?? fallback` to if let expressions.
    static let ifExpressions = FormatRule(
        help: "Prefer if expressions over ternary operators in functions and computed properties, and over `Optional.map` with a `??` default value.",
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
            // We only apply this rule to functions, computed vars, subscripts, and inits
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
                guard formatter.canConvertToIfExpression(ternary) else { return }

                // Determine if the ternary itself was originally single-line
                let ternaryEnd = formatter.falseBranchEnd(of: ternary)
                let isSingleLine = !formatter.tokens[firstTokenIndex ... ternaryEnd]
                    .contains(where: \.isLinebreak)

                // If it's single-line and we're preserving, skip it
                if isSingleLine, formatter.options.singleLineTernary == .preserve {
                    return
                }

                // Convert the ternary to an if expression
                formatter.convertTernaryToIfExpression(
                    ternary: ternary,
                    firstTokenIndex: firstTokenIndex,
                    hasReturnKeyword: hasReturnKeyword,
                    isSingleLine: isSingleLine && formatter.options.singleLineTernary == .convert
                )
            } else if formatter.tokens[firstTokenIndex] == .keyword("if") {
                // The body is already an if expression. Look for ternaries inside its branches
                // and convert them, regardless of the single-line-ternary option.
                formatter.convertTernariesInIfExpressionBranches(ifKeywordIndex: firstTokenIndex)
            }
        }

        // Convert `optional.map { ... } ?? fallback` to an if let expression. As with ternaries,
        // this only applies where the if expression has an explicit type.
        formatter.forEach(.identifier("map")) { mapIndex, _ in
            guard let optionalMap = formatter.parseOptionalMapWithDefault(mapIndex: mapIndex),
                  formatter.hasContextualType(optionalMap)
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
        var conditionRange: ClosedRange<Int>
        /// The true branch, which may itself be a nested ternary
        var trueBranch: TernaryBranch
        /// The false branch, which may itself be a nested ternary
        var falseBranch: TernaryBranch
    }

    indirect enum TernaryBranch {
        case expression(ClosedRange<Int>)
        case nestedTernary(TernaryExpression)
    }

    /// Parses a ternary expression starting at the given index.
    /// Returns nil if the expression starting at `index` is not a ternary.
    func parseTernaryExpression(startingAt index: Int) -> TernaryExpression? {
        // Find the ternary ? operator for this expression.
        // We need to find the first infix ? that is at the same scope level.
        guard let questionMarkIndex = findTernaryOperator(after: index) else {
            return nil
        }

        let conditionRange = index ... (self.index(of: .nonSpaceOrCommentOrLinebreak, before: questionMarkIndex) ?? index)

        // Parse the true branch (between ? and :)
        guard let trueStart = self.index(of: .nonSpaceOrCommentOrLinebreak, after: questionMarkIndex),
              let colonIndex = findTernaryColon(after: questionMarkIndex)
        else {
            return nil
        }

        let trueEnd = self.index(of: .nonSpaceOrCommentOrLinebreak, before: colonIndex) ?? trueStart

        // Parse the false branch (after :)
        guard let falseStart = self.index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex) else {
            return nil
        }

        // Find the end of the false branch by finding the end of the overall expression
        guard let expressionRange = parseExpressionRange(startingAt: index) else {
            return nil
        }

        let falseEnd = expressionRange.upperBound

        // Check for nested ternaries in the true branch
        let trueBranch: TernaryBranch
        if let nestedTernary = parseTernaryExpression(startingAt: trueStart),
           nestedTernary.conditionRange.lowerBound >= trueStart,
           falseBranchEnd(of: nestedTernary) <= trueEnd
        {
            trueBranch = .nestedTernary(nestedTernary)
        } else {
            trueBranch = .expression(trueStart ... trueEnd)
        }

        // Check for nested ternaries in the false branch
        let falseBranch: TernaryBranch
        if let nestedTernary = parseTernaryExpression(startingAt: falseStart),
           nestedTernary.conditionRange.lowerBound >= falseStart,
           falseBranchEnd(of: nestedTernary) <= falseEnd
        {
            falseBranch = .nestedTernary(nestedTernary)
        } else {
            falseBranch = .expression(falseStart ... falseEnd)
        }

        return TernaryExpression(
            conditionRange: conditionRange,
            trueBranch: trueBranch,
            falseBranch: falseBranch
        )
    }

    /// Finds the last token index in the false branch of a ternary expression
    func falseBranchEnd(of ternary: TernaryExpression) -> Int {
        switch ternary.falseBranch {
        case let .expression(range):
            return range.upperBound
        case let .nestedTernary(nested):
            return falseBranchEnd(of: nested)
        }
    }

    /// Finds the infix `?` operator at the current scope level, starting search after `index`.
    func findTernaryOperator(after startIndex: Int) -> Int? {
        var scopeDepth = 0
        var i = startIndex

        while i < tokens.count {
            let token = tokens[i]
            switch token {
            case .startOfScope:
                scopeDepth += 1
            case .endOfScope:
                if scopeDepth == 0 {
                    return nil
                }
                scopeDepth -= 1
            case .operator("?", .infix) where scopeDepth == 0:
                return i
            default:
                break
            }
            i += 1
        }
        return nil
    }

    /// Finds the matching `:` for a ternary `?` operator.
    /// Handles nested ternaries by tracking `?`/`:` depth.
    func findTernaryColon(after questionIndex: Int) -> Int? {
        var ternaryDepth = 1
        var scopeDepth = 0
        var i = questionIndex + 1

        while i < tokens.count {
            let token = tokens[i]
            switch token {
            case .startOfScope:
                scopeDepth += 1
            case .endOfScope:
                if scopeDepth == 0 {
                    return nil
                }
                scopeDepth -= 1
            case .operator("?", .infix) where scopeDepth == 0:
                ternaryDepth += 1
            case .operator(":", .infix) where scopeDepth == 0:
                ternaryDepth -= 1
                if ternaryDepth == 0 {
                    return i
                }
            default:
                break
            }
            i += 1
        }
        return nil
    }

    /// Converts a parsed ternary expression to an if expression.
    func convertTernaryToIfExpression(
        ternary: TernaryExpression,
        firstTokenIndex: Int,
        hasReturnKeyword: Bool,
        isSingleLine: Bool
    ) {
        // Build the replacement tokens for the if expression
        var replacementTokens = [Token]()

        // The indent for the if expression itself is the indent of the line where the ternary starts
        let ifIndent = currentIndentForLine(at: firstTokenIndex)

        if isSingleLine {
            buildSingleLineIfExpression(from: ternary, into: &replacementTokens)
        } else {
            buildMultiLineIfExpression(from: ternary, into: &replacementTokens, indent: ifIndent)
        }

        // Determine the range to replace: from replaceStart to the end of the ternary expression
        let ternaryEnd = falseBranchEnd(of: ternary)
        var replaceStart = firstTokenIndex
        if hasReturnKeyword {
            // Also remove the `return` keyword and trailing space
            replaceStart = index(of: .keyword("return"), before: firstTokenIndex) ?? firstTokenIndex
        }

        // Replace the ternary expression with the if expression
        let rangeToReplace = replaceStart ... ternaryEnd
        replaceTokens(in: rangeToReplace, with: replacementTokens)
    }

    /// Builds tokens for a single-line if expression: `if condition { trueExpr } else { falseExpr }`
    func buildSingleLineIfExpression(from ternary: TernaryExpression, into tokens: inout [Token]) {
        tokens.append(.keyword("if"))
        tokens.append(.space(" "))

        // Condition
        appendTokens(in: ternary.conditionRange, to: &tokens)

        tokens.append(.space(" "))
        tokens.append(.startOfScope("{"))
        tokens.append(.space(" "))

        // True branch
        switch ternary.trueBranch {
        case let .expression(range):
            appendTokens(in: range, to: &tokens)
        case let .nestedTernary(nested):
            buildSingleLineIfExpression(from: nested, into: &tokens)
        }

        tokens.append(.space(" "))
        tokens.append(.endOfScope("}"))
        tokens.append(.space(" "))
        tokens.append(.keyword("else"))
        tokens.append(.space(" "))
        tokens.append(.startOfScope("{"))
        tokens.append(.space(" "))

        // False branch
        switch ternary.falseBranch {
        case let .expression(range):
            appendTokens(in: range, to: &tokens)
        case let .nestedTernary(nested):
            buildSingleLineIfExpression(from: nested, into: &tokens)
        }

        tokens.append(.space(" "))
        tokens.append(.endOfScope("}"))
    }

    /// Builds tokens for a multi-line if expression
    func buildMultiLineIfExpression(from ternary: TernaryExpression, into tokens: inout [Token], indent: String) {
        let bodyIndent = indent + options.indent
        let linebreak = Token.linebreak(options.linebreak, 0)

        tokens.append(.keyword("if"))
        tokens.append(.space(" "))

        // Condition
        appendTokens(in: ternary.conditionRange, to: &tokens)

        tokens.append(.space(" "))
        tokens.append(.startOfScope("{"))
        tokens.append(linebreak)
        tokens.append(.space(bodyIndent))

        // True branch
        switch ternary.trueBranch {
        case let .expression(range):
            appendTokens(in: range, to: &tokens)
        case let .nestedTernary(nested):
            buildMultiLineIfExpression(from: nested, into: &tokens, indent: bodyIndent)
        }

        tokens.append(linebreak)
        tokens.append(.space(indent))
        tokens.append(.endOfScope("}"))
        tokens.append(.space(" "))
        tokens.append(.keyword("else"))
        tokens.append(.space(" "))
        tokens.append(.startOfScope("{"))
        tokens.append(linebreak)
        tokens.append(.space(bodyIndent))

        // False branch
        switch ternary.falseBranch {
        case let .expression(range):
            appendTokens(in: range, to: &tokens)
        case let .nestedTernary(nested):
            buildMultiLineIfExpression(from: nested, into: &tokens, indent: bodyIndent)
        }

        tokens.append(linebreak)
        tokens.append(.space(indent))
        tokens.append(.endOfScope("}"))
    }

    /// Appends tokens from the given range (trimming surrounding whitespace) into the output array
    func appendTokens(in range: ClosedRange<Int>, to output: inout [Token]) {
        var start = range.lowerBound
        while start <= range.upperBound, tokens[start].isSpaceOrLinebreak {
            start += 1
        }
        var end = range.upperBound
        while end >= start, tokens[end].isSpaceOrLinebreak {
            end -= 1
        }
        guard start <= end else { return }
        output.append(contentsOf: tokens[start ... end])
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
        if conditionRangeContainsTrailingClosure(ternary.conditionRange) {
            return false
        }

        for branch in [ternary.trueBranch, ternary.falseBranch] {
            if case let .nestedTernary(nested) = branch, !canConvertToIfExpression(nested) {
                return false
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
                firstTokenIndex: firstTokenInBranch,
                hasReturnKeyword: false,
                isSingleLine: false
            )
        }
    }

    /// Checks whether the given range contains a trailing closure `{ ... }` at the root scope level.
    /// Skips over inner scopes like `(...)` and `[...]` so that `contains({ ... })` is not flagged.
    func conditionRangeContainsTrailingClosure(_ range: ClosedRange<Int>) -> Bool {
        var i = range.lowerBound
        while i <= range.upperBound {
            let token = tokens[i]
            switch token {
            case .startOfScope("{"):
                // A `{` at the root scope level in the condition is a trailing closure
                return true
            case .startOfScope:
                // Skip over inner scopes like (...) and [...]
                guard let endOfScope = endOfScope(at: i) else { return false }
                i = endOfScope + 1
            default:
                i += 1
            }
        }
        return false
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

        // A fallback that continues on the next line, like `?? 0` followed by `+ offset`,
        // would leave the closing brace of the `else` branch after the continued line.
        let fallbackRange = fallbackStartIndex ... expressionRange.upperBound
        guard fallbackOperatorsBindTighterThanNilCoalescing(in: fallbackRange),
              !tokens[fallbackRange].contains(where: \.isLinebreak)
        else { return nil }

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
    /// than it had as the right hand side of `??`.
    func hasContextualType(_ optionalMap: OptionalMapWithDefault) -> Bool {
        let expressionRange = optionalMap.expressionRange

        // The expression has to be the end of the statement
        if let nextIndex = index(of: .nonSpaceOrComment, after: expressionRange.upperBound),
           !tokens[nextIndex].isLinebreak,
           tokens[nextIndex] != .delimiter(";"),
           tokens[nextIndex] != .endOfScope("}")
        {
            return false
        }

        guard let previousIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: optionalMap.receiverIndex) else {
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
        // A property declaration like `let foo: Foo = ...`, which isn't a condition like `if let foo = ...`
        if let introducerIndex = index(of: .keyword, before: assignmentIndex, if: { ["let", "var"].contains($0.string) }),
           let property = parsePropertyDeclaration(atIntroducerIndex: introducerIndex),
           property.value?.assignmentIndex == assignmentIndex
        {
            guard property.value?.expressionRange.upperBound == expressionRange.upperBound,
                  property.body == nil,
                  !isConditionalStatement(at: introducerIndex),
                  let type = property.type
            else { return false }

            // An opaque type doesn't give the branches a single contextual type
            return !type.tokens.contains(.identifier("some"))
        }

        // An assignment statement like `foo = ...`, `self.foo = ...` or `foo[0] = ...`,
        // but not `_ = ...`, which discards the value without giving it a type
        guard let assigneeEndIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: assignmentIndex),
              tokens[assigneeEndIndex] != .identifier("_"),
              let assigneeRange = parseExpressionRange(endingAt: assigneeEndIndex)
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
