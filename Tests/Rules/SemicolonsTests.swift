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

    func testInlineBlocksOnlyOptionParsesAndFormats() throws {
        let options = try XCTUnwrap(formatOptionsFor(["semicolons": "inline-blocks-only"]))
        let input = """
        print("hello"); print("goodbye")
        """
        let output = """
        print("hello")
        print("goodbye")
        """
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testInlineBlocksOnlyPreservesSingleLineBlocksAndClosures() {
        let input = """
        array.map { a; b }

        array.map { value in a(value); b }

        if check { a; b }
        """
        testFormatting(for: input, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly),
                       exclude: [.wrapConditionalBodies])
    }

    func testInlineBlocksOnlySplitsMultilineBlocksAndPreservesNestedInlineBlocks() {
        let input = """
        array.map { a; b
        }

        if check {
            a; b
            array.map { a; b }
        }
        """
        let output = """
        array.map {
            a
            b
        }

        if check {
            a
            b
            array.map { a; b }
        }
        """
        testFormatting(for: input, output, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly))
    }

    func testInlineBlocksOnlyRemovesTrailingSemicolons() {
        let input = """
        a;
        array.map { a; }
        if check { a; }
        """
        let output = """
        a
        array.map { a }
        if check { a }
        """
        testFormatting(for: input, output, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly),
                       exclude: [.wrapConditionalBodies])
    }

    func testInlineBlocksOnlySplitsMultilineSwitchCaseStatements() {
        let input = """
        switch foo {
        case .bar: bar(); baz()
        default: quux()
        }
        """
        let output = """
        switch foo {
        case .bar:
            bar()
            baz()
        default: quux()
        }
        """
        testFormatting(for: input, output, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly),
                       exclude: [.blankLineAfterSwitchCase])
    }

    func testInlineBlocksOnlyPreservesSingleLineSwitch() throws {
        let input = """
        switch v { case 0: a(); b();default: c() }
        """
        let expected = """
        switch v { case 0: a(); b() default: c() }
        """
        let options = FormatOptions(semicolons: .inlineBlocksOnly)
        let (output, _) = try format(input, rules: [.semicolons], options: options)
        XCTAssertEqual(output, expected)
        let (secondPass, _) = try format(output, rules: [.semicolons], options: options)
        XCTAssertEqual(secondPass, expected)
    }

    func testInlineBlocksOnlyPreservesRequiredSemicolons() {
        let input = """
        return;
        foo()
        """
        testFormatting(for: input, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly))
    }

    func testPreserveSemicolonBeforeImmediatelyInvokedClosure() {
        let input = """
        func run() {
            before(); { independent() }()
        }
        """
        for mode in SemicolonsMode.allCases {
            testFormatting(for: input, rule: .semicolons, options: FormatOptions(semicolons: mode),
                           exclude: [.redundantClosure])
        }
    }

    func testPreserveSemicolonBeforeImmediatelyInvokedClosureOnNextLine() {
        let input = """
        func run() {
            before(); // The following closure is a separate statement.
            { independent() }()
        }
        """
        for mode in SemicolonsMode.allCases {
            testFormatting(for: input, rule: .semicolons, options: FormatOptions(semicolons: mode),
                           exclude: [.redundantClosure])
        }
    }

    func testSplitSemicolonBeforeParenthesizedClosure() {
        let input = """
        func run() {
            before(); ({ independent() })()
        }
        """
        let output = """
        func run() {
            before()
            ({ independent() })()
        }
        """
        testFormatting(for: input, output, rule: .semicolons,
                       options: FormatOptions(semicolons: .inlineBlocksOnly))
    }

    func testInlineBlocksOnlyPreservesSingleLineStringInterpolation() {
        let input = #"""
        let string = "\(foo { bar(); baz() })"
        """#
        testFormatting(for: input, rule: .semicolons, options: FormatOptions(semicolons: .inlineBlocksOnly))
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

    func testPreserveInlineSemicolonInSingleLineBlock() {
        let input = """
        array.map { a; b }

        array.map { value in a(value); b }

        if check { a; b }
        """
        let options = FormatOptions(semicolons: .inlineOnly)
        testFormatting(for: input, rule: .semicolons, options: options,
                       exclude: [.wrapConditionalBodies])
    }

    func testReplaceInlineSemicolonInMultilineBlock() {
        let input = """
        array.map { a; b
        }

        if check {
            a; b
        }

        if check {
            array.map { a; b }
            #if DEBUG
                a; b
            #endif
        }
        """
        let output = """
        array.map {
            a
            b
        }

        if check {
            a
            b
        }

        if check {
            array.map { a; b }
            #if DEBUG
                a
                b
            #endif
        }
        """
        let options = FormatOptions(semicolons: .inlineOnly)
        testFormatting(for: input, output, rule: .semicolons, options: options)
    }

    func testPreserveInlineSemicolonInSwitchCase() {
        let input = """
        switch foo {
        case .bar: bar(); baz()
        default: quux()
        }
        """
        let options = FormatOptions(semicolons: .inlineOnly)
        testFormatting(for: input, rule: .semicolons, options: options)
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
