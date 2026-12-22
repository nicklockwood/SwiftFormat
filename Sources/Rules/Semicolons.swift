//
//  Semicolons.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 8/24/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove semicolons, except where doing so would change the meaning of the code
    static let semicolons = FormatRule(
        help: "Remove semicolons.",
        options: ["semicolons"],
        sharedOptions: ["linebreaks", "indent", "indent-case", "wrap-string-interpolation"]
    ) { formatter in
        formatter.forEach(.delimiter(";")) { i, _ in
            if let nextToken = formatter
                .next(.nonSpaceOrCommentOrLinebreak, after: i, if: { $0 != .endOfScope("}") }),
               let prevTokenIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: i)
            {
                let prevToken = formatter.tokens[prevTokenIndex]
                if prevToken == .keyword("return") || (
                    formatter.options.swiftVersion < "3" &&
                        // Might be a traditional for loop (not supported in Swift 3 and above)
                        formatter.currentScope(at: i) == .startOfScope("(")
                ) {
                    // Not safe to remove or replace
                } else if case .identifier = prevToken, formatter.last(
                    .nonSpaceOrCommentOrLinebreak, before: prevTokenIndex
                ) == .keyword("var") {
                    // Not safe to remove or replace
                } else if formatter.next(.nonSpaceOrComment, after: i)?.isLinebreak == true {
                    // Safe to remove
                    formatter.removeToken(at: i)
                } else if !formatter.inlineSemicolonIsAllowed(at: i),
                          !formatter.isInStringLiteralWithWrappingDisabled(at: i)
                {
                    // Replace with a linebreak
                    var indent = formatter.currentIndentForLine(at: i)
                    var inlineBodyIndex: Int?
                    if let scopeIndex = formatter.startOfScope(at: i) {
                        switch formatter.tokens[scopeIndex] {
                        case .startOfScope("{") where formatter.onSameLine(formatter.startOfBody(atStartOfScope: scopeIndex), i):
                            inlineBodyIndex = scopeIndex
                        case .startOfScope(":") where !nextToken.isSwitchCaseOrDefault && formatter.onSameLine(scopeIndex, i):
                            inlineBodyIndex = formatter.index(before: scopeIndex, where: \.isSwitchCaseOrDefault)
                        default:
                            break
                        }
                    }
                    if let inlineBodyIndex {
                        indent = formatter.currentIndentForLine(at: inlineBodyIndex) + formatter.options.indent
                    }
                    if formatter.token(at: i + 1)?.isSpace == true {
                        formatter.removeToken(at: i + 1)
                    }
                    formatter.insertSpace(indent, at: i + 1)
                    formatter.replaceToken(at: i, with: formatter.linebreakToken(for: i))
                    if let inlineBodyIndex {
                        if formatter.tokens[inlineBodyIndex] == .startOfScope("{") {
                            formatter.wrapMultilineBraceBody(at: inlineBodyIndex)
                        } else {
                            formatter.wrapCaseBody(at: inlineBodyIndex)
                        }
                    }
                }
            } else {
                // Safe to remove
                formatter.removeToken(at: i)
            }
        }
    } examples: {
        """
        ```diff
        - let foo = 5;
        + let foo = 5
        ```

        ```diff
        - let foo = 5; let bar = 6
        + let foo = 5
        + let bar = 6
        ```

        ```diff
          // semicolon is not removed if it would affect the behavior of the code
          return;
          goto(fail)
        ```
        """
    }
}

extension Formatter {
    /// Whether the `semicolons` option allows a semicolon between two statements on the same line
    func inlineSemicolonIsAllowed(at index: Int) -> Bool {
        switch options.semicolons {
        case .inlineOnly:
            return true
        case .never:
            return false
        case .inlineBlocksOnly:
            // Look through any switch case to find the braces containing the statements
            var scopeIndex = startOfScope(at: index)
            while let colonIndex = scopeIndex, tokens[colonIndex] == .startOfScope(":") {
                scopeIndex = self.index(before: colonIndex, where: \.isSwitchCaseOrDefault).flatMap(startOfScope(at:))
            }
            guard let scopeIndex, tokens[scopeIndex] == .startOfScope("{"),
                  let endIndex = endOfScope(at: scopeIndex)
            else { return false }
            return onSameLine(scopeIndex, endIndex)
        }
    }
}
