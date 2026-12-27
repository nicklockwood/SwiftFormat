//
//  GuardCase.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 11/30/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let guardCase = FormatRule(
        help: "Convert guard case statements followed by a return to switch statements.",
        sharedOptions: ["exhaustive-only", "linebreaks", "indent", "indent-case", "wrap-string-interpolation"]
    ) { formatter in
        formatter.forEach(.keyword("guard")) { guardIndex, _ in
            formatter.convertGuardCaseToSwitch(at: guardIndex)
        }
    } examples: {
        """
        ```diff
          func isLoading(_ state: State) -> Bool {
        -     guard case .loading = state else { return false }
        -     return true
        +     switch state {
        +     case .loading:
        +         return true
        +     default:
        +         return false
        +     }
          }
        ```
        """
    }
}

extension Formatter {
    /// Converts `guard case` followed by a `return` into an equivalent `if case` / `else`, then into a switch.
    func convertGuardCaseToSwitch(at guardIndex: Int) {
        guard next(.nonSpaceOrCommentOrLinebreak, after: guardIndex) == .keyword("case"),
              !isInStringLiteralWithWrappingDisabled(at: guardIndex),
              let elseIndex = index(of: .keyword("else"), after: guardIndex),
              let bodyStart = index(of: .nonSpaceOrCommentOrLinebreak, after: elseIndex),
              tokens[bodyStart] == .startOfScope("{"),
              let bodyEnd = endOfScope(at: bodyStart),
              !tokens[guardIndex ..< bodyStart].contains(where: \.isComment),
              !ifCaseBodyContainsOuterBreakOrFallthrough(at: bodyStart),
              let guardReturnIndex = lastIndex(of: .keyword("return"), in: (bodyStart + 1) ..< bodyEnd),
              endOfScope(at: guardReturnIndex) == bodyEnd,
              ifCaseReturnEndsScope(at: guardReturnIndex),
              case let conditions = parseConditionalStatement(at: guardIndex),
              conditions.count == 1,
              case let .patternMatching(range) = conditions[0],
              let equalsIndex = index(of: .operator("=", .infix), in: range),
              let patternEnd = index(of: .nonSpaceOrCommentOrLinebreak, before: equalsIndex),
              index(of: .delimiter(":"), in: range.lowerBound ... patternEnd) == nil,
              let subjectEnd = index(of: .nonSpaceOrCommentOrLinebreak, before: elseIndex),
              equalsIndex < subjectEnd,
              let returnIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: bodyEnd),
              !tokens[bodyEnd ..< returnIndex].contains(where: \.isComment),
              ifCaseReturnEndsScope(at: returnIndex),
              let scopeEnd = endOfScope(at: returnIndex),
              let returnEnd = tokens[returnIndex ..< scopeEnd].lastIndex(where: { !$0.isSpaceOrLinebreak })
        else { return }

        let indent = currentIndentForLine(at: guardIndex)
        let linebreak = linebreakToken(for: guardIndex)
        let returnTokens = Array(tokens[returnIndex ... returnEnd])
        removeTokens(in: (bodyEnd + 1) ... returnEnd)
        replaceTokens(in: (subjectEnd + 1) ..< bodyStart, with: [
            .space(" "), .startOfScope("{"), linebreak, .space(indent + options.indent),
        ] + returnTokens + [linebreak, .space(indent), .endOfScope("}"), .space(" "), .keyword("else"), .space(" ")])
        let returnStart = subjectEnd + 5
        indentBranchBody(in: returnStart ... (returnStart + returnTokens.count - 1))
        replaceToken(at: guardIndex, with: .keyword("if"))
        convertIfCaseToSwitch(at: guardIndex)
    }
}
