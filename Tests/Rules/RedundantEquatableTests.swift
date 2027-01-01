// Created by Cal Stephens on 9/25/24.
// Copyright © 2024 Airbnb Inc. All rights reserved.

import XCTest
@testable import SwiftFormat

final class RedundantEquatableTests: XCTestCase {
    func testRemoveSimpleEquatableConformanceOnType() {
        let input = """
        struct Foo: Equatable {
            let bar: Bar
            let baaz: Baaz

            static func ==(lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
                    && lhs.baaz == rhs.baaz
            }
        }

        struct Baaz: Hashable {
            let foo: Foo

            static func ==(_ lhs: Baaz, _ rhs: Baaz) -> Bool {
                return lhs.foo == rhs.foo
            }
        }
        """

        let output = """
        struct Foo: Equatable {
            let bar: Bar
            let baaz: Baaz
        }

        struct Baaz: Hashable {
            let foo: Foo
        }
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope])
    }

    func testRemoveSimpleEquatableConformanceInExtensionType() {
        let input = """
        struct Foo {
            static let shared: Foo = .init()

            let bar: Bar

            var baaz: Baaz {
                didSet {
                    print("Updated baaz")
                }
            }

            var quux: Quux {
                Quux(baaz)
            }
        }

        extension Foo: Equatable {
            static func ==(lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz 
            }
        }
        """

        let output = """
        struct Foo {
            static let shared: Foo = .init()

            let bar: Bar

            var baaz: Baaz {
                didSet {
                    print("Updated baaz")
                }
            }

            var quux: Quux {
                Quux(baaz)
            }
        }

        extension Foo: Equatable {}
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .emptyBraces])
    }

    func testRemoveSimpleEquatableConformanceUsingSelfInExtensionType() {
        let input = """
        struct Foo {
            let bar: Bar
            let baaz: Baaz
        }

        extension Foo: Equatable {
            static func ==(lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
                    && lhs.baaz == rhs.baaz
            }
        }
        """

        let output = """
        struct Foo {
            let bar: Bar
            let baaz: Baaz
        }

        extension Foo: Equatable {}
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .emptyBraces])
    }

    func testPreservesEquatableImplementationNotComparingAllProperties() {
        let input = """
        struct Foo: Equatable {
            let bar: Bar
            let baaz: Baaz

            static func == (_ lhs: Foo, _ rhs: Foo) -> Equatable {
                lhs.bar == rhs.bar
            }
        }

        struct Baaz: Equatable {
            let foo: Foo

            static func == (_ lhs: Foo, _ rhs: Baaz) -> Equatable {
                lhs.foo.bar == rhs.foo.bar
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreservesEquatableImplementationInClass() {
        let input = """
        class Foo: Equatable {
            let bar: Bar
            let baaz: Baaz

            static func == (_ lhs: Foo, _ rhs: Foo) -> Equatable {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testAdoptsEquatableMacroOnClass() {
        let input = """
        import FooLib

        class Foo: Equatable {
            let bar: Bar
            let baaz: Baaz

            static func ==(lhs: Foo, rhs: Foo) -> Equatable {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz
            }
        }

        class Quux {
            let bar: Bar
            let baaz: Baaz
        }

        extension Quux: Equatable, OtherConformance {
            static func ==(_ lhs: Quux, _ rhs: Quux) -> Equatable {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz
            }
        }
        """

        let output = """
        import FooLib
        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
            let baaz: Baaz
        }

        @Equatable
        class Quux {
            let bar: Bar
            let baaz: Baaz
        }

        extension Quux: OtherConformance {}
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .emptyBraces, .blankLinesAtEndOfScope, .wrapAttributes, .sortImports],
            options: options
        )
    }

    func testAdoptsEquatableMacroOnClassInFragment() {
        let input = """
        import FooLib

        class Foo: Equatable {
            let bar: Bar
            let baaz: Baaz

            static func ==(lhs: Foo, rhs: Foo) -> Equatable {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz
            }
        }

        class Quux {
            let bar: Bar
            let baaz: Baaz
        }

        extension Quux: Equatable, OtherConformance {
            static func ==(_ lhs: Quux, _ rhs: Quux) -> Equatable {
                lhs.bar == rhs.bar && lhs.baaz == rhs.baaz
            }
        }
        """

        let output = """
        import FooLib

        @Equatable
        class Foo {
            let bar: Bar
            let baaz: Baaz
        }

        @Equatable
        class Quux {
            let bar: Bar
            let baaz: Baaz
        }

        extension Quux: OtherConformance {}
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib"),
            fragment: true
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .emptyBraces, .blankLinesAtEndOfScope, .wrapAttributes, .sortImports],
            options: options
        )
    }

    func testStructEquatableExtensionWithWhereClause() {
        let input = """
        struct Foo<Bar> {
            let bar: Bar
        }

        extension Foo: Equatable where Bar: Equatable {
            static func ==(lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        let output = """
        struct Foo<Bar> {
            let bar: Bar
        }

        extension Foo: Equatable where Bar: Equatable {}
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .emptyBraces])
    }

    func testClassEquatableExtensionWithWhereClause() {
        let input = """
        class Foo<Bar> {
            let bar: Bar
        }

        extension Foo: Equatable where Bar: Equatable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(for: input, rule: .redundantEquatable, options: options)
    }

    func testPreservesHashableConformance() {
        let input = """
        class Foo {
            let bar: Bar
        }

        extension Foo: Hashable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
            }

            func hash(into hasher: inout Hasher) {
                hasher.combine(bar)
            }
        }
        """

        let output = """
        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
        }

        extension Foo: Hashable {
            func hash(into hasher: inout Hasher) {
                hasher.combine(bar)
            }
        }
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )
        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope, .wrapAttributes], options: options)
    }

    func testAdoptsEquatableMacroWhenConformanceFollowsEquatableFunction() {
        let input = """
        class Foo {
            let bar: Bar

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }

        extension Foo: Equatable {}
        """

        let output = """
        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
        }

        extension Foo {}
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .blankLinesAtEndOfScope, .wrapAttributes],
            options: options,
            exclude: [.emptyExtensions]
        )
    }

    func testAdoptsEquatableMacroWhenConformanceInCompositionFollowsEquatableFunction() {
        let input = """
        class Foo {
            let bar: Bar

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }

        extension Foo: Equatable & OtherConformance {}
        """

        let output = """
        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
        }

        extension Foo: OtherConformance {}
        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .blankLinesAtEndOfScope, .wrapAttributes],
            options: options
        )
    }

    func testInsertsImportBelowHeaderCommentWithNoOtherComments() {
        let input = """
        // Created by Cal Stephens on 9/25/24.
        // Copyright © 2024 Airbnb Inc. All rights reserved.

        class Foo {
            let bar: Bar
        }

        extension Foo: Equatable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        let output = """
        // Created by Cal Stephens on 9/25/24.
        // Copyright © 2024 Airbnb Inc. All rights reserved.

        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
        }

        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .blankLinesAtEndOfScope, .emptyExtensions, .wrapAttributes, .consecutiveBlankLines],
            options: options
        )
    }

    func testInsertsImportBelowHeaderCommentWithOtherComments() {
        let input = """
        // Created by Cal Stephens on 9/25/24.
        // Copyright © 2024 Airbnb Inc. All rights reserved.

        import BarLib
        import FooLib

        class Foo {
            let bar: Bar
        }

        extension Foo: Equatable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        let output = """
        // Created by Cal Stephens on 9/25/24.
        // Copyright © 2024 Airbnb Inc. All rights reserved.

        import BarLib
        import FooLib
        import MyEquatableMacroLib

        @Equatable
        class Foo {
            let bar: Bar
        }

        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(
            for: input, [output],
            rules: [.redundantEquatable, .blankLinesAtEndOfScope, .emptyExtensions, .wrapAttributes, .consecutiveBlankLines, .sortImports],
            options: options
        )
    }

    func testRemoveSimpleEquatableConformanceOnNestedType() {
        let input = """
        enum Foo {
            enum Bar {
                struct Baaz: Equatable {
                    let foo: String
                    let bar: String

                    static func ==(lhs: Baaz, rhs: Baaz) -> Bool {
                        lhs.foo == rhs.foo
                            && lhs.bar == rhs.bar
                    }
                }
            }
        }
        """

        let output = """
        enum Foo {
            enum Bar {
                struct Baaz: Equatable {
                    let foo: String
                    let bar: String
                }
            }
        }
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope])
    }

    func testRemoveSimpleSelfEquatableConformanceOnNestedType() {
        let input = """
        enum Foo {
            enum Bar {
                struct Baaz: Equatable {
                    let foo: String
                    let bar: String

                    static func ==(lhs: Self, rhs: Self) -> Bool {
                        lhs.foo == rhs.foo
                            && lhs.bar == rhs.bar
                    }
                }
            }
        }
        """

        let output = """
        enum Foo {
            enum Bar {
                struct Baaz: Equatable {
                    let foo: String
                    let bar: String
                }
            }
        }
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope])
    }

    func testRemoveSimpleEquatableConformanceOnNestedTypeWithExtension() {
        let input = """
        enum Foo {
            enum Bar {
                struct Baaz {
                    let foo: String
                    let bar: String
                }
            }
        }

        extension Foo.Bar.Baaz: Equatable {
            static func ==(lhs: Baaz, rhs: Baaz) -> Bool {
                lhs.foo == rhs.foo
                    && lhs.bar == rhs.bar
            }
        }
        """

        let output = """
        enum Foo {
            enum Bar {
                struct Baaz {
                    let foo: String
                    let bar: String
                }
            }
        }

        extension Foo.Bar.Baaz: Equatable {}
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .emptyBraces])
    }

    func testAdoptsEquatableMacroOnNestedTypeWithExtension() {
        let input = """
        enum Foo {
            enum Bar {
                final class Baaz {
                    let foo: String
                    let bar: String
                }
            }
        }

        extension Foo.Bar.Baaz: Equatable {
            static func ==(lhs: Self, rhs: Self) -> Bool {
                lhs.foo == rhs.foo
                    && lhs.bar == rhs.bar
            }
        }
        """

        let output = """
        import MyEquatableMacroLib

        enum Foo {
            enum Bar {
                @Equatable
                final class Baaz {
                    let foo: String
                    let bar: String
                }
            }
        }

        """

        let options = FormatOptions(
            typeAttributes: .prevLine,
            equatableMacro: .macro("@Equatable", module: "MyEquatableMacroLib")
        )

        testFormatting(for: input, [output], rules: [.redundantEquatable, .emptyBraces, .wrapAttributes, .emptyExtensions, .consecutiveBlankLines], options: options)
    }

    func testPreserveCustomEquatableImplementationComparingAnyClass() {
        // `AnyClass` defines an `==` operator but is not Equatable.
        let input = """
        struct Foo: Equatable {
            let classValue: AnyClass

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.classValue == rhs.classValue
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveCustomEquatableImplementationComparingAnyType() {
        // `Any.Type` defines an `==` operator but is not Equatable.
        let input = """
        struct MyStruct: Equatable {
            let ty: Any.Type

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.ty == rhs.ty
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveCustomEquatableImplementationComparingMetatype() {
        // Metatypes like `Screen.Type` support `==` but are not Equatable.
        let input = """
        struct Route: Equatable {
            let path: String
            let screen: Screen.Type
            let decoder: any Decodable.Type

            static func == (lhs: Route, rhs: Route) -> Bool {
                lhs.path == rhs.path
                    && lhs.screen == rhs.screen
                    && lhs.decoder == rhs.decoder
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveCustomEquatableImplementationComparingOptionalMetatype() {
        // Optional metatypes support `==` but are not Equatable.
        let input = """
        struct Screen: Equatable {
            let cellClass: AnyClass?

            static func == (lhs: Screen, rhs: Screen) -> Bool {
                lhs.cellClass == rhs.cellClass
            }
        }

        struct Route: Equatable {
            let screen: Screen.Type?

            static func == (lhs: Route, rhs: Route) -> Bool {
                lhs.screen == rhs.screen
            }
        }

        struct Response: Equatable {
            let decoder: (any Decodable.Type)?

            static func == (lhs: Response, rhs: Response) -> Bool {
                lhs.decoder == rhs.decoder
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveCustomEquatableImplementationComparingTuple() {
        // Tuples define an `==` operator but are not Equatable.
        let input = """
        struct Foo: Equatable {
            let tupleValue: (string: String, int: Int)

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.tupleValue == rhs.tupleValue
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveCustomEquatableImplementationComparingOptionalTuple() {
        // Tuples define an `==` operator but are not Equatable.
        let input = """
        struct Foo: Equatable {
            let tupleValue: (string: String, int: Int)?

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.tupleValue == rhs.tupleValue
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithUsableFromInlineAttribute() {
        let input = """
        public struct Foo: Equatable {
            let bar: String

            @usableFromInline
            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithInlinableAttribute() {
        let input = """
        public struct Foo: Equatable {
            let bar: String

            @inlinable
            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationForStrideableType() {
        // `Strideable` provides a default `==` implementation via `distance(to:)`,
        // so a custom `==` on a Strideable type may be intentionally overriding that default.
        let input = """
        struct Foo: Strideable, Equatable {
            let value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }

            func distance(to other: Foo) -> Int {
                other.value - value
            }

            func advanced(by n: Int) -> Foo {
                Foo(value: value + n)
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithPropertyInConditionalCompilationBlock() {
        let input = """
        struct TypeIdentifier: Hashable {
            let id: ObjectIdentifier
            #if DEBUG
                let base: Any.Type
            #endif

            static func == (lhs: TypeIdentifier, rhs: TypeIdentifier) -> Bool {
                lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) {
                hasher.combine(id)
            }
        }
        """
        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithPropertyInNestedConditionalCompilationBlock() {
        let input = """
        struct Foo: Equatable {
            let bar: Int
            #if os(macOS)
                #if DEBUG
                    let baz: Int
                #endif
            #endif

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """
        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testRemoveEquatableImplementationWithOnlyMethodInConditionalCompilationBlock() {
        let input = """
        struct Foo: Equatable {
            let bar: Int
            #if DEBUG
                func debugDescription() -> String {
                    "\\(bar)"
                }
            #endif

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar
            }
        }
        """
        let output = """
        struct Foo: Equatable {
            let bar: Int
            #if DEBUG
                func debugDescription() -> String {
                    "\\(bar)"
                }
            #endif

        }
        """
        testFormatting(for: input, output, rule: .redundantEquatable, exclude: [.blankLinesAtEndOfScope])
    }

    func testPreserveEquatableImplementationForStrideableTypeInExtension() {
        // `Strideable` provides a default `==` implementation via `distance(to:)`,
        // so a custom `==` on a Strideable type may be intentionally overriding that default.
        let input = """
        struct Foo {
            let value: Int
        }

        extension Foo: Strideable {
            func distance(to other: Foo) -> Int {
                other.value - value
            }

            func advanced(by n: Int) -> Foo {
                Foo(value: value + n)
            }
        }

        extension Foo: Equatable {
            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationForStrideableTypeWithEquatableInExtension() {
        // `Strideable` provides a default `==` implementation via `distance(to:)`,
        // so a custom `==` on a Strideable type may be intentionally overriding that default.
        let input = """
        struct Foo: Strideable {
            let value: Int

            func distance(to other: Foo) -> Int {
                other.value - value
            }

            func advanced(by n: Int) -> Foo {
                Foo(value: value + n)
            }
        }

        extension Foo: Equatable {
            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationForStrideableTypeWithStrideableInExtension() {
        // `Strideable` provides a default `==` implementation via `distance(to:)`,
        // so a custom `==` on a Strideable type may be intentionally overriding that default.
        let input = """
        struct Foo: Equatable {
            let value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }

        extension Foo: Strideable {
            func distance(to other: Foo) -> Int {
                other.value - value
            }

            func advanced(by n: Int) -> Foo {
                Foo(value: value + n)
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithPropertyWrapper() {
        // Synthesized `Equatable` compares the backing storage `_value` rather than
        // the wrapped value `value`, which may fail to compile or change semantics.
        let input = """
        struct Foo: Equatable {
            @Wrapper var value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithQualifiedPropertyWrapper() {
        let input = """
        struct Foo: Equatable {
            let id: Int
            @Module.Wrapper(initialValue: 0) var count: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.id == rhs.id && lhs.count == rhs.count
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithPropertyWrapperInExtension() {
        let input = """
        struct Foo {
            @Wrapper var value: Int
        }

        extension Foo: Equatable {
            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithPropertyWrapperAndAvailableAttribute() {
        let input = """
        struct Foo: Equatable {
            @available(*, deprecated)
            @Wrapper var value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testRemoveEquatableImplementationWithBuiltInStoredPropertyAttributes() {
        let input = """
        public struct Foo: Equatable {
            @available(*, deprecated)
            let bar: String
            @usableFromInline
            let baz: Int
            @_spi(Private)
            let qux: Bool
            @objc
            let obj: Int
            @nonobjc
            let nonObj: Int
            @MainActor
            let main: Int
            @Swift.MainActor
            let swiftMain: Int
            @_Concurrency.MainActor
            let concurrencyMain: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.bar == rhs.bar &&
                    lhs.baz == rhs.baz &&
                    lhs.qux == rhs.qux &&
                    lhs.obj == rhs.obj &&
                    lhs.nonObj == rhs.nonObj &&
                    lhs.main == rhs.main &&
                    lhs.swiftMain == rhs.swiftMain &&
                    lhs.concurrencyMain == rhs.concurrencyMain
            }
        }
        """

        let output = """
        public struct Foo: Equatable {
            @available(*, deprecated)
            let bar: String
            @usableFromInline
            let baz: Int
            @_spi(Private)
            let qux: Bool
            @objc
            let obj: Int
            @nonobjc
            let nonObj: Int
            @MainActor
            let main: Int
            @Swift.MainActor
            let swiftMain: Int
            @_Concurrency.MainActor
            let concurrencyMain: Int
        }
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope])
    }

    func testPreserveEquatableImplementationWithCapitalizedMacroAttribute() {
        let input = """
        struct Foo: Equatable {
            @CustomMacro var value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithQualifiedUnderscoreOrLowercaseModuleWrapper() {
        let input = """
        struct Foo: Equatable {
            @_MyModule.Wrapper var first: Int
            @myModule.Wrapper var second: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.first == rhs.first && lhs.second == rhs.second
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testPreserveEquatableImplementationWithNamespaceQualifiedWrapper() {
        let input = """
        struct Foo: Equatable {
            @_MyModule::Wrapper var value: Int

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.value == rhs.value
            }
        }
        """

        testFormatting(for: input, rule: .redundantEquatable)
    }

    func testRemoveEquatableImplementationWithCapitalizedBuiltInPropertyAttributes() {
        let input = """
        struct Foo: Equatable {
            @NSCopying var copied: String
            @NSManaged var managed: Int
            @IBOutlet var outlet: Int
            @IBInspectable var inspectable: Bool
            @GKInspectable var gkInspectable: Double

            static func == (lhs: Foo, rhs: Foo) -> Bool {
                lhs.copied == rhs.copied &&
                    lhs.managed == rhs.managed &&
                    lhs.outlet == rhs.outlet &&
                    lhs.inspectable == rhs.inspectable &&
                    lhs.gkInspectable == rhs.gkInspectable
            }
        }
        """

        let output = """
        struct Foo: Equatable {
            @NSCopying var copied: String
            @NSManaged var managed: Int
            @IBOutlet var outlet: Int
            @IBInspectable var inspectable: Bool
            @GKInspectable var gkInspectable: Double
        }
        """

        testFormatting(for: input, [output], rules: [.redundantEquatable, .blankLinesAtEndOfScope])
    }
}
