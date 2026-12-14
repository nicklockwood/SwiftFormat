//
//  RedundantPublic.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 5/30/2025.
//  Copyright © 2025 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    static let redundantPublic = FormatRule(
        help: "Remove redundant public access control from declarations in internal or private types."
    ) { formatter in
        let declarations = formatter.parseDeclarations()

        // Find all internally declared types in the file
        var internalTypes = Set<String>()
        declarations.forEachRecursiveDeclaration { declaration in
            if let typeDecl = declaration.asTypeDeclaration,
               typeDecl.keyword != "extension", typeDecl.keyword != "protocol",
               let typeName = declaration.fullyQualifiedName,
               declaration.visibility() == .internal || declaration.visibility() == nil,
               // `public` members of `@usableFromInline` types can be used from inlinable code,
               // and are required to satisfy protocol requirements, so they aren't redundant.
               !declaration.hasModifier("@usableFromInline")
            {
                // Inside public or package extensions, types with no access control modifier
                // inherit the extension's access level. This case is handled by the extensionAccessControl rule.
                let insidePublicOrPackageExtension = declaration.parentDeclarations.contains(where: {
                    $0.keyword == "extension" && ($0.visibility() ?? .internal) > .internal
                })

                if !insidePublicOrPackageExtension {
                    internalTypes.insert(typeName)
                }
            }
        }

        // Process all declarations recursively
        declarations.forEachRecursiveDeclaration { declaration in
            guard declaration.visibility() == .public,
                  let parentType = declaration.parentType
            else { return }

            // Inside public or package extensions, types with no access control modifier
            // inherit the extension's access level. This case is handled by the extensionAccessControl rule.
            let insidePublicOrPackageExtension = declaration.parentDeclarations.contains(where: {
                $0.keyword == "extension" && ($0.visibility() ?? .internal) > .internal
            })

            if insidePublicOrPackageExtension {
                return
            }

            if declaration.hasModifier("@_spi") {
                return
            }

            if formatter.options.enabledRules.contains(FormatRule.privateSwiftUIDynamicProperties.name),
               formatter.isPrivateSwiftUIPropertyCandidate(declaration)
            {
                return
            }

            switch parentType.keyword {
            case "extension":
                // Inside an extension where the extended type is internal, any `public` modifier has no effect.
                if let extendedTypeName = parentType.name {
                    let projectTypeIsInternal = formatter.currentFileURL.map { fileURL in
                        formatter.projectIndex(requiring: [.declarations])?.isInternalType(
                            named: extendedTypeName,
                            from: fileURL
                        ) == true
                    } ?? false
                    if internalTypes.contains(extendedTypeName) || projectTypeIsInternal {
                        declaration.removeVisibility(.public)
                    }
                }

            // Inside an internal or private type, any `public` modifier has no effect
            default:
                if (parentType.visibility() ?? .internal) <= .internal,
                   !parentType.hasModifier("@usableFromInline")
                {
                    declaration.removeVisibility(.public)
                }
            }
        }
    } examples: {
        """
        ```diff
          struct Foo {
        -     public func baz() {}
        +     func baz() {}
          }

          extension Foo {
        -     public func quux() {}
        +     func quux() {}
          }
        ```
        """
    }
}
