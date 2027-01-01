//
//  InheritanceClausesTests.swift
//  SwiftFormatTests
//
//  Created by Louis Prudhomme on 12/31/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class InheritanceClausesTests: XCTestCase {
    func testConvertsCompositionToCommaSeparatedList() {
        let input = """
        protocol Foo: Hashable & Identifiable & Sendable {}
        """
        let output = """
        protocol Foo: Hashable, Identifiable, Sendable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsCommaSeparatedListToComposition() {
        let input = """
        protocol Foo: Hashable, Identifiable, Sendable {}
        """
        let output = """
        protocol Foo: Hashable & Identifiable & Sendable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testConvertsMixedStylesToCommaSeparatedList() {
        let input = """
        protocol Foo: Hashable, Identifiable & Sendable {}
        """
        let output = """
        protocol Foo: Hashable, Identifiable, Sendable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsMixedStylesToComposition() {
        let input = """
        protocol Foo: Hashable, Identifiable & Sendable {}
        """
        let output = """
        protocol Foo: Hashable & Identifiable & Sendable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testConvertsMixedStylesStartingWithCompositionToCommaSeparatedList() {
        let input = """
        protocol Foo: Hashable & Identifiable, Sendable {}
        """
        let output = """
        protocol Foo: Hashable, Identifiable, Sendable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsMixedStylesStartingWithCompositionToComposition() {
        let input = """
        protocol Foo: Hashable & Identifiable, Sendable {}
        """
        let output = """
        protocol Foo: Hashable & Identifiable & Sendable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testConvertsWrappedCompositionToCommaSeparatedList() {
        let input = """
        protocol Foo:
            Hashable // hashable
            & Identifiable
            & Sendable
        {
            func foo()
        }
        """
        let output = """
        protocol Foo:
            Hashable, // hashable
            Identifiable,
            Sendable
        {
            func foo()
        }
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsWrappedCommaSeparatedListToComposition() {
        let input = """
        protocol Foo:
            Hashable, // hashable
            Identifiable,
            Sendable
        {
            func foo()
        }
        """
        let output = """
        protocol Foo:
            Hashable & // hashable
            Identifiable &
            Sendable
        {
            func foo()
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testConvertsCompositionWithTrailingOperatorsToCommaSeparatedList() {
        let input = """
        protocol Foo:
            Hashable &
            Identifiable
        {
            func foo()
        }
        """
        let output = """
        protocol Foo:
            Hashable,
            Identifiable
        {
            func foo()
        }
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsCompositionWithoutSpacesToCommaSeparatedList() {
        let input = """
        protocol Foo: Hashable&Identifiable {}
        """
        let output = """
        protocol Foo: Hashable, Identifiable {}
        """
        testFormatting(for: input, [output], rules: [.inheritanceClauses, .spaceAroundOperators])
    }

    func testConvertsLeadingCommasToComposition() {
        let input = """
        protocol Foo:
            Hashable
            , Identifiable
        {
            func foo()
        }
        """
        let output = """
        protocol Foo:
            Hashable
            & Identifiable
        {
            func foo()
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testConvertsUnindentedLeadingCommaToComposition() {
        let input = """
        protocol Foo: Hashable
        , Identifiable {}
        """
        let output = """
        protocol Foo: Hashable
            & Identifiable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, [output], rules: [.inheritanceClauses, .indent], options: options)
    }

    func testAddsSpacesAroundCompositionOperator() {
        let input = """
        protocol Foo: Hashable,Identifiable {}
        """
        let output = """
        protocol Foo: Hashable & Identifiable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testOnlyConvertsInheritedTypesToCommaSeparatedList() {
        let input = """
        protocol Foo<Element>: Bar<Baaz & Quux> & Quuz<Baaz & Quux> where Element: Baaz & Quux {
            associatedtype Element
            var value: Baaz & Quux { get }
        }
        """
        let output = """
        protocol Foo<Element>: Bar<Baaz & Quux>, Quuz<Baaz & Quux> where Element: Baaz & Quux {
            associatedtype Element
            var value: Baaz & Quux { get }
        }
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testOnlyConvertsInheritedTypesToComposition() {
        let input = """
        protocol Foo<Key, Value>: Bar<String, Int>, Baaz<String, Int> where Key: Hashable, Value: Sendable {
            associatedtype Key
            associatedtype Value
        }
        """
        let output = """
        protocol Foo<Key, Value>: Bar<String, Int> & Baaz<String, Int> where Key: Hashable, Value: Sendable {
            associatedtype Key
            associatedtype Value
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testPreservesCompositionInGenericArgumentsOfOnlyInheritedType() {
        let input = """
        protocol Foo: Bar<Baaz & Quux> {}
        """
        testFormatting(for: input, rule: .inheritanceClauses)
    }

    func testPreservesCommaSeparatedGenericArgumentsOfOnlyInheritedType() {
        let input = """
        protocol Foo: Bar<String, Int> {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }

    func testConvertsCompositionWithSuppressedConformance() {
        let input = """
        protocol Foo: Bar & ~Copyable {}
        """
        let output = """
        protocol Foo: Bar, ~Copyable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testPreservesCommaSeparatedListWithSuppressedConformance() {
        let input = """
        protocol Foo: AnyObject, ~Copyable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }

    func testPreservesInheritanceWithDisabledLine() {
        let input = """
        protocol Foo:
            Bar &
            // swiftformat:disable:next inheritanceClauses
            Baaz & Quux
        {
            func foo()
        }
        """
        testFormatting(for: input, rule: .inheritanceClauses)
    }

    func testPreservesInheritancePartiallyOutsideLineRange() throws {
        let input = """
        protocol Foo:
            Bar // bar
            & Baaz
        {
            func foo()
        }
        """
        XCTAssertEqual(try format(input, rules: [.inheritanceClauses], lineRange: 1 ... 2).output, input)
    }

    func testConvertsCompositionWithoutBodyAtEndOfFile() {
        let input = """
        protocol Foo: Bar & Baaz
        """
        let output = """
        protocol Foo: Bar, Baaz
        """
        // Fail quickly if parsing the inherited types never terminates, since tests have a long timeout by default
        let options = FormatOptions(timeout: 2)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testCompositionPreservesPropertyUsedBySynthesizedConformance() {
        let input = """
        protocol Foo: Equatable, Bar {}

        struct Baaz: Foo {
            private let quux: Int
        }
        """
        let output = """
        protocol Foo: Equatable & Bar {}

        struct Baaz: Foo {
            private let quux: Int
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, [output], rules: [.inheritanceClauses, .unusedDeclarations], options: options)
    }

    func testConvertsAllDeclarationTypesToCommaSeparatedList() {
        let input = """
        class Foo: Hashable & Identifiable {}
        actor Foo: Hashable & Identifiable {}
        struct Foo: Hashable & Identifiable {}
        enum Foo: Hashable & Identifiable {}
        protocol Foo: Hashable & Identifiable {}
        extension Foo: Hashable & Identifiable {}
        """
        let output = """
        class Foo: Hashable, Identifiable {}
        actor Foo: Hashable, Identifiable {}
        struct Foo: Hashable, Identifiable {}
        enum Foo: Hashable, Identifiable {}
        protocol Foo: Hashable, Identifiable {}
        extension Foo: Hashable, Identifiable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testConvertsAllDeclarationTypesToComposition() {
        let input = """
        class Foo: Hashable, Identifiable {}
        actor Foo: Hashable, Identifiable {}
        struct Foo: Hashable, Identifiable {}
        enum Foo: Hashable, Identifiable {}
        protocol Foo: Hashable, Identifiable {}
        extension Foo: Hashable, Identifiable {}
        """
        let output = """
        class Foo: Hashable & Identifiable {}
        actor Foo: Hashable & Identifiable {}
        struct Foo: Hashable & Identifiable {}
        enum Foo: Hashable & Identifiable {}
        protocol Foo: Hashable & Identifiable {}
        extension Foo: Hashable & Identifiable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testOnlyConvertsConfiguredDeclarationTypes() {
        let input = """
        class Foo: Hashable & Identifiable {}
        struct Foo: Hashable & Identifiable {}
        protocol Foo: Hashable & Identifiable {}
        """
        let output = """
        class Foo: Hashable & Identifiable {}
        struct Foo: Hashable, Identifiable {}
        protocol Foo: Hashable, Identifiable {}
        """
        let options = FormatOptions(inheritanceClauseTypes: ["struct", "protocol"])
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testMovesSuperclassToStartOfCommaSeparatedList() {
        let input = """
        class Base<Value> {}
        class Foo: Hashable & Identifiable & Base<Int> & Sendable {}
        """
        let output = """
        class Base<Value> {}
        class Foo: Base<Int>, Hashable, Identifiable, Sendable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses, exclude: [.preferFinalClasses])
    }

    func testMovesSuperclassToStartOfWrappedCommaSeparatedList() {
        let input = """
        class Base {}
        class Foo:
            Hashable &
            Identifiable &
            Base {}
        """
        let output = """
        class Base {}
        class Foo:
            Base,
            Hashable,
            Identifiable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testMovesSuperclassDeclaredInEnclosingTypeToStartOfCommaSeparatedList() {
        let input = """
        enum Outer {
            class Base {}

            enum Inner {
                class Foo: Hashable & Base {}
            }
        }
        """
        let output = """
        enum Outer {
            class Base {}

            enum Inner {
                class Foo: Base, Hashable {}
            }
        }
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testMovesSuperclassDeclaredInOtherFileToStartOfCommaSeparatedList() throws {
        let input = """
        class Foo: Bar & Base {}
        """
        let output = """
        class Foo: Base, Bar {}
        """
        let inputURL = URL(fileURLWithPath: "/Project/Sources/App/Input.swift")
        let otherURL = URL(fileURLWithPath: "/Project/Sources/App/Other.swift")
        let projectIndex = ProjectIndex(files: [
            inputURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            otherURL.path: makeSourceFileIndex(from: "class Base {}", moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.inheritanceClauses],
            to: tokenize(input),
            with: .default,
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: inputURL, projectIndex: projectIndex)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testMovesSuperclassNestedInGenericTypeToStartOfCommaSeparatedList() {
        let input = """
        enum Outer<Value> {
            class Base {}
        }

        class Foo: Hashable & Outer<[Int: Set<Int>]>.Base {}
        """
        let output = """
        enum Outer<Value> {
            class Base {}
        }

        class Foo: Outer<[Int: Set<Int>]>.Base, Hashable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testMovesSuperclassQualifiedByModuleNameToStartOfCommaSeparatedList() {
        let input = """
        class Base {}
        class Foo: Hashable & App.Base {}
        """
        let output = """
        class Base {}
        class Foo: App.Base, Hashable {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testDoesNotConfuseTypealiasInNamespaceWithSuperclass() {
        let input = """
        enum Namespace {
            typealias Alias = Hashable
        }

        class Alias {}
        class Base {}
        class Foo: Identifiable & Namespace.Alias & Base {}
        """
        let output = """
        enum Namespace {
            typealias Alias = Hashable
        }

        class Alias {}
        class Base {}
        class Foo: Base, Identifiable, Namespace.Alias {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testPreservesOrderOfTypesNotKnownToBeSuperclass() {
        let input = """
        protocol Bar {}
        class Foo: Baaz & Bar {}
        """
        let output = """
        protocol Bar {}
        class Foo: Baaz, Bar {}
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testPreservesCompositionWithCommentWhenSuperclassIsNotFirst() {
        let input = """
        class Base {}
        class Foo:
            Hashable & // hashable
            Base {}
        """
        testFormatting(for: input, rule: .inheritanceClauses)
    }

    func testPreservesPositionOfSuperclassInComposition() {
        let input = """
        class Base {}
        class Foo: Base, Hashable, Identifiable {}
        class Bar: Hashable & Base {}
        """
        let output = """
        class Base {}
        class Foo: Base & Hashable & Identifiable {}
        class Bar: Hashable & Base {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesEnumRawTypeFromComposition() {
        let input = """
        enum Foo: String, Hashable, Identifiable {
            case foo
        }
        """
        let output = """
        enum Foo: String, Hashable & Identifiable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesQualifiedEnumRawTypeFromComposition() {
        let input = """
        enum Foo: Swift.String, Hashable, Identifiable {
            case foo
        }
        """
        let output = """
        enum Foo: Swift.String, Hashable & Identifiable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesCustomEnumRawTypeFromComposition() {
        let input = """
        struct Raw: Equatable & ExpressibleByStringLiteral {
            init(stringLiteral _: String) {}
        }

        enum Foo: Raw, Hashable, Identifiable {
            case foo
        }
        """
        let output = """
        struct Raw: Equatable & ExpressibleByStringLiteral {
            init(stringLiteral _: String) {}
        }

        enum Foo: Raw, Hashable & Identifiable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesTypealiasForStandardEnumRawTypeFromComposition() {
        let input = """
        typealias Raw = String

        enum Foo: Raw, Hashable, Identifiable {
            case foo
        }
        """
        let output = """
        typealias Raw = String

        enum Foo: Raw, Hashable & Identifiable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesPrivateTypealiasForCustomEnumRawTypeFromComposition() {
        let input = """
        struct Raw: Equatable & ExpressibleByStringLiteral {
            init(stringLiteral _: String) {}
        }

        private typealias Alias = Raw

        private enum Foo: Alias, Hashable, Identifiable {
            case foo
        }
        """
        let output = """
        struct Raw: Equatable & ExpressibleByStringLiteral {
            init(stringLiteral _: String) {}
        }

        private typealias Alias = Raw

        private enum Foo: Alias, Hashable & Identifiable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testExcludesEnumRawTypeDeclaredInOtherFileFromComposition() throws {
        let input = """
        enum Foo: Raw, Bar, Baaz {}
        """
        let output = """
        enum Foo: Raw, Bar & Baaz {}
        """
        let inputURL = URL(fileURLWithPath: "/Project/Sources/App/Input.swift")
        let otherURL = URL(fileURLWithPath: "/Project/Sources/App/Other.swift")
        let projectIndex = ProjectIndex(files: [
            inputURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            otherURL.path: makeSourceFileIndex(from: "typealias Raw = String", moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.inheritanceClauses],
            to: tokenize(input),
            with: FormatOptions(inheritanceClauses: .protocolComposition),
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: inputURL, projectIndex: projectIndex)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testPreservesFirstTypeOfEnumOrClassBeforeComposition() {
        let input = """
        enum Foo: ExternalRawType, Bar & Baaz {}
        class Quux: ExternalSuperclass, Bar & Baaz<Int, String> & Hashable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options, exclude: [.preferFinalClasses])
    }

    func testComposesKnownProtocolBeforeComposition() {
        let input = """
        protocol Bar {}
        enum Foo: Bar, Baaz & Hashable {}
        class Quux: Bar, Baaz & Hashable {}
        """
        let output = """
        protocol Bar {}
        enum Foo: Bar & Baaz & Hashable {}
        class Quux: Bar & Baaz & Hashable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options, exclude: [.preferFinalClasses])
    }

    func testPreservesKnownSuperclassBeforeComposition() {
        let input = """
        class Base {}
        class Foo: Base, Bar & Baaz {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options, exclude: [.preferFinalClasses])
    }

    func testComposesFirstTypeOfStructBeforeComposition() {
        let input = """
        struct Foo: Bar, Baaz & Quux {}
        """
        let output = """
        struct Foo: Bar & Baaz & Quux {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testComposesFirstTypeOfEnumWhenOtherTypesAreNotAllInComposition() {
        let input = """
        enum Foo: Bar, Baaz & Quux, Hashable {}
        enum Quuz: Bar & Baaz, Quux {}
        """
        let output = """
        enum Foo: Bar & Baaz & Quux & Hashable {}
        enum Quuz: Bar & Baaz & Quux {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testComposesEnumConformancesNotKnownToBeRawType() {
        let input = """
        protocol Bar {}
        typealias Quux = Bar
        enum Foo: Bar, Hashable {}
        enum Baaz: Quux, Hashable {}
        enum Unknown: External, Hashable {}
        """
        let output = """
        protocol Bar {}
        typealias Quux = Bar
        enum Foo: Bar & Hashable {}
        enum Baaz: Quux & Hashable {}
        enum Unknown: External & Hashable {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, output, rule: .inheritanceClauses, options: options)
    }

    func testPreservesEnumWithOnlyRawTypeAndOneProtocol() {
        let input = """
        enum Foo: String, Hashable {
            case foo
        }
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }

    func testConvertsCompositionFollowingEnumRawTypeToCommaSeparatedList() {
        let input = """
        enum Foo: String, Hashable & Identifiable {
            case foo
        }
        """
        let output = """
        enum Foo: String, Hashable, Identifiable {
            case foo
        }
        """
        testFormatting(for: input, output, rule: .inheritanceClauses)
    }

    func testPreservesCommaSeparatedListWithNonisolatedConformance() {
        let input = """
        class Foo: Bar, nonisolated Baaz {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }

    func testPreservesCompositionWithAttribute() {
        let input = """
        protocol Foo: @MainActor Bar & Baaz {}
        """
        testFormatting(for: input, rule: .inheritanceClauses)
    }

    func testPreservesCommaSeparatedListWithAttribute() {
        let input = """
        protocol Foo: Bar, @MainActor Baaz {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }

    func testPreservesInheritanceWithClassConstraint() {
        let input = """
        protocol Foo: class, Bar {}
        """
        let options = FormatOptions(inheritanceClauses: .protocolComposition)
        testFormatting(for: input, rule: .inheritanceClauses, options: options)
    }
}
