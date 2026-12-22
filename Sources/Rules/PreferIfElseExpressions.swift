//
//  PreferIfElseExpressions.swift
//  SwiftFormat
//
//  Created by Nacho Soto on 12/22/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Make the two return paths eligible for implicit return in Swift 5.9 and later.
    static let preferIfElseExpressions = FormatRule(
        help: "Add an `else` when a function consists of an `if` returning a value and a fallback return.",
        disabledByDefault: true,
        sharedOptions: ["indent", "linebreaks"]
    ) { formatter in
        guard formatter.options.swiftVersion >= "5.9" else { return }

        formatter.forEach(.keyword("if")) { index, _ in
            guard let (branchEnd, fallback, last) = formatter.ifElseReturnIndices(at: index) else { return }
            let indent = formatter.currentIndentForLine(at: index)
            let newline = formatter.linebreakToken(for: fallback)
            formatter.insert([newline, .space(indent), .endOfScope("}")], at: last + 1)
            formatter.replaceTokens(in: branchEnd + 1 ..< fallback, with: [
                .space(" "), .keyword("else"), .space(" "), .startOfScope("{"),
                newline, .space(indent + formatter.options.indent),
            ])
        }
    } examples: {
        """
        ```diff
          func title(_ value: String?) -> String {
              if let value {
                  return value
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
    func ifElseReturnIndices(at index: Int) -> (branchEnd: Int, fallback: Int, last: Int)? {
        guard let body = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              tokens[body] == .startOfScope("{"),
              let branch = startOfConditionalBranchBody(after: index),
              next(.nonSpaceOrCommentOrLinebreak, after: branch) == .keyword("return"),
              let branchEnd = endOfScope(at: branch),
              let fallback = self.index(of: .nonSpaceOrLinebreak, after: branchEnd),
              tokens[fallback] == .keyword("return"),
              lastSignificantKeyword(at: body, excluding: ["throws", "where"]) == "func",
              !isStartOfClosure(at: body),
              let arrow = self.index(of: .operator("->", .infix), before: body),
              !tokens[arrow ..< body].contains(.identifier("some")),
              let end = endOfScope(at: body),
              let last = self.index(of: .nonSpaceOrLinebreak, before: end),
              !tokens[last].isComment,
              isSingleExpression(in: branch + 1 ..< branchEnd, allowing: .returnStatement),
              isSingleExpression(in: fallback ..< end, allowing: .returnStatement),
              isEnabled(at: fallback)
        else { return nil }
        return (branchEnd, fallback, last)
    }
}
