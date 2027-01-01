//
//  DocCommentsTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 10/19/22.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class DocCommentsTests: XCTestCase {
    func testConvertCommentsToDocComments() {
        let input = """
        // Multi-line comment before class with
        // attribute between comment and declaration
        @objc
        class Foo {
            // Single line comment before property
            let foo = Foo()

            // Single line comment before property with property wrapper
            @State
            private let bar = Bar()

            // Single line comment
            func foo() {}

            /* Single line block comment before method */
            func baaz() {}

            /*
               Multi-line block comment before method with attribute.

               This comment has a blank line in it.
             */
            @nonobjc
            func baaz() {}
        }

        // Enum with a case
        enum Quux {
            // Documentation on an enum case
            case quux
        }

        extension Collection where Element: Foo {
            // Property in extension with where clause
            var foo: Foo {
                first!
            }
        }
        """

        let output = """
        /// Multi-line comment before class with
        /// attribute between comment and declaration
        @objc
        class Foo {
            /// Single line comment before property
            let foo = Foo()

            /// Single line comment before property with property wrapper
            @State
            private let bar = Bar()

            /// Single line comment
            func foo() {}

            /** Single line block comment before method */
            func baaz() {}

            /**
               Multi-line block comment before method with attribute.

               This comment has a blank line in it.
             */
            @nonobjc
            func baaz() {}
        }

        /// Enum with a case
        enum Quux {
            /// Documentation on an enum case
            case quux
        }

        extension Collection where Element: Foo {
            /// Property in extension with where clause
            var foo: Foo {
                first!
            }
        }
        """

        testFormatting(for: input, output, rule: .docComments, exclude: [.propertyTypes])
    }

    func testConvertDocCommentsToComments() {
        let input = """
        /// Comment not associated with class

        class Foo {
            /** Comment not associated with function */

            func bar() {
                /// Comment inside function declaration.
                /// This one is multi-line.

                /// This comment is inside a function and precedes a declaration,
                /// but we don't want to use doc comments inside property or function
                /// scopes since users typically don't think of these as doc comments,
                /// and this also breaks a common pattern where comments introduce
                /// an entire following block of code (not just the property)
                let bar: Bar? = Bar()
                print(bar)

                #if DEBUG
                    /// This comment is in a conditional compilation block
                    let baaz = Baaz()
                #endif
            }

            var baaz: Baaz {
                /// Comment inside property getter
                let baazImpl = Baaz()
                return baazImpl
            }

            var quux: Quux {
                didSet {
                    /// Comment inside didSet
                    let newQuux = Quux()
                    print(newQuux)
                }
            }
        }
        """

        let output = """
        // Comment not associated with class

        class Foo {
            /* Comment not associated with function */

            func bar() {
                // Comment inside function declaration.
                // This one is multi-line.

                // This comment is inside a function and precedes a declaration,
                // but we don't want to use doc comments inside property or function
                // scopes since users typically don't think of these as doc comments,
                // and this also breaks a common pattern where comments introduce
                // an entire following block of code (not just the property)
                let bar: Bar? = Bar()
                print(bar)

                #if DEBUG
                    // This comment is in a conditional compilation block
                    let baaz = Baaz()
                #endif
            }

            var baaz: Baaz {
                // Comment inside property getter
                let baazImpl = Baaz()
                return baazImpl
            }

            var quux: Quux {
                didSet {
                    // Comment inside didSet
                    let newQuux = Quux()
                    print(newQuux)
                }
            }
        }
        """

        testFormatting(for: input, output, rule: .docComments, exclude: [.redundantVariable])
    }

    func testPreservesDocComments() {
        let input = """
        /// Comment not associated with class

        class Foo {
            /** Comment not associated with function */

            // Documentation for function
            func bar() {
                /// Comment inside function declaration.
                /// This one is multi-line.

                /// This comment is inside a function and precedes a declaration.
                /// Since the option to preserve doc comments is enabled,
                /// it should be left as-is.
                let bar: Bar? = Bar()
                print(bar)
            }

            // Documentation for property
            var baaz: Baaz {
                /// Comment inside property getter
                let baazImpl = Baaz()
                return baazImpl
            }

            // Documentation for function
            var quux: Quux {
                didSet {
                    /// Comment inside didSet
                    let newQuux = Quux()
                    print(newQuux)
                }
            }
        }
        """

        let output = """
        /// Comment not associated with class

        class Foo {
            /** Comment not associated with function */

            /// Documentation for function
            func bar() {
                /// Comment inside function declaration.
                /// This one is multi-line.

                /// This comment is inside a function and precedes a declaration.
                /// Since the option to preserve doc comments is enabled,
                /// it should be left as-is.
                let bar: Bar? = Bar()
                print(bar)
            }

            /// Documentation for property
            var baaz: Baaz {
                /// Comment inside property getter
                let baazImpl = Baaz()
                return baazImpl
            }

            /// Documentation for function
            var quux: Quux {
                didSet {
                    /// Comment inside didSet
                    let newQuux = Quux()
                    print(newQuux)
                }
            }
        }
        """

        let options = FormatOptions(docComments: .preserve)
        testFormatting(for: input, output, rule: .docComments, options: options, exclude: [.redundantVariable])
    }

    func testDoesntConvertCommentBeforeConsecutivePropertiesToDocComment() {
        let input = """
        // Names of the planets
        struct PlanetNames {
            // Inner planets
            let mercury = "Mercury"
            let venus = "Venus"
            let earth = "Earth"
            let mars = "Mars"

            // Inner planets
            let jupiter = "Jupiter"
            let saturn = "Saturn"
            let uranus = "Uranus"
            let neptune = "Neptune"

            /// Dwarf planets
            let pluto = "Pluto"
            let ceres = "Ceres"
        }
        """

        let output = """
        /// Names of the planets
        struct PlanetNames {
            // Inner planets
            let mercury = "Mercury"
            let venus = "Venus"
            let earth = "Earth"
            let mars = "Mars"

            // Inner planets
            let jupiter = "Jupiter"
            let saturn = "Saturn"
            let uranus = "Uranus"
            let neptune = "Neptune"

            /// Dwarf planets
            let pluto = "Pluto"
            let ceres = "Ceres"
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testConvertsCommentsToDocCommentsInConsecutiveDeclarations() {
        let input = """
        // Names of the planets
        enum PlanetNames {
            // Mercuy
            case mercury
            // Venus
            case venus
            // Earth
            case earth
            // Mars
            case mars

            // Jupiter
            case jupiter

            // Saturn
            case saturn

            // Uranus
            case uranus

            // Neptune
            case neptune
        }
        """

        let output = """
        /// Names of the planets
        enum PlanetNames {
            /// Mercuy
            case mercury
            /// Venus
            case venus
            /// Earth
            case earth
            /// Mars
            case mars

            /// Jupiter
            case jupiter

            /// Saturn
            case saturn

            /// Uranus
            case uranus

            /// Neptune
            case neptune
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testDoesntConvertCommentBeforeConsecutiveEnumCasesToDocComment() {
        let input = """
        // Names of the planets
        enum PlanetNames {
            // Inner planets
            case mercury
            case venus
            case earth
            case mars

            // Inner planets
            case jupiter
            case saturn
            case uranus
            case neptune

            // Dwarf planets
            case pluto
            case ceres
        }
        """

        let output = """
        /// Names of the planets
        enum PlanetNames {
            // Inner planets
            case mercury
            case venus
            case earth
            case mars

            // Inner planets
            case jupiter
            case saturn
            case uranus
            case neptune

            // Dwarf planets
            case pluto
            case ceres
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testDoesntConvertCommentBeforeCommaDelimitedEnumCasesWhenPreviousGroupIsPreserved() {
        let input = """
        // Infix operators
        enum InfixOperator: String {
            // Arithmetic operators
            case plus = "+"
            case minus = "-"
            // Comparison operators
            case lt = "<"
            case gt = ">"
            // Boolean operators
            case and, or
        }
        """

        let output = """
        /// Infix operators
        enum InfixOperator: String {
            // Arithmetic operators
            case plus = "+"
            case minus = "-"
            // Comparison operators
            case lt = "<"
            case gt = ">"
            // Boolean operators
            case and, or
        }
        """

        testFormatting(for: input, output, rule: .docComments, exclude: [.wrapEnumCases])
    }

    func testDoesntConvertCommentBeforeSingleEnumCaseWhenPreviousGroupIsPreserved() {
        let input = """
        enum InfixOperator: String {
            // Comparison operators
            case lt = "<"
            case gt = ">"
            // Single case group
            case and
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertAnnotationCommentsToDocComments() {
        let input = """
        // swiftformat:disable some_swift_format_rule
        let testSwiftLint: Foo

        // swiftlint:disable some_swift_lint_rule
        let testSwiftLint: Foo

        // sourcery:directive
        let testSourcery: Foo
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertTODOCommentsToDocComments() {
        let input = """
        // TODO: Clean up this mess
        func doSomething() {}
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertCommentAfterTODOToDocComments() {
        let input = """
        // TODO: Clean up this mess
        // because it's bothering me
        func doSomething() {}
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertCommentBeforeTODOToDocComments() {
        let input = """
        // Something, something
        // TODO: Clean up this mess
        func doSomething() {}
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertPlaygroundMarkupToDocComments() {
        let input = """
        //: Shows how to greet someone.
        func greet() {}

        // Says goodbye.
        func leave() {}
        """
        let output = """
        //: Shows how to greet someone.
        func greet() {}

        /// Says goodbye.
        func leave() {}
        """
        testFormatting(for: input, output, rule: .docComments)
    }

    func testDoesntConvertCommentBeforePlaygroundMarkupToDocComments() {
        let input = """
        // Not rendered
        //: Rendered
        func greet() {}
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testDoesntConvertPlaygroundMarkupBlockToDocComment() {
        let input = """
        /*:
         # Greetings
         */
        func greet() {}
        """
        testFormatting(for: input, rule: .docComments, exclude: [.blockComments])
    }

    func testConvertNoteCommentsToDocComments() {
        let input = """
        // Does something
        // Note: not really
        func doSomething() {}
        """
        let output = """
        /// Does something
        /// Note: not really
        func doSomething() {}
        """
        testFormatting(for: input, output, rule: .docComments)
    }

    func testConvertURLCommentsToDocComments() {
        let input = """
        // Does something
        // http://example.com
        func doSomething() {}
        """
        let output = """
        /// Does something
        /// http://example.com
        func doSomething() {}
        """
        testFormatting(for: input, output, rule: .docComments)
    }

    func testMultilineDocCommentReplaced() {
        let input = """
        // A class
        // With some other details
        class Foo {}
        """
        let output = """
        /// A class
        /// With some other details
        class Foo {}
        """
        testFormatting(for: input, output, rule: .docComments)
    }

    func testCommentWithBlankLineNotReplaced() {
        let input = """
        // A class
        // With some other details

        class Foo {}
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testDocCommentsAssociatedTypeNotReplaced() {
        let input = """
        /// An interesting comment about Foo.
        associatedtype Foo
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testNonDocCommentsAssociatedTypeReplaced() {
        let input = """
        // An interesting comment about Foo.
        associatedtype Foo
        """
        let output = """
        /// An interesting comment about Foo.
        associatedtype Foo
        """
        testFormatting(for: input, output, rule: .docComments)
    }

    func testConditionalDeclarationCommentNotReplaced() {
        let input = """
        if let foo = bar,
           // baz
           let baz = bar
        {}
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testCommentInsideSwitchCaseNotReplaced() {
        let input = """
        switch foo {
        case .bar:
            // bar
            let bar = baz()

        default:
            // baz
            let baz = quux()
        }
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testDocCommentInsideIfdef() {
        let input = """
        #if DEBUG
            // return 3
            func returnNumber() { 3 }
        #endif
        """
        let output = """
        #if DEBUG
            /// return 3
            func returnNumber() { 3 }
        #endif
        """
        testFormatting(for: input, output, rule: .docComments, exclude: [.wrapFunctionBodies])
    }

    func testDocCommentInsideIfdefElse() {
        let input = """
        #if DEBUG
        #elseif PROD
            /// return 2
            func returnNumber() { 2 }
        #else
            /// return 3
            func returnNumber() { 3 }
        #endif
        """
        testFormatting(for: input, rule: .docComments, exclude: [.wrapFunctionBodies])
    }

    func testDocCommentForMacro() {
        let input = """
        /// Adds a static `logger` member to the type.
        @attached(member, names: named(logger)) public macro StaticLogger(
            subsystem: String? = nil,
            category: String? = nil
        ) = #externalMacro(module: "StaticLoggerMacros", type: "StaticLogger")
        """
        testFormatting(for: input, rule: .docComments)
    }

    func testCommentsTrailingDeclarationPreservedAsRegularComment() {
        let input = """
        // Comment
        let foo: Foo // Foo
        let bar: Bar // Bar
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDocCommentsTrailingDeclarationConvertedToRegularComment() {
        let input = """
        // Comment
        let foo: Foo /// Foo
        let foo: bar /// Bar

        """

        let output = """
        // Comment
        let foo: Foo // Foo
        let foo: bar // Bar

        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testDocCommentsAfterSwitchCase() {
        let input = """
        func foo() {
            switch bar {
            case .foo:
                break
            default:
                break
            }
        }

        /// Baz
        func baz() {}
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDocCommentsAfterConditionalSwitchCase() {
        let input = """
        func foo() {
            switch bar {
            #if DEBUG
                case .foo:
                    break
            #endif
            default:
                break
            }
        }

        /// Baz
        func baz() {}
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testPreserveDocCommentContinuousWithMarkComment() {
        let input = """
        // MARK: - PlaceholderFlowOrigin
        /// Placeholder text describing a sample flow origin.
        public enum PlaceholderFlowOrigin {
            case standard(ScreenAuthenticationType)
            case premium(sampleType: ScreenAuthenticationType?)
        }
        """

        testFormatting(for: input, rule: .docComments, exclude: [.blankLinesAroundMark])
    }

    func testPreserveDocCommentAfterSwiftFormatDirective() {
        let input = """
        // swiftformat:enable docComments
        /// Placeholder text describing a sample flow origin.
        public enum PlaceholderFlowOrigin {
            case standard(ScreenAuthenticationType)
            case premium(sampleType: ScreenAuthenticationType?)
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testPreserveDocCommentBeforeSwiftFormatDirective() {
        let input = """
        /// Placeholder text describing a sample flow origin.
        // swiftformat:enable:next docComments
        public enum PlaceholderFlowOrigin {
            case standard(ScreenAuthenticationType)
            case premium(sampleType: ScreenAuthenticationType?)
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testDocCommentOnNestedFunction() {
        let input = """
        // Parent function at file scope
        func parentFunction() {
            // Nested function inside parent function
            func nestedFunction() {
                print("foo bar")
            }
        }
        """

        let output = """
        /// Parent function at file scope
        func parentFunction() {
            /// Nested function inside parent function
            func nestedFunction() {
                print("foo bar")
            }
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testBeforeNonLocalDeclarationsConvertsTopLevelComments() {
        let input = """
        // A top-level type
        struct Foo {
            // A property in a type
            let bar: Int

            // A method in a type
            func baz() {
                // A local variable
                let quux = 1
                print(quux)
            }
        }

        // A top-level function
        func topLevel() {}
        """

        let output = """
        /// A top-level type
        struct Foo {
            /// A property in a type
            let bar: Int

            /// A method in a type
            func baz() {
                // A local variable
                let quux = 1
                print(quux)
            }
        }

        /// A top-level function
        func topLevel() {}
        """

        let options = FormatOptions(docComments: .beforeNonLocalDeclarations)
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testBeforeNonLocalDeclarationsDoesNotConvertNestedFunctionComments() {
        let input = """
        func parentFunction() {
            // Nested function inside parent function
            func nestedFunction() {
                print("foo bar")
            }
        }
        """

        let options = FormatOptions(docComments: .beforeNonLocalDeclarations)
        testFormatting(for: input, rule: .docComments, options: options)
    }

    func testDoesNotConvertLocalFunctionCommentAfterExecutableCode() {
        let input = """
        func outer() {
            let value = foo()
            let isEnabled = value != nil
            // This comment describes the local helper below.
            // It shouldn't be treated as API documentation.
            func inner() {
                bar()
            }
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testConvertsLocalFunctionDocCommentAfterExecutableCodeToRegularComment() {
        let input = """
        func outer() {
            let value = foo()
            let isEnabled = value != nil
            /// This comment describes the local helper below.
            /// It shouldn't be treated as API documentation.
            func inner() {
                bar()
            }
        }
        """

        let output = """
        func outer() {
            let value = foo()
            let isEnabled = value != nil
            // This comment describes the local helper below.
            // It shouldn't be treated as API documentation.
            func inner() {
                bar()
            }
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testPreservesDocCommentOnLocalFunctionAfterOtherLocalFunctions() {
        let input = """
        func outer() {
            /// Doc comment on the first local function.
            func first() {}

            /// Doc comment on the second local function.
            @Sendable
            func second() throws where T: Equatable {}

            /// Doc comment on the third local function.
            func third() {}
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testPreservesDocCommentOnLocalFunctionAfterLocalTypes() {
        let input = """
        func outer() {
            struct Helper {
                func run() {}
            }

            enum Mode {
                case a
            }

            /// Doc comment on a local function after local types.
            func inner() {}
        }
        """

        testFormatting(for: input, rule: .docComments)
    }

    func testConvertsLocalFunctionDocCommentAfterStatementFollowingLocalFunction() {
        let input = """
        func outer() {
            func first() {}
            let value = foo()
            /// Doc comment on a local function after executable code.
            func second() {}
        }
        """

        let output = """
        func outer() {
            func first() {}
            let value = foo()
            // Doc comment on a local function after executable code.
            func second() {}
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testConvertsLocalFunctionDocCommentAfterTrailingClosureCall() {
        let input = """
        func outer() {
            func first() {}
            items.forEach { print($0) }
            /// Doc comment on a local function after executable code.
            func second() {}
        }
        """

        let output = """
        func outer() {
            func first() {}
            items.forEach { print($0) }
            // Doc comment on a local function after executable code.
            func second() {}
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }

    func testBeforeDeclarationsAndLocalFunctionsPreservesLocalFunctionDocCommentAfterExecutableCode() {
        let input = """
        func outer() {
            let value = foo()
            /// Doc comment on a local function after executable code.
            func inner() {
                bar(value)
            }
        }
        """

        let options = FormatOptions(docComments: .beforeDeclarationsAndLocalFunctions)
        testFormatting(for: input, rule: .docComments, options: options)
    }

    func testBeforeDeclarationsAndLocalFunctionsConvertsLocalFunctionCommentAfterExecutableCodeToDocComment() {
        let input = """
        func outer() {
            let value = foo()
            // Comment on a local function after executable code.
            func inner() {
                bar(value)
            }
        }
        """

        let output = """
        func outer() {
            let value = foo()
            /// Comment on a local function after executable code.
            func inner() {
                bar(value)
            }
        }
        """

        let options = FormatOptions(docComments: .beforeDeclarationsAndLocalFunctions)
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testBeforeDeclarationsAndLocalFunctionsPreservesDocCommentsInAccessorsAndClosures() {
        let input = """
        struct Foo {
            var bar: Int {
                let value = baz()
                /// Doc comment on a local function in a getter.
                func helper() -> Int {
                    value
                }
                return helper()
            }

            let handler = {
                let value = baz()
                /// Doc comment on a local function in a closure.
                func helper() {
                    print(value)
                }
            }
        }
        """

        let options = FormatOptions(docComments: .beforeDeclarationsAndLocalFunctions)
        testFormatting(for: input, rule: .docComments, options: options)
    }

    func testBeforeDeclarationsAndLocalFunctionsUsesRegularCommentsForOtherLocalDeclarations() {
        let input = """
        func outer() {
            let value = foo()
            /// A local constant.
            let other = value + 1
        }
        """

        let output = """
        func outer() {
            let value = foo()
            // A local constant.
            let other = value + 1
        }
        """

        let options = FormatOptions(docComments: .beforeDeclarationsAndLocalFunctions)
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testBeforeNonLocalDeclarationsConvertsDocCommentOnNestedFunctionToRegularComment() {
        let input = """
        func parentFunction() {
            /// Nested function inside parent function
            func nestedFunction() {
                print("foo bar")
            }
        }
        """

        let output = """
        func parentFunction() {
            // Nested function inside parent function
            func nestedFunction() {
                print("foo bar")
            }
        }
        """

        let options = FormatOptions(docComments: .beforeNonLocalDeclarations)
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testExcludedDeclarationTypesPreservesRegularComment() {
        let input = """
        struct Foo {
            var foo: Bool

            // This is just a dev comment
            var bar: String

            // A method in a type
            func baz() {}
        }
        """

        let output = """
        struct Foo {
            var foo: Bool

            // This is just a dev comment
            var bar: String

            /// A method in a type
            func baz() {}
        }
        """

        let options = FormatOptions(excludedDeclarationTypes: ["var"])
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testExcludedDeclarationTypesPreservesDocComment() {
        let input = """
        func foo() {
            /// A local variable
            let bar = 1
            print(bar)
        }
        """

        let options = FormatOptions(excludedDeclarationTypes: ["let"])
        testFormatting(for: input, rule: .docComments, options: options)
    }

    func testExcludedDeclarationTypesWithClassModifier() {
        let input = """
        public class Foo {
            // Makes a value
            public class func make() {}

            // A class property
            public class var value: Int {
                0
            }
        }
        """

        let output = """
        public class Foo {
            // Makes a value
            public class func make() {}

            /// A class property
            public class var value: Int {
                0
            }
        }
        """

        let options = FormatOptions(excludedDeclarationTypes: ["func"])
        testFormatting(for: input, output, rule: .docComments, options: options)
    }

    func testExcludedDeclarationTypesPreservesImportDocComment() {
        let input = """
        /// Used for the Foo type
        import Foundation

        struct Foo {}
        """

        let options = FormatOptions(excludedDeclarationTypes: ["import"])
        testFormatting(for: input, rule: .docComments, options: options)
    }

    func testConvertMultilineDocBlockCommentToCommentWithoutTrailingSpace() {
        let input = """
        struct Foo {
            /**
             * Comment not associated with a declaration
             */
        }
        """

        let output = """
        struct Foo {
            /*
             * Comment not associated with a declaration
             */
        }
        """

        testFormatting(for: input, [output], rules: [.docComments, .spaceInsideComments, .trailingSpace])
    }

    func testConvertEmptyTripleSlashLineToComment() {
        let input = """
        func foo() {
            /// First line
            ///
            /// Second paragraph
            print("foo")
        }
        """

        let output = """
        func foo() {
            // First line
            //
            // Second paragraph
            print("foo")
        }
        """

        testFormatting(for: input, [output], rules: [.docComments, .spaceInsideComments, .trailingSpace])
    }

    func testCommentConvertedToDocCommentIsWrapped() {
        let input = """
        // A comment that is long enough to wrap
        let foo = 5
        """

        let output = """
        /// A comment that is long
        /// enough to wrap
        let foo = 5
        """

        testFormatting(for: input, [output], rules: [.docComments, .wrapSingleLineComments],
                       options: FormatOptions(maxWidth: 30))
    }

    func testTrailingDocCommentConvertedToCommentIsWrapped() {
        let input = """
        func foo() {
            bar() /// a long comment
            baz()
        }
        """

        let output = """
        func foo() {
            bar() // a long
            // comment
            baz()
        }
        """

        testFormatting(for: input, [output], rules: [.docComments, .wrapSingleLineComments],
                       options: FormatOptions(maxWidth: 20))
    }

    func testDocCommentBeforeConditionalAttributes() {
        let input = """
        public struct Job {
            let id: Int

            // The kind of work a job performs.
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #endif
            public enum Kind {
                case loadImage
            }
        }
        """

        let output = """
        public struct Job {
            let id: Int

            /// The kind of work a job performs.
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #endif
            public enum Kind {
                case loadImage
            }
        }
        """

        testFormatting(for: input, output, rule: .docComments)
    }
}
