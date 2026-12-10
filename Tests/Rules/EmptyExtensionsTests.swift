//
//  EmptyExtensionsTests.swift
//  SwiftFormatTests
//
//  Created by Manny Lopez on 7/30/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class EmptyExtensionsTests: XCTestCase {
    func testRemoveEmptyExtension() {
        let input = """
        extension String {}

        extension String: Equatable {}
        """
        let output = """
        extension String: Equatable {}
        """
        testFormatting(for: input, output, rule: .emptyExtensions)
    }

    func testRemoveNonConformingEmptyExtension() {
        let input = """
        extension [Foo: Bar] {}

        extension Array where Element: Foo {}
        """
        let output = """

        """
        testFormatting(for: input, output, rule: .emptyExtensions)
    }

    func testDoNotRemoveEmptyConformingExtension() {
        let input = """
        extension String: Equatable {}
        extension Foo: @unchecked Sendable {}
        extension Bar: @retroactive @unchecked Sendable {}
        extension Module.Bar: @retroactive @unchecked Swift.Sendable {}
        """
        testFormatting(for: input, rule: .emptyExtensions)
    }

    func testDoNotRemoveAtModifierEmptyExtension() {
        let input = """
        @GenerateBoilerPlate
        extension Foo {}
        """
        testFormatting(for: input, rule: .emptyExtensions)
    }

    func testDoNotRemoveExtensionContainingFreestandingDeclarationMacro() {
        let input = """
        extension Foo {
            #bar(
                Baz.self,
                value: 1,
            )
        }
        """
        let output = """
        extension Foo {
            #bar(
                Baz.self,
                value: 1
            )
        }
        """
        testFormatting(for: input, [input, output], rules: [.emptyExtensions])
    }

    func testRemoveEmptyExtensionWithEmptyBody() {
        let input = """
        extension Foo { }

        extension Foo {

        }
        """
        let output = """

        """
        testFormatting(for: input, output, rule: .emptyExtensions)
    }

    func testRemoveUnusedPrivateDeclarationThenEmptyExtension() {
        let input = """
        class Foo {
            init() {}
        }
        extension Foo {
            private var bar: Bar { "bar" }
        }
        """

        let output = """
        class Foo {
            init() {}
        }

        """
        testFormatting(for: input, [output], rules: [.unusedDeclarations, .emptyExtensions])
    }

    func testDoNotRemoveNonEmptyExtensionHeaderOutsideLineRange() throws {
        // When a line range covers only the extension header, the body isn't parsed,
        // so the extension must not be treated as empty (would delete the header and
        // leave uncompilable body tokens behind).
        let input = """
        struct Foo {}

        extension Foo {
            func bar() {}
        }
        """
        let result = try format(input, rules: [.emptyExtensions], lineRange: 3 ... 3)
        XCTAssertEqual(result.output, input)
    }

    func testRemoveEmptyExtensionWithinLineRange() throws {
        // A genuinely empty extension that is fully inside the line range is still removed.
        let input = """
        struct Foo {}
        extension Foo {}
        struct Bar {}
        """
        let output = """
        struct Foo {}
        struct Bar {}
        """
        let result = try format(input, rules: [.emptyExtensions], lineRange: 2 ... 3)
        XCTAssertEqual(result.output, output)
    }
}
