//
//  WrapTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 7/28/2024.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class WrapTests: XCTestCase {
    func testWrapBeforeFunctionWithAttributeArguments() {
        let input = """
        @Test("cancelled SceneKit export preserves the previous file") func cancelledSceneKitExportPreservesThePreviousFile() throws {}
        """
        let output = """
        @Test("cancelled SceneKit export preserves the previous file")
        func cancelledSceneKitExportPreservesThePreviousFile() throws {}
        """
        let options = FormatOptions(maxWidth: 100, funcAttributes: .sameLine)
        testFormatting(for: input, [output], rules: [.wrap, .wrapAttributes], options: options)
    }

    func testRecoverEmptyParameterListAfterWrappingAttribute() {
        let input = """
        @Test("cancelled SceneKit export preserves the previous file")func cancelledSceneKitExportPreservesThePreviousFile(
        ) throws {}
        """
        let output = """
        @Test("cancelled SceneKit export preserves the previous file")
        func cancelledSceneKitExportPreservesThePreviousFile() throws {}
        """
        let options = FormatOptions(maxWidth: 100)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapBeforeFunctionWithAttributeAtTabAdjustedWidth() {
        let input = """
        struct ExampleTests {
        \t@Test("short description") func testExample() {}
        }
        """
        let output = """
        struct ExampleTests {
        \t@Test("short description")
        \tfunc testExample() {}
        }
        """
        let options = FormatOptions(indent: "\t", tabWidth: 4, maxWidth: 50, funcAttributes: .sameLine)
        testFormatting(for: input, [output], rules: [.wrap, .wrapAttributes], options: options)
    }

    func testUnwrapAttributeArgumentsWhenMovingAttributeToPreviousLine() {
        let input = """
        @Test(
            "scene publication validates the model and restores sidecars on failure"
        ) func scenePublicationValidatesTheModelAndRestoresSidecarsOnFailure() throws {}
        """
        let output = """
        @Test("scene publication validates the model and restores sidecars on failure")
        func scenePublicationValidatesTheModelAndRestoresSidecarsOnFailure() throws {}
        """
        let options = FormatOptions(maxWidth: 100, funcAttributes: .prevLine)
        testFormatting(for: input, [output], rules: [.wrap, .wrapAttributes], options: options)
    }

    func testKeepAttributeArgumentsTogetherBeforeAnotherAttribute() {
        let input = """
        @Test(
            "compact untextured vertices retain normals and RGBA"
        ) @MainActor func compactUntexturedVerticesRetainNormalsAndRGBA() throws {}
        """
        let output = """
        @Test("compact untextured vertices retain normals and RGBA")
        @MainActor func compactUntexturedVerticesRetainNormalsAndRGBA() throws {}
        """
        let options = FormatOptions(maxWidth: 100)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapAtMaximumWidth() {
        let input = """
        let value = first + second
        """
        testFormatting(for: input, rule: .wrap, options: FormatOptions(maxWidth: 26))
    }

    func testWrapOneColumnOverMaximumWidth() {
        let input = """
        let value = first + second
        """
        let output = """
        let value = first +
            second
        """
        testFormatting(for: input, output, rule: .wrap, options: FormatOptions(maxWidth: 25))
    }

    func testWrapUsesTabWidth() {
        let input = """
        func process() {
        \tlet value = first + second
        }
        """
        let output = """
        func process() {
        \tlet value = first +
        \t\tsecond
        }
        """
        testFormatting(for: input, rule: .wrap, options: FormatOptions(indent: "\t", tabWidth: 4, maxWidth: 30))
        testFormatting(for: input, output, rule: .wrap, options: FormatOptions(indent: "\t", tabWidth: 8, maxWidth: 30))
    }

    func testWrapFindsBreakpointBeforeLineWidthOverflows() {
        let input = """
        let foo =\tbar +\tbaz
        """
        let formatter = Formatter(tokenize(input), options: FormatOptions(tabWidth: Int.max / 2, maxWidth: 40))
        XCTAssertEqual(formatter.indexWhereLineShouldWrap(from: 0), 4)
    }

    func testNoWrapConditionalCompilationDirective() {
        let input = """
        #if os(Linux) || os(Android) || os(Windows)
            foo()
        #elseif canImport(Foundation, _version: 1) && !DEBUG
            bar()
        #endif
        """
        testFormatting(for: input, rule: .wrap, options: FormatOptions(maxWidth: 20))
        testFormatting(for: input, rule: .wrap, options: FormatOptions(wrapArguments: .afterFirst, maxWidth: 20))
    }

    func testWrapInsideConditionalCompilationBlock() {
        let input = """
        #if os(Linux) || os(Android)
            foo(bar: bar, baaz: baaz)
            let value = first + second
        #endif
        """
        let output = """
        #if os(Linux) || os(Android)
            foo(
                bar: bar,
                baaz: baaz
            )
            let value = first +
                second
        #endif
        """
        testFormatting(for: input, output, rule: .wrap,
                       options: FormatOptions(wrapArguments: .beforeFirst, maxWidth: 24))
    }

    func testWrapBeforeClosingBraceWhenItExceedsMaximumWidth() {
        let input = """
        let foo = bar { baz }
        """
        let formatter = Formatter(tokenize(input), options: FormatOptions(maxWidth: 20))
        XCTAssertEqual(formatter.indexWhereLineShouldWrap(from: 0), 10)
    }

    func testNoWrapShortNestedClosureArguments() {
        let input = """
        let transform = { (value: Widget, body: (Widget) -> Widget) in body(value) }
        """
        testFormatting(for: input, rule: .wrap, options: FormatOptions(maxWidth: 80))
    }

    func testWrapMeasuresEntireMultilineAssetLiteral() {
        let input = """
        let color = #colorLiteral(
            red: 0.123456789,
            green: 0.123456789,
            blue: 0.123456789,
            alpha: 1
        )
        """
        let output = """
        let color =
            #colorLiteral(
                red: 0.123456789,
                green: 0.123456789,
                blue: 0.123456789,
                alpha: 1
            )
        """
        testFormatting(for: input, [output], rules: [.wrap, .indent],
                       options: FormatOptions(maxWidth: 40, assetLiteralWidth: .actualWidth))
        testFormatting(for: input, rule: .wrap,
                       options: FormatOptions(maxWidth: 40, assetLiteralWidth: .visualWidth))
    }

    func testWrapIfStatement() {
        let input = """
        if let foo = foo, let bar = bar, let baz = baz {}
        """
        let output = """
        if let foo = foo,
           let bar = bar,
           let baz = baz {}
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapIfElseStatement() {
        let input = """
        if let foo = foo {} else if let bar = bar {}
        """
        let output = """
        if let foo = foo {}
            else if let bar =
            bar {}
        """
        let output2 = """
        if let foo = foo {}
        else if let bar =
            bar {}
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapGuardStatement() {
        let input = """
        guard let foo = foo, let bar = bar else {
            break
        }
        """
        let output = """
        guard let foo = foo,
              let bar = bar
              else {
            break
        }
        """
        let output2 = """
        guard let foo = foo,
              let bar = bar
        else {
            break
        }
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapClosure() {
        let input = """
        let foo = { () -> Bool in true }
        """
        let output = """
        let foo =
            { () -> Bool in
            true }
        """
        let output2 = """
        let foo =
            { () -> Bool in
                true
            }
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapClosure2() {
        let input = """
        let foo = { bar, _ in bar }
        """
        let output = """
        let foo =
            { bar, _ in
            bar }
        """
        let output2 = """
        let foo =
            { bar, _ in
                bar
            }
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapClosureWithAllmanBraces() {
        let input = """
        let foo = { bar, _ in bar }
        """
        let output = """
        let foo =
            { bar, _ in
            bar }
        """
        let output2 = """
        let foo =
        { bar, _ in
            bar
        }
        """
        let options = FormatOptions(allmanBraces: true, maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapClosure3() {
        let input = """
        let foo = bar { $0.baz }
        """
        let output = """
        let foo = bar {
            $0.baz }
        """
        let output2 = """
        let foo = bar {
            $0.baz
        }
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth() {
        let input = """
        func testFunc() -> ReturnType {
            doSomething()
            doSomething()
        }
        """
        let output = """
        func testFunc()
            -> ReturnType {
            doSomething()
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 25)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapGenericRequirementsBeforeFirst() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition, TransitionB: MirrorableAtomicTransition {}
        """
        let output = """
        extension Combined: MirrorableAtomicTransition where
            TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapGenericRequirementsAfterFirst() {
        let input = """
        extension Foo: Equatable where Bar: VeryLongProtocolNameNumberOne, Quux: VeryLongProtocolNameNumberTwo {}
        """
        let output = """
        extension Foo: Equatable where Bar: VeryLongProtocolNameNumberOne,
            Quux: VeryLongProtocolNameNumberTwo {}
        """
        let options = FormatOptions(wrapGenericRequirements: .afterFirst, maxWidth: 70)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapWhereClauseIfMultilineKeepsRequirementsThatFitOnOneLine() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: Mirrorable, TransitionB: Mirrorable {}
        """
        let output = """
        extension Combined: MirrorableAtomicTransition
            where TransitionA: Mirrorable, TransitionB: Mirrorable {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, wrapWhereClause: .ifMultiline, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapWhereClauseIfMultilineWithGenericRequirementsAfterFirst() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition, TransitionB: MirrorableAtomicTransition {}
        """
        let output = """
        extension Combined: MirrorableAtomicTransition
            where TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition {}
        """
        let options = FormatOptions(wrapGenericRequirements: .afterFirst, wrapWhereClause: .ifMultiline, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapWhereClauseNeverWithGenericRequirementsBeforeFirst() {
        let input = """
        extension Combined: MirrorableAtomicTransition
            where TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition {}
        """
        let output = """
        extension Combined: MirrorableAtomicTransition where
            TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, wrapWhereClause: .never, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapGenericRequirementsBeforeMultilineBodyBrace() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition, TransitionB: MirrorableAtomicTransition {
            typealias Value = (TransitionA, TransitionB)
        }
        """
        let output = """
        extension Combined: MirrorableAtomicTransition where
            TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition
        {
            typealias Value = (TransitionA, TransitionB)
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 80)
        testFormatting(for: input, [output], rules: [.wrap, .wrapMultilineStatementBraces], options: options)
    }

    func testCompletePartialGenericRequirementWrappingWithComment() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition, // first transition
            TransitionB: MirrorableAtomicTransition {
            typealias Value = (TransitionA, TransitionB)
        }
        """
        let output = """
        extension Combined: MirrorableAtomicTransition where
            TransitionA: MirrorableAtomicTransition, // first transition
            TransitionB: MirrorableAtomicTransition {
            typealias Value = (TransitionA, TransitionB)
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 100)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapGenericRequirementsWithCommentAfterWhere() {
        let input = """
        extension Foo where // constraints
            T: VeryLongProtocolName, U: AnotherLongProtocolName {
            func foo() {}
        }
        """
        let output = """
        extension Foo where // constraints
            T: VeryLongProtocolName,
            U: AnotherLongProtocolName {
            func foo() {}
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 40)
        testFormatting(for: input, output, rule: .wrap, options: options,
                       exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapGenericRequirementsInFunctionLikeDeclarations() {
        let input = """
        func resolve<T, U>() where T == Result<Value, Error>, U == (Value, Error) {}
        init?<T, U>() where T: VeryLongProtocolName, U: AnotherLongProtocolName {}
        init!<T, U>() where T: VeryLongProtocolName, U: AnotherLongProtocolName {}
        subscript<T, U>(_: T, _: U) -> Value where T: VeryLongProtocolName, U: AnotherLongProtocolName {}
        """
        let output = """
        func resolve<T, U>() where
            T == Result<Value, Error>,
            U == (Value, Error) {}
        init?<T, U>() where
            T: VeryLongProtocolName,
            U: AnotherLongProtocolName {}
        init!<T, U>() where
            T: VeryLongProtocolName,
            U: AnotherLongProtocolName {}
        subscript<T, U>(_: T, _: U) -> Value where
            T: VeryLongProtocolName,
            U: AnotherLongProtocolName {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 70)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapGenericRequirementsInNestedType() {
        let input = """
        struct Outer {
            let value: Int

            struct Inner<T: Sequence, U: Sequence> where T.Element: VeryLongProtocolName, U.Element: AnotherLongProtocolName {}
        }
        """
        let output = """
        struct Outer {
            let value: Int

            struct Inner<T: Sequence, U: Sequence> where
                T.Element: VeryLongProtocolName,
                U.Element: AnotherLongProtocolName {}
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 70)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapGenericRequirementsInAssociatedType() {
        let input = """
        protocol Foo {
            associatedtype Value where Value: VeryLongProtocolName, Value: AnotherLongProtocolName
        }
        """
        let output = """
        protocol Foo {
            associatedtype Value where
                Value: VeryLongProtocolName,
                Value: AnotherLongProtocolName
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 70)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapGenericRequirementsWithoutSpaceAfterComma() {
        let input = """
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition,TransitionB: MirrorableAtomicTransition {}
        """
        let output = """
        extension Combined: MirrorableAtomicTransition where
            TransitionA: MirrorableAtomicTransition,
            TransitionB: MirrorableAtomicTransition {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapGenericRequirementsBelowMaxWidth() {
        let input = """
        extension Foo where Bar: Baaz, Quux: Quuz {
            func foo() {}
        }
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 80)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapGenericRequirementsWhenMultilineDeclarationIsBelowMaxWidth() {
        let input = """
        func resolve<T, U>(
            value: T,
            fallback: U
        ) where T: ProtocolOne, U: ProtocolTwo {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 50)
        testFormatting(for: input, rule: .wrap, options: options,
                       exclude: [.simplifyGenericConstraints, .unusedArguments])
    }

    func testNoWrapGenericRequirementsWhenRuleDisabled() {
        let input = """
        // swiftformat:disable:next wrap, wrapArguments
        extension Combined: MirrorableAtomicTransition where TransitionA: MirrorableAtomicTransition, TransitionB: MirrorableAtomicTransition {}
        """
        let options = FormatOptions(wrapGenericRequirements: .beforeFirst, maxWidth: 80)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidthWithXcodeIndentation() {
        let input = """
        func testFunc() -> ReturnType {
            doSomething()
            doSomething()
        }
        """
        let output = """
        func testFunc()
            -> ReturnType {
            doSomething()
            doSomething()
        }
        """
        let output2 = """
        func testFunc()
        -> ReturnType {
            doSomething()
            doSomething()
        }
        """
        let options = FormatOptions(xcodeIndentation: true, maxWidth: 25)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth2() {
        let input = """
        func testFunc() -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let output = """
        func testFunc()
            -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 35)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth2WithXcodeIndentation() {
        let input = """
        func testFunc() throws -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let output = """
        func testFunc() throws
            -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let output2 = """
        func testFunc() throws
        -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let options = FormatOptions(xcodeIndentation: true, maxWidth: 35)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth2WithXcodeIndentation2() {
        let input = """
        func testFunc() throws(Foo) -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let output = """
        func testFunc() throws(Foo)
            -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let output2 = """
        func testFunc() throws(Foo)
        -> (ReturnType, ReturnType2) {
            doSomething()
        }
        """
        let options = FormatOptions(xcodeIndentation: true, maxWidth: 35)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth3() {
        let input = """
        func testFunc() -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc()
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 35)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth3WithXcodeIndentation() {
        let input = """
        func testFunc() -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc()
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output2 = """
        func testFunc()
        -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(xcodeIndentation: true, maxWidth: 35)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth4() {
        let input = """
        func testFunc(_: () -> Void) -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc(_: () -> Void)
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 35)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapFunctionIfReturnTypeExceedsMaxWidth4WithXcodeIndentation() {
        let input = """
        func testFunc(_: () -> Void) -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc(_: () -> Void)
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output2 = """
        func testFunc(_: () -> Void)
        -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(xcodeIndentation: true, maxWidth: 35)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testWrapChainedFunctionAfterSubscriptCollection() {
        let input = """
        let foo = bar["baz"].quuz()
        """
        let output = """
        let foo = bar["baz"]
            .quuz()
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapChainedFunctionInSubscriptCollection() {
        let input = """
        let foo = bar[baz.quuz()]
        """
        let output = """
        let foo =
            bar[baz.quuz()]
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapThrowingFunctionIfReturnTypeExceedsMaxWidth() {
        let input = """
        func testFunc(_: () -> Void) throws -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc(_: () -> Void) throws
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 42)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testWrapTypedThrowingFunctionIfReturnTypeExceedsMaxWidth() {
        let input = """
        func testFunc(_: () -> Void) throws(Foo) -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let output = """
        func testFunc(_: () -> Void) throws(Foo)
            -> (Bool, String) -> String? {
            doSomething()
        }
        """
        let options = FormatOptions(maxWidth: 42)
        testFormatting(for: input, output, rule: .wrap, options: options, exclude: [.wrapMultilineStatementBraces])
    }

    func testNoWrapInterpolatedStringLiteral() {
        let input = """
        "a very long \\(string) literal"
        """
        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapAtUnspacedOperator() {
        let input = """
        let foo = bar+baz+quux
        """
        let output = """
        let foo =
            bar+baz+quux
        """
        let options = FormatOptions(maxWidth: 15)
        testFormatting(for: input, output, rule: .wrap, options: options,
                       exclude: [.spaceAroundOperators])
    }

    func testNoWrapAtUnspacedEquals() {
        let input = """
        let foo=bar+baz+quux
        """
        let options = FormatOptions(maxWidth: 15)
        testFormatting(for: input, rule: .wrap, options: options,
                       exclude: [.spaceAroundOperators])
    }

    func testNoWrapSingleParameter() {
        let input = """
        let fooBar = try unkeyedContainer.decode(FooBar.self)
        """
        let output = """
        let fooBar = try unkeyedContainer
            .decode(FooBar.self)
        """
        let options = FormatOptions(maxWidth: 50)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapSingleParameter() {
        let input = """
        let fooBar = try unkeyedContainer.decode(FooBar.self)
        """
        let output = """
        let fooBar = try unkeyedContainer.decode(
            FooBar.self
        )
        """
        let options = FormatOptions(maxWidth: 50, noWrapOperators: [".", "="])
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapFunctionArrow() {
        let input = """
        func foo() -> Int {}
        """
        let output = """
        func foo()
            -> Int {}
        """
        let options = FormatOptions(maxWidth: 14)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapFunctionArrow() {
        let input = """
        func foo() -> Int {}
        """
        let output = """
        func foo(
        ) -> Int {}
        """
        let options = FormatOptions(maxWidth: 14, noWrapOperators: ["->"])
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoCrashWrap() {
        let input = """
        struct Foo {
            func bar(a: Set<B>, c: D) {}
        }
        """
        let output = """
        struct Foo {
            func bar(
                a: Set<
                    B
                >,
                c: D
            ) {}
        }
        """
        let options = FormatOptions(maxWidth: 10)
        testFormatting(for: input, output, rule: .wrap, options: options,
                       exclude: [.unusedArguments])
    }

    func testNoCrashWrap2() {
        let input = """
        struct Test {
            func webView(_: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
                authenticationChallengeProcessor.process(challenge: challenge, completionHandler: completionHandler)
            }
        }
        """
        let output = """
        struct Test {
            func webView(
                _: WKWebView,
                didReceive challenge: URLAuthenticationChallenge,
                completionHandler: @escaping (URLSession.AuthChallengeDisposition,
                                              URLCredential?) -> Void
            ) {
                authenticationChallengeProcessor.process(
                    challenge: challenge,
                    completionHandler: completionHandler
                )
            }
        }
        """
        let options = FormatOptions(wrapParameters: .preserve, maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapColorLiteral() {
        let input = """
        button.setTitleColor(#colorLiteral(red: 0.2392156863, green: 0.6470588235, blue: 0.3647058824, alpha: 1), for: .normal)
        """
        let options = FormatOptions(maxWidth: 80, assetLiteralWidth: .visualWidth)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testWrapImageLiteral() {
        let input = """
        if let image = #imageLiteral(resourceName: \"abc.png\") {}
        """
        let options = FormatOptions(maxWidth: 40, assetLiteralWidth: .visualWidth)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapBeforeFirstArgumentInSingleLineStringInterpolation() {
        let input = """
        "a very long string literal with \\(interpolation) inside"
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testWrapBeforeFirstArgumentInMultineStringInterpolation() {
        let input = """
        \"""
        a very long string literal with \\(interpolation) inside
        \"""
        """
        let output = """
        \"""
        a very long string literal with \\(
            interpolation
        ) inside
        \"""
        """
        let options = FormatOptions(wrapStringInterpolation: true, maxWidth: 40)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testPreserveMultiLineStringInterpolationWrapAfterFirst() {
        let input = """
        \"""
        a very long string literal with \\(interpolation) inside
        \"""
        """
        let options = FormatOptions(wrapArguments: .afterFirst, wrapStringInterpolation: false, maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testPreserveMultiLineStringInterpolationWrapBeforeFirst() {
        let input = """
        \"""
        a very long string literal with \\(interpolation) inside
        \"""
        """
        let options = FormatOptions(wrapArguments: .beforeFirst, wrapStringInterpolation: false, maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testPreserveCustomMultiLineStringInterpolationWrapBeforeFirst() {
        let input = #"""
        """
        \(raw: isPublic ? "public " : "")lazy var \(raw: name.trimmed.description): \(raw: typeName)<\(raw: genericName),\(returnType)> = {
        """
        """#
        let options = FormatOptions(wrapArguments: .beforeFirst, wrapStringInterpolation: false, maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    // ternary expressions

    func testWrapSimpleTernaryOperator() {
        let input = """
        let foo = fooCondition ? longValueThatContainsFoo(bar) : longValueThatContainsBar(baaz)
        """

        let output = """
        let foo = fooCondition
            ? longValueThatContainsFoo(bar)
            : longValueThatContainsBar(baaz)
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 40)
        testFormatting(for: input, [output], rules: [.wrap, .wrapArguments], options: options)
    }

    func testRewrapsSimpleTernaryOperator() {
        let input = """
        let foo = fooCondition ? longValueThatContainsFoo(bar) :
            longValueThatContainsBar(baaz)
        """

        let output = """
        let foo = fooCondition
            ? longValueThatContainsFoo(bar)
            : longValueThatContainsBar(baaz)
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 40)
        testFormatting(for: input, [output], rules: [.wrap, .wrapArguments], options: options)
    }

    func testWrapComplexTernaryOperator() {
        let input = """
        let foo = fooCondition ? Foo(property: value) : barContainer.getBar(using: barProvider)
        """

        let output = """
        let foo = fooCondition
            ? Foo(property: value)
            : barContainer.getBar(using: barProvider)
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 60)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testRewrapsComplexTernaryOperator() {
        let input = """
        let foo = fooCondition ? Foo(property: value) :
            barContainer.getBar(using: barProvider)
        """

        let output = """
        let foo = fooCondition
            ? Foo(property: value)
            : barContainer.getBar(using: barProvider)
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 60)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapsSimpleNestedTernaryOperator() {
        let input = """
        let foo = fooCondition ? (barCondition ? a : b) : (baazCondition ? c : d)
        """

        let output = """
        let foo = fooCondition
            ? (barCondition ? a : b)
            : (baazCondition ? c : d)
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 60)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapsDoubleNestedTernaryOperation() {
        let input = """
        let foo = fooCondition ? barCondition ? longTrueBarResult : longFalseBarResult : baazCondition ? longTrueBaazResult : longFalseBaazResult
        """

        let output = """
        let foo = fooCondition
            ? barCondition
                ? longTrueBarResult
                : longFalseBarResult
            : baazCondition
                ? longTrueBaazResult
                : longFalseBaazResult
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 60)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapsTripleNestedTernaryOperation() {
        let input = """
        let foo = fooCondition ? barCondition ? quuxCondition ? longTrueQuuxResult : longFalseQuuxResult : barCondition2 ? longTrueBarResult : longFalseBarResult : baazCondition ? longTrueBaazResult : longFalseBaazResult
        """

        let output = """
        let foo = fooCondition
            ? barCondition
                ? quuxCondition
                    ? longTrueQuuxResult
                    : longFalseQuuxResult
                : barCondition2
                    ? longTrueBarResult
                    : longFalseBarResult
            : baazCondition
                ? longTrueBaazResult
                : longFalseBaazResult
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 60)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapTernaryWrappedWithinChildExpression() {
        let input = """
        func foo() {
            return _skipString(string) ? .token(
                string, Location(source: input, range: startIndex ..< index)
            ) : nil
        }
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 0)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapTernaryWrappedWithinChildExpression2() {
        let input = """
        let types: [PolygonType] = plane.isEqual(to: plane) ? [] : vertices.map {
            let t = plane.normal.dot($0.position) - plane.w
            let type: PolygonType = (t < -epsilon) ? .back : (t > epsilon) ? .front : .coplanar
            polygonType = PolygonType(rawValue: polygonType.rawValue | type.rawValue)!
            return type
        }
        """

        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 0)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapTernaryInsideStringLiteral() {
        let input = """
        "\\(true ? "Some string literal" : "Some other string")"
        """
        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, maxWidth: 50)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testWrapTernaryInsideMultilineStringLiteral() {
        let input = """
        let foo = \"""
        \\(true ? "Some string literal" : "Some other string")"
        \"""
        """
        let output = """
        let foo = \"""
        \\(true
            ? "Some string literal"
            : "Some other string")"
        \"""
        """
        let options = FormatOptions(wrapTernaryOperators: .beforeOperators, wrapStringInterpolation: true, maxWidth: 50)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoCrashWrap3() throws {
        let input = """
        override func invalidationContext(forBoundsChange newBounds: CGRect) -> UICollectionViewLayoutInvalidationContext {
            let context = super.invalidationContext(forBoundsChange: newBounds) as! UICollectionViewFlowLayoutInvalidationContext
            context.invalidateFlowLayoutDelegateMetrics = newBounds.size != collectionView?.bounds.size
            return context
        }
        """
        let options = FormatOptions(wrapArguments: .afterFirst, maxWidth: 100)
        let rules: [FormatRule] = [.wrap, .wrapArguments]
        XCTAssertNoThrow(try format(input, rules: rules, options: options))
    }

    func testErrorNotReportedOnBlankLineAfterWrap() throws {
        let input = """
        [
            abagdiasiudbaisndoanosdasdasdasdasdnaosnooanso(),

            bar(),
        ]
        """
        let options = FormatOptions(truncateBlankLines: false, maxWidth: 40)
        let changes = try lint(input, rules: [.wrap, .indent], options: options)
        XCTAssertEqual(changes, [.init(line: 2, rule: .wrap, filePath: nil, isMove: false)])
    }

    func testNoReportIndentAsWrap() throws {
        let input = """
        let package = Package(
            name: "ExampleApp",
            products: [
                .executable(
                    name: "ExampleApp",
                    targets: ["ExampleApp"]
                ),
            ],
            dependencies: [
                .package(url: "https://example.com/package.swift", from: "1.0"),
                // Plugins:
                .package(url: "https://github.com/nicklockwood/SwiftFormat", from: "0.54.5"),
             ]
        )
        """
        let options = FormatOptions(truncateBlankLines: false, maxWidth: 120)
        let changes = try lint(input, rules: [.wrap, .indent], options: options)
        XCTAssertEqual(changes, [.init(line: 13, rule: .indent, filePath: nil, isMove: false)])
    }

    func testKeepTrailingCommentWithLine() {
        // https://github.com/nicklockwood/SwiftFormat/issues/2261
        let input = """
        [
            item1, // Comment 1
            item2, // Comment 2
            item3 // Comment 3
        ]
        """

        let options = FormatOptions(maxWidth: 20)
        testFormatting(for: input, rule: .wrap, options: options,
                       exclude: [.trailingCommas, .wrapSingleLineComments])
    }

    func testKeepTrailingCommentWithLine2() {
        let input = """
        [
            item1, // Comment 1
            item2, // Comment 2
            item3 // Comment 3
        ]
        """

        let output = """
        [
            item1, // Comment
            // 1
            item2, // Comment
            // 2
            item3 // Comment
            // 3
        ]
        """

        testFormatting(for: input, [output],
                       rules: [.wrap, .wrapSingleLineComments],
                       options: FormatOptions(maxWidth: 20),
                       exclude: [.trailingCommas])
    }

    func testWrapDoubleColonBreaksBeforeOperator() {
        let input = """
        NationalAeronauticsAndSpaceAdministration::RocketEngine
        """
        let output = """
        NationalAeronauticsAndSpaceAdministration
            ::RocketEngine
        """
        let options = FormatOptions(maxWidth: 50)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapDoubleColonWithSpacesBreaksBeforeOperator() {
        let input = """
        NationalAeronauticsAndSpaceAdministration :: RocketEngine
        """
        let output = """
        NationalAeronauticsAndSpaceAdministration
            :: RocketEngine
        """
        let output2 = """
        NationalAeronauticsAndSpaceAdministration
            ::RocketEngine
        """
        let options = FormatOptions(maxWidth: 50)
        testFormatting(for: input, [output, output2], rules: [.wrap], options: options)
    }

    func testNoWrapEmptyFuncParens() {
        let input = """
        func aVeryLongFunctionNameThatExceedsTheMaxWidthLimit() {
            print("hello")
        }
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testNoWrapEmptyFuncParensSingleLine() {
        let input = """
        func aVeryLongFunctionNameThatExceedsTheMaxWidthLimit() {}
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testUnwrapAlreadyWrappedEmptyFuncParens() {
        let input = """
        func aVeryLongFunctionNameThatExceedsTheMaxWidthLimit(
        ) {
            print("hello")
        }
        """
        let output = """
        func aVeryLongFunctionNameThatExceedsTheMaxWidthLimit() {
            print("hello")
        }
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapInsideModifierArguments() {
        let input = """
        class Config {
            nonisolated(unsafe) var sharedConfiguration: Int
            private(set) var sharedConfigurationName: String
            fileprivate(set) var sharedConfigurationPath: String
            package(set) var sharedConfigurationVersion: Int
            unowned(unsafe) let sharedConfigurationOwner: Owner
            unowned(safe) let sharedConfigurationParent: Owner
        }
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, rule: .wrap, options: options)
    }

    func testWrapAssignmentToMemberAfterEquals() {
        let input = """
        final class AppDelegate {
          func setUpSentry() {
            SentrySDK.start { options in
              options.tracesSampleRate = NSNumber(value: Double(Config.sentryTracesSampleRate)!)
            }
          }
        }
        """
        let output = """
        final class AppDelegate {
          func setUpSentry() {
            SentrySDK.start { options in
              options.tracesSampleRate =
                NSNumber(value: Double(Config.sentryTracesSampleRate)!)
            }
          }
        }
        """
        let options = FormatOptions(indent: "  ", maxWidth: 80)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapExpressionWithinAssignedArray() {
        let input = """
        material.properties["opacity"] = [(material.properties["opacity"]?.first ?? 1) * (material.properties["opacityTextureFactor"]?.first ?? 1)]
        """
        let output = """
        material.properties["opacity"] = [
            (material.properties["opacity"]?.first ?? 1) *
                (material.properties["opacityTextureFactor"]?.first ?? 1),
        ]
        """
        let options = FormatOptions(wrapArguments: .beforeFirst, wrapCollections: .beforeFirst, maxWidth: 96)
        testFormatting(for: input, [output], rules: [.wrap, .indent, .trailingCommas], options: options)
    }

    func testWrapExpressionWithinAssignedArrayWithCollectionWrappingDisabled() {
        let input = """
        material.properties["opacity"] = [(material.properties["opacity"]?.first ?? 1) * (material.properties["opacityTextureFactor"]?.first ?? 1)]
        """
        let output = """
        material.properties["opacity"] = [(material.properties["opacity"]?.first ?? 1) *
            (material.properties["opacityTextureFactor"]?.first ?? 1)]
        """
        let options = FormatOptions(wrapArguments: .beforeFirst, wrapCollections: .disabled, maxWidth: 96)
        testFormatting(for: input, [output], rules: [.wrap, .indent], options: options)
    }

    func testWrapAssignmentToOptionalChainAfterEquals() {
        let input = """
        cell.textLabel?.text = localizedTitle(for: item)
        """
        let output = """
        cell.textLabel?.text =
            localizedTitle(for: item)
        """
        let options = FormatOptions(maxWidth: 30)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapAssignmentToMemberBeforeMemberIfValueFits() {
        let input = """
        options.sampleRate = NSNumber(value: rate)
        """
        let output = """
        options
            .sampleRate = NSNumber(value: rate)
        """
        let options = FormatOptions(maxWidth: 40)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testWrapAssignedMemberChainBeforeMember() {
        let input = """
        options.sampleRate = configuration.sampleRate(for: environment)
        """
        let output = """
        options.sampleRate = configuration
            .sampleRate(for: environment)
        """
        let options = FormatOptions(maxWidth: 50)
        testFormatting(for: input, output, rule: .wrap, options: options)
    }

    func testNoWrapAfterEqualsThatExceedsMaxWidth() {
        let input = """
        func testAnimatedImage() {
            defer { imageView.image = nil }
        }
        """
        let output = """
        func testAnimatedImage() {
            defer {
                imageView
                    .image = nil
            }
        }
        """
        let options = FormatOptions(maxWidth: 24)
        testFormatting(for: input, [output], rules: [.wrap, .indent, .braces], options: options)
    }
}
