//
//  PreferLazyMap.swift
//  SwiftFormat
//
//  Created by Jon Parise on 8/19/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let preferLazyMap = FormatRule(
        help: "Prefer `lazy.map` over `map` before single-pass operations like `min()`.",
        disabledByDefault: true
    ) { formatter in
        guard formatter.tokens.contains(.identifier("map")) else { return }
        let bindings = formatter.explicitBindingTypes()
        let closureAliases = Set(formatter.closureTypealiasNames().map { Token.identifier($0).unescaped() })
        formatter.forEach(.identifier("map")) { mapIndex, _ in
            // Require a member call with a trailing closure: something `.map { ... }`.
            // `.map(transform)` is left alone — detecting where to insert `.lazy` safely across
            // the other call forms isn't worth the added complexity.
            guard let dotBeforeMap = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: mapIndex),
                  formatter.tokens[dotBeforeMap] == .operator(".", .infix),
                  let openBraceIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: mapIndex),
                  formatter.tokens[openBraceIndex] == .startOfScope("{"),
                  let closeBraceIndex = formatter.endOfScope(at: openBraceIndex)
            else { return }

            // Don't insert `.lazy` again if the receiver is already lazy. `lazy` can sit anywhere in
            // the chain — `xs.lazy.filter { ... }.map { ... }` is already lazy — so checking only the
            // token before the `map` would append a second, redundant `.lazy`.
            if formatter.memberCallReceiverIsLazy(endingAt: dotBeforeMap) {
                return
            }

            // An identity `map { $0 }` transforms nothing, so making it lazy saves no work while
            // still requiring `lazy` on the receiver — which only exists on a `Sequence`, and the
            // receiver's type isn't knowable here. Leave these alone: there is nothing to gain, and
            // `map` is defined on plenty of non-`Sequence` types.
            if let onlyBodyIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: openBraceIndex),
               formatter.tokens[onlyBodyIndex] == .identifier("$0"),
               formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: onlyBodyIndex) == closeBraceIndex
            {
                return
            }

            // `lazy.map` stores its transform, so the closure becomes escaping. Where `self` is a
            // reference that turns an implicit `self` member reference — legal in the non-escaping
            // closure eager `map` takes — into "requires explicit use of 'self'", so the rewrite
            // would not compile. A bare name can't be resolved to a member of `self` from the tokens
            // alone, so unless implicit capture is permitted here, bail on any of them.
            guard formatter.closureBodyOnlyReferencesItsArguments(atStartOfScope: openBraceIndex)
                || (formatter.implicitSelfCaptureIsPermittedInEscapingClosure(at: openBraceIndex)
                    && !formatter.closureCapturesNonEscapingValue(atStartOfScope: openBraceIndex, closureAliases: closureAliases))
            else { return }

            // The mapped sequence must be consumed directly by one of the operations that walks it
            // a single time, since those never need the intermediate array an eager `map` allocates.
            guard let dotBeforeConsumer = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: closeBraceIndex),
                  formatter.tokens[dotBeforeConsumer] == .operator(".", .infix),
                  let consumerIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: dotBeforeConsumer),
                  case let .identifier(consumer) = formatter.tokens[consumerIndex],
                  Formatter.lazyMapConsumers.contains(consumer),
                  let callIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: consumerIndex)
            else { return }

            // The consumer has to actually be *called*, either with an argument list (`min()`) or a
            // trailing closure (`allSatisfy { ... }`). This is what limits `first` to `first(where:)`
            // — see `lazyMapConsumers` — and skips an uncalled method reference. A `{` that opens a
            // control-flow body rather than a closure doesn't count, since in that case the consumer
            // is a property access rather than a call.
            let callToken = formatter.tokens[callIndex]
            guard callToken == .startOfScope("(")
                || (callToken == .startOfScope("{") && formatter.isStartOfClosure(at: callIndex))
            else { return }

            // `joined()` has to be passed a separator. Without one it resolves differently on a lazy
            // sequence — to the overload that flattens a sequence of sequences, rather than the
            // `StringProtocol` one — so a `String` result silently becomes a lazy sequence, and any
            // string interpolation of it starts emitting the sequence's description.
            // `joined(separator:)` returns `String` either way.
            if consumer == "joined" {
                guard callToken == .startOfScope("("),
                      !formatter.parseFunctionCallArguments(startOfScope: callIndex).isEmpty
                else { return }
            }

            guard !formatter.closureCapturesInoutClosureParameter(at: openBraceIndex, endingAt: closeBraceIndex)
            else { return }

            // A lazy `map` runs its closure in between the consumer's steps rather than all up front.
            // If the consumer's arguments refer to a name the map closure also uses, the consumer may
            // change it partway through (`offset += 1` in a `reduce` closure), and later elements would
            // then be mapped with the new value. Whether a name is changed can't be told reliably from
            // the tokens alone (a mutating method call changes it too), so leave these alone.
            guard !formatter.consumerCall(at: callIndex, sharesNamesWithClosureAt: openBraceIndex)
            else { return }

            // `AsyncSequence` has `map` and async versions of these consumers, but no `lazy`. Calls to
            // them have to be awaited, so leave an awaited chain alone: its receiver may be one.
            guard !formatter.isAwaited(at: mapIndex) else { return }

            // Combine publishers also have `map` and these consumers, but no `lazy`. Leave the chain
            // alone when the receiver is a publisher or has an explicit non-collection type.
            guard !formatter.memberCallReceiverIsPublisherOrNonCollection(endingAt: dotBeforeMap, bindings: bindings)
            else { return }

            formatter.insert([.identifier("lazy"), .operator(".", .infix)], at: mapIndex)
        }
    } examples: {
        """
        ```diff
        - let minY = vertices.map { $0.y }.min()
        + let minY = vertices.lazy.map { $0.y }.min()

        - let names = users.map { $0.name }.joined(separator: ", ")
        + let names = users.lazy.map { $0.name }.joined(separator: ", ")

        - let hasEmpty = rows.map { $0.title }.contains(where: { $0.isEmpty })
        + let hasEmpty = rows.lazy.map { $0.title }.contains(where: { $0.isEmpty })
        ```
        """
    }
}

extension Formatter {
    /// Return a reference without backticks, keeping `$weight` distinct from a parameter named
    /// `weight`. Only shared-state checks need to consider members qualified with `self.`.
    func mapReference(at index: Int) -> (name: String, isSelfMember: Bool)? {
        guard case let .identifier(spelling) = tokens[index], spelling != "_", !tokens[index].isLiteralIdentifier
        else { return nil }

        // Only numbered names like `$0` are shorthand arguments. `$weight` may be a capture.
        if spelling.hasPrefix("$"), Int(spelling.dropFirst()) != nil {
            return nil
        }
        // A dictionary key is a reference, unlike a call or subscript label.
        if isLabel(at: index) {
            guard let open = startOfScope(at: index), tokens[open] == .startOfScope("["),
                  !isSubscriptOrFunctionCall(at: open)
            else { return nil }
        }
        let name = spelling.hasPrefix("$") ? spelling : tokens[index].unescaped()
        if let dot = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index), tokens[dot].isOperator(".") {
            guard var receiver = self.index(of: .nonSpaceOrCommentOrLinebreak, before: dot) else { return nil }
            // Look through grouping parentheses in `(self).value`, but not a call like `copy(self).value`.
            while tokens[receiver] == .endOfScope(")") {
                guard let open = startOfScope(at: receiver), !isSubscriptOrFunctionCall(at: open),
                      let first = self.index(of: .nonSpaceOrCommentOrLinebreak, after: open),
                      let last = self.index(of: .nonSpaceOrCommentOrLinebreak, before: receiver),
                      first == last || endOfScope(at: first) == last
                else { return nil }
                receiver = last
            }
            guard isReference(to: "self", at: receiver) else { return nil }
            return (name, true)
        }
        return (name, false)
    }

    /// Whether the call starting at `callIndex`, including any trailing closure, refers to a name
    /// that the body of the closure starting at `closureIndex` also refers to, other than the
    /// closure's own arguments.
    func consumerCall(at callIndex: Int, sharesNamesWithClosureAt closureIndex: Int) -> Bool {
        guard let closureEnd = endOfScope(at: closureIndex),
              var callEnd = endOfScope(at: callIndex)
        else { return true }

        if tokens[callIndex] == .startOfScope("("),
           let next = index(of: .nonSpaceOrCommentOrLinebreak, after: callEnd),
           tokens[next] == .startOfScope("{"), isStartOfClosure(at: next),
           let trailingClosureEnd = endOfScope(at: next)
        {
            callEnd = trailingClosureEnd
        }

        let arguments = parseClosureArguments(at: closureIndex)
        let argumentNames = closureLocalNames(arguments)
        let bodyStart = (arguments?.inKeywordIndex ?? closureIndex) + 1

        // The outer token walk can't be re-entered, and references inside nested scopes count too.
        func referencedNames(in range: Range<Int>, excluding locals: Set<String> = []) -> Set<String> {
            Set(tokens[range].indices.compactMap { index in
                guard let reference = mapReference(at: index),
                      reference.isSelfMember || !locals.contains(reference.name)
                else { return nil }
                // Compare projected and wrapped storage only after excluding shadowed names.
                return Token.identifier(reference.name).unescaped()
            })
        }

        let closureNames = referencedNames(in: bodyStart ..< closureEnd, excluding: argumentNames)
        guard !closureNames.isEmpty else { return false }
        return !closureNames.isDisjoint(with: referencedNames(in: callIndex + 1 ..< callEnd))
    }

    /// Whether the closure at `start` captures an `inout` parameter of an enclosing closure: one with an
    /// explicit `inout` type, or the first parameter of the standard `reduce(into:_:)` closure.
    func closureCapturesInoutClosureParameter(at start: Int, endingAt end: Int) -> Bool {
        let arguments = parseClosureArguments(at: start)
        var shadowedNames = closureLocalNames(arguments)
        var inoutNames = Set<String>()
        var scope = start
        while let enclosingScope = startOfScope(at: scope) {
            scope = enclosingScope
            guard tokens[scope] == .startOfScope("{"),
                  let enclosingArguments = parseClosureArguments(at: scope),
                  enclosingArguments.inKeywordIndex < start
            else { continue }

            // An implicit `$0` in the map body belongs to the map, and a parameter copied in
            // the map's capture list is evaluated before entering the escaping closure.
            for argument in enclosingArguments.argumentIndices {
                guard tokens[argument].string != "_",
                      !shadowedNames.contains(tokens[argument].unescaped())
                else { continue }
                let isInout = closureParameterType(at: argument)?.tokens.contains(.keyword("inout"))
                    ?? (argument == enclosingArguments.argumentIndices.first && isReduceIntoClosure(at: scope))
                if isInout {
                    inoutNames.insert(tokens[argument].unescaped())
                }
            }
            shadowedNames.formUnion(closureLocalNames(enclosingArguments))
        }

        guard !inoutNames.isEmpty else { return false }
        var unusedNames = Array(inoutNames)
        var associatedData = unusedNames
        let bodyStart = (arguments?.inKeywordIndex ?? start) + 1
        removeUsed(from: &unusedNames, with: &associatedData,
                   respectingClosureParameterShadowing: true, in: bodyStart ..< end)
        return unusedNames.count < inoutNames.count
    }

    func closureLocalNames(_ arguments: ClosureArguments?) -> Set<String> {
        var names = Set((arguments?.argumentIndices ?? []).compactMap {
            tokens[$0].string == "_" ? nil : tokens[$0].unescaped()
        })
        if let captures = arguments?.captureListRange {
            names.formUnion(parseClosureCaptures(in: captures).map(\.name))
        }
        return names
    }

    /// The explicit type of the closure parameter at the given index, if it has one.
    func closureParameterType(at argument: Int) -> TypeName? {
        guard let colon = index(of: .nonSpaceOrCommentOrLinebreak, after: argument),
              tokens[colon] == .delimiter(":"),
              let typeStart = index(of: .nonSpaceOrCommentOrLinebreak, after: colon)
        else { return nil }
        return parseType(at: typeStart)
    }

    func isReduceIntoClosure(at start: Int) -> Bool {
        guard let preceding = index(of: .nonSpaceOrCommentOrLinebreak, before: start),
              let end = endOfScope(at: start)
        else { return false }

        let argumentIndex: Int
        switch tokens[preceding] {
        case .endOfScope(")"):
            argumentIndex = preceding
        case .startOfScope("("), .delimiter(","), .operator(_, .infix), .operator(_, .prefix),
             .keyword("try"), .keyword("await"):
            argumentIndex = start
        default:
            // A trailing closure attached directly to another callee cannot be the reducer.
            return false
        }

        var enclosingScope = startOfScope(at: argumentIndex)
        while let call = enclosingScope, tokens[call] == .startOfScope("(") {
            if let reducer = reduceIntoArgument(at: call) {
                return reducer.contains(start) && reducer.contains(end)
            }

            // Grouping and operators preserve the context of the reducer argument. A callback
            // passed to a nested call gets its parameter types from that call.
            guard scopeType(at: call) != .functionCall else { return false }
            enclosingScope = startOfScope(at: call)
        }
        return false
    }

    func reduceIntoArgument(at call: Int) -> ClosedRange<Int>? {
        guard let callee = index(of: .nonSpaceOrCommentOrLinebreak, before: call) else { return nil }

        // Overloads with the same signature are treated as possible reducers. The standard
        // method can be called with an implicit receiver or via its compound-name reference.
        let isCompoundReference = isReduceIntoReference(endingAt: callee)
        guard isCompoundReference || (tokens[callee].isIdentifier && tokens[callee].unescaped() == "reduce")
        else { return nil }

        let arguments = parseFunctionCallArguments(startOfScope: call)
        guard arguments.count == 2, arguments[1].label == nil else { return nil }
        let initialLabel = arguments[0].labelIndex.map { tokens[$0].unescaped() }
        guard initialLabel == (isCompoundReference ? nil : "into") else { return nil }
        return arguments[1].valueRange
    }

    func isReduceIntoReference(endingAt index: Int) -> Bool {
        var end = index
        while tokens[end] == .endOfScope(")"),
              let open = startOfScope(at: end), tokens[open] == .startOfScope("(")
        {
            if let method = parseFunctionIdentifier(beforeStartOfScope: open) {
                guard tokens[method].unescaped() == "reduce",
                      let labels = parseFunctionReferenceLabels(at: open),
                      labels.count == 2, let first = labels[0], labels[1] == nil
                else { return false }
                return Token.identifier(first).unescaped() == "into"
            }
            // Look through parentheses grouping the function reference before its invocation.
            guard scopeType(at: open) != .functionCall,
                  let previous = self.index(of: .nonSpaceOrCommentOrLinebreak, before: end),
                  previous > open
            else { return false }
            end = previous
        }
        return false
    }

    /// Whether the receiver of the member call at `dotIndex` may not be a `Sequence`: Combine's
    /// `Sequence.publisher`, or a name declared in this file with an explicit type other than an array,
    /// dictionary or set. Any other receiver's type can't be determined from the tokens.
    func memberCallReceiverIsPublisherOrNonCollection(
        endingAt dotIndex: Int,
        bindings: [String: [ExplicitBindingType]]
    ) -> Bool {
        guard let receiver = index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex),
              case let .identifier(name) = tokens[receiver]
        else { return false }
        if last(.nonSpaceOrCommentOrLinebreak, before: receiver)?.isOperator(".") == true {
            return name == "publisher"
        }
        guard let types = bindings[name], types.count == 1,
              let binding = types.first, !binding.type.isEmpty,
              binding.scope?.range.contains(receiver) != false,
              let type = Formatter(tokenize(binding.type)).parseType(at: 0)
        else { return false }
        return !type.isArray && !type.isDictionary && !type.isSet
    }

    /// Whether the token at `index` is part of an awaited expression: the operand of an `await`, or
    /// the initializer of an `async let`, which is awaited implicitly.
    func isAwaited(at index: Int) -> Bool {
        if let awaitIndex = self.index(of: .keyword("await"), before: index),
           parseExpressionRange(startingAt: awaitIndex)?.contains(index) == true
        {
            return true
        }
        if let letIndex = self.index(of: .keyword("let"), before: index),
           last(.nonSpaceOrCommentOrLinebreak, before: letIndex) == .identifier("async"),
           parsePropertyDeclaration(atIntroducerIndex: letIndex)?.value?.expressionRange.contains(index) == true
        {
            return true
        }
        // Look outward through the parentheses, brackets and string interpolations that `hoistAwait`
        // moves an `await` out of, but not through braces: an `await` doesn't cover a closure body.
        guard let scope = startOfScope(at: index),
              [.startOfScope("("), .startOfScope("[")].contains(tokens[scope]) || tokens[scope].isStringDelimiter
        else { return false }
        return isAwaited(at: scope)
    }

    /// Whether a closure at `index` may refer to members of `self` implicitly even once it is
    /// escaping, which is decided by what `self` is at that point.
    ///
    /// Only a reference — a `class` or `actor` — requires an explicit `self.` in an escaping closure,
    /// so a value type imposes no such requirement, and outside of any type there is no `self` to
    /// capture at all. The innermost enclosing type wins, since that is what `self` refers to.
    ///
    /// `extension` and `protocol` bodies return `false`: the underlying type may well be a class, and
    /// its declaration is usually in another file, so it can't be resolved from here.
    func implicitSelfCaptureIsPermittedInEscapingClosure(at index: Int) -> Bool {
        var scopeIndex = index
        while let startIndex = startOfScope(at: scopeIndex) {
            if isStartOfTypeBody(at: startIndex),
               let keyword = lastSignificantKeyword(at: startIndex, excluding: ["where"])
            {
                return keyword == "struct" || keyword == "enum"
            }
            scopeIndex = startIndex
        }
        // Not inside any type, so there is no `self`.
        return true
    }

    /// Whether the closure starting at `startOfScopeIndex` refers to something an escaping closure
    /// can't capture: `self` in a `mutating` function or `init`, where `self` is `inout`, or an `inout`
    /// or non-escaping closure parameter of an enclosing function.
    ///
    /// A bare name may be a member of `self`, so any bare name in a `mutating` function or `init`
    /// counts. Callers only need this once the body refers to more than its own arguments.
    func closureCapturesNonEscapingValue(atStartOfScope startOfScopeIndex: Int, closureAliases: Set<String>) -> Bool {
        assert(tokens[startOfScopeIndex] == .startOfScope("{"))
        guard let endOfScopeIndex = endOfScope(at: startOfScopeIndex) else { return true }

        // Match the type name in `Operations.Op<Int>` without looking inside type arguments.
        // An optional closure is escaping, even if its wrapped type is an alias.
        func isClosureAlias(_ type: TypeName) -> Bool {
            guard !closureAliases.isEmpty, !type.isOptionalType, let name = last(.identifier, in: type.tokens.indices) else { return false }
            return closureAliases.contains(name.unescaped())
        }

        var nonEscapingNames = Set<String>()
        var scopeIndex = startOfScopeIndex
        while let startIndex = startOfScope(at: scopeIndex) {
            scopeIndex = startIndex
            guard let keywordIndex = indexOfLastSignificantKeyword(at: startIndex, excluding: ["where"]),
                  tokens[keywordIndex].isFunctionDeclarationKeyword,
                  let function = parseFunctionDeclaration(keywordIndex: keywordIndex),
                  function.bodyRange?.lowerBound == startIndex
            else { continue }

            if tokens[keywordIndex] == .keyword("init")
                || modifiersForDeclaration(at: keywordIndex, contains: "mutating")
            {
                return true
            }

            for argument in function.arguments {
                let type = argument.type.withoutParens()
                let isInout = type.tokens.contains(.keyword("inout"))
                let isNonEscapingClosure = (type.isClosure || isClosureAlias(type))
                    && !argument.attributes.contains("@escaping")
                    && !argument.type.tokens.contains(.keyword("@escaping"))
                if isInout || isNonEscapingClosure, let name = argument.internalLabel {
                    nonEscapingNames.insert(name)
                }
            }
        }

        guard !nonEscapingNames.isEmpty else { return false }
        return tokens[startOfScopeIndex + 1 ..< endOfScopeIndex].indices.contains { index in
            guard let reference = mapReference(at: index), !reference.isSelfMember else { return false }
            return nonEscapingNames.contains(reference.name)
        }
    }

    /// Whether the body of the closure starting at `startOfScopeIndex` refers to nothing but its own
    /// arguments — either the implicit `$0` shorthand or names it declares in its parameter list.
    ///
    /// Any other bare name may be an implicit `self` member, which is only legal in a non-escaping
    /// closure, so callers that make a closure escaping must not rewrite when this returns `false`.
    /// Names reached through a `.` (`$0.foo`), argument labels, keywords, and literals are all fine.
    ///
    /// This is deliberately conservative: a bare name that is really a global function or a type
    /// (`hypot($0)`, `String($0)`) is indistinguishable from a member of `self` here, so it is
    /// treated as one.
    func closureBodyOnlyReferencesItsArguments(atStartOfScope startOfScopeIndex: Int) -> Bool {
        assert(tokens[startOfScopeIndex] == .startOfScope("{"))
        guard let endOfScopeIndex = endOfScope(at: startOfScopeIndex) else { return false }

        let arguments = parseClosureArguments(at: startOfScopeIndex)
        let argumentNames = Set((arguments?.argumentIndices ?? []).map { tokens[$0].string })
        let bodyStart = (arguments?.inKeywordIndex ?? startOfScopeIndex) + 1
        return tokens[bodyStart ..< endOfScopeIndex].indices.allSatisfy { index in
            guard let reference = mapReference(at: index), !reference.isSelfMember else { return true }
            // Compare the spelling here so a wildcard cannot shadow a property named `_`.
            return argumentNames.contains(tokens[index].string)
        }
    }

    /// `Sequence` operations that consume their receiver in a single pass without materializing it,
    /// so a preceding `map` can be made lazy to avoid allocating an intermediate array.
    ///
    /// Deliberately excludes operations that must materialize their receiver to do their work
    /// (`sorted()`, `reversed()`), where laziness buys nothing.
    ///
    /// `first` refers only to `first(where:)`. The `first` *property* is declared on `Collection`
    /// rather than `Sequence`, so its meaning depends on the receiver's type in a way that can't be
    /// determined from the tokens alone — callers must require a call paren, which excludes it.
    static let lazyMapConsumers: Set<String> = [
        // Visit every element exactly once, so the closure is called the same number of times
        // whether the `map` is eager or lazy — safe even for a closure with side effects.
        "min", "max", "reduce", "joined",
        // May exit early, so a lazy `map` can call the closure fewer times than an eager one.
        // This is the same tradeoff the `preferFirstWhere` rule already makes.
        "contains", "allSatisfy", "first",
    ]
}
