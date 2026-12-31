//
//  RedundantPatternTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 12/14/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantPatternTests: XCTestCase {
    func testRemoveRedundantPatternInIfCase() {
        let input = """
        if case let .foo(_, _) = bar {}
        """
        let output = """
        if case .foo = bar {}
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testNoRemoveRequiredPatternInIfCase() {
        let input = """
        if case (_, _) = bar {}
        """
        testFormatting(for: input, rule: .redundantPattern)
    }

    func testRemoveRedundantPatternInSwitchCase() {
        let input = """
        switch foo {
        case let .bar(_, _): break
        default: break
        }
        """
        let output = """
        switch foo {
        case .bar: break
        default: break
        }
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testNoRemoveRequiredPatternLetInSwitchCase() {
        let input = """
        switch foo {
        case let .bar(_, a): break
        default: break
        }
        """
        testFormatting(for: input, rule: .redundantPattern)
    }

    func testNoRemoveRequiredPatternInSwitchCase() {
        let input = """
        switch foo {
        case (_, _): break
        default: break
        }
        """
        testFormatting(for: input, rule: .redundantPattern)
    }

    func testKeepOtherPatternsInSwitchCase() {
        let input = """
        switch foo {
        case let .bar(_),
             .baz(_): break
        default: break
        }
        """
        let output = """
        switch foo {
        case let .bar(_),
             .baz: break
        default: break
        }
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testRemoveOnlyLetOfLastPatternInSwitchCase() {
        let input = """
        switch foo {
        case let .bar(_, _),
             let .baz(_): break
        default: break
        }
        """
        let output = """
        switch foo {
        case let .bar(_, _),
             .baz: break
        default: break
        }
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testKeepWrappedPatternsInSwitchCase() {
        let input = """
        switch foo {
        case .bar,
             let .baz(_), // baz
             var .quux(_): break
        default: break
        }
        """
        let output = """
        switch foo {
        case .bar,
             let .baz(_), // baz
             .quux: break
        default: break
        }
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testKeepTypeNameWhenRemovingRedundantPattern() {
        let input = """
        if case let FooError.bar(_) = error {}
        """
        let output = """
        if case FooError.bar = error {}
        """
        testFormatting(for: input, output, rule: .redundantPattern)
    }

    func testSimplifyLetPattern() {
        let input = """
        let(_, _) = bar
        """
        let output = """
        let _ = bar
        """
        testFormatting(for: input, output, rule: .redundantPattern, exclude: [.redundantLet])
    }

    func testNoRemoveVoidFunctionCall() {
        let input = """
        if case .foo() = bar {}
        """
        testFormatting(for: input, rule: .redundantPattern)
    }

    func testNoRemoveMethodSignature() {
        let input = """
        func foo(_, _) {}
        """
        testFormatting(for: input, rule: .redundantPattern)
    }
}
