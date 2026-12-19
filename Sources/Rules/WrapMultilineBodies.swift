//
//  WrapMultilineBodies.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 12/19/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let wrapMultilineBodies = FormatRule(
        help: "Wrap inline portions of multiline statement, declaration, closure and switch case bodies onto their own lines.",
        orderAfter: [.semicolons, .wrap, .wrapArguments],
        sharedOptions: ["linebreaks", "indent", "indent-case", "wrap-string-interpolation"]
    ) { formatter in
        formatter.forEachToken(where: {
            [.startOfScope("{"), .endOfScope("case"), .endOfScope("default")].contains($0)
        }) { i, token in
            if token == .startOfScope("{") {
                formatter.wrapMultilineBraceBody(at: i)
            } else {
                formatter.wrapCaseBody(at: i, multilineOnly: true)
            }
        }
    } examples: {
        """
        ```diff
        - if foo { bar()
        + if foo {
        +     bar()
              baz()
          }
        ```

        ```diff
        - values.map { value in bar(value)
        + values.map { value in
        +     bar(value)
              baz(value)
          }
        ```

        ```diff
        - case .foo: bar()
        + case .foo:
        +     bar()
              baz()
        ```
        """
    }
}
