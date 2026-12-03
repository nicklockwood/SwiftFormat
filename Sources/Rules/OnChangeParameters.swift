//
//  OnChangeParameters.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-11-20.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Prefer the `onChange(of:)` closure with no parameters when the old and new values are unused
    static let onChangeParameters = FormatRule(
        help: """
        Prefer the SwiftUI `onChange(of:)` closure with no parameters
        when neither the old value nor the new value is used.
        """,
        disabledByDefault: true
    ) { formatter in
        formatter.forEach(.identifier("onChange")) { onChangeIndex, _ in
            guard let onChange = formatter.parseOnChangeWithTwoParameters(at: onChangeIndex),
                  formatter.parametersAreUnused(in: onChange)
            else { return }

            formatter.removeClosureArguments(in: onChange.argumentsRange)
        }
    } examples: {
        """
        ```diff
          ScrollView { content }
        -   .onChange(of: store.items) { _, _ in
        +   .onChange(of: store.items) {
              scrollToBottom()
            }
        ```

        The closure is preserved when it uses the old value or the new value:

        ```swift
        Toggle("Notifications", isOn: $isOn)
          .onChange(of: isOn) { _, newValue in
            service.update(isEnabled: newValue)
          }
        ```
        """
    }
}

extension Formatter {
    /// A SwiftUI `onChange(of:initial:_:)` call with a trailing closure
    /// that takes the old value and the new value: `{ oldValue, newValue in ... }`
    struct OnChangeWithTwoParameters {
        /// The index of the `{` token of the trailing closure
        let closureStartIndex: Int
        /// The range of the closure arguments, from the first argument to the `in` keyword
        let argumentsRange: ClosedRange<Int>
        /// The names of the two closure arguments, each of which may be `_`
        let parameterNames: [String]
    }

    /// Parses the `onChange(of:initial:_:)` call at the given `onChange` identifier,
    /// if its trailing closure is of the form `{ oldValue, newValue in ... }`.
    func parseOnChangeWithTwoParameters(at onChangeIndex: Int) -> OnChangeWithTwoParameters? {
        guard let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: onChangeIndex),
              tokens[dotIndex].isOperator("."),
              let startOfArguments = index(of: .nonSpaceOrCommentOrLinebreak, after: onChangeIndex),
              tokens[startOfArguments] == .startOfScope("("),
              let endOfArguments = endOfScope(at: startOfArguments)
        else { return nil }

        // The call must be `onChange(of: value) { ... }` or `onChange(of: value, initial: bool) { ... }`
        let arguments = parseFunctionCallArguments(startOfScope: startOfArguments)
        guard let observedValue = arguments.first,
              observedValue.label == "of",
              let closure = arguments.last,
              closure.label == nil,
              closure.valueRange.lowerBound > endOfArguments,
              arguments.dropFirst().dropLast().map(\.label) == Array(["initial"].prefix(arguments.count - 2))
        else { return nil }

        // Other libraries define `onChange(of:)` methods where the value is a key path or closure
        // and the two-argument closure is the only supported form, so only handle plain values.
        guard !tokens[observedValue.valueRange.lowerBound].isOperator("\\"),
              tokens[observedValue.valueRange.lowerBound] != .startOfScope("{")
        else { return nil }

        // The closure must be exactly `{ oldValue, newValue in`, with no capture list, attributes, or types
        let closureStartIndex = closure.valueRange.lowerBound
        guard let closureArguments = parseClosureArguments(at: closureStartIndex),
              closureArguments.captureListRange == nil,
              closureArguments.globalActorIndex == nil,
              closureArguments.returnTypeRange == nil,
              closureArguments.argumentIndices.count == 2,
              let parametersRange = closureArguments.parametersRange,
              parametersRange.lowerBound == closureArguments.argumentIndices[0],
              index(of: .nonSpaceOrLinebreak, after: parametersRange.upperBound) == closureArguments.inKeywordIndex,
              !tokens[parametersRange].contains(where: \.isComment)
        else { return nil }

        return OnChangeWithTwoParameters(
            closureStartIndex: closureStartIndex,
            argumentsRange: parametersRange.lowerBound ... closureArguments.inKeywordIndex,
            parameterNames: closureArguments.argumentIndices.map { tokens[$0].unescaped() }
        )
    }

    /// Whether neither of the closure parameters is used in the body of the closure
    func parametersAreUnused(in onChange: OnChangeWithTwoParameters) -> Bool {
        guard let endOfClosure = endOfScope(at: onChange.closureStartIndex) else { return false }
        let bodyRange = (onChange.argumentsRange.upperBound + 1) ..< endOfClosure
        let parameterNames = onChange.parameterNames.filter { $0 != "_" }

        for index in bodyRange where tokens[index].isIdentifier && parameterNames.contains(tokens[index].unescaped()) {
            // `foo.newValue` and `foo(newValue: bar)` aren't usages of the closure parameter
            if last(.nonSpaceOrCommentOrLinebreak, before: index)?.isOperator(".") == true {
                continue
            }
            if next(.nonSpaceOrCommentOrLinebreak, after: index) == .delimiter(":"),
               currentScope(at: index) == .startOfScope("(")
            {
                continue
            }
            return false
        }

        return true
    }

    /// Removes the closure arguments in the given range, which ends with the `in` keyword,
    /// along with the whitespace that separated them from the rest of the closure.
    func removeClosureArguments(in argumentsRange: ClosedRange<Int>) {
        removeTokens(in: argumentsRange)

        // `{ _, _ in foo() }` -> `{ foo() }` and `{ _, _ in⏎` -> `{⏎`
        var index = argumentsRange.lowerBound
        if token(at: index - 1)?.isSpace == true, token(at: index)?.isSpaceOrLinebreak == true {
            removeToken(at: index - 1)
            index -= 1
        }

        // `{⏎ _, _ in⏎ foo()` -> `{⏎ foo()`
        if token(at: index - 1)?.isLinebreak == true, token(at: index)?.isLinebreak == true {
            removeToken(at: index)
        }
    }
}
