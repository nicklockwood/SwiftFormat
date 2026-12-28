//
//  RedundantParensTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 11/2/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantParensTests: XCTestCase {
    func testUnsafeForLoop() {
        let input = """
        for unsafe (child) in unsafe (children) {
            print(child)
        }
        """
        let output = """
        for unsafe child in unsafe children {
            print(child)
        }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testUnsafeExpressionParensRemoved() {
        let input = """
        let value = unsafe (pointer.pointee + 1)
        """
        let output = """
        let value = unsafe pointer.pointee + 1
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testMultilineUnsafeExpressionParensNotRemoved() {
        // `unsafe` on a line of its own is parsed as an identifier, so this wouldn't compile.
        let input = """
        let value = unsafe (
            pointer.pointee + 1
        )
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMultilineTryUnsafeExpressionParensNotRemoved() {
        let input = """
        return try unsafe ( // comment
            pointer.load()
        )
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // around expressions

    func testRedundantParensRemoved() {
        let input = """
        (x || y)
        """
        let output = """
        x || y
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemoved2() {
        let input = """
        (x) || y
        """
        let output = """
        x || y
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemoved3() {
        let input = """
        x + (5)
        """
        let output = """
        x + 5
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemoved4() {
        let input = """
        (.bar)
        """
        let output = """
        .bar
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemoved5() {
        let input = """
        (Foo.bar)
        """
        let output = """
        Foo.bar
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemoved6() {
        let input = """
        (foo())
        """
        let output = """
        foo()
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemoved() {
        let input = """
        (x || y) * z
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemoved2() {
        let input = """
        (x + y) as Int
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemoved3() {
        let input = """
        x+(-5)
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators])
    }

    func testRedundantParensAroundIsNotRemoved() {
        let input = """
        a = (x is Int)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedBeforeSubscript() {
        let input = """
        (foo + bar)[baz]
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedBeforeCollectionLiteral() {
        let input = """
        (foo + bar)
        [baz]
        """
        let output = """
        foo + bar
        [baz]
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedBeforeFunctionInvocation() {
        let input = """
        (foo + bar)(baz)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedBeforeTuple() {
        let input = """
        (foo + bar)
        (baz, quux).0
        """
        let output = """
        foo + bar
        (baz, quux).0
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedBeforePostfixOperator() {
        let input = """
        (foo + bar)!
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedBeforeInfixOperator() {
        let input = """
        (foo + bar) * baz
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensNotRemovedAroundSelectorStringLiteral() {
        let input = """
        Selector((\"foo\"))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensRemovedOnLineAfterSelectorIdentifier() {
        let input = """
        Selector
        ((\"foo\"))
        """
        let output = """
        Selector
        (\"foo\")
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testMeaningfulParensNotRemovedAroundFileLiteral() {
        let input = """
        func foo(_ file: String = (#file)) {}
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.unusedArguments])
    }

    func testMeaningfulParensNotRemovedAroundOperator() {
        let input = """
        let foo: (Int, Int) -> Bool = (<)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensNotRemovedAroundOperatorWithSpaces() {
        let input = """
        let foo: (Int, Int) -> Bool = ( < )
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators, .spaceInsideParens])
    }

    func testMeaningfulParensNotRemovedAroundPrefixOperator() {
        let input = """
        let foo: (Int) -> Int = ( -)
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.spaceInsideParens])
    }

    func testMeaningfulParensAroundPrefixExpressionFollowedByDotNotRemoved() {
        let input = """
        let foo = (!bar).description
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensAroundPrefixExpressionWithSpacesFollowedByDotNotRemoved() {
        let input = """
        let foo = ( !bar ).description
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators, .spaceInsideParens])
    }

    func testMeaningfulParensAroundPrefixExpressionFollowedByPostfixExpressionNotRemoved() {
        let input = """
        let foo = (!bar)!
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensAroundPrefixExpressionFollowedBySubscriptNotRemoved() {
        let input = """
        let foo = (!bar)[5]
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensAroundPostfixExpressionFollowedByPostfixOperatorRemoved() {
        let input = """
        let foo = (bar!)!
        """
        let output = """
        let foo = bar!!
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensAroundPostfixExpressionFollowedByPostfixOperatorRemoved2() {
        let input = """
        let foo = ( bar! )!
        """
        let output = """
        let foo = bar!!
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensAroundPostfixExpressionRemoved() {
        let input = """
        let foo = foo + (bar!)
        """
        let output = """
        let foo = foo + bar!
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensAroundPostfixExpressionFollowedBySubscriptRemoved() {
        let input = """
        let foo = (bar!)[5]
        """
        let output = """
        let foo = bar![5]
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensAroundPrefixExpressionRemoved() {
        let input = """
        let foo = foo + (!bar)
        """
        let output = """
        let foo = foo + !bar
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensAroundInfixExpressionNotRemoved() {
        let input = """
        let foo = (foo + bar)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensAroundInfixEqualsExpressionNotRemoved() {
        let input = """
        let foo = (bar == baz)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensAroundClosureTypeRemoved() {
        let input = """
        typealias Foo = ((Int) -> Bool)
        """
        let output = """
        typealias Foo = (Int) -> Bool
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testNonRedundantParensAroundClosureTypeNotRemoved() {
        let input = """
        describe("getAlbums") {
            typealias PhotoCollectionEnumerationHandler = (PhotoCollection) -> Void
            typealias PhotoEnumerationHandler = (PhotoFetchResultEnumeration) -> Void
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // TODO: future enhancement
//    func testRedundantParensAroundClosureReturnTypeRemoved() {
//        let input = "typealias Foo = (Int) -> ((Int) -> Bool)"
//        let output = "typealias Foo = (Int) -> (Int) -> Bool"
//        testFormatting(for: input, output, rule: .redundantParens)
//    }

    func testRedundantParensAroundNestedClosureTypesNotRemoved() {
        let input = """
        typealias Foo = (((Int) -> Bool) -> Int) -> ((String) -> Bool) -> Void
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensAroundClosureTypeNotRemoved() {
        let input = """
        let foo = ((Int) -> Bool)?
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensAroundTryExpressionNotRemoved() {
        let input = """
        let foo = (try? bar()) != nil
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMeaningfulParensAroundAwaitExpressionNotRemoved() {
        let input = """
        if !(await isSomething()) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensAroundConsumeAndCopyNotRemoved() {
        let input = """
        let foo = (consume self).take()
        let bar = (copy values)[0]
        let baz = (consume callback)()
        let quux = (copy value)?.count
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensAroundConsumeAndCopyRemoved() {
        let input = """
        let foo = (consume bar)
        let baz = (copy).count
        """
        let output = """
        let foo = consume bar
        let baz = copy.count
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensInReturnRemoved() {
        let input = """
        return (true)
        """
        let output = """
        return true
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensInMultilineReturnRemovedCleanly() {
        let input = """
        return (
            foo
                .bar
        )
        """
        let output = """
        return
            foo
                .bar

        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    // around conditions

    func testRedundantParensRemovedInIf() {
        let input = """
        if (x || y) {}
        """
        let output = """
        if x || y {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf2() {
        let input = """
        if (x) || y {}
        """
        let output = """
        if x || y {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf3() {
        let input = """
        if x + (5) == 6 {}
        """
        let output = """
        if x + 5 == 6 {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf4() {
        let input = """
        if (x || y), let foo = bar {}
        """
        let output = """
        if x || y, let foo = bar {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf5() {
        let input = """
        if (.bar) {}
        """
        let output = """
        if .bar {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf6() {
        let input = """
        if (Foo.bar) {}
        """
        let output = """
        if Foo.bar {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf7() {
        let input = """
        if (foo()) {}
        """
        let output = """
        if foo() {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIf8() {
        let input = """
        if x, (y == 2) {}
        """
        let output = """
        if x, y == 2 {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInIfWithNoSpace() {
        let input = """
        if(x) {}
        """
        let output = """
        if x {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedInHashIfWithNoSpace() {
        let input = """
        #if(x)
        #endif
        """
        let output = """
        #if x
        #endif
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedInIf() {
        let input = """
        if (x || y) * z {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testOuterParensRemovedInWhile() {
        let input = """
        while ((x || y) && z) {}
        """
        let output = """
        while (x || y) && z {}
        """
        testFormatting(for: input, output, rule: .redundantParens, exclude: [.andOperator])
    }

    func testOuterParensRemovedInIf() {
        let input = """
        if (Foo.bar(baz)) {}
        """
        let output = """
        if Foo.bar(baz) {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testCaseOuterParensRemoved() {
        let input = """
        switch foo {
        case (Foo.bar(let baz)):
        }
        """
        let output = """
        switch foo {
        case Foo.bar(let baz):
        }
        """
        testFormatting(for: input, output, rule: .redundantParens, exclude: [.hoistPatternLet])
    }

    func testCaseLetOuterParensRemoved() {
        let input = """
        switch foo {
        case let (Foo.bar(baz)):
        }
        """
        let output = """
        switch foo {
        case let Foo.bar(baz):
        }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testCaseVarOuterParensRemoved() {
        let input = """
        switch foo {
        case var (Foo.bar(baz)):
        }
        """
        let output = """
        switch foo {
        case var Foo.bar(baz):
        }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testGuardParensRemoved() {
        let input = """
        guard (x == y) else { return }
        """
        let output = """
        guard x == y else { return }
        """
        testFormatting(for: input, output, rule: .redundantParens,
                       exclude: [.wrapConditionalBodies])
    }

    func testForValueParensRemoved() {
        let input = """
        for (x) in (y) {}
        """
        let output = """
        for _ in y {}
        """
        testFormatting(for: input, [output], rules: [.redundantParens, .unusedArguments])
    }

    func testParensForLoopWhereClauseMethodNotRemoved() {
        let input = """
        for foo in foos where foo.method() { print(foo) }
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.wrapLoopBodies])
    }

    func testSpaceInsertedWhenRemovingParens() {
        let input = """
        if(x.y) {}
        """
        let output = """
        if x.y {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testSpaceInsertedWhenRemovingParens2() {
        let input = """
        while(!foo) {}
        """
        let output = """
        while !foo {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testNoDoubleSpaceWhenRemovingParens() {
        let input = """
        if ( x.y ) {}
        """
        let output = """
        if x.y {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testNoDoubleSpaceWhenRemovingParens2() {
        let input = """
        if (x.y) {}
        """
        let output = """
        if x.y {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    // around function and closure arguments

    func testNestedClosureParensNotRemoved() {
        let input = """
        foo { _ in foo(y) {} }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testClosureTypeNotUnwrapped() {
        let input = """
        foo = (Bar) -> Baz
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testOptionalFunctionCallNotUnwrapped() {
        let input = """
        foo?(bar)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testOptionalFunctionCallResultNotUnwrapped() {
        let input = """
        bar = (foo?()).flatMap(Bar.init)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testOptionalSubscriptResultNotUnwrapped() {
        let input = """
        bar = (foo?[0]).flatMap(Bar.init)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testOptionalMemberResultNotUnwrapped() {
        let input = """
        bar = (foo?.baz).flatMap(Bar.init)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testForceUnwrapFunctionCallNotUnwrapped() {
        let input = """
        foo!(bar)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testCurriedFunctionCallNotUnwrapped() {
        let input = """
        foo(bar)(baz)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testCurriedFunctionCallNotUnwrapped2() {
        let input = """
        foo(bar)(baz) + quux
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testSubscriptFunctionCallNotUnwrapped() {
        let input = """
        foo[\"bar\"](baz)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedInsideClosure() {
        let input = """
        { (foo) + bar }
        """
        let output = """
        { foo + bar }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensRemovedAroundFunctionArgument() {
        let input = """
        foo(bar: (5))
        """
        let output = """
        foo(bar: 5)
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAroundOptionalClosureType() {
        let input = """
        let foo = (() -> ())?
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.void])
    }

    func testRequiredParensNotRemovedAroundOptionalRange() {
        let input = """
        let foo = (2...)?
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundOptionalUnwrap() {
        let input = """
        let foo = (bar!)+5
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators])
    }

    func testRedundantParensRemovedAroundOptionalOptional() {
        let input = """
        let foo: (Int?)?
        """
        let output = """
        let foo: Int??
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundOptionalOptional2() {
        let input = """
        let foo: (Int!)?
        """
        let output = """
        let foo: Int!?
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundOptionalOptional3() {
        let input = """
        let foo: (Int?)!
        """
        let output = """
        let foo: Int?!
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAroundOptionalAnyType() {
        let input = """
        let foo: (any Foo)?
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundOptionalAnyTypeInSwift64() {
        let input = """
        let foo: (any Foo)?
        """
        let output = """
        let foo: any Foo?
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options)
    }

    func testRedundantParensRemovedAroundOptionalSomeTypeInSwift64() {
        let input = """
        let foo: (some Publisher<String, Never>)?
        """
        let output = """
        let foo: some Publisher<String, Never>?
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options)
    }

    func testParensNotRemovedAroundOptionalAnyComposedTypeInSwift64() {
        let input = """
        let foo: (any Foo & Bar)?
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, rule: .redundantParens, options: options)
    }

    func testRedundantParensRemovedAroundOptionalAnyReturnTypeInSwift64() {
        let input = """
        func foo() -> (any Foo)? { nil }
        func bar(_ bar: (any Bar)?) async throws -> (any Bar)? { bar }
        func baaz(
            baaz: Baaz
        ) -> (some Baaz)? {
            baaz
        }

        let quux: () -> (any Quux)?
        let closure = { (foo: (any Foo)?) -> (any Foo)? in foo }
        subscript(index: Int) -> (any Foo<Bar>)? { nil }
        """
        let output = """
        func foo() -> any Foo? { nil }
        func bar(_ bar: any Bar?) async throws -> any Bar? { bar }
        func baaz(
            baaz: Baaz
        ) -> some Baaz? {
            baaz
        }

        let quux: () -> any Quux?
        let closure = { (foo: any Foo?) -> any Foo? in foo }
        subscript(index: Int) -> any Foo<Bar>? { nil }
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options,
                       exclude: [.wrapFunctionBodies, .trailingCommas, .unusedArguments])
    }

    func testParensNotRemovedAroundOptionalAnyReturnTypeBeforeSwift64() {
        let input = """
        func foo() -> (any Foo)? { nil }
        weak var bar: (any Bar)!
        """
        let options = FormatOptions(swiftVersion: "6.3")
        testFormatting(for: input, rule: .redundantParens, options: options,
                       exclude: [.wrapFunctionBodies])
    }

    func testRedundantParensRemovedAroundImplicitlyUnwrappedAnyTypeInSwift64() {
        let input = """
        weak var foo: (any Foo)!
        func bar() -> (any Bar)! { nil }
        """
        let output = """
        weak var foo: any Foo!
        func bar() -> any Bar! { nil }
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options,
                       exclude: [.wrapFunctionBodies])
    }

    func testRedundantParensRemovedAroundOptionalAnyTypeInCastInSwift64() {
        let input = """
        let foo = bar as (any Foo)?
        let baaz = bar as? (any Foo)?
        let quux = bar as! (any Foo)?
        if bar is (any Foo)? {}
        """
        let output = """
        let foo = bar as any Foo?
        let baaz = bar as? any Foo?
        let quux = bar as! any Foo?
        if bar is any Foo? {}
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options)
    }

    func testRedundantParensRemovedAroundOptionalAnyTypeAfterParameterModifierInSwift64() {
        let input = """
        func foo(
            a: inout (any Foo)?,
            b: borrowing (any Foo)?,
            c: consuming (any Foo)?,
            d: sending (any Foo)?,
            e: isolated (any Actor)? = #isolation
        ) {}
        """
        let output = """
        func foo(
            a: inout any Foo?,
            b: borrowing any Foo?,
            c: consuming any Foo?,
            d: sending any Foo?,
            e: isolated any Actor? = #isolation
        ) {}
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options,
                       exclude: [.trailingCommas, .unusedArguments, .noExplicitOwnership])
    }

    func testRedundantParensRemovedAroundNestedOptionalAnyTypeInSwift64() {
        let input = """
        let foo: (any Foo)??
        let bar: [String: (any Bar)?]
        let baaz: (Int?, (any Baaz)?) -> Void
        let quux: (any Quux.Type)?
        """
        let output = """
        let foo: any Foo??
        let bar: [String: any Bar?]
        let baaz: (Int?, any Baaz?) -> Void
        let quux: any Quux.Type?
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, output, rule: .redundantParens, options: options)
    }

    func testParensNotRemovedAroundOptionalAnyTypeWithMemberAccessInSwift64() {
        let input = """
        let foo: (any Foo)?.Type
        let bar = (any Foo)?.self
        let baaz = (any Foo)?.none
        let quux = (any Foo)?(nil)
        let fooBar = (any Foo)??
            .none
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, rule: .redundantParens, options: options)
    }

    func testParensNotRemovedAroundOptionalAnyTypeWithTrailingCommentInSwift64() {
        let input = """
        let foo: (any Foo /* comment */ )?
        """
        let options = FormatOptions(swiftVersion: "6.4")
        testFormatting(for: input, rule: .redundantParens, options: options)
    }

    func testRequiredParensNotRemovedAroundAnyTypeSelf() {
        let input = """
        let foo = (any Foo).self
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAroundAnyTypeType() {
        let input = """
        let foo: (any Foo).Type
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAroundAnyComposedMetatype() {
        let input = """
        let foo: any (A & B).Type
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundAnyType() {
        let input = """
        let foo: (any Foo)
        """
        let output = """
        let foo: any Foo
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundAnyTypeInsideArray() {
        let input = """
        let foo: [(any Foo)]
        """
        let output = """
        let foo: [any Foo]
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensAroundParameterPackEachNotRemoved() {
        let input = """
        func f<each V>(_: repeat ((each V).Type, as: (each V) -> String)) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundOptionalClosureType() {
        let input = """
        let foo = ((() -> ()))?
        """
        let output = """
        let foo = (() -> ())?
        """
        testFormatting(for: input, output, rule: .redundantParens, exclude: [.void])
    }

    func testRequiredParensNotRemovedAfterClosureArgument() {
        let input = """
        foo({ /* code */ }())
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAfterClosureArgument2() {
        let input = """
        foo(bar: { /* code */ }())
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAfterClosureArgument3() {
        let input = """
        foo(bar: 5, { /* code */ }())
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAfterClosureInsideArray() {
        let input = """
        [{ /* code */ }()]
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAfterClosureInsideArrayWithTrailingComma() {
        let input = """
        [{ /* code */ }(),]
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.trailingCommas])
    }

    func testRequiredParensNotRemovedAfterClosureInWhereClause() {
        let input = """
        case foo where { x == y }():
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.redundantClosure])
    }

    // around closure arguments

    func testSingleClosureArgumentUnwrapped() {
        let input = """
        { (foo) in }
        """
        let output = """
        { foo in }
        """
        testFormatting(for: input, output, rule: .redundantParens, exclude: [.unusedArguments])
    }

    func testSingleMainActorClosureArgumentUnwrapped() {
        let input = """
        { @MainActor (foo) in }
        """
        let output = """
        { @MainActor foo in }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testSingleClosureArgumentWithReturnValueUnwrapped() {
        let input = """
        { (foo) -> Int in 5 }
        """
        let output = """
        { foo -> Int in 5 }
        """
        testFormatting(for: input, output, rule: .redundantParens, exclude: [.unusedArguments])
    }

    func testSingleAnonymousClosureArgumentUnwrapped() {
        let input = """
        { (_) in }
        """
        let output = """
        { _ in }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testSingleAnonymousClosureArgumentNotUnwrapped() {
        let input = """
        { (_ foo) in }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testTypedClosureArgumentNotUnwrapped() {
        let input = """
        { (foo: Int) in print(foo) }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testSingleClosureArgumentAfterCaptureListUnwrapped() {
        let input = """
        { [weak self] (foo) in self.bar(foo) }
        """
        let output = """
        { [weak self] foo in self.bar(foo) }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testMultipleClosureArgumentUnwrapped() {
        let input = """
        { (foo, bar) in foo(bar) }
        """
        let output = """
        { foo, bar in foo(bar) }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testTypedMultipleClosureArgumentNotUnwrapped() {
        let input = """
        { (foo: Int, bar: String) in foo(bar) }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testEmptyClosureArgsNotUnwrapped() {
        let input = """
        { () in }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMainActorEmptyParensWithReturnTypeNotUnwrapped() {
        let input = """
        { @MainActor () -> Bool in
            false
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMainActorEmptyParensWithReturnTypeNotUnwrappedInTask() {
        let input = """
        func someFunction() async -> Bool {
            await Task { @MainActor () -> Bool in
                false
            }.value
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testMainActorEmptyParensWithThrowsNotUnwrapped() {
        let input = """
        { @MainActor () throws -> Bool in
            false
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testClosureArgsContainingSelfNotUnwrapped() {
        let input = """
        { (self) in self }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testClosureArgsContainingSelfNotUnwrapped2() {
        let input = """
        { (foo, self) in foo(self) }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testClosureArgsContainingSelfNotUnwrapped3() {
        let input = """
        { (self, foo) in foo(self) }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testNoRemoveParensAroundArrayInitializer() {
        let input = """
        let foo = bar { [Int](foo) }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testNoRemoveParensAroundForIndexInsideClosure() {
        let input = """
        let foo = {
            for (_, _) in bar {}
        }()
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testNoRemoveRequiredParensInsideClosure() {
        let input = """
        let foo = { _ in (a + b).c }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // before trailing closure

    func testParensRemovedBeforeTrailingClosure() {
        let input = """
        var foo = bar() { /* some code */ }
        """
        let output = """
        var foo = bar { /* some code */ }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensRemovedBeforeTrailingClosure2() {
        let input = """
        let foo = bar() { /* some code */ }
        """
        let output = """
        let foo = bar { /* some code */ }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensRemovedBeforeTrailingClosure3() {
        let input = """
        var foo = bar() { /* some code */ }
        """
        let output = """
        var foo = bar { /* some code */ }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensRemovedBeforeTrailingClosureInsideHashIf() {
        let input = """
        #if baz
            let foo = bar() { /* some code */ }
        #endif
        """
        let output = """
        #if baz
            let foo = bar { /* some code */ }
        #endif
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeVarBody() {
        let input = """
        var foo = bar() { didSet {} }
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.wrapPropertyBodies])
    }

    func testParensNotRemovedBeforeFunctionBody() {
        let input = """
        func bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeIfBody() {
        let input = """
        if let foo = bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeIfBody2() {
        let input = """
        if try foo as Bar && baz() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeIfBody3() {
        let input = """
        if #selector(foo(_:)) && bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.andOperator])
    }

    func testParensNotRemovedBeforeIfBody4() {
        let input = """
        if let data = #imageLiteral(resourceName: \"abc.png\").pngData() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeIfBody5() {
        let input = """
        if currentProducts != newProducts.map { $0.id }.sorted() {
            self?.products.accept(newProducts)
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeIfBodyAfterTry() {
        let input = """
        if let foo = try bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeCompoundIfBody() {
        let input = """
        if let foo = bar(), let baz = quux() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeForBody() {
        let input = """
        for _ in bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeWhileBody() {
        let input = """
        while let foo = bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeCaseBody() {
        let input = """
        if case foo = bar() { /* some code */ }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedBeforeSwitchBody() {
        let input = """
        switch foo() {
        default: break
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAfterAnonymousClosureInsideIfStatementBody() {
        let input = """
        if let foo = bar(), { x == y }() {}
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.redundantClosure])
    }

    func testParensNotRemovedInGenericInit() {
        let input = """
        init<T>(_: T) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedInGenericInit2() {
        let input = """
        init<T>() {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedInGenericFunction() {
        let input = """
        func foo<T>(_: T) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedInGenericFunction2() {
        let input = """
        func foo<T>() {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedInGenericInstantiation() {
        let input = """
        let foo = Foo<T>()
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.propertyTypes])
    }

    func testParensNotRemovedInGenericInstantiation2() {
        let input = """
        let foo = Foo<T>(bar)
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.propertyTypes])
    }

    func testRedundantParensRemovedAfterGenerics() {
        let input = """
        let foo: Foo<T>
        (a) + b
        """
        let output = """
        let foo: Foo<T>
        a + b
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testRedundantParensRemovedAfterGenerics2() {
        let input = """
        let foo: Foo<T>
        (foo())
        """
        let output = """
        let foo: Foo<T>
        foo()
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    // closure expression

    func testParensAroundClosureRemoved() {
        let input = """
        let foo = ({ /* some code */ })
        """
        let output = """
        let foo = { /* some code */ }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensAroundClosureAssignmentBlockRemoved() {
        let input = """
        let foo = ({ /* some code */ })()
        """
        let output = """
        let foo = { /* some code */ }()
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensAroundClosureInCompoundExpressionRemoved() {
        let input = """
        if foo == ({ /* some code */ }), let bar = baz {}
        """
        let output = """
        if foo == { /* some code */ }, let bar = baz {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedAroundClosure() {
        let input = """
        if (foo { $0 }) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundClosure2() {
        let input = """
        if (foo.filter { $0 > 1 }.isEmpty) {}
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.preferContains])
    }

    func testParensNotRemovedAroundClosure3() {
        let input = """
        if let foo = (bar.filter { $0 > 1 }).first {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // around tuples

    func testsTupleNotUnwrapped() {
        let input = """
        tuple = (1, 2)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testsTupleOfClosuresNotUnwrapped() {
        let input = """
        tuple = ({}, {})
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testSwitchTupleNotUnwrapped() {
        let input = """
        switch (x, y) {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensRemovedAroundTuple() {
        let input = """
        let foo = ((bar: Int, baz: String))
        """
        let output = """
        let foo = (bar: Int, baz: String)
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedAroundTupleFunctionArgument() {
        let input = """
        let foo = bar((bar: Int, baz: String))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundTupleFunctionArgumentAfterSubscript() {
        let input = """
        bar[5]((bar: Int, baz: String))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testNestedParensRemovedAroundTupleFunctionArgument() {
        let input = """
        let foo = bar(((bar: Int, baz: String)))
        """
        let output = """
        let foo = bar((bar: Int, baz: String))
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testNestedParensRemovedAroundTupleFunctionArgument2() {
        let input = """
        let foo = bar(foo: ((bar: Int, baz: String)))
        """
        let output = """
        let foo = bar(foo: (bar: Int, baz: String))
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testNestedParensRemovedAroundTupleOperands() {
        let input = """
        ((1, 2)) == ((1, 2))
        """
        let output = """
        (1, 2) == (1, 2)
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedAroundTupleFunctionTypeDeclaration() {
        let input = """
        let foo: ((bar: Int, baz: String)) -> Void
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundUnlabelledTupleFunctionTypeDeclaration() {
        let input = """
        let foo: ((Int, String)) -> Void
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundTupleFunctionTypeAssignment() {
        let input = """
        foo = ((bar: Int, baz: String)) -> Void { _ in }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundTupleFunctionTypeAssignment() {
        let input = """
        foo = ((((bar: Int, baz: String)))) -> Void { _ in }
        """
        let output = """
        foo = ((bar: Int, baz: String)) -> Void { _ in }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedAroundUnlabelledTupleFunctionTypeAssignment() {
        let input = """
        foo = ((Int, String)) -> Void { _ in }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRedundantParensRemovedAroundUnlabelledTupleFunctionTypeAssignment() {
        let input = """
        foo = ((((Int, String)))) -> Void { _ in }
        """
        let output = """
        foo = ((Int, String)) -> Void { _ in }
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensNotRemovedAroundTupleArgument() {
        let input = """
        foo((bar, baz))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundVoidGenerics() {
        let input = """
        let foo = Foo<Bar, (), ()>
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.void])
    }

    func testParensNotRemovedAroundTupleGenerics() {
        let input = """
        let foo = Foo<Bar, (Int, String), ()>
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.void])
    }

    func testParensNotRemovedAroundLabeledTupleGenerics() {
        let input = """
        let foo = Foo<Bar, (a: Int, b: String), ()>
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.void])
    }

    // after indexed tuple

    func testParensNotRemovedAfterTupleIndex() {
        let input = """
        foo.1()
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAfterTupleIndex2() {
        let input = """
        foo.1(true)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAfterTupleIndex3() {
        let input = """
        foo.1((bar: Int, baz: String))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testNestedParensRemovedAfterTupleIndex3() {
        let input = """
        foo.1(((bar: Int, baz: String)))
        """
        let output = """
        foo.1((bar: Int, baz: String))
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    // inside string interpolation

    func testParensInStringNotRemoved() {
        let input = """
        \"hello \\(world)\"
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // around ranges

    func testParensAroundRangeNotRemoved() {
        let input = """
        (1 ..< 10).reduce(0, combine: +)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensRemovedAroundRangeArguments() {
        let input = """
        (a)...(b)
        """
        let output = """
        a...b
        """
        testFormatting(for: input, output, rule: .redundantParens,
                       exclude: [.spaceAroundOperators])
    }

    func testParensNotRemovedAroundRangeArgumentBeginningWithDot() {
        let input = """
        a...(.b)
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators])
    }

    func testParensNotRemovedAroundTrailingRangeFollowedByDot() {
        let input = """
        (a...).b
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundRangeArgumentBeginningWithPrefixOperator() {
        let input = """
        a...(-b)
        """
        testFormatting(for: input, rule: .redundantParens,
                       exclude: [.spaceAroundOperators])
    }

    func testParensRemovedAroundRangeArgumentBeginningWithDot() {
        let input = """
        a ... (.b)
        """
        let output = """
        a ... .b
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensRemovedAroundRangeArgumentBeginningWithPrefixOperator() {
        let input = """
        a ... (-b)
        """
        let output = """
        a ... -b
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    // around ternaries

    func testParensNotRemovedAroundTernaryCondition() {
        let input = """
        let a = (b == c) ? d : e
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedAroundTernaryAssignment() {
        let input = """
        a ? (b = c) : (b = d)
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // around parameter repeat each

    func testRequiredParensNotRemovedAroundRepeat() {
        let input = """
        (repeat (each foo, each bar))
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // in attributes

    func testEmptyParensRemovedFromAttribute() {
        let input = """
        @Test()
        func testFoo() {}
        """
        let output = """
        @Test
        func testFoo() {}
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testEmptyParensRemovedFromStateAttribute() {
        let input = """
        @State()
        private var foo: Int
        """
        let output = """
        @State
        private var foo: Int
        """
        testFormatting(for: input, output, rule: .redundantParens)
    }

    func testParensWithContentNotRemovedFromAttribute() {
        let input = """
        @Test(arguments: foo)
        func testFoo() {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensWithContentNotRemovedFromAvailableAttribute() {
        let input = """
        @available(iOS 15, *)
        func foo() {}
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    // in async expression

    func testRequiredParensNotRemovedInAsyncLet() {
        let input = """
        Task {
            async let dataTask1: Void = someTask(request)
            async let dataTask2: Void = someTask(request)
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testRequiredParensNotRemovedInAsyncLet2() {
        let input = """
        Task {
            let processURL: (URL) async throws -> Void = { _ in }
        }
        """
        testFormatting(for: input, rule: .redundantParens)
    }

    func testParensNotRemovedAroundMultilineCompilerDirectiveCondition() {
        let input = """
        #if (os(iOS) ||
            os(tvOS))
            print("mobile")
        #elseif (DEBUG &&
            !BETA)
            print("debug")
        #endif
        """
        testFormatting(for: input, rule: .redundantParens, exclude: [.indent])
    }
}
