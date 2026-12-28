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
        let bindings = formatter.tokens.contains(where: {
            $0 == .identifier("compactMap") || $0 == .identifier("flatMap") || $0 == .identifier("Type")
        }) ? formatter.explicitBindingTypes() : [:]
        lazy var project: ProjectIndex = formatter.projectIndexOrCurrentFile()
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
            let functionIndex = parenthesized
                ? formatter.index(of: .nonSpaceOrLinebreak, before: prevIndex) : prevIndex
            var replacementTokens: [Token]
            if nextIndex == lastIndex {
                // https://bugs.swift.org/browse/SR-12897
                guard formatter.options.swiftVersion >= "6" else { return }
                replacementTokens = tokenize("\\.self")
            } else {
                let tokens = formatter.tokens[nextIndex + 1 ... lastIndex]
                guard tokens.allSatisfy({ $0.isSpace || $0.isIdentifier || $0.isOperator(".") }),
                      let functionIndex, !formatter.mayAccessStaticProtocolMember(
                          in: tokens, passedToFunctionAt: functionIndex, bindings: bindings, project: project
                      )
                else { return }
                replacementTokens = [.operator("\\", .prefix)] + tokens
            }
            if ["compactMap", "flatMap"].contains(name) {
                guard let functionIndex,
                      let dot = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: functionIndex),
                      formatter.tokens[dot].isOperator("."),
                      let receiver = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: dot),
                      formatter.tokens[receiver].isIdentifier,
                      formatter.last(.nonSpaceOrCommentOrLinebreak, before: receiver)?.isOperator(".") != true,
                      let types = bindings[formatter.tokens[receiver].string],
                      types.count == 1,
                      let receiverType = types.first, !receiverType.type.isEmpty,
                      receiverType.scope?.range.contains(receiver) != false
                else { return }
                let fileURL = formatter.currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")
                guard formatter.keyPathResultIsCompatible(
                    in: nextIndex ... lastIndex, receiverType: receiverType.type,
                    method: name, project: project, fileURL: fileURL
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

    /// Whether a closure body like `$0.foo` might access a static member of a protocol type, as in
    /// `[Foo.Type].map { $0.foo }`. Key paths can't refer to these. Leaving a closure unchanged is
    /// always safe, so any matching declaration is enough.
    func mayAccessStaticProtocolMember(
        in body: ArraySlice<Token>,
        passedToFunctionAt functionIndex: Int,
        bindings: [String: [ExplicitBindingType]],
        project: ProjectIndex
    ) -> Bool {
        func containsMetatype(_ type: String) -> Bool {
            let tokens = tokenize(type)
            return zip(tokens, tokens.dropFirst()).contains { $0.isOperator(".") && $1 == .identifier("Type") }
        }
        var receiver: String?
        if let dot = index(of: .nonSpaceOrCommentOrLinebreak, before: functionIndex), tokens[dot].isOperator(".") {
            receiver = tokens[..<dot].last(where: { !$0.isSpaceOrCommentOrLinebreak && !$0.isUnwrapOperator })?.string
        }
        if let receiver, bindings[receiver, default: []].contains(where: {
            $0.scope?.range.contains(functionIndex) != false && containsMetatype($0.type)
        }) {
            return true
        }
        // The type of the receiver often isn't known, so check whether a protocol declares the member
        let members = body.filter(\.isIdentifier).map(\.string).filter(project.isStaticPropertyOfProtocol(named:))
        guard !members.isEmpty else { return false }
        let fileURL = currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")
        let properties = project.propertyDeclarations(visibleFrom: fileURL)
        return properties.contains { $0.name == receiver && $0.type.map(containsMetatype) == true } ||
            members.contains { member in !properties.contains { !$0.isStatic && $0.name == member } }
    }

    func keyPathResultIsCompatible(
        in range: ClosedRange<Int>,
        receiverType: String,
        method: String,
        project: ProjectIndex,
        fileURL: URL
    ) -> Bool {
        let receiver = Formatter(tokenize(receiverType))
        guard let type = receiver.parseType(at: 0) else { return false }
        let isOptionalReceiver = type.isOptionalType
        let element: String
        if isOptionalReceiver {
            element = type.tokens.dropLast().string
        } else if type.isArray,
                  let start = receiver.index(of: .nonSpaceOrCommentOrLinebreak, after: type.range.lowerBound),
                  let elementType = receiver.parseType(at: start)
        {
            element = elementType.string
        } else {
            return false
        }
        let properties = project.propertyDeclarations(visibleFrom: fileURL)
        var resultType = element
        for token in tokens[range].dropFirst() where token.isIdentifier {
            let matches = properties.filter {
                !$0.isStatic && $0.declaringType == resultType && $0.name == token.string
            }
            guard matches.count == 1, let propertyType = matches.first?.type else { return false }
            resultType = propertyType
        }
        let result = Formatter(tokenize(resultType))
        guard let resultType = result.parseType(at: 0) else { return false }
        // Optional promotion performed for closures is not available to key paths.
        // Sequence.flatMap also accepts non-optional sequences, unlike Optional.flatMap.
        if resultType.isOptionalType {
            return true
        }
        return method == "flatMap" && !isOptionalReceiver &&
            (resultType.isArray || resultType.isDictionary)
    }
}
