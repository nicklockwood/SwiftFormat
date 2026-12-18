//
//  WrapArguments.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 11/23/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Normalize argument wrapping style
    static let wrapArguments = FormatRule(
        help: "Align wrapped function arguments or collection elements.",
        orderAfter: [.wrap],
        options: ["wrap-arguments", "wrap-parameters", "wrap-collections", "closing-paren", "call-site-paren",
                  "wrap-return-type", "wrap-conditions", "wrap-type-aliases", "wrap-generic-requirements",
                  "wrap-where-clause", "wrap-effects", "wrap-string-interpolation", "allow-partial-wrapping"],
        sharedOptions: ["indent", "trim-whitespace", "linebreaks",
                        "tab-width", "max-width", "list-wrap-threshold", "smart-tabs", "asset-literals", "wrap-ternary",
                        "no-wrap-operators"]
    ) { formatter in
        formatter.wrapCollectionsAndArguments(completePartialWrapping: true,
                                              wrapSingleArguments: true)
    } examples: {
        """
        **NOTE:** For backwards compatibility with previous versions, if no value is
        provided for `--wrap-parameters`, the value for `--wrap-arguments` will be used.

        `--wrap-arguments before-first`

        ```diff
        - foo(bar: Int,
        -     baz: String)

        + foo(
        +   bar: Int,
        +   baz: String
        + )
        ```

        ```diff
        - class Foo<Bar,
        -           Baz>

        + class Foo<
        +   Bar,
        +   Baz
        + >
        ```

        `--wrap-parameters after-first`

        ```diff
        - func foo(
        -   bar: Int,
        -   baz: String
        - ) {
            ...
          }

        + func foo(bar: Int,
        +          baz: String)
        + {
            ...
          }
        ```

        `--wrap-collections before-first`:

        ```diff
        - let foo = [bar,
                     baz,
        -            quuz]

        + let foo = [
        +   bar,
            baz,
        +   quuz
        + ]
        ```

        `--wrap-generic-requirements before-first`:

        ```diff
        - extension Foo where Bar: Baaz, Quux: Quuz {}
        + extension Foo where
        +     Bar: Baaz,
        +     Quux: Quuz {}
        ```

        `--wrap-where-clause if-multiline`:

        ```diff
        - extension Foo: Bar where Baaz: Quux,
        + extension Foo: Bar
        +     where Baaz: Quux,
              Quuz: Corge {}
        ```
        """
    }
}
