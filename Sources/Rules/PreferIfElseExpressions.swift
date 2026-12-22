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

        // Swift 6.2 and earlier can't infer this type from the closure's `formatter` argument.
        lazy var project: ProjectIndex = formatter.projectIndexOrCurrentFile()
        let fileURL = formatter.currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")
        formatter.forEach(.keyword("if")) { index, _ in
            guard let chain = formatter.ifElseReturnChain(at: index),
                  !project.hasResultBuilder(for: chain.function, in: formatter, visibleFrom: fileURL)
            else { return }

            // Apply the edits from the end so earlier ranges stay valid.
            let separator: [Token] = [.space(" "), .keyword("else"), .space(" ")]
            if let fallback = chain.fallback {
                let indent = formatter.currentIndentForLine(at: index)
                let newline = formatter.linebreakToken(for: fallback.gap.upperBound)
                formatter.insert([newline, .space(indent), .endOfScope("}")], at: fallback.last + 1)
                formatter.indentBranchBody(in: fallback.gap.upperBound ... fallback.last)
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
        let function: FunctionDeclaration
        var elseIfGaps = [Range<Int>]()
        var fallback: (gap: Range<Int>, last: Int)?
    }

    func ifElseReturnChain(at index: Int) -> IfElseReturnChain? {
        guard let body = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              tokens[body] == .startOfScope("{"),
              let function = functionDeclaration(atBody: body),
              let returnType = function.returnType, !function.returnsVoid,
              !returnType.tokens.contains(.identifier("some")),
              let end = function.bodyRange?.upperBound,
              let last = self.index(of: .nonSpaceOrLinebreak, before: end),
              !tokens[last].isComment,
              isEnabled(in: index ... last)
        else { return nil }

        // Validate the entire function before joining any of its statements.
        var chain = IfElseReturnChain(function: function)
        var ifIndex = index
        while true {
            let branches = ifStatementBranches(at: ifIndex)
            guard let branchEnd = branches.last?.endOfBranch,
                  let following = self.index(of: .nonSpaceOrLinebreak, after: branchEnd),
                  branches.allSatisfy({ branch in
                      next(.nonSpaceOrCommentOrLinebreak, after: branch.startOfBranch) == .keyword("return") &&
                          isSingleExpression(in: branch.startOfBranch + 1 ..< branch.endOfBranch, allowing: .returnStatement)
                  })
            else { return nil }

            if conditionalBranchesAreExhaustive(conditionKeywordIndex: ifIndex, branches: branches) {
                return following == end && !chain.elseIfGaps.isEmpty ? chain : nil
            }

            let gap = branchEnd + 1 ..< following
            if tokens[following] == .keyword("if") {
                chain.elseIfGaps.append(gap)
                ifIndex = following
                continue
            }

            guard tokens[following] == .keyword("return"),
                  isSingleExpression(in: following ..< end, allowing: .returnStatement)
            else { return nil }
            chain.fallback = (gap, last)
            return chain
        }
    }
}
