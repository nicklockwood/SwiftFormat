//
//  RepeatedGuard.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 10/3/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Merge consecutive guard statements that have identical bodies.
    static let repeatedGuard = FormatRule(
        help: "Merge consecutive guard statements that have identical bodies.",
        sharedOptions: ["linebreaks", "indent", "tab-width", "smart-tabs"]
    ) { formatter in
        formatter.forEach(.keyword("guard")) { guardIndex, _ in
            while formatter.mergeGuardFollowingGuard(at: guardIndex) {}
        }
    } examples: {
        """
        ```diff
        - guard isValid else { return }
        - guard isEnabled else { return }
        + guard isValid, isEnabled else { return }
        ```
        """
    }
}

extension Formatter {
    /// Merges the guard immediately following the guard at `guardIndex`, if possible.
    func mergeGuardFollowingGuard(at guardIndex: Int) -> Bool {
        guard let firstGuard = repeatedGuardParts(at: guardIndex),
              let nextGuardIndex = index(of: .nonSpaceOrLinebreak, after: firstGuard.bodyRange.upperBound),
              tokens[nextGuardIndex] == .keyword("guard"),
              let secondGuard = repeatedGuardParts(at: nextGuardIndex),
              repeatedGuardBodiesMatch(firstGuard.bodyRange, secondGuard.bodyRange),
              canMergeConditions(ofStatementAt: guardIndex, withStatementAt: nextGuardIndex),
              let firstNames = namesDeclaredByRepeatedGuard(at: guardIndex),
              namesDeclaredByRepeatedGuard(at: nextGuardIndex) != nil,
              !firstNames.contains(where: { name in
                  tokens[secondGuard.bodyRange].contains(.identifier(name))
              }),
              let firstConditionEnd = index(
                  of: .nonSpaceOrCommentOrLinebreak,
                  before: firstGuard.elseIndex
              )
        else {
            return false
        }

        let removalRange = firstConditionEnd + 1 ... nextGuardIndex
        guard !tokens[removalRange].contains(where: \.isComment) else {
            return false
        }

        if conditionsAreWrapped(after: guardIndex, before: firstGuard.elseIndex) ||
            conditionsAreWrapped(after: nextGuardIndex, before: secondGuard.elseIndex),
           let firstCondition = parseConditionalStatement(at: guardIndex).first,
           let secondConditionStart = index(of: .nonSpaceOrLinebreak, after: nextGuardIndex)
        {
            let indent = spaceEquivalentToTokens(
                from: startOfLine(at: firstCondition.range.lowerBound),
                upTo: firstCondition.range.lowerBound
            )
            replaceTokens(in: firstConditionEnd + 1 ..< secondConditionStart,
                          with: [.delimiter(","), linebreakToken(for: guardIndex), .space(indent)])
        } else {
            replaceTokens(in: removalRange, with: .delimiter(","))
        }
        return true
    }

    /// Returns the `else` keyword and body range for the guard at `guardIndex`.
    func repeatedGuardParts(at guardIndex: Int) -> (elseIndex: Int, bodyRange: ClosedRange<Int>)? {
        guard tokens[guardIndex] == .keyword("guard"),
              let elseIndex = index(of: .keyword("else"), after: guardIndex),
              let bodyStart = index(of: .startOfScope("{"), after: elseIndex),
              let bodyEnd = endOfScope(at: bodyStart)
        else {
            return nil
        }
        return (elseIndex, bodyStart ... bodyEnd)
    }

    /// Compares guard bodies without considering their whitespace formatting.
    func repeatedGuardBodiesMatch(_ lhs: ClosedRange<Int>, _ rhs: ClosedRange<Int>) -> Bool {
        let lhsTokens = tokens[lhs].filter { !$0.isSpaceOrLinebreak }
        let rhsTokens = tokens[rhs].filter { !$0.isSpaceOrLinebreak }
        guard !lhsTokens.contains(where: \.isComment),
              !rhsTokens.contains(where: \.isComment)
        else {
            return false
        }
        return lhsTokens == rhsTokens
    }

    /// Returns names that may be introduced by a guard.
    func namesDeclaredByRepeatedGuard(at guardIndex: Int) -> Set<String>? {
        let conditions = parseConditionalStatement(at: guardIndex)
        guard !conditions.isEmpty else { return nil }

        var names = Set<String>()
        for condition in conditions {
            switch condition {
            case let .optionalBinding(_, property):
                names.insert(property.identifier)
            case let .patternMatching(range):
                guard let equalsIndex = index(of: .operator("=", .infix), in: range) else {
                    return nil
                }
                names.formUnion(tokens[range.lowerBound ..< equalsIndex].compactMap { token in
                    guard case let .identifier(name) = token, name != "_" else { return nil }
                    return name
                })
            case .availabilityCondition, .booleanExpression:
                break
            }
        }
        return names
    }
}
