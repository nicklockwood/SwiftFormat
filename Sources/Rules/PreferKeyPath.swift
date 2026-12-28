//
//  PreferKeyPath.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 7/29/20.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let preferKeyPath = FormatRule(
        help: "Convert trivial `map { $0.foo }` closures to keyPath-based syntax.",
        orderAfter: [.redundantCompactMap]
    ) { formatter in
        let bindings = formatter.tokens.contains(.identifier("$0")) ? formatter.explicitBindingTypes() : [:]
        lazy var project: ProjectIndex = formatter.projectIndexOrCurrentFile()
        lazy var staticProtocolMembers = project.staticPropertyNamesOfProtocols()
        formatter.forEach(.startOfScope("{")) { i, _ in
            guard formatter.options.swiftVersion >= "5.2",
                  var prevIndex = formatter.index(of: .nonSpaceOrLinebreak, before: i)
            else {
                return
            }
            var prevToken = formatter.tokens[prevIndex]
            var label: String?
            if prevToken == .delimiter(":"),
               let labelIndex = formatter.index(of: .nonSpace, before: prevIndex),
               case let .identifier(name) = formatter.tokens[labelIndex],
               let prevIndex2 = formatter.index(of: .nonSpaceOrLinebreak, before: labelIndex)
            {
                label = name
                prevToken = formatter.tokens[prevIndex2]
                prevIndex = prevIndex2
            }
            let parenthesized = prevToken == .startOfScope("(")
            if parenthesized {
                prevToken = formatter.last(.nonSpaceOrLinebreak, before: prevIndex) ?? prevToken
            }
            guard case let .identifier(name) = prevToken,
                  ["map", "flatMap", "compactMap", "allSatisfy", "filter", "contains"].contains(name),
                  !formatter.isInsideSwiftTestingExpectation(at: i),
                  let nextIndex = formatter.index(of: .nonSpaceOrLinebreak, after: i, if: {
                      $0 == .identifier("$0")
                  }),
                  let endIndex = formatter.endOfScope(at: i),
                  let lastIndex = formatter.index(of: .nonSpaceOrLinebreak, before: endIndex)
            else {
                return
            }
            if let nextIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: endIndex),
               formatter.isLabel(at: nextIndex)
            {
                return
            }
            if name == "contains" {
                if label != "where" {
                    return
                }
            } else if label != nil {
                return
            }
            guard let functionIndex = parenthesized
                ? formatter.index(of: .nonSpaceOrLinebreak, before: prevIndex) : prevIndex
            else { return }
            let receiver = formatter.explicitReceiverType(ofMethodAt: functionIndex, bindings: bindings)
            var replacementTokens: [Token]
            if nextIndex == lastIndex {
                // https://bugs.swift.org/browse/SR-12897
                guard formatter.options.swiftVersion >= "6" else { return }
                replacementTokens = tokenize("\\.self")
            } else {
                let tokens = formatter.tokens[nextIndex + 1 ... lastIndex]
                guard tokens.allSatisfy({ $0.isSpace || $0.isIdentifier || $0.isOperator(".") }),
                      !receiver.mayContainMetatypes, !formatter.mayAccessStaticProtocolMember(
                          in: nextIndex ... lastIndex, receiverType: receiver.type,
                          staticProtocolMembers: staticProtocolMembers, project: project
                      )
                else { return }
                replacementTokens = [.operator("\\", .prefix)] + tokens
            }
            if ["compactMap", "flatMap"].contains(name) {
                guard let receiverType = receiver.type, formatter.keyPathResultIsCompatible(
                    in: nextIndex ... lastIndex, receiverType: receiverType,
                    method: name, project: project
                )
                else { return }
            }
            if let label {
                replacementTokens = [.identifier(label), .delimiter(":"), .space(" ")] + replacementTokens
            }
            if !parenthesized {
                replacementTokens = [.startOfScope("(")] + replacementTokens + [.endOfScope(")")]
            }
            formatter.replaceTokens(in: prevIndex + 1 ... endIndex, with: replacementTokens)
        }
    } examples: {
        """
        ```diff
        - let barArray = fooArray.map { $0.bar }
        + let barArray = fooArray.map(\\.bar)

        - let barArray = fooArray.compactMap { $0.optionalBar }
        + let barArray = fooArray.compactMap(\\.optionalBar)
        ```

        Closures for `compactMap` and `flatMap` are converted only when the return type
        can be determined. This uses the project index when available, otherwise it is
        limited to declarations in the current file.
        """
    }
}

extension Formatter {
    /// Whether the index is inside the arguments of a Swift Testing `#expect` or `#require` macro.
    /// These macros pass call arguments to the call through closure parameters, so a key path
    /// argument to a `rethrows` function such as `allSatisfy` no longer compiles without `try`.
    func isInsideSwiftTestingExpectation(at index: Int) -> Bool {
        var index = index
        while let scope = startOfScope(at: index) {
            if tokens[scope] == .startOfScope("("),
               let macro = last(.nonSpaceOrCommentOrLinebreak, before: scope),
               [.keyword("#expect"), .keyword("#require")].contains(macro)
            {
                return true
            }
            index = scope
        }
        return false
    }

    /// The explicit type of the variable that a method like `foo.map` is called on, if it can be determined,
    /// and whether the variable might contain metatypes, like `[Foo.Type]`.
    func explicitReceiverType(
        ofMethodAt functionIndex: Int,
        bindings: [String: [ExplicitBindingType]]
    ) -> (type: String?, mayContainMetatypes: Bool) {
        func containsMetatype(_ type: String) -> Bool {
            let tokens = tokenize(type)
            return zip(tokens, tokens.dropFirst()).contains { $0.isOperator(".") && $1 == .identifier("Type") }
        }
        guard let dot = index(of: .nonSpaceOrCommentOrLinebreak, before: functionIndex),
              tokens[dot].isOperator("."),
              let receiver = tokens[..<dot].lastIndex(where: { !$0.isSpaceOrCommentOrLinebreak && !$0.isUnwrapOperator })
        else { return (nil, false) }
        let visibleBindings = bindings[tokens[receiver].string, default: []].filter {
            $0.scope?.range.contains(receiver) != false
        }
        let innermostScope = visibleBindings.compactMap { $0.scope?.range.lowerBound }.max()
        let innermostBindings = visibleBindings.filter { $0.scope?.range.lowerBound == innermostScope }
        // The scope of a closure argument or loop variable isn't known, so it might shadow the others
        if innermostBindings.count == 1, visibleBindings.allSatisfy({ !$0.type.isEmpty }),
           // The type of `bar.foo` or `foo?` isn't the type of the variable `foo`
           last(.nonSpaceOrCommentOrLinebreak, before: receiver)?.isOperator(".") != true,
           index(of: .nonSpaceOrCommentOrLinebreak, after: receiver) == dot
        {
            let type = innermostBindings[0].type
            return (type, containsMetatype(type))
        }
        return (nil, visibleBindings.contains { containsMetatype($0.type) })
    }

    /// Whether a closure body like `$0.foo` might access a static member of a protocol type, as in
    /// `[Foo.Type].map { $0.foo }`. Key paths can't refer to these.
    func mayAccessStaticProtocolMember(
        in range: ClosedRange<Int>,
        receiverType: String?,
        staticProtocolMembers: Set<String>,
        project: ProjectIndex
    ) -> Bool {
        guard tokens[range].contains(where: { $0.isIdentifier && staticProtocolMembers.contains($0.string) }) else {
            return false
        }
        // An instance property can have the same name, so the receiver's type has to show which one is used
        return receiverType.flatMap { keyPathResultType(in: range, receiverType: $0, project: project) } == nil
    }

    /// The type of a closure body like `$0.foo.bar` when called with an element of the receiver,
    /// if every member is a known instance property.
    func keyPathResultType(in range: ClosedRange<Int>, receiverType: String, project: ProjectIndex) -> String? {
        let receiver = Formatter(tokenize(receiverType))
        guard let type = receiver.parseType(at: 0) else { return nil }
        var resultType: String
        if type.isOptionalType {
            resultType = type.tokens.dropLast().string
        } else if type.isArray,
                  let start = receiver.index(of: .nonSpaceOrCommentOrLinebreak, after: type.range.lowerBound),
                  let elementType = receiver.parseType(at: start)
        {
            resultType = elementType.string
        } else {
            return nil
        }
        let properties = project.propertyDeclarations(visibleFrom: currentFileURL)
        for token in tokens[range].dropFirst() where token.isIdentifier {
            let matches = properties.filter {
                !$0.isStatic && $0.declaringType == resultType && $0.name == token.string
            }
            guard matches.count == 1, let propertyType = matches.first?.type else { return nil }
            resultType = propertyType
        }
        return resultType
    }

    func keyPathResultIsCompatible(
        in range: ClosedRange<Int>,
        receiverType: String,
        method: String,
        project: ProjectIndex
    ) -> Bool {
        guard let type = keyPathResultType(in: range, receiverType: receiverType, project: project),
              let resultType = Formatter(tokenize(type)).parseType(at: 0)
        else { return false }
        // Optional promotion performed for closures is not available to key paths.
        // Sequence.flatMap also accepts non-optional sequences, unlike Optional.flatMap.
        if resultType.isOptionalType {
            return true
        }
        let isOptionalReceiver = Formatter(tokenize(receiverType)).parseType(at: 0)?.isOptionalType == true
        return method == "flatMap" && !isOptionalReceiver &&
            (resultType.isArray || resultType.isDictionary)
    }
}
