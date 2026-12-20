//
//  EmptyExtensions.swift
//  SwiftFormat
//
//  Created by Manny Lopez on 7/30/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove empty, non-conforming, extensions.
    static let emptyExtensions = FormatRule(
        help: "Remove empty, non-protocol-conforming extensions.",
        disabledByDefault: true,
        orderAfter: [.unusedDeclarations]
    ) { formatter in
        var removalRanges = [ClosedRange<Int>]()

        for declaration in formatter.parseDeclarations() {
            guard declaration.keyword == "extension",
                  let extensionDeclaration = declaration.asTypeDeclaration,
                  extensionDeclaration.body.isEmpty,
                  // Ensure that the extension itself is not an attached macro expansion.
                  !extensionDeclaration.modifiers.contains(where: \.isAttribute)
            else { continue }

            // Ensure that the extension does not conform to any protocols
            guard extensionDeclaration.conformances.isEmpty else { continue }

            // The parsed body omits declarations where the rule is disabled or outside the
            // formatting range, so check that the braces contain no code at all
            let openBraceIndex = extensionDeclaration.openBraceIndex
            guard let endOfScope = formatter.endOfScope(at: openBraceIndex),
                  formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: openBraceIndex) == endOfScope
            else { continue }

            // Only remove extensions that are entirely within the formatting range,
            // including any leading comments, which are removed with the extension
            if let range = formatter.range {
                let startIndex = formatter.index(of: .nonSpaceOrLinebreak, after: extensionDeclaration.range.lowerBound - 1)
                    ?? extensionDeclaration.startOfModifiersIndex(includingAttributes: true)
                guard range.contains(startIndex), range.contains(endOfScope) else { continue }
            }

            // The last declaration can include top-level statements or comments after its closing brace.
            let range = extensionDeclaration.range
            guard range.contains(endOfScope) else { continue }
            let trailing = (endOfScope + 1) ..< (range.upperBound + 1)
            if let next = formatter.index(in: trailing, where: { !$0.isSpaceOrLinebreak && $0 != .delimiter(";") }) {
                let lineStart = formatter.startOfLine(at: next)
                let end = lineStart > endOfScope ? lineStart : next
                removalRanges.append(range.lowerBound ... end - 1)
            } else {
                removalRanges.append(range)
            }
        }

        formatter.removeTokens(in: removalRanges)
    } examples: {
        """
        ```diff
        - extension String {}
        -
          extension String: Equatable {}
        ```
        """
    }
}
