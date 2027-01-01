//
//  InheritanceClauses.swift
//  SwiftFormat
//
//  Created by Louis Prudhomme on 12/31/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Use a consistent style for inheritance clauses with multiple types
    static let inheritanceClauses = FormatRule(
        help: "Use a consistent style for inheritance clauses with multiple types.",
        disabledByDefault: true,
        options: ["inheritance-clauses", "inheritance-clause-types"]
    ) { formatter in
        lazy var project: ProjectIndex = formatter.projectIndexOrCurrentFile()

        formatter.forEach(.keyword) { keywordIndex, keyword in
            guard formatter.options.inheritanceClauseTypes.contains(keyword.string),
                  let inheritedTypes = formatter.parseConvertibleInheritedTypes(atKeywordIndex: keywordIndex)
            else { return }

            switch formatter.options.inheritanceClauses {
            case .commaSeparated:
                formatter.separateInheritedTypesWithCommas(inheritedTypes, isSuperclass: { type in
                    keyword.string == "class" && project.isClass(
                        named: formatter.nameWithoutGenericArguments(type),
                        enclosingTypes: formatter.namesOfEnclosingTypes(at: keywordIndex)
                    )
                })
            case .protocolComposition:
                // The raw type of an enum can't be part of a protocol composition
                let firstType = inheritedTypes[0].string
                let hasRawType = keyword.string == "enum" && Formatter.rawValueTypes.contains(
                    firstType.hasPrefix("Swift.") ? String(firstType.dropFirst("Swift.".count)) : firstType
                )
                formatter.composeInheritedTypes(Array(inheritedTypes.dropFirst(hasRawType ? 1 : 0)))
            }
        }
    } examples: {
        """
        `--inheritance-clauses comma-separated` (default)

        ```diff
        - struct Foo: Hashable & Identifiable {}
        + struct Foo: Hashable, Identifiable {}
        ```

        `--inheritance-clauses protocol-composition`

        ```diff
        - struct Foo: Hashable, Identifiable {}
        + struct Foo: Hashable & Identifiable {}

        - enum Bar: String, Hashable, Identifiable {}
        + enum Bar: String, Hashable & Identifiable {}
        ```
        """
    }
}

extension Formatter {
    /// The types in the inheritance clause of the type with the given keyword index.
    /// Returns `nil` if there are no types, or if the style of the clause can't be changed.
    func parseConvertibleInheritedTypes(atKeywordIndex keywordIndex: Int) -> [TypeName]? {
        // The legacy `class` constraint isn't parsed as a type, so `protocol Foo: class, Bar` is left as-is
        let inheritedTypes = parseConformancesOfType(atKeywordIndex: keywordIndex).map(\.conformance)
        guard let first = inheritedTypes.first, let last = inheritedTypes.last else { return nil }

        // An attribute or `nonisolated` isn't allowed after an `&`, and applies to the entire composition
        // when used before one. Changing only some of the separators could produce invalid code,
        // so the entire range must be enabled.
        let range = first.range.lowerBound ... last.range.upperBound
        guard !tokens[range].contains(where: { $0.isAttribute || $0.string == "nonisolated" }),
              isEnabled(in: range)
        else { return nil }

        return inheritedTypes
    }

    /// The names of the types that contain the given index, from outer-most to inner-most
    func namesOfEnclosingTypes(at index: Int) -> [String] {
        guard let type = parseEnclosingType(containing: index) else { return [] }
        return namesOfEnclosingTypes(at: type.keywordIndex) + [type.name].compactMap { $0 }
    }

    /// The name of the given type without any generic arguments, like `Foo.Bar` for `Foo<Int>.Bar`
    func nameWithoutGenericArguments(_ type: TypeName) -> String {
        var name = ""
        var nextIndex: Int? = type.range.lowerBound
        while let index = nextIndex, type.range.contains(index) {
            // Skip from the `<` to the `>`
            let endOfArguments = tokens[index] == .startOfScope("<") ? endOfScope(at: index) : nil
            if endOfArguments == nil {
                name += tokens[index].string
            }
            nextIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: endOfArguments ?? index)
        }
        return name
    }

    /// Converts `Foo & Bar` to `Foo, Bar`
    func separateInheritedTypesWithCommas(_ inheritedTypes: [TypeName], isSuperclass: (TypeName) -> Bool) {
        let range = inheritedTypes[0].range.lowerBound ... inheritedTypes[inheritedTypes.count - 1].range.upperBound
        guard lastIndex(of: .operator("&", .infix), in: Range(range)) != nil else { return }

        // A superclass can be anywhere in a composition, but must be the first type in a comma-separated list
        if let superclassIndex = inheritedTypes.firstIndex(where: isSuperclass), superclassIndex > 0 {
            // Any comments would end up next to a different type
            guard !tokens[range].contains(where: \.isComment) else { return }

            let reorderedTypes = [inheritedTypes[superclassIndex]] + inheritedTypes[..<superclassIndex]
            let replacements = zip(inheritedTypes.map(\.range), reorderedTypes.map { Array($0.tokens) })
            for (range, tokens) in replacements.reversed() {
                replaceTokens(in: range, with: tokens)
            }
        }

        // Include the last token, so that separators within a trailing `<...>` or `(...)` scope are skipped
        var endIndex = range.upperBound + 1
        while let andIndex = lastIndex(of: .operator("&", .infix), in: range.lowerBound ..< endIndex),
              let endOfPreviousType = index(of: .nonSpaceOrCommentOrLinebreak, before: andIndex)
        {
            // Remove the space on one side of the `&`, since the other side can be preserved
            removeToken(at: andIndex)
            if tokens[andIndex].isSpace {
                removeToken(at: andIndex)
            } else if tokens[andIndex - 1].isSpace {
                removeToken(at: andIndex - 1)
            }

            // The `&` could be on a new line or follow a comment, but the comma always follows the type
            insert(.delimiter(","), at: endOfPreviousType + 1)
            endIndex = endOfPreviousType + 1
        }
    }

    /// Converts `Foo, Bar` to `Foo & Bar`
    func composeInheritedTypes(_ inheritedTypes: [TypeName]) {
        guard let first = inheritedTypes.first, let last = inheritedTypes.last else { return }
        let range = first.range.lowerBound ... last.range.upperBound

        // `Foo, ~Copyable` is valid but `Foo & ~Copyable` isn't, unless `Foo` also suppresses `Copyable`
        guard !tokens[range].contains(.operator("~", .prefix)) else { return }

        // Include the last token, so that separators within a trailing `<...>` or `(...)` scope are skipped
        var endIndex = range.upperBound + 1
        while let commaIndex = lastIndex(of: .delimiter(","), in: range.lowerBound ..< endIndex) {
            // Infix operators must have consistent whitespace on both sides
            if !tokens[commaIndex + 1].isSpaceOrLinebreak {
                insert(.space(" "), at: commaIndex + 1)
            }
            replaceToken(at: commaIndex, with: .operator("&", .infix))
            if !tokens[commaIndex - 1].isSpaceOrLinebreak {
                insert(.space(" "), at: commaIndex)
            }
            endIndex = commaIndex
        }
    }
}
