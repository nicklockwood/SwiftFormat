//
//  RedundantExtendedLifetime.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 2026-08-26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove redundant `withExtendedLifetime` calls and `_ = value` statements in test cases
    static let redundantExtendedLifetime = FormatRule(
        help: "Remove redundant `withExtendedLifetime` calls and `_ = value` statements in tests.",
        disabledByDefault: true
    ) { formatter in
        guard let testFramework = formatter.detectTestingFramework() else { return }

        formatter.forEachToken(where: { $0 == .identifier("withExtendedLifetime") || $0 == .identifier("_") }) { index, _ in
            guard let testCaseBodyRange = formatter.enclosingTestCaseBodyRange(at: index, for: testFramework),
                  let statement = formatter.parseExtendedLifetimeStatement(at: index),
                  formatter.isRedundantExtendedLifetimeStatement(statement, in: testCaseBodyRange)
            else { return }

            formatter.removeExtendedLifetimeStatement(statement)
        }
    } examples: {
        """
        ```diff
          import Testing

          struct MyFeatureTests {
              @Test
              func myFeature() {
                  let observer = Observer()
        -         defer { withExtendedLifetime(observer) {} }
                  observer.start()
                  #expect(observer.isRunning)
        -         withExtendedLifetime(observer) {}
        -         _ = observer
              }
          }
        ```
        """
    }
}

extension Formatter {
    /// A statement that extends the lifetime of a value,
    /// either `withExtendedLifetime(value) { ... }` or `_ = value`
    struct ExtendedLifetimeStatement {
        /// The full range of the statement, excluding the body of any trailing closure
        let range: ClosedRange<Int>
        /// The name of the variable whose lifetime is extended
        let identifier: String
        /// The body of the trailing closure, which takes the place of the statement, unless the closure is empty
        let closureBodyRange: ClosedRange<Int>?
        /// The indices where the closure body refers to the closure's own argument, like `value` or `$0`.
        /// These are renamed to `identifier` when the body takes the place of the statement.
        let closureArgumentReferences: [Int]
    }

    /// Parses the lifetime extension statement at the given index, if there is one
    func parseExtendedLifetimeStatement(at index: Int) -> ExtendedLifetimeStatement? {
        switch tokens[index] {
        case .identifier("withExtendedLifetime"):
            return parseExtendedLifetimeCall(at: index)
        case .identifier("_"):
            return parseDiscardedValueStatement(at: index)
        default:
            return nil
        }
    }

    /// Parses the `withExtendedLifetime(value) { ... }` statement at the given index, if there is one
    func parseExtendedLifetimeCall(at index: Int) -> ExtendedLifetimeStatement? {
        guard tokens[index] == .identifier("withExtendedLifetime"),
              // An inline statement can also be removed with its enclosing defer
              startOfLine(at: index, excludingIndent: true) == index || deferredScope(at: index) != nil,
              // The result of the call has to be unused, so the call can't be part of a larger expression
              isStartOfStatement(at: index),
              // A single variable argument, like `withExtendedLifetime(observer)`
              let startOfArguments = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              tokens[startOfArguments] == .startOfScope("("),
              let endOfArguments = endOfScope(at: startOfArguments),
              let identifierIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: startOfArguments),
              case let .identifier(identifier) = tokens[identifierIndex],
              self.index(of: .nonSpaceOrCommentOrLinebreak, after: identifierIndex) == endOfArguments,
              // Followed by a trailing closure whose body can take the place of the call
              let closureStartIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: endOfArguments),
              tokens[closureStartIndex] == .startOfScope("{"),
              let closureEndIndex = endOfScope(at: closureStartIndex),
              let closure = parseExtendedLifetimeClosure(at: closureStartIndex, valueName: identifier)
        else { return nil }

        // Nothing can follow the call, since the closure body takes its place
        if let tokenAfterCall = self.index(of: .nonSpaceOrCommentOrLinebreak, after: closureEndIndex),
           tokens[tokenAfterCall].isOperator || tokens[tokenAfterCall].isStartOfScope || tokens[tokenAfterCall].isDelimiter
        {
            return nil
        }

        return ExtendedLifetimeStatement(
            range: index ... closureEndIndex,
            identifier: identifier,
            closureBodyRange: closure.bodyRange,
            closureArgumentReferences: closure.argumentReferences
        )
    }

    /// Parses the `_ = value` statement at the given index, if there is one
    func parseDiscardedValueStatement(at index: Int) -> ExtendedLifetimeStatement? {
        guard tokens[index] == .identifier("_"),
              startOfLine(at: index, excludingIndent: true) == index || deferredScope(at: index) != nil,
              isStartOfStatement(at: index),
              let equalsIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              tokens[equalsIndex] == .operator("=", .infix),
              // A single variable is discarded, like `_ = observer`
              let identifierIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: equalsIndex),
              case let .identifier(identifier) = tokens[identifierIndex]
        else { return nil }

        // Nothing can follow the value, since the whole statement is removed
        if let tokenAfterValue = self.index(of: .nonSpaceOrCommentOrLinebreak, after: identifierIndex),
           tokens[tokenAfterValue].isOperator || tokens[tokenAfterValue].isStartOfScope || tokens[tokenAfterValue].isDelimiter
        {
            return nil
        }

        return ExtendedLifetimeStatement(
            range: index ... identifierIndex,
            identifier: identifier,
            closureBodyRange: nil,
            closureArgumentReferences: []
        )
    }

    /// The body of the given `withExtendedLifetime` closure, if the body can take the place of the call
    func parseExtendedLifetimeClosure(at closureStartIndex: Int, valueName: String)
        -> (bodyRange: ClosedRange<Int>?, argumentReferences: [Int])?
    {
        guard let closureEndIndex = endOfScope(at: closureStartIndex) else { return nil }

        // The closure can name the value it's passed, like `{ observer in ... }`.
        // Otherwise the body refers to the value using the `$0` shorthand.
        var startOfBody = closureStartIndex
        var closureValueName: String? = "$0"

        if let closureArguments = parseClosureArguments(at: closureStartIndex) {
            guard closureArguments.captureListRange == nil,
                  closureArguments.globalActorIndex == nil,
                  closureArguments.returnTypeRange == nil,
                  closureArguments.argumentIndices.count <= 1
            else { return nil }

            startOfBody = closureArguments.inKeywordIndex
            let argumentName = closureArguments.argumentIndices.first.map { tokens[$0].string }
            closureValueName = argumentName == "_" ? nil : argumentName
        }

        guard let firstBodyToken = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfBody),
              let lastBodyToken = index(of: .nonSpaceOrCommentOrLinebreak, before: closureEndIndex),
              firstBodyToken <= lastBodyToken
        else { return (bodyRange: nil, argumentReferences: []) }

        let bodyRange = firstBodyToken ... lastBodyToken

        // Once hoisted, a `return` would return from the enclosing function
        guard !bodyRange.contains(where: { tokens[$0] == .keyword("return") }) else { return nil }

        // A shorthand argument in a nested closure belongs to that closure instead
        let shorthandArguments = bodyRange.filter { index in
            tokens[index].isIdentifier
                && tokens[index].string.hasPrefix("$")
                && isInClosureScope(at: index, of: closureStartIndex)
        }

        guard shorthandArguments.allSatisfy({ tokens[$0] == .identifier("$0") }) else { return nil }

        var argumentReferences = [Int]()
        if closureValueName == "$0" {
            argumentReferences = shorthandArguments
        } else {
            // A closure with an argument clause can't use shorthand arguments
            guard shorthandArguments.isEmpty else { return nil }

            // `{ _ in ... }` discards the value, and `{ observer in ... }` already uses its name
            if let closureValueName, closureValueName != valueName {
                argumentReferences = indicesOfReferences(to: closureValueName, in: bodyRange)
            }
        }

        // Renaming the closure's argument isn't valid if the body declares either name itself
        if !argumentReferences.isEmpty {
            let namesToPreserve = [valueName, closureValueName].compactMap { $0 }
            guard !namesToPreserve.contains(where: { indexOfLocalDeclaration(of: $0, in: bodyRange) != nil }) else {
                return nil
            }
        }

        return (bodyRange: bodyRange, argumentReferences: argumentReferences)
    }

    /// Whether the given lifetime extension statement has no effect, so can be removed
    func isRedundantExtendedLifetimeStatement(_ statement: ExtendedLifetimeStatement, in testCaseBodyRange: ClosedRange<Int>) -> Bool {
        let deferred = deferredScope(at: statement.range.lowerBound)
        // A deferred statement normally executes at the end of the scope containing the defer,
        // unless its variable is declared in the defer itself.
        let localDeclaration = deferred.flatMap {
            indexOfLocalDeclaration(of: statement.identifier, in: $0.start ... statement.range.lowerBound)
        }
        let statementIndex = localDeclaration == nil ? (deferred?.keyword ?? statement.range.lowerBound) : statement.range.lowerBound
        guard let scopeIndex = startOfScope(at: statementIndex),
              let declarationIndex = indexOfLocalDeclaration(of: statement.identifier, in: scopeIndex ... statementIndex),
              startOfScope(at: declarationIndex) == scopeIndex
        else { return false }

        if deferred != nil, tokens[statement.range].contains(where: \.isComment) {
            return false
        }

        // Inline empty statements can only be removed along with the entire defer.
        if statement.closureBodyRange == nil,
           removableDeferRange(containing: statement) == nil,
           startOfLine(at: statement.range.lowerBound, excludingIndent: true) != statement.range.lowerBound ||
           index(of: .nonSpaceOrComment, in: (statement.range.upperBound + 1) ..< endOfLine(at: statement.range.upperBound)) != nil
        {
            return false
        }

        // References to the closure's own argument become references to the variable
        if !statement.closureArgumentReferences.isEmpty {
            return true
        }

        // If the variable isn't referenced anywhere else, the statement is suppressing an
        // "initialization of immutable value was never used" warning. Only the references
        // that survive the removal count, so not the ones in the statement itself.
        let referenceRange = localDeclaration.flatMap { _ in deferred.map { $0.start ... $0.end } } ?? testCaseBodyRange
        return indicesOfReferences(to: statement.identifier, in: referenceRange).contains(where: { index in
            (!statement.range.contains(index) || statement.closureBodyRange?.contains(index) == true)
                && isReadReference(at: index)
        })
    }

    /// Removes the given lifetime extension statement, but keeps the body of any trailing closure
    func removeExtendedLifetimeStatement(_ statement: ExtendedLifetimeStatement) {
        // Renaming the closure's argument doesn't change any indices, so this is safe to do first
        for referenceIndex in statement.closureArgumentReferences {
            replaceToken(at: referenceIndex, with: .identifier(statement.identifier))
        }

        if let closureBodyRange = statement.closureBodyRange {
            // The `indent` rule updates the indentation of the hoisted body.
            replaceTokens(in: statement.range, with: Array(tokens[closureBodyRange]))
        } else if let deferRange = removableDeferRange(containing: statement) {
            removeTokens(in: startOfLinesToRemove(at: deferRange.lowerBound) ... endOfLine(at: deferRange.upperBound))
        } else {
            removeTokens(in: startOfLinesToRemove(at: statement.range.lowerBound) ... endOfLine(at: statement.range.upperBound))
        }
    }

    /// The immediately enclosing defer, if the statement is directly in its body
    func deferredScope(at index: Int) -> (keyword: Int, start: Int, end: Int)? {
        guard let start = startOfScope(at: index),
              tokens[start] == .startOfScope("{"),
              let keyword = self.index(of: .nonSpaceOrCommentOrLinebreak, before: start),
              tokens[keyword] == .keyword("defer"),
              let end = endOfScope(at: start)
        else { return nil }
        return (keyword, start, end)
    }

    /// An otherwise empty defer can be removed with its lifetime statement.
    func removableDeferRange(containing statement: ExtendedLifetimeStatement) -> ClosedRange<Int>? {
        guard let deferred = deferredScope(at: statement.range.lowerBound),
              startOfLine(at: deferred.keyword, excludingIndent: true) == deferred.keyword,
              index(of: .nonSpaceOrCommentOrLinebreak, after: deferred.start) == statement.range.lowerBound,
              index(of: .nonSpaceOrCommentOrLinebreak, after: statement.range.upperBound) == deferred.end,
              !tokens[deferred.keyword ... deferred.end].contains(where: \.isComment),
              index(of: .nonSpace, in: (deferred.end + 1) ..< endOfLine(at: deferred.end)) == nil
        else { return nil }
        return deferred.keyword ... deferred.end
    }

    /// The start of the line range to remove when removing the statement at the given index,
    /// including any comments that describe the statement
    func startOfLinesToRemove(at index: Int) -> Int {
        let startOfStatement = startOfLine(at: index)
        var startIndex = startOfStatement

        // Comments on their own line above the statement describe the statement, so are removed with it
        while startIndex > 0 {
            let previousLine = startOfLine(at: startIndex - 1) ..< startIndex
            guard self.index(of: .nonSpaceOrCommentOrLinebreak, in: previousLine) == nil,
                  tokens[previousLine].contains(where: \.isComment)
            else { break }

            startIndex = previousLine.lowerBound
        }

        // Without the comments, the blank line that separated them from the code above is redundant
        if startIndex != startOfStatement, startIndex > 0 {
            let previousLine = startOfLine(at: startIndex - 1) ..< startIndex
            if self.index(of: .nonSpaceOrLinebreak, in: previousLine) == nil {
                startIndex = previousLine.lowerBound
            }
        }

        return startIndex
    }

    /// The body range of the test case function containing the given index, if there is one
    func enclosingTestCaseBodyRange(at index: Int, for testFramework: TestingFramework) -> ClosedRange<Int>? {
        var scopeIndex = startOfScope(at: index)

        while let startOfScopeIndex = scopeIndex {
            if tokens[startOfScopeIndex] == .startOfScope("{"),
               let keywordIndex = indexOfLastSignificantKeyword(at: startOfScopeIndex, excluding: ["throws", "rethrows"]),
               tokens[keywordIndex] == .keyword("func"),
               let functionDecl = parseFunctionDeclaration(keywordIndex: keywordIndex),
               functionDecl.bodyRange?.lowerBound == startOfScopeIndex
            {
                guard isTestCase(at: keywordIndex, in: functionDecl, for: testFramework) else { return nil }
                return functionDecl.bodyRange
            }

            scopeIndex = startOfScope(at: startOfScopeIndex)
        }

        return nil
    }

    /// Whether the token at the given index is in the given closure itself,
    /// rather than in a closure nested inside it
    func isInClosureScope(at index: Int, of closureStartIndex: Int) -> Bool {
        var scopeIndex = startOfScope(at: index)

        while let currentScopeIndex = scopeIndex, currentScopeIndex != closureStartIndex {
            if isStartOfClosure(at: currentScopeIndex) {
                return false
            }
            scopeIndex = startOfScope(at: currentScopeIndex)
        }

        return scopeIndex == closureStartIndex
    }

    /// The index of the `let` or `var` keyword that declares the given variable, searching backwards through the given range
    func indexOfLocalDeclaration(of name: String, in range: ClosedRange<Int>) -> Int? {
        range.last(where: { index in
            guard tokens[index] == .keyword("let") || tokens[index] == .keyword("var"),
                  let nameIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index)
            else { return false }

            return tokens[nameIndex] == .identifier(name)
        })
    }

    /// The indices where the given variable is referenced within the given range,
    /// excluding its own declaration, member names, and argument labels
    func indicesOfReferences(to name: String, in range: ClosedRange<Int>) -> [Int] {
        range.filter { index in
            guard tokens[index] == .identifier(name),
                  let previousIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index)
            else { return false }

            // Not a declaration like `let name`, or a member name like `foo.name`
            if [.keyword("let"), .keyword("var"), .keyword("func")].contains(tokens[previousIndex]) {
                return false
            }
            if tokens[previousIndex].isOperator(".") {
                return false
            }

            // Not an argument label like `Foo(name: value)`
            if next(.nonSpaceOrCommentOrLinebreak, after: index) == .delimiter(":") {
                return false
            }

            return true
        }
    }

    /// Whether the identifier at the given index is read, not only written to
    func isReadReference(at index: Int) -> Bool {
        guard tokens[index].isIdentifier else { return false }
        return next(.nonSpaceOrCommentOrLinebreak, after: index) != .operator("=", .infix)
    }
}
