//
//  PreferForLoop.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 8/12/23.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let preferForLoop = FormatRule(
        help: "Convert functional `forEach` calls to for loops.",
        options: ["anonymous-for-each", "single-line-for-each"]
    ) { formatter in
        // Project types with their own `forEach` method, which may not conform to `Sequence`
        let project = formatter.tokens.contains(.identifier("forEach")) ? formatter.projectIndexOrCurrentFile() : nil
        let customForEachTypes = project.map(formatter.typesDeclaringForEach) ?? []
        // Bindings are also needed to find implicitly unwrapped optionals, like `var foo: Foo!`
        let mayDeclareImplicitlyUnwrappedOptionals = project != nil && formatter.tokens.contains(.operator("!", .postfix))
        let bindings = customForEachTypes.isEmpty && !mayDeclareImplicitlyUnwrappedOptionals
            ? [:] : formatter.explicitBindingTypes()
        let customForEachProperties = project.map {
            formatter.properties(ofTypeIn: customForEachTypes, in: $0)
        } ?? []
        // Computed on first use, since most files don't need them
        var implicitlyUnwrappedProperties: [SourceFileIndex.PropertyDeclaration]?
        formatter.forEach(.identifier("forEach")) { forEachIndex, _ in
            // Make sure this is a function call preceded by a `.`
            guard let functionCallDotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: forEachIndex),
                  formatter.tokens[functionCallDotIndex] == .operator(".", .infix),
                  let indexAfterForEach = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: forEachIndex),
                  let indexBeforeFunctionCallDot = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: functionCallDotIndex)
            else { return }

            // Parse either `{ ... }` or `({ ... })` using the shared helper
            guard let args = formatter.parseFunctionCallArguments(after: forEachIndex),
                  args.count == 1,
                  let closureArg = args.first,
                  formatter.tokens[closureArg.valueRange.lowerBound] == .startOfScope("{"),
                  formatter.tokens[closureArg.valueRange.upperBound] == .endOfScope("}")
            else { return }

            let closureOpenBraceIndex = closureArg.valueRange.lowerBound
            let closureCloseBraceIndex = closureArg.valueRange.upperBound

            let isTrailingClosure = formatter.tokens[indexAfterForEach] == .startOfScope("{")
            let forEachCallCloseParenIndex: Int? = isTrailingClosure
                ? nil
                : formatter.endOfScope(at: indexAfterForEach)

            // Abort early for single-line loops
            guard !formatter.options.preserveSingleLineForEach || formatter
                .tokens[closureOpenBraceIndex ..< closureCloseBraceIndex].contains(where: \.isLinebreak)
            else { return }

            // A for loop cannot preserve a closure's attributes or capture list.
            guard let first = formatter.next(.nonSpaceOrCommentOrLinebreak, after: closureOpenBraceIndex),
                  !first.isAttribute, first != .startOfScope("[")
            else { return }

            // Parse the value that `forEach` is being called on
            let forLoopSubjectRange: ClosedRange<Int>
            var forLoopSubjectIdentifier: String?

            // Parse a functional chain backwards from the `forEach` token
            var currentIndex = forEachIndex

            while let previousDotIndex = formatter.index(of: .nonSpaceOrLinebreak, before: currentIndex),
                  formatter.tokens[previousDotIndex] == .operator(".", .infix),
                  let tokenBeforeDotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: previousDotIndex)
            {
                guard let startOfChainComponent = formatter.startOfChainComponent(at: tokenBeforeDotIndex, forLoopSubjectIdentifier: &forLoopSubjectIdentifier) else {
                    // If we parse a dot we expect to parse at least one additional component in the chain.
                    // Otherwise we'd have a malformed chain that starts with a dot, so abort.
                    return
                }

                currentIndex = startOfChainComponent
            }

            guard currentIndex != forEachIndex else { return }

            let isUnsafe: Bool
            if let unsafeIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: currentIndex),
               formatter.isUnsafeExpression(at: unsafeIndex)
            {
                isUnsafe = true
                currentIndex = unsafeIndex
            } else {
                isUnsafe = false
            }
            forLoopSubjectRange = currentIndex ... indexBeforeFunctionCallDot

            // If there is a `try` before the `forEach` we cannot know if the subject is async/throwing or the body,
            // which makes it impossible to know if we should move it or *remove* it, so we must abort (same for await).
            if let tokenIndexBeforeForLoop = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: currentIndex),
               var prevToken = formatter.token(at: tokenIndexBeforeForLoop)
            {
                if prevToken.isUnwrapOperator {
                    prevToken = formatter.last(.nonSpaceOrComment, before: tokenIndexBeforeForLoop) ?? .space("")
                }
                if [.keyword("try"), .keyword("await")].contains(prevToken) {
                    return
                }

                // A `for` loop is a statement, so we can only convert a `forEach` call
                // that is used as a statement, not one whose result is used in an expression
                // like `let result = foo.forEach { ... }` or `return !foo.forEach { ... }`.
                switch prevToken {
                case .operator(_, .infix), .operator(_, .prefix),
                     .keyword("return"), .keyword("throw"), .identifier("yield"):
                    return
                default:
                    break
                }
            }

            // A `forEach` call inside parens or brackets is a function argument,
            // collection element or tuple element, so it is also an expression.
            if let scope = formatter.currentScope(at: currentIndex),
               [.startOfScope("("), .startOfScope("[")].contains(scope)
            {
                return
            }

            // If the chain includes linebreaks, don't convert it to a for loop.
            //
            // In this case converting something like:
            //
            //  placeholderStrings
            //    .filter { $0.style == .fooBar }
            //    .map { $0.uppercased() }
            //    .forEach { print($0) }
            //
            // to:
            //
            //  for placeholderString in placeholderStrings
            //    .filter { $0.style == .fooBar }
            //    .map { $0.uppercased() } { print($0) }
            //
            // would be a pretty obvious downgrade.
            if formatter.tokens[forLoopSubjectRange].contains(where: \.isLinebreak) {
                return
            }

            if formatter.isForEachCall(
                on: forLoopSubjectRange, ofTypeIn: customForEachTypes,
                bindings: bindings, properties: customForEachProperties
            ) {
                return
            }

            // A collection literal of implicitly unwrapped optionals is inferred as an array
            // of optionals in a for loop, but `forEach` unwraps the elements for its closure.
            if formatter.tokens[forLoopSubjectRange].contains(.startOfScope("[")) {
                if implicitlyUnwrappedProperties == nil {
                    implicitlyUnwrappedProperties = project.map {
                        $0.propertyDeclarations().filter { !$0.isStatic && $0.type?.hasSuffix("!") == true }
                    } ?? []
                }
                if formatter.containsImplicitlyUnwrappedLiteralElement(
                    in: forLoopSubjectRange, bindings: bindings,
                    properties: implicitlyUnwrappedProperties ?? []
                ) {
                    return
                }
            }

            // The names of the argument to the `forEach` closure.
            // e.g. `["foo"]` in `forEach { foo in ... }`
            // or `["foo, bar"]` in `forEach { (foo: Foo, bar: Bar) in ... }`
            let forEachValueNames: [String]
            let inKeywordIndex: Int?
            let isAnonymousClosure: Bool

            if let closureArguments = formatter.parseClosureArguments(at: closureOpenBraceIndex) {
                // A closure with an explicit but empty argument list (e.g. `{ () in ... }`) has no
                // element binding to use as the loop variable, so we can't convert it to a for loop.
                guard !closureArguments.argumentIndices.isEmpty else { return }

                isAnonymousClosure = false
                forEachValueNames = closureArguments.argumentIndices.map { formatter.tokens[$0].string }
                inKeywordIndex = closureArguments.inKeywordIndex

                // Dollar-prefixed parameters such as `$element` are invalid in
                // for loop syntax, so we can't convert it to a for loop.
                guard !forEachValueNames.contains(where: { $0.hasPrefix("$") }) else { return }
            } else {
                isAnonymousClosure = true
                inKeywordIndex = nil

                if formatter.options.preserveAnonymousForEach {
                    return
                }

                // We can't introduce an identifier that matches a keyword or already exists in
                // the loop body so choose the first eligible option from a set of potential names
                var eligibleValueNames = ["item", "element", "value"]
                if var identifier = forLoopSubjectIdentifier?.singularized(), !identifier.isSwiftKeyword {
                    eligibleValueNames = [identifier] + eligibleValueNames
                }

                // The chosen name shouldn't already exist in the closure body
                guard let chosenValueName = eligibleValueNames.first(where: { name in
                    !formatter.tokens[closureOpenBraceIndex ... closureCloseBraceIndex].contains(where: { $0.string == name })
                }) else { return }

                forEachValueNames = [chosenValueName]
            }

            // A `return` inside a nested loop would become a `continue` of that inner loop
            let nestedLoopBodies = formatter.loopBodies(in: closureOpenBraceIndex, closureCloseBraceIndex)

            // Validate that the closure body is eligible to be converted to a for loop
            for closureBodyIndex in closureOpenBraceIndex ... closureCloseBraceIndex {
                guard !formatter.indexIsWithinNestedClosure(closureBodyIndex, startOfScopeIndex: closureOpenBraceIndex) else { continue }

                // We can only handle anonymous closures that just use $0, since we don't have good names to
                // use for other arguments like $1, $2, etc. If the closure has an anonymous argument
                // other than just $0 then we have to ignore it.
                if formatter.tokens[closureBodyIndex].string.hasPrefix("$"),
                   let intValue = Int(formatter.tokens[closureBodyIndex].string.dropFirst()),
                   intValue != 0
                {
                    return
                }

                // We can convert `return`s to `continue`, but only when `return` is the last token in the scope.
                // It's legal to write something like `return print("foo")` in a `forEach` as long as
                // you're still returning a `Void` value. Since `continue print("foo")` isn't legal,
                // we should just ignore this closure.
                if formatter.tokens[closureBodyIndex] == .keyword("return"),
                   nestedLoopBodies.contains(where: { $0.contains(closureBodyIndex) })
                {
                    return
                }

                if formatter.tokens[closureBodyIndex] == .keyword("return"),
                   let tokenAfterReturnKeyword = formatter.next(.nonSpaceOrComment, after: closureBodyIndex),
                   !(tokenAfterReturnKeyword.isLinebreak || tokenAfterReturnKeyword == .endOfScope("}"))
                {
                    return
                }
            }

            // Start updating the `forEach` call to a `for .. in .. {` loop
            for closureBodyIndex in closureOpenBraceIndex ... closureCloseBraceIndex {
                guard !formatter.indexIsWithinNestedClosure(closureBodyIndex, startOfScopeIndex: closureOpenBraceIndex) else { continue }

                // The for loop won't have any `$0` identifiers anymore, so we have to
                // update those to the value at the current loop index
                if isAnonymousClosure, formatter.tokens[closureBodyIndex].string == "$0" {
                    formatter.replaceToken(at: closureBodyIndex, with: .identifier(forEachValueNames[0]))
                }

                // In a `forEach` closure, `return` continues to the next loop iteration.
                // To get the same behavior in a for loop we convert `return`s to `continue`s.
                if formatter.tokens[closureBodyIndex] == .keyword("return") {
                    formatter.replaceToken(at: closureBodyIndex, with: .keyword("continue"))
                }
            }

            if let forEachCallCloseParenIndex {
                formatter.removeToken(at: forEachCallCloseParenIndex)
            }

            // Construct the new for loop
            var newTokens: [Token] = [
                .keyword("for"),
                .space(" "),
            ]
            if isUnsafe {
                newTokens.append(contentsOf: [.identifier("unsafe"), .space(" ")])
            }

            let forEachValueNameTokens: [Token]
            if forEachValueNames.count == 1 {
                newTokens.append(.identifier(forEachValueNames[0]))
            } else {
                newTokens.append(contentsOf: tokenize("(\(forEachValueNames.joined(separator: ", ")))"))
            }

            newTokens.append(contentsOf: [
                .space(" "),
                .keyword("in"),
                .space(" "),
            ])

            newTokens.append(contentsOf: formatter.tokens[forLoopSubjectRange])

            newTokens.append(contentsOf: [
                .space(" "),
                .startOfScope("{"),
            ])

            formatter.replaceTokens(
                in: (forLoopSubjectRange.lowerBound) ... (inKeywordIndex ?? closureOpenBraceIndex),
                with: newTokens
            )
        }
    } examples: {
        """
        ```diff
          let strings = ["foo", "bar", "baaz"]
        - strings.forEach { placeholder in
        + for placeholder in strings {
              print(placeholder)
          }

          // Supports anonymous closures
        - strings.forEach {
        -     print($0)
        + for string in strings {
        +     print(string)
          }

          // Doesn't affect long multiline functional chains
          placeholderStrings
              .filter { $0.style == .fooBar }
              .map { $0.uppercased() }
              .forEach { print($0) }
        ```
        """
    }
}

extension Formatter {
    /// The project index, or an index of the current file if there is none
    func projectIndexOrCurrentFile() -> ProjectIndex {
        let path = (currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")).standardizedFileURL.path
        return projectIndex(requiring: [.declarations]).flatMap {
            $0.files[path]?.moduleIdentifiers.isEmpty == false ? $0 : nil
        } ?? ProjectIndex(files: [path: makeSourceFileIndex(
            from: sourceCode(for: tokens), moduleIdentifiers: ["SwiftFormat.CurrentFile"],
            includeFunctionReferences: false, includeSymbolReferences: false
        )])
    }

    /// The types in the project with an instance member named `forEach`
    func typesDeclaringForEach(in project: ProjectIndex) -> Set<String> {
        let fileURL = currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")
        return Set(project.memberNamesByType(visibleFrom: fileURL).instance.compactMap { type, members in
            members.contains("forEach") ? type : nil
        })
    }

    /// The instance properties in the project declared with one of the given types
    func properties(
        ofTypeIn types: Set<String>,
        in project: ProjectIndex
    ) -> [SourceFileIndex.PropertyDeclaration] {
        guard !types.isEmpty else { return [] }
        return project.propertyDeclarations().filter { property in
            !property.isStatic && property.type.map { types.contains(baseTypeName(of: $0)) } == true
        }
    }

    /// Whether `forEach` is called on a single identifier declared with one of the given types.
    /// Leaving a call unchanged is always safe, so any matching declaration in scope is enough.
    func isForEachCall(
        on subjectRange: ClosedRange<Int>,
        ofTypeIn types: Set<String>,
        bindings: [String: [ExplicitBindingType]],
        properties: [SourceFileIndex.PropertyDeclaration]
    ) -> Bool {
        guard !types.isEmpty, subjectRange.count == 1,
              case let .identifier(name) = tokens[subjectRange.lowerBound]
        else { return false }
        // A local, parameter or property in scope
        if bindings[name, default: []].contains(where: {
            $0.scope?.range.contains(subjectRange.lowerBound) != false && types.contains(baseTypeName(of: $0.type))
        }) {
            return true
        }
        // A property of the enclosing type, which can be declared in another extension or file
        guard properties.contains(where: { $0.name == name }),
              let enclosingType = parseEnclosingType(containing: subjectRange.lowerBound)?.fullyQualifiedName
        else { return false }
        return properties.contains { $0.name == name && $0.declaringType == enclosingType }
    }

    /// Whether the given range contains a collection literal with an element, key or value that is
    /// a variable, parameter or property declared as an implicitly unwrapped optional, like `[a, b]`
    /// for `var a: String!`. Only explicitly typed declarations are detected.
    func containsImplicitlyUnwrappedLiteralElement(
        in range: ClosedRange<Int>,
        bindings: [String: [ExplicitBindingType]],
        properties: [SourceFileIndex.PropertyDeclaration]
    ) -> Bool {
        range.contains { i in
            guard case let .identifier(name) = tokens[i],
                  let startOfLiteral = startOfScope(at: i), range.contains(startOfLiteral),
                  tokens[startOfLiteral] == .startOfScope("["), !isSubscriptOrFunctionCall(at: startOfLiteral),
                  let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: i),
                  [.delimiter(","), .delimiter(":"), .endOfScope("]")].contains(tokens[nextIndex]),
                  var startOfElement = index(of: .nonSpaceOrCommentOrLinebreak, before: i)
            else { return false }

            // Allow `self.foo` as well as `foo`
            if tokens[startOfElement] == .operator(".", .infix) {
                guard let selfIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfElement),
                      tokens[selfIndex] == .identifier("self"),
                      let previousIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: selfIndex)
                else { return false }
                startOfElement = previousIndex
            }
            guard [.startOfScope("["), .delimiter(","), .delimiter(":")].contains(tokens[startOfElement]) else {
                return false
            }

            // A local, parameter or property in scope
            if let binding = bindings[name]?.last(where: { $0.scope?.range.contains(range.lowerBound) != false }) {
                return binding.type.hasSuffix("!")
            }
            // A property of the enclosing type, which can be declared in another extension or file
            guard properties.contains(where: { $0.name == name }),
                  let enclosingType = parseEnclosingType(containing: i)?.fullyQualifiedName
            else { return false }
            return properties.contains { $0.name == name && $0.declaringType == enclosingType }
        }
    }

    /// The type name without ownership modifiers, generic arguments and optionality,
    /// like `Pool` for `inout Pool<Int>?`
    func baseTypeName(of type: String) -> String {
        tokenize(type)
            .drop(while: { $0.isSpace || ["inout", "borrowing", "consuming", "sending", "any", "some"].contains($0.string) })
            .prefix(while: { $0.isIdentifier || $0.isOperator(".") })
            .string
    }

    /// Returns the start index of the chain component ending at the given index
    func startOfChainComponent(at index: Int, forLoopSubjectIdentifier: inout String?) -> Int? {
        // The previous item in a dot chain can either be:
        //  1. an identifier like `foo.`
        //  2. a function call like `foo(...).`
        //  3. a subscript like `foo[...].
        //  4. a trailing closure like `map { ... }`
        //  5. Some other combination of parens / subscript like `(foo).`
        //     or even `foo["bar"]()()`.
        // And any of these can be preceded by one of the others
        switch tokens[index] {
        case let .identifier(identifierName):
            // Allowlist certain dot chain elements that should be ignored.
            // For example, in `foos.reversed().forEach { ... }` we want
            // `forLoopSubjectIdentifier` to be `foos` rather than `reversed`.
            let chainElementsToIgnore = Set([
                "reversed", "sorted", "shuffled", "enumerated", "dropFirst", "dropLast",
                "map", "flatMap", "compactMap", "filter", "reduce", "lazy",
            ])

            if forLoopSubjectIdentifier == nil || chainElementsToIgnore.contains(forLoopSubjectIdentifier ?? "") {
                // Since we have to pick a single identifier to represent the subject of the for loop,
                // just use the last identifier in the chain
                forLoopSubjectIdentifier = identifierName
            }

            return index

        case .endOfScope(")"), .endOfScope("]"):
            let closingParenIndex = index
            guard let startOfScopeIndex = startOfScope(at: closingParenIndex),
                  let previousNonSpaceNonCommentIndex = self.index(of: .nonSpaceOrComment, before: startOfScopeIndex)
            else { return nil }

            if isUnsafeExpression(at: previousNonSpaceNonCommentIndex) {
                return startOfScopeIndex
            }

            // When we find parens for a function call or braces for a subscript,
            // continue parsing at the previous non-space non-comment token.
            //  - If the previous token is a newline then this isn't a function call
            //    and we'd stop parsing. `foo   ()` is a function call but `foo\n()` isn't.
            return startOfChainComponent(at: previousNonSpaceNonCommentIndex, forLoopSubjectIdentifier: &forLoopSubjectIdentifier) ?? startOfScopeIndex

        case .endOfScope("}"):
            // Stop parsing if we reach a trailing closure.
            // Converting this to a for loop would result in unusual looking syntax like
            // `for string in strings.map { $0.uppercased() } { print(string) }`
            // which causes a warning to be emitted: "trailing closure in this context is
            // confusable with the body of the statement; pass as a parenthesized argument
            // to silence this warning".
            return nil

        default:
            return nil
        }
    }
}

extension Formatter {
    /// The bodies of the `for`, `while` and `repeat` loops in the given closure,
    /// excluding loops in nested closures.
    func loopBodies(in closureOpenBraceIndex: Int, _ closureCloseBraceIndex: Int) -> [ClosedRange<Int>] {
        var bodies = [ClosedRange<Int>]()
        for index in closureOpenBraceIndex + 1 ..< closureCloseBraceIndex {
            guard !indexIsWithinNestedClosure(index, startOfScopeIndex: closureOpenBraceIndex) else { continue }

            let bodyStart: Int?
            switch tokens[index] {
            case .keyword("for"):
                bodyStart = self.index(of: .keyword("in"), after: index).flatMap { startOfForLoopBody(after: $0) }
            case .keyword("while"):
                // The `while` of a `repeat { ... } while` loop has no body of its own
                if let previousIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
                   tokens[previousIndex] == .endOfScope("}"),
                   let previousScopeStart = startOfScope(at: previousIndex),
                   last(.nonSpaceOrCommentOrLinebreak, before: previousScopeStart) == .keyword("repeat")
                {
                    bodyStart = nil
                } else {
                    bodyStart = self.index(of: .startOfScope("{"), after: index)
                }
            case .keyword("repeat"):
                bodyStart = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index)
            default:
                bodyStart = nil
            }

            if let bodyStart, tokens[bodyStart] == .startOfScope("{"),
               bodyStart < closureCloseBraceIndex,
               let bodyEnd = endOfScope(at: bodyStart)
            {
                bodies.append(bodyStart ... bodyEnd)
            }
        }
        return bodies
    }
}
