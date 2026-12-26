//
//  ExplicitSelfCapture.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 2026-12-15.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Add explicit self captures to closures that reference self.
    static let explicitSelfCapture = FormatRule(
        help: "Add `[self]` to closures that explicitly reference `self`.",
        options: ["explicit-self-capture"]
    ) { formatter in
        let swiftVersion = formatter.options.swiftVersion
        guard swiftVersion == .undefined || swiftVersion >= "5.3" else { return }
        let minimumReferences = formatter.options.explicitSelfCapture == .always ? 1 : 2
        let checkingShadowing = formatter.tokens.enumerated().contains { index, token in
            token == .identifier("`self`") || (token == .identifier("self") && formatter.isMutableSelfBinding(at: index))
        }

        let noncopyableTypes = formatter.noncopyableTypes()

        formatter.forEach(.startOfScope("{")) { start, _ in
            guard formatter.isStartOfClosure(at: start),
                  formatter.indexOfAccessor(forBodyAt: start) == nil,
                  let end = formatter.endOfScope(at: start),
                  !checkingShadowing || !formatter.tokens[start ..< end].contains(.identifier("`self`"))
            else { return }

            let arguments = formatter.parseClosureArguments(at: start)
            let captures = arguments?.captureListRange
            if let captures, formatter.parseClosureCaptures(in: captures).contains(where: { $0.name == "self" }) {
                return
            }

            let bodyStart = (arguments?.inKeywordIndex ?? start) + 1
            guard bodyStart < end,
                  formatter.hasSelfReferences(in: bodyStart ..< end, closureStart: start, minimum: minimumReferences),
                  formatter.canInsertSelfCapture(
                      at: start,
                      checkingShadowing: checkingShadowing,
                      noncopyableTypes: noncopyableTypes
                  )
            else { return }

            if let captures {
                let firstCapture = captures.lowerBound + 1
                if formatter.index(of: .nonSpaceOrCommentOrLinebreak, in: firstCapture ..< captures.upperBound) == nil {
                    formatter.insert(.identifier("self"), at: firstCapture)
                } else {
                    formatter.insert([.identifier("self"), .delimiter(",")], at: firstCapture)
                    formatter.spaceAfterSelfCapture(at: firstCapture + 2)
                }
            } else {
                let insertionIndex = (arguments?.globalActorIndex ?? start) + 1
                var capture: [Token] = [.space(" "), .startOfScope("["), .identifier("self"), .endOfScope("]")]
                if arguments == nil {
                    // An attribute requires an explicit signature. If parsing failed, leave it alone.
                    guard formatter.next(.nonSpaceOrCommentOrLinebreak, after: start)?.isAttribute != true else { return }
                    capture += [.space(" "), .keyword("in")]
                }
                formatter.insert(capture, at: insertionIndex)
                formatter.spaceAfterSelfCapture(at: insertionIndex + capture.count)
            }
        }
    } examples: {
        """
        ```diff
        - run { self.refresh(self.value) }
        + run { [self] in self.refresh(self.value) }
        ```

        By default, the closure body must contain at least two explicit references to `self`.
        Use `--explicit-self-capture always` to add a capture for a single reference as well.
        The rule preserves existing captures and skips contexts
        where capturing a value would change how mutable `self` is accessed.

        On Swift 5.3 and later, the `redundantSelf` rule can remove `self.` from the body after capture.
        """
    }
}

extension Formatter {
    func hasSelfReferences(in body: Range<Int>, closureStart: Int, minimum: Int) -> Bool {
        var remaining = minimum
        references: for (offset, token) in tokens[body].enumerated() where token == .identifier("self") {
            let index = body.lowerBound + offset
            // Exclude metatype expressions and the identity key path.
            let previous = last(.nonSpaceOrCommentOrLinebreak, before: index)
            if previous?.isOperator(".") == true || previous?.isOperator("\\.") == true {
                continue
            }

            var scope = index
            while let parent = startOfScope(at: scope), parent > closureStart {
                scope = parent
                if tokens[scope] == .startOfScope("{"),
                   isStartOfClosure(at: scope) || isStartOfTypeBody(at: scope)
                {
                    continue references
                }
            }
            if previous == .keyword("let") || previous == .keyword("var") {
                return false
            }
            remaining -= 1
            if remaining == 0 {
                return true
            }
        }
        return false
    }

    func canInsertSelfCapture(
        at closureStart: Int,
        checkingShadowing: Bool,
        noncopyableTypes: NoncopyableTypes
    ) -> Bool {
        // A lazy initializer may access mutable self on a value type.
        var mightMutateSelf = isInLazyInitializer(at: closureStart)
        var index = closureStart
        while let scope = startOfScope(at: index) {
            if checkingShadowing, hasShadowingSelf(in: scope + 1 ..< index) {
                return false
            }
            index = scope
            guard tokens[scope] == .startOfScope("{") else { continue }

            let accessor = indexOfAccessor(forBodyAt: scope)
            if accessor == nil, isStartOfClosure(at: scope) {
                mightMutateSelf = mightMutateSelf || isInLazyInitializer(at: scope)
                if let range = parseClosureArguments(at: scope)?.captureListRange,
                   let capture = parseClosureCaptures(in: range).first(where: { $0.name == "self" })
                {
                    // Preserve weak, unowned, and rebound self in nested closures.
                    let previous = last(.nonSpaceOrCommentOrLinebreak, before: capture.referenceRange.lowerBound)
                    guard previous == .startOfScope("[") || previous == .delimiter(",") else { return false }
                }
                continue
            }

            if let keyword = indexOfLastSignificantKeyword(at: scope, excluding: ["where", "throws", "rethrows"]) {
                if Token.swiftTypeKeywords.contains(tokens[keyword].string) {
                    if [.keyword("class"), .keyword("actor")].contains(tokens[keyword]) {
                        return true
                    }
                    // A noncopyable `self` can't be captured by value.
                    return !mightMutateSelf && (
                        !enclosingTypeMayBeNoncopyable(at: closureStart, noncopyableTypes: noncopyableTypes)
                            || isExtensionOfClass(at: keyword, noncopyableTypes: noncopyableTypes)
                    )
                }
                if tokens[keyword] == .keyword("deinit") {
                    return false
                }
                // Explicit captures are immutable. A value-type initializer or mutable member
                // may need to use the original mutable self.
                if tokens[keyword] == .keyword("init") || modifiersForDeclaration(at: keyword, contains: { _, modifier in
                    modifier == "mutating" || modifier == "consuming"
                }) {
                    mightMutateSelf = true
                }
            }

            if let accessor,
               ["set", "willSet", "didSet", "_modify", "modify"].contains(tokens[accessor].string) ||
               modifiersForDeclaration(at: accessor, contains: "mutating")
            {
                mightMutateSelf = true
            }
        }
        return !mightMutateSelf && (!checkingShadowing || !hasShadowingSelf(in: 0 ..< index))
    }

    /// Whether the keyword at the given index extends a class or actor declared in this file.
    func isExtensionOfClass(at keywordIndex: Int, noncopyableTypes: NoncopyableTypes) -> Bool {
        guard tokens[keywordIndex] == .keyword("extension"),
              let nameIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: keywordIndex),
              let name = parseType(at: nameIndex)?.nominalTypeName,
              !noncopyableTypes.names.contains(name)
        else { return false }
        return tokens.indices.contains { index in
            [.keyword("class"), .keyword("actor")].contains(tokens[index])
                && next(.nonSpaceOrCommentOrLinebreak, after: index) == .identifier(name)
        }
    }

    /// The accessor keyword for the body at the given index, or `nil` if it isn't an accessor body.
    /// Unlike `isStartOfClosure`, this handles attributes and modifiers, e.g. `@inlinable mutating get`.
    func indexOfAccessor(forBodyAt scope: Int) -> Int? {
        guard var accessor = index(of: .nonSpaceOrCommentOrLinebreak, before: scope) else { return nil }
        if tokens[accessor] == .identifier("async"),
           let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: accessor)
        {
            accessor = previous
        } else if tokens[accessor] == .endOfScope(")"),
                  let previous = startOfScope(at: accessor).flatMap({ index(of: .nonSpaceOrCommentOrLinebreak, before: $0) })
        {
            accessor = previous
        }
        guard tokens[accessor].isPropertyAccessorKeyword else { return nil }

        let start = startOfModifiers(at: accessor, includingAttributes: true)
        if isAccessorKeyword(at: start, checkKeyword: false) {
            return accessor
        }
        // The previous accessor might have attributes or modifiers too
        guard let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: start),
              tokens[previous] == .endOfScope("}"),
              let previousScope = startOfScope(at: previous),
              indexOfAccessor(forBodyAt: previousScope) != nil
        else { return nil }
        return accessor
    }

    func isMutableSelfBinding(at index: Int) -> Bool {
        last(.nonSpaceOrCommentOrLinebreak, before: index) == .keyword("var")
    }

    func hasShadowingSelf(in range: Range<Int>) -> Bool {
        var start = range.lowerBound
        while let name = index(in: start ..< range.upperBound, where: {
            $0 == .identifier("self") || $0 == .identifier("`self`")
        }) {
            if tokens[name] == .identifier("`self`") || isMutableSelfBinding(at: name) {
                return true
            }
            start = name + 1
        }
        return false
    }

    func isInLazyInitializer(at closureStart: Int) -> Bool {
        guard let keyword = indexOfLastSignificantKeyword(at: closureStart), tokens[keyword] == .keyword("var") else {
            return false
        }
        return modifiersForDeclaration(at: keyword, contains: "lazy")
    }

    func spaceAfterSelfCapture(at index: Int) {
        if token(at: index)?.isSpaceOrLinebreak == false {
            insert(.space(" "), at: index)
        }
    }
}
