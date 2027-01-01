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
        // Can't be computed lazily, since iterating through the tokens isn't supported within `forEach`
        let localTypealiases = formatter.indexedTypealiases()
        lazy var project: ProjectIndex = formatter.projectIndexOrCurrentFile()

        formatter.forEach(.keyword) { keywordIndex, keyword in
            guard formatter.options.inheritanceClauseTypes.contains(keyword.string),
                  let inheritedTypes = formatter.parseConvertibleInheritedTypes(atKeywordIndex: keywordIndex)
            else { return }

            switch formatter.options.inheritanceClauses {
            case .commaSeparated:
                formatter.separateInheritedTypesWithCommas(inheritedTypes, isSuperclass: { type in
                    keyword.string == "class" && project.typeKeywords(
                        named: formatter.nameWithoutGenericArguments(type),
                        enclosingTypes: formatter.namesOfEnclosingTypes(at: keywordIndex)
                    ) == ["class"]
                })
            case .protocolComposition:
                let enclosingTypes = formatter.namesOfEnclosingTypes(at: keywordIndex)

                // The raw type of an enum can't be part of a protocol composition. If only the first type of an enum
                // or class is separated by a comma, assume that it's a raw type or superclass unless it's known
                // to be a protocol.
                let preservesFirstType = ["class", "enum"].contains(keyword.string)
                    && formatter.hasCompositionAfterFirstType(inheritedTypes)
                    && project.typeKeywords(
                        named: formatter.nameWithoutGenericArguments(inheritedTypes[0]),
                        enclosingTypes: enclosingTypes
                    ) != ["protocol"]
                    || keyword.string == "enum" && formatter.isRawValueType(
                        inheritedTypes[0],
                        enclosingTypes: enclosingTypes,
                        project: project,
                        localTypealiases: localTypealiases
                    )
                formatter.composeInheritedTypes(Array(inheritedTypes.dropFirst(preservesFirstType ? 1 : 0)))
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
    /// Returns `nil` if there are fewer than two types, or if the style of the clause can't be changed.
    func parseConvertibleInheritedTypes(atKeywordIndex keywordIndex: Int) -> [TypeName]? {
        // The legacy `class` constraint isn't parsed as a type, so `protocol Foo: class, Bar` is left as-is
        let inheritedTypes = parseConformancesOfType(atKeywordIndex: keywordIndex).map(\.conformance)
        guard inheritedTypes.count > 1, let first = inheritedTypes.first, let last = inheritedTypes.last else { return nil }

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

    /// Whether all of the types other than the first are in a single composition, like `Foo, Bar & Baaz`
    func hasCompositionAfterFirstType(_ inheritedTypes: [TypeName]) -> Bool {
        guard inheritedTypes.count > 2, let first = inheritedTypes.first, let last = inheritedTypes.last,
              let lastComma = lastIndex(of: .delimiter(","), in: first.range.upperBound ..< last.range.lowerBound)
        else { return false }
        return lastComma < inheritedTypes[1].range.lowerBound
    }

    /// Whether the given type from the inheritance clause of an enum is known to be a raw type instead of a protocol
    func isRawValueType(
        _ type: TypeName,
        enclosingTypes: [String],
        project: ProjectIndex,
        localTypealiases: [SourceFileIndex.TypealiasDeclaration]
    ) -> Bool {
        func isStandardRawValueType(_ name: String) -> Bool {
            Formatter.rawValueTypes.contains(name.hasPrefix("Swift.") ? String(name.dropFirst("Swift.".count)) : name)
        }

        let name = nameWithoutGenericArguments(type)
        let keywords = project.typeKeywords(named: name, enclosingTypes: enclosingTypes)
        guard keywords.isEmpty else { return keywords != ["protocol"] }

        return isStandardRawValueType(name)
            || project.typealiasTargets(named: name, including: localTypealiases).contains { target in
                isStandardRawValueType(target)
                    || project.typeKeywords(named: target, enclosingTypes: enclosingTypes).contains { $0 != "protocol" }
            }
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
