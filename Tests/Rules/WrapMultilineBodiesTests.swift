//
//  WrapMultilineBodiesTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 12/19/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class WrapMultilineBodiesTests: XCTestCase {
    func testWrapMixedIfBody() {
        let input = """
        if foo { bar()
            baz()
        }
        """
        let output = """
        if foo {
            bar()
            baz()
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedFunctionBody() {
        let input = """
        func foo() { bar()
            baz() }
        """
        let output = """
        func foo() {
            bar()
            baz()
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedClosureBody() {
        let input = """
        foo { value in bar(value)
            baz(value)
        }
        """
        let output = """
        foo { value in
            bar(value)
            baz(value)
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testPreserveWrappedClosureBody() {
        let input = """
        foo { value in
            bar(value)
        }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }

    func testWrapBodyAfterMultilineClosureArguments() {
        let input = """
        foo { (
            bar: Int,
            baz: Int
        ) in quux(bar)
            quuz(baz)
        }
        """
        let output = """
        foo { (
            bar: Int,
            baz: Int
        ) in
            quux(bar)
            quuz(baz)
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testPreserveBodyAfterMultilineClosureArguments() {
        let input = """
        foo { (
            bar: Int,
            baz: Int
        ) in
            quux(bar, baz)
        }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }

    func testPreserveSingleLineClosureBody() {
        let input = """
        foo { value in bar(value) }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }

    func testWrapMixedTypeBody() {
        let input = """
        struct Foo { var bar: Int
            var baz: Int
        }
        """
        let output = """
        struct Foo {
            var bar: Int
            var baz: Int
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedPropertyBody() {
        let input = """
        var foo: Int { bar()
            return baz()
        }
        """
        let output = """
        var foo: Int {
            bar()
            return baz()
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedSwitchBody() {
        let input = """
        switch foo { case .bar: bar()
        default: baz()
        }
        """
        let output = """
        switch foo {
        case .bar: bar()
        default: baz()
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedClosureBodyWithoutArguments() {
        let input = """
        foo { bar()
            baz() }
        """
        let output = """
        foo {
            bar()
            baz()
        }
        """
        testFormatting(for: input, output, rule: .wrapMultilineBodies)
    }

    func testWrapMixedCaseBodies() {
        let input = #"""
        switch escaped {
        case "n": result.append("\n")
        case "r": result.append("\r")
        case "t": result.append("\t")
        case "\"", "\\": result.append(escaped)
        default: result.append("\\")
            result.append(escaped)
        }
        """#
        let output = #"""
        switch escaped {
        case "n": result.append("\n")
        case "r": result.append("\r")
        case "t": result.append("\t")
        case "\"", "\\": result.append(escaped)
        default:
            result.append("\\")
            result.append(escaped)
        }
        """#
        testFormatting(for: input, output, rule: .wrapMultilineBodies,
                       exclude: [.wrapSwitchCases])
    }

    func testWrapMultilineStatementInCase() {
        let input = """
        switch foo {
        case .bar: do {
            baz()
          }
        default: break
        }
        """
        let output = """
        switch foo {
        case .bar:
          do {
            baz()
          }
        default: break
        }
        """
        let options = FormatOptions(indent: "  ")
        testFormatting(for: input, output, rule: .wrapMultilineBodies,
                       options: options, exclude: [.blankLineAfterSwitchCase])
    }

    func testWrapMixedIndentedCase() {
        let input = """
        switch foo {
            case .bar: bar()
                baz()
            default: break
        }
        """
        let output = """
        switch foo {
            case .bar:
                bar()
                baz()
            default: break
        }
        """
        let options = FormatOptions(indentCase: true)
        testFormatting(for: input, output, rule: .wrapMultilineBodies,
                       options: options, exclude: [.blankLineAfterSwitchCase])
    }

    func testSingleLineCasesWithCommentsAndUnknownDefault() {
        let input = """
        switch foo {
        case .bar: bar() // comment
        // Handle any other case
        @unknown default: baz()
        }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }

    func testSingleLineCasesInConditionalCompilation() {
        let input = """
        switch foo {
        case .bar: bar()
        #if DEBUG
            case .baz: baz()
        #else
            case .quux: quux()
        #endif
        }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }

    func testCaseWithMultilineLabel() {
        let input = """
        switch foo {
        case .bar,
             .baz: bar()
        default: break
        }
        """
        testFormatting(for: input, rule: .wrapMultilineBodies)
    }
}
