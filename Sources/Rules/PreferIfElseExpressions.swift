//
//  PreferIfElseExpressions.swift
//  SwiftFormat
//
//  Created by Nacho Soto on 12/22/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Make all return paths eligible for implicit return in Swift 5.9 and later.
    static let preferIfElseExpressions = FormatRule(
        help: "Join consecutive value-returning `if` statements and their fallback into an `if` / `else if` / `else` chain.",
        disabledByDefault: true,
        sharedOptions: ["indent", "linebreaks"]
    ) { formatter in
        guard formatter.options.swiftVersion >= "5.9" else { return }

        formatter.forEach(.keyword("if")) { index, _ in
            guard let chain = formatter.ifElseReturnChain(at: index) else { return }

            // Apply the edits from the end so earlier ranges stay valid.
            let separator: [Token] = [.space(" "), .keyword("else"), .space(" ")]
            if let fallback = chain.fallback {
                let indent = formatter.currentIndentForLine(at: index)
                let newline = formatter.linebreakToken(for: fallback.gap.upperBound)
                formatter.insert([newline, .space(indent), .endOfScope("}")], at: fallback.last + 1)
                formatter.replaceTokens(in: fallback.gap, with: separator + [
                    .startOfScope("{"), newline, .space(indent + formatter.options.indent),
                ])
            }
            for gap in chain.elseIfGaps.reversed() {
                formatter.replaceTokens(in: gap, with: separator)
            }
        }
    } examples: {
        """
        ```diff
          func title(_ value: String?, _ subtitle: String?) -> String {
              if let value {
                  return value
        -     }
        -     if let subtitle {
        +     } else if let subtitle {
                  return subtitle
        +     } else {
        +         return "Untitled"
              }
        -     return "Untitled"
          }
        ```
        """
    }
}

extension Formatter {
    struct IfElseReturnChain {
        var elseIfGaps = [Range<Int>]()
        var fallback: (gap: Range<Int>, last: Int)?
    }

    func ifElseReturnChain(at index: Int) -> IfElseReturnChain? {
        guard let body = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              tokens[body] == .startOfScope("{"),
              let function = indexOfLastSignificantKeyword(at: body, excluding: ["throws", "where"]),
              tokens[function] == .keyword("func"),
              !isStartOfClosure(at: body),
              let arrow = lastIndex(of: .operator("->", .infix), in: function ..< body),
              !tokens[arrow ..< body].contains(.identifier("some"))
        else { return nil }

        // Validate the entire function before joining any of its statements.
        var chain = IfElseReturnChain()
        var ifIndex = index
        while true {
            let branches = ifStatementBranches(at: ifIndex)
            guard let branchEnd = branches.last?.endOfBranch,
                  let following = self.index(of: .nonSpaceOrLinebreak, after: branchEnd),
                  isEnabled(at: following),
                  branches.allSatisfy({ branch in
                      next(.nonSpaceOrCommentOrLinebreak, after: branch.startOfBranch) == .keyword("return") &&
                          isSingleExpression(in: branch.startOfBranch + 1 ..< branch.endOfBranch, allowing: .returnStatement)
                  })
            else { return nil }

            if conditionalBranchesAreExhaustive(conditionKeywordIndex: ifIndex, branches: branches) {
                return tokens[following] == .endOfScope("}") ? chain : nil
            }

            let gap = branchEnd + 1 ..< following
            if tokens[following] == .keyword("if") {
                chain.elseIfGaps.append(gap)
                ifIndex = following
                continue
            }

            guard tokens[following] == .keyword("return"),
                  let end = endOfScope(at: body),
                  let last = self.index(of: .nonSpaceOrLinebreak, before: end),
                  !tokens[last].isComment,
                  isSingleExpression(in: following ..< end, allowing: .returnStatement)
            else { return nil }
            chain.fallback = (gap, last)
            return chain
        }
    }
}
