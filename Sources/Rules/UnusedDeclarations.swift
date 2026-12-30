//
//  UnusedDeclarations.swift
//  SwiftFormat
//
//  Created by Manny Lopez on 7/17/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove unused declarations up to the configured visibility threshold
    static let unusedDeclarations = FormatRule(
        help: "Remove unused declarations.",
        disabledByDefault: true,
        options: ["preserve-decls", "unused-visibility"]
    ) { formatter in
        guard !formatter.options.fragment else { return }

        let declarations = formatter.parseDeclarations()
        let synthesizedConformanceTypes = formatter.synthesizedEquatableAndHashableTypes(in: declarations)

        // Only remove unused properties, functions, or typealiases.
        //  - This rule doesn't currently support removing unused types,
        //    and it's more difficult to track the usage of other declaration
        //    types like `init`, `subscript`, `operator`, etc.
        let allowlist = ["let", "var", "func", "typealias"]
        let disallowedModifiers = ["override", "@objc", "@IBAction", "@IBSegueAction", "@IBOutlet", "@IBDesignable", "@IBInspectable", "@NSManaged", "@GKInspectable", "@Test"]

        // Collect declarations within the configured visibility threshold.
        var unusedDeclarationCandidates = [(declaration: Declaration, visibility: Visibility)]()
        declarations.forEachRecursiveDeclaration { declaration in
            let declarationModifiers = Set(declaration.modifiers)
            let hasDisallowedModifiers = disallowedModifiers.contains(where: { declarationModifiers.contains($0) })
            let parentTypeName = declaration.parentType?.fullyQualifiedName
            var participatesInSynthesizedConformance = false
            if declaration.isStoredInstanceProperty, let parentTypeName {
                participatesInSynthesizedConformance = synthesizedConformanceTypes.contains(parentTypeName)
            }

            guard allowlist.contains(declaration.keyword),
                  let name = declaration.name,
                  !name.isOperator,
                  !formatter.options.preservedPrivateDeclarations.contains(name),
                  !participatesInSynthesizedConformance,
                  !hasDisallowedModifiers
            else { return }

            // Use the declaration's explicit visibility here to preserve the behavior of
            // unusedPrivateDeclarations. An implicit member of a private type wasn't
            // previously treated as an unused private declaration.
            let visibility = declaration.visibility() ?? .internal
            guard formatter.options.unusedVisibility.includes(visibility) else { return }
            unusedDeclarationCandidates.append((declaration, visibility))
        }

        // Count the usage of each identifier in the file
        var usage: [String: Int] = [:]
        formatter.forEachToken(onlyWhereEnabled: false) { _, token in
            if case let .identifier(name) = token {
                usage[name, default: 0] += 1
            }
        }

        // Remove any candidate whose name only appears in its declaration in this file
        // and, for wider visibilities, isn't referenced by another indexed file.
        for (declaration, visibility) in unusedDeclarationCandidates {
            // Strip backticks from name for a normalized base name for cases like `default`
            guard let name = declaration.name?.trimmingCharacters(in: CharacterSet(charactersIn: "`")) else { continue }
            // Check for regular usage, common property wrapper prefixes, and protected names
            let variants = [name, "_\(name)", "$\(name)", "`\(name)`"]
            let count = variants.compactMap { usage[$0] }.reduce(0, +)
            if count <= 1 {
                if visibility > .fileprivate {
                    guard let fileURL = formatter.currentFileURL,
                          formatter.projectIndex(requiring: [.symbolReferences])?.containsSymbolReference(
                              named: name,
                              visibility: visibility,
                              visibleFrom: fileURL
                          ) == false
                    else { continue }
                }
                guard !formatter.implementsProjectProtocolRequirement(declaration) else { continue }
                declaration.remove()
            }
        }
    } examples: {
        """
        ```diff
          struct Foo {
        -     fileprivate var foo = "foo"
        -     fileprivate var baz = "baz"
              var bar = "bar"
          }
        ```
        """
    }
}

extension Formatter {
    /// Whether the function implements a requirement of a protocol that is declared in another file of the project.
    func implementsProjectProtocolRequirement(_ declaration: Declaration) -> Bool {
        guard declaration.keyword == "func",
              declaration.visibility() != .private,
              let function = parseFunctionDeclaration(keywordIndex: declaration.keywordIndex),
              let name = function.name,
              let typeName = declaration.parentType?.fullyQualifiedName,
              let fileURL = currentFileURL,
              let project = projectIndex(requiring: [.declarations])
        else { return false }
        return project.conformanceRequirementStatus(
            forType: typeName,
            functionName: name,
            isStatic: declaration.hasModifier("static") || declaration.hasModifier("class"),
            argumentLabels: function.arguments.map(\.externalLabel),
            visibleFrom: fileURL
        ) == .required
    }

    /// The structs in this file that use compiler-synthesized `Equatable` or `Hashable` requirements.
    func synthesizedEquatableAndHashableTypes(in declarations: [Declaration]) -> Set<String> {
        var structNames = Set<String>()
        var conformancesByTypeName: [String: Set<String>] = [:]
        var conformanceDependenciesByName: [String: Set<String>] = [:]
        var equatableConformances = Set<String>()
        var hashableConformances = Set<String>()
        var manualEquatableImplementations = Set<String>()
        var manualHashableImplementations = Set<String>()

        declarations.forEachRecursiveDeclaration { declaration in
            if declaration.keyword == "struct", let typeName = declaration.fullyQualifiedName {
                structNames.insert(typeName)
            }

            if let typeDeclaration = declaration.asTypeDeclaration,
               let typeName = typeDeclaration.fullyQualifiedName
            {
                let conformances = Set(typeDeclaration.conformances.map(\.conformance.string))
                if declaration.keyword == "protocol" {
                    conformanceDependenciesByName[typeName, default: []].formUnion(conformances)
                    if let name = declaration.name {
                        conformanceDependenciesByName[name, default: []].formUnion(conformances)
                    }
                } else {
                    conformancesByTypeName[typeName, default: []].formUnion(conformances)
                }
            }

            // For the purpose of this function, a typealias is treated as a conformance to the aliased types.
            if declaration.keyword == "typealias",
               let typeName = declaration.fullyQualifiedName
            {
                let aliasedTypes = aliasedTypes(in: declaration)
                conformanceDependenciesByName[typeName, default: []].formUnion(aliasedTypes)
                if let name = declaration.name {
                    conformanceDependenciesByName[name, default: []].formUnion(aliasedTypes)
                }
            }

            guard declaration.keyword == "func",
                  let parentTypeName = declaration.parentType?.fullyQualifiedName
            else { return }

            // Find manual implementations of `==` that satisfy the `Equatable` conformance.
            if declaration.name == "==",
               declaration.hasModifier("static"),
               let function = parseFunctionDeclaration(keywordIndex: declaration.keywordIndex),
               isUnconditionalProtocolWitnessCandidate(declaration, function: function),
               function.arguments.count == 2,
               ["Bool", "Swift.Bool"].contains(function.returnType?.string),
               function.arguments.allSatisfy({ argument in
                   let argumentType = argument.type.string
                   return argumentType == "Self"
                       || argumentType == parentTypeName
                       || parentTypeName.hasSuffix("." + argumentType) // Unqualified spelling of a nested type.
               })
            {
                manualEquatableImplementations.insert(parentTypeName)
            }

            // Find manual implementations of `hash(into:)` that satisfy the `Hashable` conformance.
            if declaration.name == "hash",
               !declaration.hasModifier("static"),
               !declaration.hasModifier("mutating"),
               !declaration.hasModifier("consuming"),
               let function = parseFunctionDeclaration(keywordIndex: declaration.keywordIndex),
               isUnconditionalProtocolWitnessCandidate(declaration, function: function),
               function.arguments.count == 1,
               function.arguments[0].externalLabel == "into",
               ["inout Hasher", "inout Swift.Hasher"].contains(function.arguments[0].type.string),
               [nil, "Void", "Swift.Void", "()"].contains(function.returnType?.string)
            {
                manualHashableImplementations.insert(parentTypeName)
            }
        }

        let equatableProtocols = Set(["Equatable", "Swift.Equatable", "Hashable", "Swift.Hashable"])
        let hashableProtocols = Set(["Hashable", "Swift.Hashable"])

        // Build sets of types that conform to `Equatable` or `Hashable`, either directly or indirectly.
        for (typeName, conformances) in conformancesByTypeName {
            if conformances.contains(where: { conformance in
                var visitedProtocols = Set<String>()
                return conformanceNamed(
                    conformance,
                    resolvesToAnyOf: equatableProtocols,
                    in: conformanceDependenciesByName,
                    visited: &visitedProtocols
                )
            }) {
                equatableConformances.insert(typeName)
            }

            if conformances.contains(where: { conformance in
                var visitedProtocols = Set<String>()
                return conformanceNamed(
                    conformance,
                    resolvesToAnyOf: hashableProtocols,
                    in: conformanceDependenciesByName,
                    visited: &visitedProtocols
                )
            }) {
                hashableConformances.insert(typeName)
            }
        }

        // A type is "synthesized" iff it conforms to `Equatable` without a manual implementation
        // of `==`, or it conforms to `Hashable` without a manual implementation of `hash(into:)`.
        let synthesizedEquatableTypes = structNames.intersection(equatableConformances)
            .subtracting(manualEquatableImplementations)
        let synthesizedHashableTypes = structNames.intersection(hashableConformances)
            .subtracting(manualHashableImplementations)
        return synthesizedEquatableTypes.union(synthesizedHashableTypes)
    }

    /// The types referenced by a typealias, split into individual protocol-composition elements.
    func aliasedTypes(in declaration: Declaration) -> Set<String> {
        guard let equalsIndex = index(
            of: .operator("=", .infix),
            in: declaration.keywordIndex ..< declaration.range.upperBound
        ) else { return [] }

        let andTokenIndices = parseProtocolCompositionTypealias(at: declaration.keywordIndex)?.andTokenIndices ?? []
        return Set(([equalsIndex] + andTokenIndices).compactMap { delimiterIndex in
            guard let typeIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: delimiterIndex) else { return nil }
            return parseType(at: typeIndex, excludeProtocolCompositions: true)?.string
        })
    }

    /// Whether this function can unambiguously serve as an unconditional protocol witness.
    func isUnconditionalProtocolWitnessCandidate(_ declaration: Declaration, function: FunctionDeclaration) -> Bool {
        guard declaration.attributes.isEmpty,
              !declaration.parentDeclarations.contains(where: { $0.keyword == "#if" }),
              function.genericParameterRange == nil,
              function.whereClauseRange == nil,
              function.effects.isEmpty,
              let parentType = declaration.parentType
        else { return false }

        if parentType.keyword == "extension" {
            // A method in a constrained extension may not serve as the witness for every specialization.
            guard let startOfBody = index(of: .startOfScope("{"), after: parentType.keywordIndex) else { return false }
            return index(of: .keyword("where"), in: parentType.keywordIndex ..< startOfBody) == nil
        }

        return true
    }

    /// Whether a conformance resolves to any of the given protocols through typealiases or protocol refinements.
    func conformanceNamed(
        _ conformanceName: String,
        resolvesToAnyOf expectedProtocols: Set<String>,
        in conformanceDependenciesByName: [String: Set<String>],
        visited: inout Set<String>
    ) -> Bool {
        if expectedProtocols.contains(conformanceName) {
            return true
        }

        // Stop if malformed source contains a cyclic chain of aliases or protocol refinements.
        guard visited.insert(conformanceName).inserted,
              let dependencies = conformanceDependenciesByName[conformanceName]
        else { return false }

        return dependencies.contains { dependency in
            conformanceNamed(
                dependency,
                resolvesToAnyOf: expectedProtocols,
                in: conformanceDependenciesByName,
                visited: &visited
            )
        }
    }
}
