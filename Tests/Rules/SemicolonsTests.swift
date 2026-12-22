//
//  SemicolonsTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 8/24/16.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class SemicolonsTests: XCTestCase {
    func testSemicolonRemovedAtEndOfLine() {
        let input = """
        print(\"hello\");

        """
        let output = """
        print(\"hello\")

        """
        testFormatting(for: input, output, rule: .semicolons)
    }

    func testSemicolonRemovedAtStartOfLine() {
        let input = """

        ;print(\"hello\")
        """
        let output = """

        print(\"hello\")
        """
        testFormatting(for: input, output, rule: .semicolons)
    }

    func testSemicolonRemovedAtEndOfProgram() {
        let input = """
        print(\"hello\");
        """
        let output = """
        print(\"hello\")
        """
        testFormatting(for: input, output, rule: .semicolons)
    }

    func testSemicolonRemovedAtStartOfProgram() {
        let input = """
        ;print(\"hello\")
        """
        let output = """
        print(\"hello\")
        """
        testFormatting(for: input, output, rule: .semicolons)
    }

    func testIgnoreInlineSemicolon() {
        let input = """
        print(\"hello\"); print(\"goodbye\")
        """
        let options = FormatOptions(semicolons: .inlineOnly)
        testFormatting(for: input, rule: .semicolons, options: options)
    }

    func testReplaceInlineSemicolon() {
        let input = """
        print(\"hello\"); print(\"goodbye\")
        """
        let output = """
        print(\"hello\")
        print(\"goodbye\")
        """
        let options = FormatOptions(semicolons: .never)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testReplaceInlineSemicolonInSwitchCase() {
        let input = """
        switch foo {
        case .bar: bar()
        default: baz(); quux(); quuz()
        }
        """
        let output = """
        switch foo {
        case .bar: bar()
        default:
            baz()
            quux()
            quuz()
        }
        """
        let options = FormatOptions(semicolons: .never)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testReplaceInlineSemicolonInBracedBody() {
        let input = """
        if foo { bar(); baz() }
        """
        let output = """
        if foo {
            bar()
            baz()
        }
        """
        let options = FormatOptions(semicolons: .never)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testReplaceInlineSemicolonInClosureBody() {
        let input = """
        foo { value in bar(value); baz(value) }
        """
        let output = """
        foo { value in
            bar(value)
            baz(value)
        }
        """
        let options = FormatOptions(semicolons: .never)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testPreserveInlineSemicolonInSingleLineStringInterpolation() {
        let input = #"""
        let string = "\(foo { bar(); baz() })"
        """#
        let options = FormatOptions(semicolons: .never)
        testFormatting(for: input, rule: .semicolons, options: options)
    }

    func testReplaceSemicolonFollowedByComment() {
        let input = """
        print(\"hello\"); // comment
        print(\"goodbye\")
        """
        let output = """
        print(\"hello\") // comment
        print(\"goodbye\")
        """
        let options = FormatOptions(semicolons: .inlineOnly)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testPreserveSemicolonInSingleLineBlock() {
        let input = """
        array.map { a; b }

        array.map { value in a(value); b }

        if check { a; b }

        let string = "\\(foo { a; b })"
        """
        let options = FormatOptions(semicolons: .inlineBlocksOnly)
        testFormatting(for: input, rule: .semicolons, options: options,
                       exclude: [.wrapConditionalBodies])
    }

    func testReplaceSemicolonOutsideSingleLineBlock() {
        let input = """
        a;

        a; b

        array.map { a; }

        array.map { a; b
        }

        if check {
            a; b
        }
        """
        let output = """
        a

        a
        b

        array.map { a }

        array.map {
            a
            b
        }

        if check {
            a
            b
        }
        """
        let options = FormatOptions(semicolons: .inlineBlocksOnly)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testReplaceSemicolonInSwitchCaseUnlessSwitchIsSingleLine() {
        let input = """
        switch foo { case .bar: a; b default: c; d }

        switch foo {
        case .bar: a; b
        }
        """
        let output = """
        switch foo { case .bar: a; b default: c; d }

        switch foo {
        case .bar:
            a
            b
        }
        """
        let options = FormatOptions(semicolons: .inlineBlocksOnly)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testSemicolonNotReplacedAfterReturn() {
        let input = """
        return;
        foo()
        """
        testFormatting(for: input, rule: .semicolons)
    }

    func testSemicolonReplacedAfterReturnIfEndOfScope() {
        let input = """
        do { return; }
        """
        let output = """
        do { return }
        """
        testFormatting(for: input, output, rule: .semicolons)
    }

    func testRequiredSemicolonNotRemovedAfterInferredVar() {
        let input = """
        func foo() {
            @Environment(\\.colorScheme) private var colorScheme;
            print(colorScheme)
        }
        """
        testFormatting(for: input, rule: .semicolons)
    }
}
