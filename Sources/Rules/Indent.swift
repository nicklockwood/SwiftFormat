//
//  Indent.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 8/22/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Indent code according to standard scope indenting rules.
    /// The type (tab or space) and level (2 spaces, 4 spaces, etc.) of the
    /// indenting can be configured with the `options` parameter of the formatter.
    static let indent = FormatRule(
        help: "Indent code in accordance with the scope level.",
        orderAfter: [.trailingSpace, .wrap, .wrapArguments],
        options: ["indent", "tab-width", "smart-tabs", "indent-case", "ifdef", "xcode-indentation", "indent-strings", "indent-blank-lines"],
        sharedOptions: ["allman", "wrap-ternary", "trim-whitespace"]
    ) { formatter in
        var scopeStack: [Token] = []
        var scopeStartLineIndexes: [Int] = []
        var lastNonSpaceOrLinebreakIndex = -1
        var lastNonSpaceIndex = -1
        var indentStack = [""]
        var stringBodyIndentStack = [""]
        var indentCounts = [1]
        var linewrapStack = [false]
        var lineIndex = 0
        var preserveIfdefDepth = 0
        // In .noIndent mode, tracks the indent applied to each open #if so that
        // the matching #else/#elseif/#endif can be aligned to the same level
        var noIndentIfdefIndents: [String] = []

        @discardableResult
        func applyIndent(_ indent: String, at index: Int) -> Int {
            if formatter.options.ifdefIndent == .preserve, preserveIfdefDepth > 0 {
                return 0
            }
            return formatter.insertSpaceIfEnabled(indent, at: index)
        }

        func isIfdefDirective(_ token: Token) -> Bool {
            [.startOfScope("#if"), .keyword("#else"), .keyword("#elseif"), .endOfScope("#endif")].contains(token)
        }

        func startsWithIfdefDirective(lineContaining index: Int) -> Bool {
            isIfdefDirective(formatter.tokens[formatter.startOfLine(at: index, excludingIndent: true)])
        }

        // In .noIndent mode, conditional compilation directives are transparent
        // to indent computation: code is indented as if the directives were absent.
        // Returns the last code token index at or before `index`, looking back past
        // any lines that consist of a conditional compilation directive.
        func lastNonIfdefIndex(from index: Int) -> Int {
            var index = index
            while index > -1, startsWithIfdefDirective(lineContaining: index) {
                guard let prev = formatter.index(
                    of: .nonSpaceOrCommentOrLinebreak,
                    before: formatter.startOfLine(at: index)
                ) else {
                    return -1
                }
                index = prev
            }
            return index
        }

        // Returns the next code token index at or after `index`, skipping past
        // conditional compilation directive lines (used in .noIndent mode)
        func nextNonIfdefIndex(from index: Int?) -> Int? {
            var index = index
            while let i = index, isIfdefDirective(formatter.tokens[i]) {
                index = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: formatter.endOfLine(at: i))
            }
            return index
        }

        if formatter.options.fragment,
           let firstIndex = formatter.index(of: .nonSpaceOrLinebreak, after: -1),
           let indentToken = formatter.token(at: firstIndex - 1), case let .space(string) = indentToken
        {
            indentStack[0] = string
        }
        formatter.forEachToken(onlyWhereEnabled: false) { i, token in
            func popScope() {
                if linewrapStack.last == true {
                    indentStack.removeLast()
                    stringBodyIndentStack.removeLast()
                }
                indentStack.removeLast()
                stringBodyIndentStack.removeLast()
                indentCounts.removeLast()
                linewrapStack.removeLast()
                scopeStartLineIndexes.removeLast()
                scopeStack.removeLast()
            }

            var i = i
            switch token {
            case let .startOfScope(string):
                switch string {
                case ":" where scopeStack.last == .endOfScope("case"):
                    popScope()
                case "{" where !formatter.isStartOfClosure(at: i) && linewrapStack.last == true:
                    indentStack.removeLast()
                    linewrapStack[linewrapStack.count - 1] = false
                default:
                    break
                }
                // Handle start of scope
                scopeStack.append(token)
                var indentCount: Int
                if lineIndex > scopeStartLineIndexes.last ?? -1 {
                    indentCount = 1
                } else if token.isMultilineStringDelimiter, let endIndex = formatter.endOfScope(at: i),
                          let closingIndex = formatter.index(of: .endOfScope(")"), after: endIndex),
                          formatter.next(.linebreak, in: endIndex + 1 ..< closingIndex) != nil
                {
                    indentCount = 1
                } else if scopeStack.count > 1, scopeStack[scopeStack.count - 2] == .startOfScope(":") {
                    indentCount = 1
                } else {
                    indentCount = indentCounts.last! + 1
                }
                var indent = indentStack[indentStack.count - indentCount]
                if indentCount > 1, formatter.options.indentCase,
                   scopeStack.count > 1, scopeStack[scopeStack.count - 2] == .endOfScope("case"),
                   !formatter.isInIfdef(at: i, scopeStack: scopeStack)
                {
                    // Scope opened on the same line as `case`, so align with the indented case
                    indent += formatter.options.indent
                }

                switch string {
                case "/*":
                    if scopeStack.count < 2 || scopeStack[scopeStack.count - 2] != .startOfScope("/*") {
                        // Comments only indent one space
                        indent += " "
                    }
                case ":":
                    indent += formatter.options.indent
                    if formatter.options.indentCase,
                       scopeStack.count < 2 || scopeStack[scopeStack.count - 2] != .startOfScope("#if")
                       || !formatter.isInIfdef(at: i, scopeStack: scopeStack)
                    {
                        indent += formatter.options.indent
                    }
                case "#if":
                    if let lineIndex = formatter.index(of: .linebreak, after: i),
                       let nextKeyword = formatter.next(.nonSpaceOrCommentOrLinebreak, after: lineIndex), [
                           .endOfScope("case"), .endOfScope("default"), .keyword("@unknown"),
                       ].contains(nextKeyword)
                    {
                        indent = indentStack[indentStack.count - indentCount - 1]
                        if formatter.options.indentCase {
                            indent += formatter.options.indent
                        }
                    }
                    switch formatter.options.ifdefIndent {
                    case .indent:
                        i += applyIndent(indent, at: formatter.startOfLine(at: i))
                        indent += formatter.options.indent
                    case .noIndent:
                        i += applyIndent(indent, at: formatter.startOfLine(at: i))
                    case .preserve:
                        indent = formatter.currentIndentForLine(at: i)
                    case .outdent:
                        i += applyIndent("", at: formatter.startOfLine(at: i))
                    }
                    if formatter.options.ifdefIndent == .preserve {
                        preserveIfdefDepth += 1
                    }
                case "{" where formatter.isFirstStackedClosureArgument(at: i):
                    guard var prevIndex = formatter.index(of: .nonSpace, before: i) else {
                        assertionFailure()
                        break
                    }
                    if formatter.tokens[prevIndex] == .delimiter(":") {
                        guard formatter.token(at: prevIndex - 1)?.isIdentifier == true,
                              let parenIndex = formatter.index(of: .nonSpace, before: prevIndex - 1, if: {
                                  $0 == .startOfScope("(")
                              })
                        else {
                            let stringIndent = formatter.stringBodyIndent(at: i)
                            stringBodyIndentStack[stringBodyIndentStack.count - 1] = stringIndent
                            indent += stringIndent + formatter.options.indent
                            break
                        }
                        prevIndex = parenIndex
                    }
                    let startIndex = formatter.startOfLine(at: i)
                    indent = formatter.spaceEquivalentToTokens(from: startIndex, upTo: prevIndex + 1)
                    indentStack[indentStack.count - 1] = indent
                    indent += formatter.options.indent
                    indentCount -= 1
                case "{" where formatter.isStartOfClosure(at: i):
                    // When a trailing closure starts on the same line as the end of a multi-line
                    // method call the trailing closure body should be double-indented
                    if let prevIndex = formatter.index(of: .nonSpaceOrComment, before: i),
                       formatter.tokens[prevIndex] == .endOfScope(")"),
                       case let prevIndent = formatter.currentIndentForLine(at: prevIndex),
                       prevIndent == indent + formatter.options.indent
                    {
                        if linewrapStack.last == false {
                            linewrapStack[linewrapStack.count - 1] = true
                            indentStack.append(prevIndent)
                            stringBodyIndentStack.append("")
                        }
                        indent = prevIndent
                    }
                    if !formatter.options.xcodeIndentation,
                       let conditionIndent = formatter.indentForScopeInMultilineCondition(at: i)
                    {
                        indent = conditionIndent
                    }
                    let stringIndent = formatter.stringBodyIndent(at: i)
                    stringBodyIndentStack[stringBodyIndentStack.count - 1] = stringIndent
                    indent += stringIndent + formatter.options.indent
                case _ where token.isMultilineStringDelimiter:
                    // A string that starts inside an interpolation sits in the body of the outer
                    // string. Its lines keep that body indent, like its closing delimiter does.
                    indent += stringBodyIndentStack[stringBodyIndentStack.count - indentCount]
                case _ where token.isStringDelimiter, "//":
                    break
                case "[", "(":
                    guard let linebreakIndex = formatter.index(of: .linebreak, after: i),
                          let nextIndex = formatter.index(of: .nonSpace, after: i),
                          nextIndex != linebreakIndex
                    else {
                        fallthrough
                    }
                    if formatter.last(.nonSpaceOrComment, before: linebreakIndex) != .delimiter(","),
                       formatter.next(.nonSpaceOrComment, after: linebreakIndex) != .delimiter(",")
                    {
                        fallthrough
                    }
                    let start = formatter.startOfLine(at: i)
                    // Align indent with previous value
                    let lastIndentCount = indentCounts.last ?? 0
                    if indentCount > lastIndentCount {
                        indentCount = lastIndentCount
                        indentCounts[indentCounts.count - 1] = 1
                    }
                    indent = formatter.spaceEquivalentToTokens(from: start, upTo: nextIndex)
                default:
                    if token == .startOfScope("("), !formatter.options.xcodeIndentation,
                       let conditionIndent = formatter.indentForScopeInMultilineCondition(at: i)
                    {
                        indent = conditionIndent
                    }
                    let stringIndent = formatter.stringBodyIndent(at: i)
                    stringBodyIndentStack[stringBodyIndentStack.count - 1] = stringIndent
                    indent += stringIndent + formatter.options.indent
                }
                indentStack.append(indent)
                stringBodyIndentStack.append("")
                indentCounts.append(indentCount)
                scopeStartLineIndexes.append(lineIndex)
                linewrapStack.append(false)
                if string == "#if", formatter.options.ifdefIndent == .noIndent {
                    // Remember the indent applied to this #if so the matching
                    // #else/#elseif/#endif can be aligned to the same level
                    noIndentIfdefIndents.append(indent)
                    // Inherit the enclosing scope's linewrap state so that content
                    // inside the ifdef is indented as if the directive were absent
                    // (e.g. a method chain wrapped in #if stays at the chain level)
                    if linewrapStack.count > 1, linewrapStack[linewrapStack.count - 2] {
                        linewrapStack[linewrapStack.count - 1] = true
                        indentStack.append(indent)
                        stringBodyIndentStack.append("")
                    }
                }
            case .space:
                if i == 0, !formatter.options.fragment,
                   formatter.token(at: i + 1)?.isLinebreak != true
                {
                    formatter.removeToken(at: i)
                }
            case .error("}"), .error("]"), .error(")"), .error(">"):
                // Handled over-terminated fragment
                if let prevToken = formatter.token(at: i - 1) {
                    if case let .space(string) = prevToken {
                        let prevButOneToken = formatter.token(at: i - 2)
                        if prevButOneToken == nil || prevButOneToken!.isLinebreak {
                            indentStack[0] = string
                        }
                    } else if prevToken.isLinebreak {
                        indentStack[0] = ""
                    }
                }
                return
            case .keyword("#else"), .keyword("#elseif"):
                var indent = indentStack[indentStack.count - 2]
                if scopeStack.last == .startOfScope(":") {
                    indent = indentStack[indentStack.count - 4]
                    if formatter.options.indentCase {
                        indent += formatter.options.indent
                    }
                }
                let start = formatter.startOfLine(at: i)
                switch formatter.options.ifdefIndent {
                case .indent:
                    i += applyIndent(indent, at: start)
                case .noIndent:
                    // Align with the indent applied to the matching #if,
                    // or the current scope level for unmatched directives
                    i += applyIndent(noIndentIfdefIndents.last ?? indentStack.last ?? indent, at: start)
                case .outdent:
                    i += applyIndent("", at: start)
                case .preserve:
                    break
                }
            case .keyword("@unknown") where scopeStack.last != .startOfScope("#if"):
                var indent = indentStack[indentStack.count - 2]
                if formatter.options.indentCase {
                    indent += formatter.options.indent
                }
                let start = formatter.startOfLine(at: i)
                let stringIndent = stringBodyIndentStack.last!
                i += applyIndent(stringIndent + indent, at: start)
            case .keyword("in") where scopeStack.last == .startOfScope("{"):
                if let startIndex = formatter.index(of: .startOfScope("{"), before: i),
                   formatter.index(of: .keyword("for"), in: startIndex + 1 ..< i) == nil,
                   let paramsIndex = formatter.index(of: .startOfScope, in: startIndex + 1 ..< i),
                   !formatter.tokens[startIndex + 1 ..< paramsIndex].contains(where: \.isLinebreak), formatter.tokens[paramsIndex + 1 ..< i].contains(where: \.isLinebreak)
                {
                    indentStack[indentStack.count - 1] += formatter.options.indent
                }
            case .operator("=", .infix):
                // If/switch expressions on their own line following an `=` assignment should always be indented
                guard let nextKeyword = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: i),
                      ["if", "switch"].contains(formatter.tokens[nextKeyword].string),
                      !formatter.onSameLine(i, nextKeyword)
                else { fallthrough }

                let indent = (indentStack.last ?? "") + formatter.options.indent
                indentStack.append(indent)
                stringBodyIndentStack.append("")
                indentCounts.append(1)
                scopeStartLineIndexes.append(lineIndex)
                linewrapStack.append(false)
                scopeStack.append(.operator("=", .infix))
                scopeStartLineIndexes.append(lineIndex)
            default:
                // If this is the final `endOfScope` in a conditional assignment,
                // we have to end the scope introduced by that assignment operator.
                defer {
                    if token == .endOfScope("}"),
                       scopeStack.last == .operator("=", .infix),
                       let startOfScope = formatter.startOfScope(at: i)
                    {
                        // Find the `=` before this start of scope, which isn't itself part of the conditional statement
                        var previousAssignmentIndex = formatter.index(of: .operator("=", .infix), before: startOfScope)
                        while let currentPreviousAssignmentIndex = previousAssignmentIndex,
                              formatter.isConditionalStatement(at: currentPreviousAssignmentIndex),
                              let nextPreviousAssignmentIndex = formatter.index(of: .operator("=", .infix),
                                                                                before: currentPreviousAssignmentIndex)
                        {
                            previousAssignmentIndex = nextPreviousAssignmentIndex
                        }

                        // Parse the conditional branches following the `=` assignment operator
                        if let previousAssignmentIndex,
                           let nextTokenAfterAssignment = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: previousAssignmentIndex),
                           let conditionalBranches = formatter.conditionalBranches(at: nextTokenAfterAssignment),
                           // If this is the very end of the conditional assignment following the `=`,
                           // then we can end the scope.
                           conditionalBranches.last?.endOfBranch == i
                        {
                            popScope()
                        }
                    }
                }

                // Handle end of scope
                if let scope = scopeStack.last, token.isEndOfScope(scope) {
                    let indentCount = indentCounts.last! - 1
                    popScope()
                    guard !token.isLinebreak, lineIndex > scopeStartLineIndexes.last ?? -1 else {
                        break
                    }

                    // If indentCount > 0, drop back to previous indent level
                    if indentCount > 0 {
                        indentStack.removeLast(indentCount)
                        stringBodyIndentStack.removeLast(indentCount)
                        for _ in 0 ..< indentCount {
                            indentStack.append(indentStack.last ?? "")
                            stringBodyIndentStack.append(stringBodyIndentStack.last ?? "")
                        }
                        if formatter.options.indentCase, scopeStack.last == .endOfScope("case"),
                           !formatter.isInIfdef(at: i, scopeStack: scopeStack)
                        {
                            indentStack[indentStack.count - 1] += formatter.options.indent
                        }
                    }

                    // If this is a multi-line method call followed by a trailing closure,
                    // indent the trailing closure by the same amount as the function call.
                    if token == .endOfScope(")"),
                       let nextTokenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: i),
                       formatter.isTrailingClosureOnLineAfterMultilineMethodCall(at: nextTokenIndex),
                       let functionCallStartOfScope = formatter.startOfScope(at: i)
                    {
                        let indent = formatter.currentIndentForLine(at: functionCallStartOfScope)
                        indentStack.append(indent)
                        stringBodyIndentStack.append("")
                        indentCounts.append(indentCount)
                        scopeStartLineIndexes.append(lineIndex)
                        linewrapStack.append(false)
                        scopeStack.append(.startOfScope("{"))
                    }

                    // When we find the end of the trailing closure with extra indentation, pop the extra indentation scope.
                    if token == .endOfScope("}"),
                       let startOfScope = formatter.startOfScope(at: i),
                       formatter.isTrailingClosureOnLineAfterMultilineMethodCall(at: startOfScope)
                    {
                        popScope()
                    }

                    // Don't reduce indent if line doesn't start with end of scope
                    let start = formatter.startOfLine(at: i)
                    guard let firstIndex = formatter.index(of: .nonSpaceOrComment, after: start - 1) else {
                        break
                    }
                    if firstIndex != i {
                        break
                    }

                    if token == .endOfScope("#endif"), formatter.options.ifdefIndent == .outdent {
                        i += applyIndent("", at: start)
                    } else if token == .endOfScope("#endif"), formatter.options.ifdefIndent == .noIndent,
                              let ifdefIndent = noIndentIfdefIndents.last
                    {
                        // Align with the indent applied to the matching #if
                        i += applyIndent(ifdefIndent, at: start)
                    } else {
                        var indent = indentStack.last ?? ""
                        if token == .endOfScope("}") || token == .endOfScope(")"),
                           !formatter.options.xcodeIndentation,
                           let closureStartIndex = formatter.startOfScope(at: i),
                           let conditionIndent = formatter.indentForScopeInMultilineCondition(
                               at: closureStartIndex
                           )
                        {
                            indent = conditionIndent
                        } else if token.isSwitchCaseOrDefault,
                                  formatter.options.indentCase, !formatter.isInIfdef(at: i, scopeStack: scopeStack)
                        {
                            indent += formatter.options.indent
                        }
                        let stringIndent = stringBodyIndentStack.last!
                        i += applyIndent(stringIndent + indent, at: start)
                    }
                } else if token == .endOfScope("#endif"), indentStack.count > 1 {
                    var indent = indentStack[indentStack.count - 2]
                    if scopeStack.last == .startOfScope(":"), indentStack.count > 1 {
                        indent = indentStack[indentStack.count - 4]
                        if formatter.options.indentCase {
                            indent += formatter.options.indent
                        }
                        popScope()
                    }
                    switch formatter.options.ifdefIndent {
                    case .indent:
                        i += applyIndent(indent, at: formatter.startOfLine(at: i))
                    case .noIndent:
                        // Align with the indent applied to the matching #if
                        i += applyIndent(noIndentIfdefIndents.last ?? indent, at: formatter.startOfLine(at: i))
                    case .outdent:
                        i += applyIndent("", at: formatter.startOfLine(at: i))
                    case .preserve:
                        break
                    }
                    if scopeStack.last == .startOfScope("#if") {
                        popScope()
                    }
                }
                if token == .endOfScope("#endif") {
                    if formatter.options.ifdefIndent == .preserve {
                        preserveIfdefDepth = max(preserveIfdefDepth - 1, 0)
                    } else if formatter.options.ifdefIndent == .noIndent, !noIndentIfdefIndents.isEmpty {
                        noIndentIfdefIndents.removeLast()
                    }
                }
            }
            switch token {
            case .endOfScope("case"):
                scopeStack.append(token)
                var indent = (indentStack.last ?? "")
                if formatter.next(.nonSpaceOrComment, after: i)?.isLinebreak == true {
                    indent += formatter.options.indent
                } else {
                    if formatter.options.indentCase {
                        indent += formatter.options.indent
                    }
                    // Align indent with previous case value
                    indent += formatter.spaceEquivalentToWidth(5)
                }
                indentStack.append(indent)
                stringBodyIndentStack.append("")
                indentCounts.append(1)
                scopeStartLineIndexes.append(lineIndex)
                linewrapStack.append(false)
                fallthrough
            case .endOfScope("default"), .keyword("@unknown"),
                 .startOfScope("#if"), .keyword("#else"), .keyword("#elseif"):
                var index = formatter.startOfLine(at: i)
                if index == i || index == i - 1 {
                    let indent: String
                    if case let .space(space) = formatter.tokens[index] {
                        indent = space
                    } else {
                        indent = ""
                    }
                    index -= 1
                    while let prevToken = formatter.token(at: index - 1), prevToken.isComment,
                          let startIndex = formatter.index(of: .nonSpaceOrComment, before: index),
                          formatter.tokens[startIndex].isLinebreak
                    {
                        // Set indent for comment immediately before this line to match this line
                        if !formatter.isCommentedCode(at: startIndex + 1) {
                            applyIndent(indent, at: startIndex + 1)
                        }
                        if case .endOfScope("*/") = prevToken,
                           var index = formatter.index(of: .startOfScope("/*"), after: startIndex)
                        {
                            while let linebreakIndex = formatter.index(of: .linebreak, after: index) {
                                applyIndent(indent + " ", at: linebreakIndex + 1)
                                index = linebreakIndex
                            }
                        }
                        index = startIndex
                    }
                }
            case .linebreak:
                // Detect linewrap
                // In .noIndent mode, compute the linewrap state as if conditional
                // compilation directives were absent, so that method chains and other
                // continuations are unaffected by intervening #if/#endif lines
                var effectiveLastIndex = lastNonSpaceOrLinebreakIndex
                var nextTokenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: i)
                if formatter.options.ifdefIndent == .noIndent {
                    if effectiveLastIndex > -1 {
                        effectiveLastIndex = lastNonIfdefIndex(from: effectiveLastIndex)
                    }
                    nextTokenIndex = nextNonIfdefIndex(from: nextTokenIndex)
                }
                let _nextToken = nextTokenIndex.map { formatter.tokens[$0] } ?? .space("")
                let linewrapped = effectiveLastIndex > -1 && (
                    !formatter.isEndOfStatement(at: effectiveLastIndex, in: scopeStack.last) ||
                        (nextTokenIndex.map { formatter.isTrailingClosureLabel(at: $0) } == true) ||
                        !(nextTokenIndex == nil || [
                            .endOfScope("}"), .endOfScope("]"), .endOfScope(")"),
                        ].contains(_nextToken) || _nextToken.isStringBody ||
                            formatter.isStartOfStatement(at: nextTokenIndex!, in: scopeStack.last) || (
                                ((_nextToken.isIdentifier && !(
                                    _nextToken == .identifier("async") && formatter.currentScope(at: nextTokenIndex!) != .startOfScope("(")
                                )) || _nextToken.isMacro || [.keyword("try"), .keyword("await")].contains(_nextToken)) &&
                                    formatter.last(.nonSpaceOrCommentOrLinebreak, before: nextTokenIndex!).map {
                                        $0 != .keyword("return") && !$0.isOperator(ofType: .infix)
                                    } ?? false
                            ) || (
                                _nextToken == .delimiter(",") && [
                                    "<", "[", "(", "case",
                                ].contains(formatter.currentScope(at: nextTokenIndex!)?.string ?? "")
                            ))
                )

                // Determine current indent
                var indent = indentStack.last ?? ""
                if linewrapped, lineIndex == scopeStartLineIndexes.last {
                    indent = indentStack.count > 1 ? indentStack[indentStack.count - 2] : ""
                }
                lineIndex += 1

                guard var nextNonSpaceIndex = formatter.index(of: .nonSpace, after: i),
                      let nextToken = formatter.token(at: nextNonSpaceIndex)
                else {
                    break
                }

                // Begin wrap scope
                if linewrapStack.last == true {
                    if !linewrapped {
                        indentStack.removeLast()
                        stringBodyIndentStack.removeLast()
                        linewrapStack[linewrapStack.count - 1] = false
                        indent = indentStack.last!
                    } else {
                        let shouldIndentLeadingDotStatement: Bool
                        if formatter.options.xcodeIndentation {
                            if let prevIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: i),
                               formatter.token(at: formatter.startOfLine(
                                   at: prevIndex, excludingIndent: true
                               )) == .endOfScope("}"),
                               formatter.index(of: .linebreak, in: prevIndex + 1 ..< i) != nil
                            {
                                shouldIndentLeadingDotStatement = false
                            } else {
                                shouldIndentLeadingDotStatement = true
                            }
                        } else {
                            shouldIndentLeadingDotStatement = formatter.startOfConditionalStatement(at: i) != nil
                        }
                        // In .noIndent mode, look back past directive lines so the
                        // check below sees the last code line, as if the directives
                        // were absent
                        var prevCodeIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: i)
                        if formatter.options.ifdefIndent == .noIndent, let index = prevCodeIndex {
                            let lastCodeIndex = lastNonIfdefIndex(from: index)
                            prevCodeIndex = lastCodeIndex > -1 ? lastCodeIndex : nil
                        }
                        if shouldIndentLeadingDotStatement,
                           formatter.next(.nonSpace, after: i) == .operator(".", .infix),
                           let prevIndex = prevCodeIndex,
                           case let lineStart = formatter.index(of: .linebreak, before: prevIndex + 1) ??
                           formatter.startOfLine(at: prevIndex),
                           let startIndex = formatter.index(of: .nonSpace, after: lineStart),
                           formatter.isStartOfStatement(at: startIndex) || (
                               (formatter.tokens[startIndex].isIdentifier || [
                                   .keyword("try"), .keyword("await"),
                               ].contains(formatter.tokens[startIndex]) ||
                                   formatter.isTrailingClosureLabel(at: startIndex)) &&
                                   formatter.last(.nonSpaceOrCommentOrLinebreak, before: startIndex).map {
                                       $0 != .keyword("return") && !$0.isOperator(ofType: .infix)
                                   } ?? false
                           )
                        {
                            if formatter.options.xcodeIndentation {
                                let column = formatter.tokenLength(.space(indent))
                                let indentWidth = max(1, formatter.tokenLength(.space(formatter.options.indent)))
                                let spaces = indentWidth - column % indentWidth
                                indent += formatter.spaceEquivalentToWidth(spaces)
                            } else {
                                indent += formatter.options.indent
                            }
                            indentStack[indentStack.count - 1] = indent
                        }

                        // When inside conditionals, unindent after any commas (which separate conditions)
                        // that were indented by the block above
                        if formatter.lastToken(before: i, where: {
                               $0.is(.nonSpaceOrCommentOrLinebreak)
                           }) == .delimiter(","),
                           let conditionBeginIndex = formatter.startOfConditionalStatementContainingLinewrap(at: i),
                           let conditionIndent = formatter.indentForConditions(after: conditionBeginIndex),
                           conditionIndent.count < indent.count
                        {
                            indent = conditionIndent
                            indentStack[indentStack.count - 1] = indent
                        }

                        let startOfLineIndex = formatter.startOfLine(at: i, excludingIndent: true)
                        let startOfLine = formatter.tokens[startOfLineIndex]

                        if formatter.options.wrapTernaryOperators == .beforeOperators,
                           startOfLine == .operator(":", .infix) || startOfLine == .operator("?", .infix)
                        {
                            // Push a ? scope onto the stack so we can easily know
                            // that the next : is the closing operator of this ternary
                            if startOfLine.string == "?" {
                                // We smuggle the index of this operator in the scope stack
                                // so we can recover it trivially when handling the
                                // corresponding : operator.
                                scopeStack.append(.operator("?-\(startOfLineIndex)", .infix))
                            }

                            // Indent any operator-leading lines following a compomnent operator
                            // of a wrapped ternary operator expression, except for the :
                            // following a ?
                            if let nextToken = formatter.next(.nonSpace, after: i),
                               nextToken.isOperator(ofType: .infix),
                               nextToken != .operator(":", .infix)
                            {
                                indent += formatter.options.indent
                                indentStack[indentStack.count - 1] = indent
                            }
                        }

                        // Make sure the indentation for this : operator matches
                        // the indentation of the previous ? operator
                        if formatter.options.wrapTernaryOperators == .beforeOperators,
                           formatter.next(.nonSpace, after: i) == .operator(":", .infix),
                           let scope = scopeStack.last,
                           scope.string.hasPrefix("?"),
                           scope.isOperator(ofType: .infix),
                           let previousOperatorIndex = scope.string.components(separatedBy: "-").last.flatMap({ Int($0) })
                        {
                            scopeStack.removeLast()
                            indent = formatter.currentIndentForLine(at: previousOperatorIndex)
                            indentStack[indentStack.count - 1] = indent
                        }
                    }
                } else if linewrapped {
                    // Don't indent line starting with dot if previous line was just a closing brace
                    var lastToken = formatter.tokens[effectiveLastIndex]
                    if formatter.options.allmanBraces, nextToken == .startOfScope("{"),
                       formatter.isStartOfClosure(at: nextNonSpaceIndex)
                    {
                        // Don't indent further
                    } else if formatter.token(at: nextTokenIndex ?? -1) == .operator(".", .infix) ||
                        formatter.isLabel(at: nextTokenIndex ?? -1)
                    {
                        var lineStart = formatter.startOfLine(at: effectiveLastIndex, excludingIndent: true)
                        let startToken = formatter.token(at: lineStart)
                        if let startToken, isIfdefDirective(startToken) {
                            if let index = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: lineStart) {
                                lastNonSpaceOrLinebreakIndex = index
                                effectiveLastIndex = index
                                lastToken = formatter.tokens[effectiveLastIndex]
                                lineStart = formatter.startOfLine(at: effectiveLastIndex, excludingIndent: true)
                            }
                        }
                        if formatter.token(at: lineStart) == .operator(".", .infix),
                           [.keyword("#else"), .keyword("#elseif"), .endOfScope("#endif")].contains(startToken)
                        {
                            indent = formatter.currentIndentForLine(at: lineStart)
                        } else if formatter.tokens[lineStart ..< effectiveLastIndex].allSatisfy({
                            $0.isEndOfScope || $0.isSpaceOrComment
                        }) {
                            if lastToken.isEndOfScope {
                                indent = formatter.currentIndentForLine(at: effectiveLastIndex)
                            }
                            if formatter.options.ifdefIndent == .preserve, preserveIfdefDepth > 0 {
                                // keep relative indentation unchanged
                            } else if !lastToken.isEndOfScope || lastToken == .endOfScope("case") ||
                                formatter.options.xcodeIndentation, ![
                                    .endOfScope("}"), .endOfScope(")"),
                                ].contains(lastToken)
                            {
                                indent += formatter.options.indent
                            }
                        } else if !formatter.options.xcodeIndentation || !formatter.isWrappedDeclaration(at: i) {
                            indent += formatter.linewrapIndent(at: i)
                        }
                    } else if !formatter.isWrappedFunctionName(at: i),
                              !formatter.options.xcodeIndentation || !formatter.isWrappedDeclaration(at: i),
                              !formatter.isInClosureArguments(at: i)
                              || (lineIndex - 1) == scopeStartLineIndexes.last
                    {
                        if formatter.lastToken(before: i, where: {
                               $0.is(.nonSpaceOrCommentOrLinebreak)
                           }) == .delimiter(","),
                           [.endOfScope("}"), .endOfScope(")")].contains(formatter.tokens[
                               formatter.startOfLine(at: effectiveLastIndex, excludingIndent: true)
                           ]),
                           let conditionBeginIndex = formatter.index(before: i, where: {
                               ["if", "guard", "while", "for"].contains($0.string)
                           }),
                           formatter.startOfScope(at: conditionBeginIndex) == formatter.startOfScope(at: i),
                           let conditionIndent = formatter.indentForConditions(after: conditionBeginIndex)
                        {
                            indent = conditionIndent
                        } else {
                            indent += formatter.linewrapIndent(at: i)
                        }
                    }

                    linewrapStack[linewrapStack.count - 1] = true
                    indentStack.append(indent)
                    stringBodyIndentStack.append("")
                }
                if linewrapped, formatter.options.xcodeIndentation,
                   let alignedIndent = formatter.indentForTypeConformances(at: i) ??
                   formatter.indentForWhereClauseRequirements(at: i)
                {
                    indent = alignedIndent
                }
                // Avoid indenting commented code
                guard !formatter.isCommentedCode(at: nextNonSpaceIndex) else {
                    break
                }
                if formatter.options.ifdefIndent == .preserve, preserveIfdefDepth > 0 {
                    break
                }
                // Apply indent
                switch nextToken {
                case .stringBody("") where formatter.options.truncateBlankLines:
                    break
                case .linebreak:
                    if formatter.options.indentBlankLines, !indent.isEmpty {
                        applyIndent(indent, at: i + 1)
                    }
                case .error, .keyword("#else"), .keyword("#elseif"), .endOfScope("#endif"),
                     .startOfScope("#if") where formatter.options.ifdefIndent != .indent:
                    break
                case .startOfScope("/*"), .commentBody, .endOfScope("*/"):
                    let endIndex = formatter.endOfScope(at: nextNonSpaceIndex) ?? nextNonSpaceIndex
                    // A tab can span the one-space margin before */. Keep those tab
                    // stops in lists, but still normalize a uniformly indented block.
                    if case .commentBody = nextToken, indent.hasSuffix(" "),
                       formatter.currentIndentForLine(at: nextNonSpaceIndex).hasPrefix(indent.dropLast() + "\t"),
                       formatter.currentIndentForLine(at: endIndex) == indent
                    {
                        break
                    }
                    nextNonSpaceIndex = endIndex
                    fallthrough
                case .startOfScope("//"):
                    nextNonSpaceIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak,
                                                        after: nextNonSpaceIndex) ?? nextNonSpaceIndex
                    nextNonSpaceIndex = formatter.index(of: .nonSpaceOrLinebreak,
                                                        before: nextNonSpaceIndex) ?? nextNonSpaceIndex
                    if let lineIndex = formatter.index(of: .linebreak, after: nextNonSpaceIndex),
                       let nextToken = formatter.next(.nonSpace, after: lineIndex),
                       [.startOfScope("#if"), .keyword("#else"), .keyword("#elseif")].contains(nextToken)
                    {
                        break
                    }
                    fallthrough
                case .startOfScope("#if"):
                    if let lineIndex = formatter.index(of: .linebreak, after: nextNonSpaceIndex),
                       let nextKeyword = formatter.next(.nonSpaceOrCommentOrLinebreak, after: lineIndex), [
                           .endOfScope("case"), .endOfScope("default"), .keyword("@unknown"),
                       ].contains(nextKeyword)
                    {
                        break
                    }
                    applyIndent(indent, at: i + 1)
                case .endOfScope, .keyword("@unknown"):
                    if let scope = scopeStack.last {
                        switch scope {
                        case .startOfScope("/*"), .startOfScope("#if"),
                             .keyword("#else"), .keyword("#elseif"),
                             .startOfScope where scope.isStringDelimiter:
                            applyIndent(indent, at: i + 1)
                        default:
                            break
                        }
                    }
                default:
                    if formatter.options.ifdefIndent == .preserve, preserveIfdefDepth > 0 {
                        break
                    }
                    var lastIndex = effectiveLastIndex > -1 ? effectiveLastIndex : i
                    while formatter.token(at: lastIndex) == .endOfScope("#endif"),
                          let index = formatter.index(of: .startOfScope, before: lastIndex, if: {
                              $0 == .startOfScope("#if")
                          })
                    {
                        lastIndex = formatter.index(
                            of: .nonSpaceOrCommentOrLinebreak,
                            before: index
                        ) ?? index
                    }
                    let lastToken = formatter.tokens[lastIndex]
                    if formatter.options.fragment, lastToken == .delimiter(","), formatter.startOfScope(at: i) == nil {
                        break // Can't reliably indent
                    }
                    if lastIndex == formatter.startOfLine(at: lastIndex, excludingIndent: true) {
                        switch lastToken {
                        case .endOfScope("}"):
                            if formatter.token(at: nextNonSpaceIndex) == .operator(".", .infix) ||
                                formatter.isLabel(at: nextNonSpaceIndex)
                            {
                                indent = formatter.currentIndentForLine(at: lastIndex)
                            } else if [.keyword("else"), .startOfScope("{")].contains(nextToken),
                                      let scopeStart = formatter.startOfScope(at: lastIndex),
                                      let startIndex = formatter.indexOfLastSignificantKeyword(at: scopeStart),
                                      [.keyword("else"), .keyword("switch")].contains(formatter.tokens[startIndex]),
                                      let equalsIndex = formatter.index(of: .operator("=", .infix), before: startIndex),
                                      let outerIndex = formatter.startOfConditionalStatement(at: equalsIndex)
                            {
                                indent = formatter.currentIndentForLine(at: outerIndex)
                            }
                        case .endOfScope(")"):
                            if formatter.token(at: nextNonSpaceIndex) == .operator(".", .infix) {
                                indent = formatter.currentIndentForLine(at: lastIndex)
                            }
                        default:
                            break
                        }
                    }
                    applyIndent(indent, at: i + 1)
                }

                if linewrapped, formatter.shouldIndentNextLine(at: i) {
                    indentStack[indentStack.count - 1] += formatter.options.indent
                }
            default:
                break
            }
            // Track token for line wraps
            if !token.isSpaceOrComment {
                lastNonSpaceIndex = i
                if !token.isLinebreak {
                    lastNonSpaceOrLinebreakIndex = i
                }
            }
        }

        if formatter.options.indentStrings {
            formatter.forEachToken(where: {
                // Match multiline string literals (""", #""", ##""", etc.) but not multiline regex literals (#/.../#)
                $0.isStartOfScope && $0.isMultilineStringDelimiter && $0.string.contains("\"")
            }) { stringStartIndex, _ in
                let baseIndent = formatter.currentIndentForLine(at: stringStartIndex)
                let expectedIndent = baseIndent + formatter.options.indent

                guard let stringEndIndex = formatter.endOfScope(at: stringStartIndex),
                      // Preserve the default indentation if the opening """ is on a line by itself
                      formatter.startOfLine(at: stringStartIndex, excludingIndent: true) != stringStartIndex
                else { return }

                for linebreakIndex in (stringStartIndex ..< stringEndIndex).reversed()
                    where formatter.tokens[linebreakIndex].isLinebreak
                {
                    // If this line is completely blank, do nothing
                    //  - This prevents conflicts with the trailingSpace rule
                    let nextToken = formatter.nextToken(after: linebreakIndex)
                    if nextToken?.isLinebreak == true ||
                        (formatter.options.truncateBlankLines && nextToken == .stringBody(""))
                    {
                        continue
                    }

                    let indentIndex = linebreakIndex + 1
                    if formatter.tokens[indentIndex].is(.space) {
                        formatter.replaceToken(at: indentIndex, with: .space(expectedIndent))
                    } else {
                        formatter.insert(.space(expectedIndent), at: indentIndex)
                    }
                }
            }
        }
    } examples: {
        """
        ```diff
          if x {
        -     // foo
          } else {
        -     // bar
        -       }

          if x {
        +   // foo
          } else {
        +   // bar
        + }
        ```

        ```diff
          let array = [
            foo,
        -     bar,
        -       baz
        -   ]

          let array = [
            foo,
        +   bar,
        +   baz
        + ]
        ```

        ```diff
          switch foo {
        -   case bar: break
        -   case baz: break
          }

          switch foo {
        + case bar: break
        + case baz: break
          }
        ```

        **Member chains**

        By default, a member chain on a new line is aligned with the previous line
        when that line's code consists only of closing parentheses, brackets or braces.
        If there is other code on that line, such as an inline trailing closure,
        the member chain is indented one level:

        ```swift
        let a = Foo(
            x: 1
        )
        .load(2)

        let b = [
            1,
            2,
        ]
        .map { $0 }

        let c = Foo(
            x: 1
        ) { $0 }
            .load(2)
        ```

        Wrapping the trailing closure puts its closing brace on a separate line,
        so the member chain is aligned with that brace:

        ```swift
        let d = Foo(
            x: 1
        ) {
            $0
        }
        .load(2)
        ```

        With `--xcode-indentation enabled`, the member chain after the standalone `]`
        in the array example is indented one level. Chains after a standalone `)`
        or `}` remain aligned with that line, as shown above.
        """
    }
}

extension Formatter {
    func startOfConditionalStatementContainingLinewrap(at index: Int) -> Int? {
        if let startIndex = startOfConditionalStatement(at: index) {
            return startIndex
        }
        guard let guardIndex = self.index(of: .keyword("guard"), before: index),
              startOfScope(at: guardIndex) == startOfScope(at: index),
              let elseIndex = self.index(of: .keyword("else"), after: index),
              isGuardElse(at: elseIndex)
        else {
            return nil
        }
        return guardIndex
    }

    func indentForConditions(after keywordIndex: Int) -> String? {
        guard let firstConditionIndex = index(
            of: .nonSpaceOrCommentOrLinebreak,
            after: keywordIndex
        ) else {
            return nil
        }
        if onSameLine(keywordIndex, firstConditionIndex) {
            return spaceEquivalentToTokens(
                from: startOfLine(at: keywordIndex),
                upTo: firstConditionIndex
            )
        }
        return currentIndentForLine(at: firstConditionIndex)
    }

    func indentForScopeInMultilineCondition(at scopeStartIndex: Int) -> String? {
        // Only scopes on a condition keyword's line can be realigned.
        guard isStartOfClosure(at: scopeStartIndex) || tokens[scopeStartIndex] == .startOfScope("("),
              tokens[startOfLine(at: scopeStartIndex) ..< scopeStartIndex].contains(where: {
                  $0.isKeyword && ["if", "guard", "while", "for", "repeat", "case", "switch"].contains($0.string)
              }),
              let scopeEndIndex = endOfScope(at: scopeStartIndex),
              !onSameLine(scopeStartIndex, scopeEndIndex)
        else {
            return nil
        }

        var index = scopeEndIndex
        while let nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index) {
            switch tokens[nextIndex] {
            case .delimiter(","):
                // Argument and collection commas do not separate conditions.
                if let scope = currentScope(at: nextIndex),
                   scope == .startOfScope("(") || scope == .startOfScope("[")
                {
                    break
                }
                // Only realign scopes on the condition keyword's line. Wrapped scopes
                // already have their own indentation, and later statements are unrelated.
                guard let conditionStartIndex = startOfConditionalStatement(at: nextIndex),
                      conditionStartIndex < scopeStartIndex,
                      onSameLine(conditionStartIndex, scopeStartIndex),
                      startOfScope(at: nextIndex) == startOfScope(at: conditionStartIndex),
                      let firstConditionIndex = self.index(
                          of: .nonSpaceOrCommentOrLinebreak,
                          after: conditionStartIndex
                      ),
                      onSameLine(firstConditionIndex, scopeStartIndex),
                      let nextConditionIndex = self.index(
                          of: .nonSpaceOrCommentOrLinebreak,
                          after: nextIndex
                      )
                else { return nil }
                if !onSameLine(nextIndex, nextConditionIndex) {
                    return indentForConditions(after: conditionStartIndex)
                }
            case .startOfScope("{"):
                return nil
            case .keyword("else"):
                return nil
            default:
                break
            }
            index = nextIndex
        }
        return nil
    }

    func inFunctionDeclarationWhereReturnTypeIsWrappedToStartOfLine(at i: Int) -> Bool {
        guard let returnOperatorIndex = startOfReturnType(at: i) else {
            return false
        }
        return last(.nonSpaceOrComment, before: returnOperatorIndex)?.isLinebreak == true
    }

    func isFirstStackedClosureArgument(at i: Int) -> Bool {
        assert(tokens[i] == .startOfScope("{"))
        if let prevIndex = index(of: .nonSpace, before: i),
           let prevToken = token(at: prevIndex), prevToken == .startOfScope("(") ||
           (prevToken == .delimiter(":") && token(at: prevIndex - 1)?.isIdentifier == true
               && last(.nonSpace, before: prevIndex - 1) == .startOfScope("(")),
           let endIndex = endOfScope(at: i),
           let commaIndex = index(of: .nonSpace, after: endIndex, if: {
               $0 == .delimiter(",")
           }),
           next(.nonSpaceOrComment, after: commaIndex)?.isLinebreak == true
        {
            return true
        }
        return false
    }

    func stringBodyIndent(at i: Int) -> String {
        var space = ""
        let start = startOfLine(at: i)
        if let index = index(of: .nonSpace, in: start ..< i),
           case let .stringBody(string) = tokens[index],
           string.unicodeScalars.first?.isSpace == true
        {
            var index = string.startIndex
            while index < string.endIndex, string[index].unicodeScalars.first!.isSpace {
                space.append(string[index])
                index = string.index(after: index)
            }
        }
        return space
    }

    func shouldIndentNextLine(at i: Int) -> Bool {
        // If there is a linebreak after certain symbols, we should add
        // an additional indentation to the lines at the same indention scope
        // after this line.
        let endOfLine = endOfLine(at: i)
        // Defer until the linebreak before the next line of code
        guard let nextIndex = index(of: .nonSpace, after: endOfLine),
              !tokens[nextIndex].isLinebreak, !tokens[nextIndex].isComment
        else {
            return false
        }
        switch last(.nonSpaceOrCommentOrLinebreak, before: endOfLine + 1) {
        case .keyword("return")?, .operator("=", .infix)?:
            let endOfNextLine = self.endOfLine(at: nextIndex)
            switch last(.nonSpaceOrCommentOrLinebreak, before: endOfNextLine) {
            case .operator(_, .infix)?, .delimiter(",")?:
                return false
            case .endOfScope(")")?:
                return !options.xcodeIndentation
            default:
                return lastIndex(of: .startOfScope,
                                 in: nextIndex ..< endOfNextLine) == nil
            }
        default:
            return false
        }
    }

    func isInIfdef(at i: Int, scopeStack: [Token]) -> Bool {
        guard scopeStack.contains(.startOfScope("#if")) else {
            return false
        }
        var index = i - 1
        while index > 0 {
            switch tokens[index] {
            case .keyword("switch"):
                return false
            case .startOfScope("#if"), .keyword("#else"), .keyword("#elseif"):
                return true
            default:
                index -= 1
            }
        }
        return false
    }

    /// Whether or not the line wrap at the given index separates a function's
    /// `func` keyword from the function name that follows it. The name is part of
    /// the declaration's introducer rather than a wrapped continuation of it, so it
    /// shouldn't be given a line wrap indent (which would indent the signature
    /// more deeply than the function body).
    func isWrappedFunctionName(at i: Int) -> Bool {
        last(.nonSpaceOrCommentOrLinebreak, before: i) == .keyword("func")
    }

    func indentForTypeConformances(at i: Int) -> String? {
        guard last(.nonSpaceOrCommentOrLinebreak, before: i) == .delimiter(","),
              let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i),
              let keywordIndex = index(before: i, where: { $0.isKeyword && !$0.isAttribute }),
              Token.swiftTypeKeywords.contains(tokens[keywordIndex].string)
        else { return nil }

        let conformances = parseConformancesOfType(atKeywordIndex: keywordIndex)
        guard let first = conformances.first,
              conformances.dropFirst().contains(where: { $0.index == nextIndex })
        else { return nil }

        return spaceEquivalentToTokens(from: startOfLine(at: first.index), upTo: first.index)
    }

    /// Xcode aligns the wrapped requirements of a declaration's generic `where` clause
    /// with the first requirement in the clause.
    func indentForWhereClauseRequirements(at i: Int) -> String? {
        guard last(.nonSpaceOrCommentOrLinebreak, before: i) == .delimiter(","),
              let whereIndex = index(before: i, where: { $0.isKeyword && $0 != .keyword("repeat") }),
              tokens[whereIndex] == .keyword("where"),
              let keywordIndex = index(before: whereIndex, where: {
                  $0.isKeyword && !$0.isAttribute && !["throws", "rethrows", "repeat"].contains($0.string)
              }),
              case let .keyword(keyword) = tokens[keywordIndex],
              Token.swiftTypeKeywords.contains(keyword) || tokens[keywordIndex].isFunctionDeclarationKeyword
              || ["associatedtype", "typealias"].contains(keyword),
              let firstIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: whereIndex)
        else { return nil }

        // Lines nested inside a requirement are indented relative to the declaration rather than
        // the requirement, so only align the clause if every requirement fits on a single line
        var requirementIndex = firstIndex
        while true {
            let endOfLine = endOfLine(at: requirementIndex)
            guard let lastIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: endOfLine),
                  !tokens[lastIndex].isOperator(ofType: .infix),
                  next(.nonSpaceOrCommentOrLinebreak, after: endOfLine)?.isOperator(ofType: .infix) != true
            else { return nil }
            if let scopeStart = startOfScope(at: lastIndex + 1), scopeStart > whereIndex,
               tokens[scopeStart] != .startOfScope("{")
            {
                return nil
            }
            guard tokens[lastIndex] == .delimiter(","),
                  let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: lastIndex)
            else { break }
            requirementIndex = nextIndex
        }

        return spaceEquivalentToTokens(from: startOfLine(at: firstIndex), upTo: firstIndex)
    }

    func isWrappedDeclaration(at i: Int) -> Bool {
        guard let keywordIndex = indexOfLastSignificantKeyword(at: i, excluding: [
            "where", "throws", "rethrows",
        ]), !tokens[keywordIndex ..< i].contains(.endOfScope("}")),
        case let .keyword(keyword) = tokens[keywordIndex],
        ["class", "actor", "struct", "enum", "protocol", "extension",
         "func"].contains(keyword)
        else {
            return false
        }

        let end = endOfLine(at: i + 1)
        guard let lastToken = last(.nonSpaceOrCommentOrLinebreak, before: end + 1),
              [.startOfScope("{"), .endOfScope("}")].contains(lastToken) else { return false }

        return true
    }

    /// Whether or not this index is the start of a trailing closure written on
    /// the line after the closing paren of a multi-line method call. In this case,
    /// the closure should have the same indentation as the open paren of the function call.
    func isTrailingClosureOnLineAfterMultilineMethodCall(at startOfScope: Int) -> Bool {
        guard isStartOfClosure(at: startOfScope),
              let endOfFunctionCall = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfScope),
              tokens[endOfFunctionCall] == .endOfScope(")"),
              startOfLine(at: endOfFunctionCall) != startOfLine(at: startOfScope),
              let startOfFunctionCall = self.startOfScope(at: endOfFunctionCall),
              startOfLine(at: startOfFunctionCall) != startOfLine(at: endOfFunctionCall)
        else { return false }

        return true
    }
}
