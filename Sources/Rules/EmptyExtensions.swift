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
        var emptyExtensions = [TypeDeclaration]()

        for declaration in formatter.parseDeclarations() {
            guard declaration.keyword == "extension",
                  let extensionDeclaration = declaration.asTypeDeclaration,
                  extensionDeclaration.body.isEmpty,
                  // Ensure that the extension itself is not an attached macro expansion.
                  !extensionDeclaration.modifiers.contains(where: \.isAttribute)
            else { continue }

            // Ensure that the extension does not conform to any protocols
            guard extensionDeclaration.conformances.isEmpty else { continue }

            // When a formatting range is active (e.g. `--line-range`), tokens outside
            // the range aren't visited, so an extension's body can be parsed as empty
            // even when it isn't. Only remove the extension if its entire range is
            // editable; otherwise we'd delete the header of a non-empty extension and
            // leave behind body tokens that no longer compile.
            guard formatter.isEnabled(at: extensionDeclaration.range.lowerBound),
                  formatter.isEnabled(at: extensionDeclaration.range.upperBound)
            else { continue }

            emptyExtensions.append(extensionDeclaration)
        }

        for emptyExtension in emptyExtensions {
            emptyExtension.remove()
        }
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
