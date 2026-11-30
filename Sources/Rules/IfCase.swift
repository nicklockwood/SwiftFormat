//
//  IfCase.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 10/23/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let ifCase = FormatRule(
        help: "Convert if case statements to switch statements or expressions.",
        options: ["exhaustive-only"],
        sharedOptions: ["linebreaks", "indent", "indent-case", "wrap-string-interpolation"]
    ) { formatter in
        formatter.forEach(.keyword("if")) { ifIndex, _ in
            formatter.convertIfCaseToSwitch(at: ifIndex, exhaustiveOnly: formatter.options.exhaustiveOnly)
        }
    } examples: {
        """
        `--exhaustive-only true`:

        ```diff
        - if case let .success(value) = result {
        + switch result {
        + case let .success(value):
              handle(value)
        - } else {
        + default:
              handle(fallback)
          }
        ```

        `--exhaustive-only false`:

        ```diff
        - if case let .success(value) = result {
        + switch result {
        + case let .success(value):
              handle(value)
        + default:
        +     break
          }
        ```
        """
    }
}
