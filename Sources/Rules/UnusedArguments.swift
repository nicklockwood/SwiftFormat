//
//  UnusedArguments.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 1/3/17.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Replace unused arguments with an underscore
    static let unusedArguments = FormatRule(
        help: "Mark unused function arguments with `_`.",
        options: ["strip-unused-args"]
    ) { formatter in
        guard !formatter.options.fragment else { return }

        // Function arguments
        formatter.forEach(.keyword) { i, token in
            guard formatter.options.stripUnusedArguments != .closureOnly,
                  token.isFunctionDeclarationKeyword
            else { return }

            // In subscripts and operators, external function labels are unnecessary
            let isOperator = (token.string == "subscript") ||
                (token.string == "func" && formatter.next(.nonSpaceOrCommentOrLinebreak, after: i)?.isOperator == true)

            guard let declaration = formatter.parseFunctionDeclaration(keywordIndex: i),
                  let bodyRange = declaration.bodyRange
            else { return }

            var arguments = declaration.arguments.filter { $0.internalLabel != nil }
            var argNames = arguments.compactMap(\.internalLabel)

            formatter.removeUsed(from: &argNames, with: &arguments, in: bodyRange.lowerBound + 1 ..< bodyRange.upperBound)

            // An argument named in a lifetime attribute is used, even if the body doesn't reference it
            let startOfAttributes = formatter.startOfModifiers(at: i, includingAttributes: true)
            for attributeIndex in startOfAttributes ..< i where ["@_lifetime", "@lifetime"].contains(formatter.tokens[attributeIndex].string) {
                // An attribute without arguments ends at its own index
                guard let endOfAttribute = formatter.endOfAttribute(at: attributeIndex),
                      endOfAttribute > attributeIndex
                else { continue }
                for index in attributeIndex + 1 ... endOfAttribute {
                    if case .identifier = formatter.tokens[index],
                       let nameIndex = argNames.firstIndex(of: formatter.tokens[index].unescaped())
                    {
                        argNames.remove(at: nameIndex)
                        arguments.remove(at: nameIndex)
                    }
                }
            }

            // Also simplify arguments already written as `_ _:`, preserving any intervening comments.
            arguments += declaration.arguments.filter { argument in
                guard argument.internalLabel == nil, argument.externalLabel == nil,
                      let externalLabelIndex = argument.externalLabelIndex
                else { return false }
                return formatter.index(of: .comment, in: externalLabelIndex + 1 ..< argument.internalLabelIndex) == nil
            }

            for argument in arguments.sorted(by: { $0.internalLabelIndex > $1.internalLabelIndex })
                where formatter.isEnabled(at: argument.internalLabelIndex)
            {
                // In subscripts and operators, external function labels are unnecessary
                if isOperator {
                    // Convert `_ name:` to just `_:`
                    if let externalLabelIndex = argument.externalLabelIndex, argument.externalLabel == nil {
                        formatter.removeTokens(in: (externalLabelIndex + 1) ... argument.internalLabelIndex)
                    }

                    // Convert `name:` to just `_:`
                    else {
                        formatter.replaceToken(at: argument.internalLabelIndex, with: .identifier("_"))
                    }
                }

                // When using --stripunusedargs unnamed-only, only remove the internal label
                // when the external label is already explicitly removed.
                else if formatter.options.stripUnusedArguments == .unnamedOnly {
                    // Convert `_ name:` to just `_:`
                    if let externalLabelIndex = argument.externalLabelIndex, argument.externalLabel == nil {
                        formatter.removeTokens(in: (externalLabelIndex + 1) ... argument.internalLabelIndex)
                    }
                }

                else {
                    // Convert `_ name:` to just `_:`
                    if let externalLabelIndex = argument.externalLabelIndex, argument.externalLabel == nil {
                        formatter.removeTokens(in: (externalLabelIndex + 1) ... argument.internalLabelIndex)
                    }

                    // Convert `name:` to `name _:`,
                    else if argument.externalLabelIndex == nil, !isOperator {
                        formatter.insert([.space(" "), .identifier("_")], at: argument.internalLabelIndex + 1)
                    }

                    // Convert `in name:` to `in _:`
                    else {
                        formatter.replaceToken(at: argument.internalLabelIndex, with: .identifier("_"))
                    }
                }
            }
        }

        // For loop variables (only when --strip-unused-args is "always")
        if formatter.options.stripUnusedArguments == .all {
            formatter.forEach(.keyword("for")) { i, _ in
                // Find the "in" keyword that belongs to this for loop
                guard let inIndex = formatter.index(of: .keyword("in"), after: i) else { return }

                // Collect binding names between "for" and "in"
                var argNames = [String]()
                var nameIndexes = [Int]()
                guard var index = formatter.startOfForLoopPattern(after: i) else { return }
                while index < inIndex {
                    switch formatter.tokens[index] {
                    case .keyword("case"):
                        // Skip `for case .foo in ...` pattern-matching for loops
                        return
                    case .identifier("await"), .keyword("await"):
                        // Skip `for await ...` async sequence iteration marker
                        break
                    case .identifier:
                        let name = formatter.tokens[index].unescaped()
                        guard name != "_" else { break }
                        argNames.append(name)
                        nameIndexes.append(index)
                    case .delimiter(":"):
                        // In a tuple pattern the name before `:` is a label (e.g. `for (key: k, value: v) in`)
                        if let scope = formatter.startOfScope(at: index), scope > i {
                            if let lastIndex = nameIndexes.last,
                               lastIndex == formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: index)
                            {
                                argNames.removeLast()
                                nameIndexes.removeLast()
                            }
                            break
                        }
                        // Skip type annotation after `:` (e.g. `for x: CGFloat? in`)
                        if let typeStart = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
                           let type = formatter.parseType(at: typeStart)
                        {
                            index = type.range.upperBound
                        }
                    default:
                        break
                    }
                    index += 1
                }

                guard !argNames.isEmpty else { return }

                // Find the loop body
                guard let bodyStart = formatter.startOfForLoopBody(after: inIndex),
                      let bodyEnd = formatter.endOfScope(at: bodyStart) else { return }

                // Check usage in the body
                formatter.removeUsed(from: &argNames, with: &nameIndexes, in: bodyStart + 1 ..< bodyEnd)

                // Check usage in the `where` clause (if present)
                if let whereIndex = formatter.index(of: .keyword("where"), after: inIndex),
                   whereIndex < bodyStart
                {
                    formatter.removeUsed(from: &argNames, with: &nameIndexes, in: whereIndex + 1 ..< bodyStart)
                }

                // Replace unused bindings with `_`
                for nameIndex in nameIndexes.reversed() where formatter.isEnabled(at: nameIndex) {
                    formatter.replaceToken(at: nameIndex, with: .identifier("_"))
                }
            }
        }

        // Closure arguments
        formatter.forEach(.keyword("in")) { i, _ in
            var argNames = [String]()
            var nameIndexPairs = [(Int, Int)]()
            guard let start = formatter.index(of: .startOfScope("{"), before: i) else {
                return
            }
            var index = i - 1
            var argCountStack = [0]
            while index > start {
                let token = formatter.tokens[index]
                switch token {
                case .endOfScope("}"):
                    return
                case .endOfScope("]"):
                    // TODO: handle unused capture list arguments
                    index = formatter.index(of: .startOfScope("["), before: index) ?? index
                case .endOfScope(")"):
                    argCountStack.append(argNames.count)
                case .startOfScope("("):
                    argCountStack.removeLast()
                case .delimiter(","):
                    argCountStack[argCountStack.count - 1] = argNames.count
                case .identifier("async") where
                    formatter.last(.nonSpaceOrLinebreak, before: index)?.isIdentifier == true:
                    fallthrough
                case .operator("->", .infix), .keyword("throws"):
                    // Everything after this was part of return value
                    let count = argCountStack.last ?? 0
                    argNames.removeSubrange(count ..< argNames.count)
                    nameIndexPairs.removeSubrange(count ..< nameIndexPairs.count)
                case let .keyword(name) where !token.isAttribute && !token.isMacro && name != "inout":
                    return
                case .identifier:
                    guard argCountStack.count < 3,
                          let prevToken = formatter.last(.nonSpaceOrCommentOrLinebreak, before: index), [
                              .delimiter(","), .startOfScope("("), .startOfScope("{"), .endOfScope("]"),
                          ].contains(prevToken), let scopeStart = formatter.index(of: .startOfScope, before: index),
                          ![.startOfScope("["), .startOfScope("<")].contains(formatter.tokens[scopeStart])
                    else {
                        break
                    }
                    let name = token.unescaped()
                    if let nextIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
                       let nextToken = formatter.token(at: nextIndex), case .identifier = nextToken,
                       formatter.next(.nonSpaceOrCommentOrLinebreak, after: nextIndex) == .delimiter(":")
                    {
                        let internalName = nextToken.unescaped()
                        if internalName != "_" {
                            argNames.append(internalName)
                            nameIndexPairs.append((index, nextIndex))
                        }
                    } else if name != "_" {
                        argNames.append(name)
                        nameIndexPairs.append((index, index))
                    }
                default:
                    break
                }
                index -= 1
            }
            guard !argNames.isEmpty, let bodyEndIndex = formatter.index(of: .endOfScope("}"), after: i) else {
                return
            }
            formatter.removeUsed(from: &argNames, with: &nameIndexPairs, in: i + 1 ..< bodyEndIndex)
            for pair in nameIndexPairs where formatter.isEnabled(at: pair.1) {
                if case .identifier("_") = formatter.tokens[pair.0], pair.0 != pair.1 {
                    formatter.removeToken(at: pair.1)
                    if formatter.tokens[pair.1 - 1] == .space(" ") {
                        formatter.removeToken(at: pair.1 - 1)
                    }
                } else {
                    formatter.replaceToken(at: pair.1, with: .identifier("_"))
                }
            }
        }
    } examples: {
        """
        ```diff
        - func foo(bar: Int, baz: String) {
            print("Hello \\(baz)")
          }

        + func foo(bar _: Int, baz: String) {
            print("Hello \\(baz)")
          }
        ```

        ```diff
        - request { response, data in
            self.data += data
          }

        + request { _, data in
            self.data += data
          }
        ```

        ```diff
        - for (key, value) in dictionary {
            print(key)
          }

        + for (key, _) in dictionary {
            print(key)
          }
        ```
        """
    }
}
