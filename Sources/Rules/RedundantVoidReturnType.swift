//
//  RedundantVoidReturnType.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 1/3/17.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove redundant void return values for function and closure declarations
    static let redundantVoidReturnType = FormatRule(
        help: "Remove explicit `Void` return type.",
        options: ["closure-void"]
    ) { formatter in
        formatter.forEach(.operator("->", .infix)) { i, _ in
            guard let startIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: i),
                  let endIndex = formatter.endOfVoidType(at: startIndex)
            else {
                return
            }

            // If this is the explicit return type of a closure, it should
            // be safe to remove unless the closure would then return `Void?`
            if formatter.options.closureVoidReturn == .remove,
               let inIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex),
               formatter.tokens[inIndex] == .keyword("in")
            {
                if let endOfClosure = formatter.endOfScope(at: inIndex),
                   formatter.isPossibleOptionalVoidExpression(in: inIndex + 1 ..< endOfClosure)
                {
                    return
                }
                formatter.removeTokens(in: i ..< formatter.index(of: .nonSpace, after: endIndex)!)
                return
            }

            guard let nextToken = formatter.next(.nonSpaceOrCommentOrLinebreak, after: endIndex) else { return }

            // Ensure that `-> ()` isn't actually a closure, like `-> () -> Void`.
            guard !formatter.isStartOfClosureType(at: startIndex) else {
                return
            }

            let isInProtocol = nextToken == .endOfScope("}") || (nextToken.isKeywordOrAttribute && nextToken != .keyword("in"))

            // After a `Void` we could see the start of a function's body, or if the function is inside a protocol declaration
            // we can find a keyword related to other declarations or the end scope of the protocol definition.
            guard nextToken == .startOfScope("{") || isInProtocol,
                  let prevIndex = formatter.index(of: .endOfScope(")"), before: i),
                  let parenIndex = formatter.index(of: .startOfScope("("), before: prevIndex),
                  let startToken = formatter.last(.nonSpaceOrCommentOrLinebreak, before: parenIndex),
                  startToken.isIdentifier || [.startOfScope("{"), .endOfScope("]")].contains(startToken)
            else {
                return
            }

            let startRemoveIndex: Int
            if isInProtocol, formatter.token(at: i - 1)?.isSpace == true {
                startRemoveIndex = i - 1
            } else {
                startRemoveIndex = i
            }
            formatter.removeTokens(in: startRemoveIndex ..< formatter.index(of: .nonSpace, after: endIndex)!)
        }
    } examples: {
        """
        ```diff
        - func foo() -> Void {
            // returns nothing
          }

        + func foo() {
            // returns nothing
          }
        ```
        """
    }
}

extension Formatter {
    /// Whether the closure or branch body in the given range is a single expression that uses
    /// optional chaining or `try?`, like `self?.foo = bar`. The type of these is `Void?` when the
    /// value is otherwise `Void`. The upper bound is the token that ends the body, like a closing `}`.
    func isPossibleOptionalVoidExpression(in range: Range<Int>) -> Bool {
        guard let startIndex = index(of: .nonSpaceOrCommentOrLinebreak, in: range) else { return false }

        let branches: [ConditionalBranch]
        if tokens[startIndex] == .startOfScope("#if") {
            branches = conditionalCompilationBranches(at: startIndex)?.map { ($0.startOfBranch, $0.endOfBranch) } ?? []
        } else if [.keyword("if"), .keyword("switch")].contains(tokens[startIndex]) {
            branches = conditionalBranches(at: startIndex) ?? []
            // An `if` without an `else` is a statement, so it has no type
            guard conditionalBranchesAreExhaustive(conditionKeywordIndex: startIndex, branches: branches) else { return false }
        } else {
            return isOptionalChainOrOptionalTry(in: startIndex ..< range.upperBound)
        }

        return branches.last.map { indexAfterOptionalSemicolon(after: $0.endOfBranch) == range.upperBound } == true
            && branches.contains { isPossibleOptionalVoidExpression(in: $0.startOfBranch + 1 ..< $0.endOfBranch) }
    }

    /// Whether the range is a single expression or assignment that uses optional chaining or `try?`
    func isOptionalChainOrOptionalTry(in range: Range<Int>) -> Bool {
        guard let expression = parseExpressionRange(startingAt: range.lowerBound) else { return false }

        // The value being assigned doesn't affect the type of the assignment
        var endIndex = expression.upperBound
        if let equalsIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex),
           tokens[equalsIndex] == .operator("=", .infix),
           let valueIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: equalsIndex),
           let value = parseExpressionRange(startingAt: valueIndex, allowConditionalExpressions: true)
        {
            endIndex = value.upperBound
        }
        guard indexAfterOptionalSemicolon(after: endIndex) == range.upperBound else { return false }

        var i = expression.lowerBound
        while i <= expression.upperBound {
            if tokens[i] == .operator("?", .postfix) {
                return true
            }
            if tokens[i].isStartOfScope, let endOfScope = endOfScope(at: i) {
                // The parentheses in `(self?.foo = bar)` don't change the type
                if i == expression.lowerBound, tokens[i] == .startOfScope("("),
                   isOptionalChainOrOptionalTry(in: i + 1 ..< endOfScope)
                {
                    return true
                }
                i = endOfScope
            }
            i += 1
        }
        return false
    }

    /// The index of the next token after the given index, ignoring any semicolon
    func indexAfterOptionalSemicolon(after index: Int) -> Int? {
        guard let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index) else { return nil }
        return tokens[nextIndex] == .delimiter(";") ? self.index(of: .nonSpaceOrCommentOrLinebreak, after: nextIndex) : nextIndex
    }
}
