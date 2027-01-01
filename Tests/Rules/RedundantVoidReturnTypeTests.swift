//
//  RedundantVoidReturnTypeTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 1/3/17.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantVoidReturnTypeTests: XCTestCase {
    func testRemoveRedundantVoidReturnType() {
        let input = """
        func foo() -> Void {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantVoidReturnType2() {
        let input = """
        func foo() ->
            Void {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantSwiftDotVoidReturnType() {
        let input = """
        func foo() -> Swift.Void {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantSwiftDotVoidReturnType2() {
        let input = """
        func foo() -> Swift
            .Void {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantEmptyReturnType() {
        let input = """
        func foo() -> () {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantVoidTupleReturnType() {
        let input = """
        func foo() -> (Void) {}
        """
        let output = """
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testPreserveCommentBeforeVoidReturnType() {
        let input = """
        func notify() -> /* no result */ Void {}
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testPreserveCommentBeforeClosureVoidReturnType() {
        let input = """
        let handle = { () -> // Called for side effects
            Void in
            print("done")
        }
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveCommentFollowingRedundantVoidReturnType() {
        let input = """
        func foo() -> Void /* void */ {}
        """
        let output = """
        func foo() /* void */ {}
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testNoRemoveRequiredVoidReturnType() {
        let input = """
        typealias Foo = () -> Void
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveChainedVoidReturnType() {
        let input = """
        func foo() -> () -> Void {}
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantVoidInClosureArguments() {
        let input = """
        { (foo: Bar) -> Void in foo() }
        """
        let output = """
        { (foo: Bar) in foo() }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantEmptyReturnTypeInClosureArguments() {
        let input = """
        { (foo: Bar) -> () in foo() }
        """
        let output = """
        { (foo: Bar) in foo() }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantVoidInClosureArguments2() {
        let input = """
        methodWithTrailingClosure { foo -> Void in foo() }
        """
        let output = """
        methodWithTrailingClosure { foo in foo() }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testRemoveRedundantSwiftDotVoidInClosureArguments2() {
        let input = """
        methodWithTrailingClosure { foo -> Swift.Void in foo() }
        """
        let output = """
        methodWithTrailingClosure { foo in foo() }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testNoRemoveRedundantVoidInClosureArgument() {
        let input = """
        { (foo: Bar) -> Void in foo() }
        """
        let options = FormatOptions(closureVoidReturn: .preserve)
        testFormatting(for: input, rule: .redundantVoidReturnType, options: options)
    }

    func testRemoveRedundantVoidInProtocolDeclaration() {
        let input = """
        protocol Foo {
            func foo() -> Void
            func bar() -> ()
            var baz: Int { get }
            func bazz() -> ( )
        }
        """

        let output = """
        protocol Foo {
            func foo()
            func bar()
            var baz: Int { get }
            func bazz()
        }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }

    func testNoRemoveThrowingClosureVoidReturnType() {
        // https://github.com/nicklockwood/SwiftFormat/issues/1978
        let input = """
        func foo(bar: Bar) -> () throws -> Void
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveClosureVoidReturnType() {
        let input = """
        func foo(bar: Bar) -> () -> Void
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveAsyncClosureVoidReturnType() {
        let input = """
        func foo(bar: Bar) -> () async -> Void
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveVoidInClosureAssigningThroughOptionalChain() {
        // https://github.com/nicklockwood/SwiftFormat/issues/1578
        let input = """
        let handler = { [weak self] () -> Void in
            self?.x = 1
        }

        let increment = { [weak self] () -> Void in
            self?.values?[0] += 1 // increment
        }
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveVoidInClosureWithSingleOptionalVoidExpression() {
        let input = """
        let callback = { () -> Void in
            completion?()
        }

        let forEach = { [weak self] () -> Void in
            self?.items.forEach { item in
                print(item)
            }
        }

        let tryCall = { () -> Void in
            try? foo()
        }

        let ternary = { () -> Void in
            condition ? foo?.bar() : foo?.baz()
        }
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testNoRemoveVoidInClosureWithParensOrSemicolonAroundOptionalChain() {
        let input = """
        let parens = { () -> Void in (foo?.bar = 1) }
        let semicolon = { () -> Void in foo?.bar = 1; }
        """
        testFormatting(for: input, rule: .redundantVoidReturnType, exclude: [.semicolons])
    }

    func testNoRemoveVoidInClosureWithOptionalVoidConditionalBranches() {
        let input = """
        let ifElse = { () -> Void in
            if condition {
                foo?.bar = 1
            } else {
                foo?.bar = 2
            }
        }

        let switchCase = { () -> Void in
            switch condition {
            case true:
                foo?.bar = 1
            case false:
                foo?.bar = 2
            }
        }

        let ifdef = { () -> Void in
            #if DEBUG
                foo?.bar = 1
            #endif
        }
        """
        testFormatting(for: input, rule: .redundantVoidReturnType)
    }

    func testRemoveVoidInClosureWhereOptionalChainDoesNotAffectType() {
        let input = """
        let assignedValue = { () -> Void in
            foo.bar = baz?.quux
        }

        let argument = { () -> Void in
            print(foo?.bar)
        }

        let nestedClosure = { () -> Void in
            items.forEach { _ in foo?.bar() }
        }

        let multipleStatements = { () -> Void in
            foo?.bar = 1
            foo?.baz = 2
        }

        let ifWithoutElse = { () -> Void in
            if condition {
                foo?.bar = 1
            }
        }
        """
        let output = """
        let assignedValue = { () in
            foo.bar = baz?.quux
        }

        let argument = { () in
            print(foo?.bar)
        }

        let nestedClosure = { () in
            items.forEach { _ in foo?.bar() }
        }

        let multipleStatements = { () in
            foo?.bar = 1
            foo?.baz = 2
        }

        let ifWithoutElse = { () in
            if condition {
                foo?.bar = 1
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantVoidReturnType)
    }
}
