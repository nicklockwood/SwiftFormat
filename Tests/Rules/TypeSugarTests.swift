//
//  TypeSugarTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 2/2/19.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class TypeSugarTests: XCTestCase {
    // arrays

    func testArrayTypeConvertedToSugar() {
        let input = """
        var foo: Array<String>
        """
        let output = """
        var foo: [String]
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testSwiftArrayTypeConvertedToSugar() {
        let input = """
        var foo: Swift.Array<String>
        """
        let output = """
        var foo: [String]
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testSwiftModuleSelectorStrippedWhenConvertedToSugar() {
        let input = """
        let a: Swift::Array<Swift::String>
        let b: Swift::Dictionary<String, Int>
        let c: Swift::Optional<Foo>
        """
        let output = """
        let a: [Swift::String]
        let b: [String: Int]
        let c: Foo?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testArrayNestedTypeAliasNotConvertedToSugar() {
        let input = """
        typealias Indices = Array<Foo>.Indices
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testTrailingCommaRemovedWhenConvertedToSugar() {
        let input = """
        let a: Array<Int,>
        let b: Optional<
            Int,
        >
        let c: Dictionary<String, Int,>
        """
        let output = """
        let a: [Int]
        let b: Int?
        let c: [String: Int]
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testTypeWithTrailingLineCommentNotConvertedToSugar() {
        let input = """
        let a: Array<
            Int // note
        >
        let b: Array<
            Int, // note
        >
        let c: Optional<Int // note
            ,>
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.trailingCommas, .leadingDelimiters])
    }

    func testTypeWithCommentAfterTrailingCommaNotConvertedToSugar() {
        let input = """
        let a: Array<Int, /* note */>
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.trailingCommas])
    }

    func testGenericListContainingOnlyACommaNotConvertedToSugar() {
        let input = """
        let a: Array<,>
        let b: Dictionary<,>
        let c: Optional<,>
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.trailingCommas])
    }

    func testArrayTypeReferenceConvertedToSugar() {
        let input = """
        let type = Array<Foo>.Type
        """
        let output = """
        let type = [Foo].Type
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testSwiftArrayTypeReferenceConvertedToSugar() {
        let input = """
        let type = Swift.Array<Foo>.Type
        """
        let output = """
        let type = [Foo].Type
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testArraySelfReferenceConvertedToSugar() {
        let input = """
        let type = Array<Foo>.self
        """
        let output = """
        let type = [Foo].self
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testSwiftArraySelfReferenceConvertedToSugar() {
        let input = """
        let type = Swift.Array<Foo>.self
        """
        let output = """
        let type = [Foo].self
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testArrayDeclarationNotConvertedToSugar() {
        let input = """
        struct Array<Element> {}
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testExtensionTypeSugar() {
        let input = """
        extension Array<Foo> {}
        extension Optional<Foo> {}
        extension Dictionary<Foo, Bar> {}
        extension Optional<Array<Dictionary<Foo, Array<Bar>>>> {}
        """

        let output = """
        extension [Foo] {}
        extension Foo? {}
        extension [Foo: Bar] {}
        extension [[Foo: [Bar]]]? {}
        """
        testFormatting(for: input, output, rule: .typeSugar, exclude: [.emptyExtensions])
    }

    // dictionaries

    func testDictionaryTypeConvertedToSugar() {
        let input = """
        var foo: Dictionary<String, Int>
        """
        let output = """
        var foo: [String: Int]
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testSwiftDictionaryTypeConvertedToSugar() {
        let input = """
        var foo: Swift.Dictionary<String, Int>
        """
        let output = """
        var foo: [String: Int]
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    // optionals

    func testOptionalPropertyTypeNotConvertedToSugarByDefault() {
        let input = """
        struct Bar {
            var bar: Optional<String>
        }
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testPreserveStructInitializerWithNestedEnum() {
        let input = """
        struct Material {
            var name: Swift.Optional<String> = "default"
            var opacity: Optional<Double>

            enum Mode {
                case opaque
            }

            var mode: Optional<Mode>
        }
        """
        let output = """
        struct Material {
            var name: String? = "default"
            var opacity: Optional<Double>

            enum Mode {
                case opaque
            }

            var mode: Optional<Mode>
        }
        """
        testFormatting(for: input, output, rule: .typeSugar,
                       options: FormatOptions(shortOptionals: .exceptPropertiesDeprecated))
    }

    func testOptionalTypeConvertedToSugar() {
        let input = """
        struct Bar {
            init() {
                foo = "foo"
            }

            var foo: Optional<String>
        }

        struct Baaz {
            var bar: Optional<String> = nil
            let bar: Optional<String>
        }

        struct Quuz {
            let bar: Optional<String>
        }
        """
        let output = """
        struct Bar {
            init() {
                foo = "foo"
            }

            var foo: String?
        }

        struct Baaz {
            var bar: String? = nil
            let bar: String?
        }

        struct Quuz {
            let bar: String?
        }
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testSwiftOptionalTypeConvertedToSugar() {
        let input = """
        var foo: Swift.Optional<String>
        """
        let output = """
        var foo: String?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testOptionalClosureParenthesizedConvertedToSugar() {
        let input = """
        var foo: Optional<(Int) -> String>
        """
        let output = """
        var foo: ((Int) -> String)?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testOptionalTupleWrappedInParensConvertedToSugar() {
        let input = """
        let foo: Optional<(foo: Int, bar: String)>
        """
        let output = """
        let foo: (foo: Int, bar: String)?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testOptionalComposedProtocolWrappedInParensConvertedToSugar() {
        let input = """
        let foo: Optional<UIView & Foo>
        """
        let output = """
        let foo: (UIView & Foo)?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testSwiftOptionalClosureParenthesizedConvertedToSugar() {
        let input = """
        var foo: Swift.Optional<(Int) -> String>
        """
        let output = """
        var foo: ((Int) -> String)?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testStrippingSwiftNamespaceInOptionalTypeWhenConvertedToSugar() {
        let input = """
        Swift.Optional<String>
        """
        let output = """
        String?
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testNestedTypesNamedLikeStandardTypesNotConvertedToSugar() {
        let input = """
        func foo(_ value: Foo.Optional<String>) {}
        func bar(_ value: Foo<Bar>.Optional<String>) {}
        func baz(_ value: Foo<Bar>.Array<String>) {}
        func quux(_ value: Foo.Dictionary<String, Int>) {}
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.unusedArguments])
    }

    func testModuleSelectorTypesNamedLikeStandardTypesNotConvertedToSugar() {
        let input = """
        func foo(_ value: Foo::Optional<String>) {}
        func bar(_ value: Foo::Array<String>) {}
        func baz(_ value: Foo::Dictionary<String, Int>) {}
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.unusedArguments])
    }

    func testStrippingSwiftNamespaceDoesNotStripPreviousSwiftNamespaceReferences() {
        let input = """
        let a: Swift.String = Optional<String>
        """
        let output = """
        let a: Swift.String = String?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testOptionalTypeInsideCaseConvertedToSugar() {
        let input = """
        if case .some(Optional<Any>.some(let foo)) = bar else {}
        """
        let output = """
        if case .some(Any?.some(let foo)) = bar else {}
        """
        testFormatting(for: input, output, rule: .typeSugar, exclude: [.hoistPatternLet])
    }

    func testSwitchCaseOptionalNotReplaced() {
        let input = """
        switch foo {
        case Optional<Any>.none:
        }
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testCaseOptionalNotReplaced2() {
        let input = """
        if case Optional<Any>.none = foo {}
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testSwitchCaseOptionalNotReplacedAfterOtherPattern() {
        let input = """
        switch foo {
        case .some(.bar), Optional<Foo>.none:
            break
        }
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.sortSwitchCases, .wrapSwitchCases])
    }

    func testSwitchCaseOptionalNotReplacedInTuplePattern() {
        let input = """
        switch (foo, bar) {
        case (Optional<Foo>.none, _):
            break
        }
        """
        testFormatting(for: input, rule: .typeSugar)
    }

    func testSwitchCaseOptionalNotReplacedAfterNestedSwitch() {
        let input = """
        switch foo {
        case 1 where ({ switch bar { case 1: return true; default: return false } }()), Optional<Int>.none:
            break
        }
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.wrapCaseBodies, .wrapSwitchCases])
    }

    func testSwitchCaseOptionalNotReplacedInTuplePatternAfterNestedSwitch() {
        let input = """
        switch foo {
        case (1, _) where bars.contains {
            switch $0 {
            case .some(1): true
            @unknown default: false
            }
        }, (Optional<Int>.none, _):
            break
        }
        """
        testFormatting(for: input, rule: .typeSugar, exclude: [.wrapSwitchCases])
    }

    func testOptionalReplacedInBodyOfSwitchNestedInPattern() {
        let input = """
        switch foo {
        case 1 where bars.contains {
            switch $0 {
            case .some(1): baz($0, Optional<Int>.none)
            default: baz($0, Optional<Int>.none)
            }
        }:
            foo = Optional<Int>.none
        }
        """
        let output = """
        switch foo {
        case 1 where bars.contains {
            switch $0 {
            case .some(1): baz($0, Int?.none)
            default: baz($0, Int?.none)
            }
        }:
            foo = Int?.none
        }
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testOptionalReplacedInSwitchCaseBody() {
        let input = """
        switch foo {
        case .bar(true):
            foo = Optional<Foo>.none
        }
        """
        let output = """
        switch foo {
        case .bar(true):
            foo = Foo?.none
        }
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testUnwrappedOptionalSomeParenthesized() {
        let input = """
        func foo() -> Optional<some Publisher<String, Never>> {}
        """
        let output = """
        func foo() -> (some Publisher<String, Never>)? {}
        """
        testFormatting(for: input, output, rule: .typeSugar)
    }

    func testUnwrappedOptionalSomeNotParenthesizedInSwift64() {
        let input = """
        func foo() -> Optional<some Publisher<String, Never>> {}
        """
        let output = """
        func foo() -> some Publisher<String, Never>? {}
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testUnwrappedOptionalAnyNotParenthesizedInSwift64() {
        let input = """
        func foo() -> Optional<any Publisher<String, Never>> {}
        """
        let output = """
        func foo() -> any Publisher<String, Never>? {}
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    // swift parser bug

    func testAvoidSwiftParserBugWithClosuresInsideArrays() {
        let input = """
        var foo = Array<(_ image: Data?) -> Void>()
        """
        testFormatting(for: input, rule: .typeSugar, options: FormatOptions(shortOptionals: .always), exclude: [.propertyTypes])
    }

    func testAvoidSwiftParserBugWithClosuresInsideDictionaries() {
        let input = """
        var foo = Dictionary<String, (_ image: Data?) -> Void>()
        """
        testFormatting(for: input, rule: .typeSugar, options: FormatOptions(shortOptionals: .always), exclude: [.propertyTypes])
    }

    func testAvoidSwiftParserBugWithClosuresInsideOptionals() {
        let input = """
        var foo = Optional<(_ image: Data?) -> Void>()
        """
        testFormatting(for: input, rule: .typeSugar, options: FormatOptions(shortOptionals: .always), exclude: [.propertyTypes])
    }

    func testDontOverApplyBugWorkaround() {
        let input = """
        var foo: Array<(_ image: Data?) -> Void>
        """
        let output = """
        var foo: [(_ image: Data?) -> Void]
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testDontOverApplyBugWorkaround2() {
        let input = """
        var foo: Dictionary<String, (_ image: Data?) -> Void>
        """
        let output = """
        var foo: [String: (_ image: Data?) -> Void]
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testDontOverApplyBugWorkaround3() {
        let input = """
        var foo: Optional<(_ image: Data?) -> Void>
        """
        let output = """
        var foo: ((_ image: Data?) -> Void)?
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options)
    }

    func testDontOverApplyBugWorkaround4() {
        let input = """
        var foo = Array<(image: Data?) -> Void>()
        """
        let output = """
        var foo = [(image: Data?) -> Void]()
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options, exclude: [.propertyTypes])
    }

    func testDontOverApplyBugWorkaround5() {
        let input = """
        var foo = Array<(Data?) -> Void>()
        """
        let output = """
        var foo = [(Data?) -> Void]()
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options, exclude: [.propertyTypes])
    }

    func testDontOverApplyBugWorkaround6() {
        let input = """
        var foo = Dictionary<Int, Array<(_ image: Data?) -> Void>>()
        """
        let output = """
        var foo = [Int: Array<(_ image: Data?) -> Void>]()
        """
        let options = FormatOptions(shortOptionals: .always)
        testFormatting(for: input, output, rule: .typeSugar, options: options, exclude: [.propertyTypes])
    }
}
