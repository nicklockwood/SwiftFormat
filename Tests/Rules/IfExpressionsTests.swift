//
//  IfExpressionsTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 7/31/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class IfExpressionsTests: XCTestCase {
    func testPreserveTernaryWithHoistedTry() {
        let input = """
        func value(_ flag: Bool) throws -> Int {
            flag ? normalize(try load()) : 0
        }
        """
        let output = """
        func value(_ flag: Bool) throws -> Int {
            try flag ? normalize(load()) : 0
        }
        """
        testFormatting(for: input, [output], rules: [.hoistTry, .ifExpressions],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveTernaryWithLeadingAwaitInsideIfExpression() {
        let input = """
        func value(_ first: Bool, _ second: Bool) async -> Int {
            if first {
                1
            } else {
                await second ? load() : 0
            }
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveTernaryWithLeadingTryOnNestedTernary() {
        let input = """
        func value(_ first: Bool, _ second: Bool) throws -> Int {
            first
                ? 0
                : try second ? load() : 1
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertTernaryWithTryInsideBranch() {
        let input = """
        func value(_ flag: Bool) throws -> Int {
            flag ? try load() : 0
        }
        """
        let output = """
        func value(_ flag: Bool) throws -> Int {
            if flag { try load() } else { 0 }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testSimpleTernaryInFunction() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition
                ? "foo"
                : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testSimpleTernaryInComputedVar() {
        let input = """
        var foo: String {
            condition
                ? "foo"
                : "bar"
        }
        """
        let output = """
        var foo: String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryWithReturnKeyword() {
        let input = """
        func foo(_ condition: Bool) -> String {
            return condition
                ? "foo"
                : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryInSubscript() {
        let input = """
        subscript(index: Int) -> String {
            index > 0
                ? "positive"
                : "non-positive"
        }
        """
        let output = """
        subscript(index: Int) -> String {
            if index > 0 {
                "positive"
            } else {
                "non-positive"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testNestedTernaryInFunction() {
        let input = """
        func foo(_ x: Int) -> String {
            x > 0
                ? "positive"
                : x == 0 ? "zero" : "negative"
        }
        """
        let output = """
        func foo(_ x: Int) -> String {
            if x > 0 {
                "positive"
            } else {
                if x == 0 {
                    "zero"
                } else {
                    "negative"
                }
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testDoublyNestedTernary() {
        let input = """
        func foo(_ x: Int) -> String {
            x > 10
                ? "big"
                : x > 0
                    ? "small"
                    : x == 0 ? "zero" : "negative"
        }
        """
        let output = """
        func foo(_ x: Int) -> String {
            if x > 10 {
                "big"
            } else {
                if x > 0 {
                    "small"
                } else {
                    if x == 0 {
                        "zero"
                    } else {
                        "negative"
                    }
                }
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testSingleLineTernaryPreservedByDefault() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition ? "foo" : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition { "foo" } else { "bar" }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options)
    }

    func testSingleLineTernaryPreservedWithPreserveOption() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition ? "foo" : "bar"
        }
        """
        let options = FormatOptions(singleLineTernary: .preserve, swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testSingleLineTernaryConvertedToSingleLineIfExpression() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition ? "foo" : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition { "foo" } else { "bar" }
        }
        """
        let options = FormatOptions(singleLineTernary: .convert, swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testSingleLineTernaryConvertWithWrapIfExpressionBodies() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition ? "foo" : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(singleLineTernary: .convert, swiftVersion: "5.9")
        testFormatting(for: input, [output], rules: [.ifExpressions, .indent, .wrapIfExpressionBodies],
                       options: options)
    }

    func testMultiLineTernaryConverted() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition
                ? "foo"
                : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, [output], rules: [.ifExpressions, .indent], options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testDoesNotConvertTernaryInClosure() {
        let input = """
        let foo = items.map { $0 > 0 ? "positive" : "negative" }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertTernaryPreSwift5_9() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition ? "foo" : "bar"
        }
        """
        let options = FormatOptions(swiftVersion: "5.8")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertTernaryInVoidFunction() {
        let input = """
        func foo(_ condition: Bool) {
            condition ? doSomething() : doSomethingElse()
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertTernaryInMultiStatementFunction() {
        let input = """
        func foo(_ condition: Bool) -> String {
            let x = "hello"
            return condition ? x : "world"
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertTernaryWithOpaqueReturnType() {
        let input = """
        func foo(_ condition: Bool) -> some View {
            condition
                ? Text("foo")
                : Text("bar")
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertTernaryWithOpaqueVarType() {
        let input = """
        var body: some View {
            condition
                ? Text("foo")
                : Text("bar")
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testMultiLineTernaryWithIndent() {
        let input = """
        func foo(_ condition: Bool) -> String {
            condition
                ? "foo"
                : "bar"
        }
        """
        let output = """
        func foo(_ condition: Bool) -> String {
            if condition {
                "foo"
            } else {
                "bar"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, [output], rules: [.ifExpressions, .indent], options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testDoesNotConvertTernaryWithTrailingClosureInCondition() {
        let input = """
        func foo(_ channels: [Channel]) -> String {
            channels.contains { $0.property == .color }
                ? "has color"
                : "no color"
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testDoesNotConvertSingleLineTernaryWithTrailingClosureInCondition() {
        let input = """
        func foo(_ channels: [Channel]) -> String {
            channels.contains { $0.property == .color } ? "has color" : "no color"
        }
        """
        let options = FormatOptions(singleLineTernary: .convert, swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testConvertsTernaryWithClosureInsideParens() {
        let input = """
        func foo(_ channels: [Channel]) -> String {
            channels.contains(where: { $0.property == .color })
                ? "has color"
                : "no color"
        }
        """
        let output = """
        func foo(_ channels: [Channel]) -> String {
            if channels.contains(where: { $0.property == .color }) {
                "has color"
            } else {
                "no color"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryInsideIfExpressionBranch() {
        let input = """
        private var contentOpacity: Double {
            if screenshotTestsEnabled {
                1.0
            } else {
                isMinimized ? 0.0 : 1.0
            }
        }
        """
        let output = """
        private var contentOpacity: Double {
            if screenshotTestsEnabled {
                1.0
            } else {
                if isMinimized {
                    0.0
                } else {
                    1.0
                }
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryInsideIfExpressionBranchWithPreserveOption() {
        let input = """
        private var contentOpacity: Double {
            if screenshotTestsEnabled {
                1.0
            } else {
                isMinimized ? 0.0 : 1.0
            }
        }
        """
        let output = """
        private var contentOpacity: Double {
            if screenshotTestsEnabled {
                1.0
            } else {
                if isMinimized {
                    0.0
                } else {
                    1.0
                }
            }
        }
        """
        let options = FormatOptions(singleLineTernary: .preserve, swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryInBothIfExpressionBranches() {
        let input = """
        func foo(_ x: Bool, _ y: Bool) -> String {
            if x {
                y ? "a" : "b"
            } else {
                y ? "c" : "d"
            }
        }
        """
        let output = """
        func foo(_ x: Bool, _ y: Bool) -> String {
            if x {
                if y {
                    "a"
                } else {
                    "b"
                }
            } else {
                if y {
                    "c"
                } else {
                    "d"
                }
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testTernaryInElseIfBranch() {
        let input = """
        func foo(_ x: Int) -> String {
            if x > 0 {
                "positive"
            } else if x == 0 {
                "zero"
            } else {
                x < -10 ? "very negative" : "negative"
            }
        }
        """
        let output = """
        func foo(_ x: Int) -> String {
            if x > 0 {
                "positive"
            } else if x == 0 {
                "zero"
            } else {
                if x < -10 {
                    "very negative"
                } else {
                    "negative"
                }
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, output, rule: .ifExpressions, options: options,
                       exclude: [.wrapIfExpressionBodies])
    }

    func testNoConversionForNonTernaryIfBranches() {
        let input = """
        var foo: String {
            if condition {
                "hello"
            } else {
                "world"
            }
        }
        """
        let options = FormatOptions(swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testConvertTernaryInTypedDeclaration() {
        let input = """
        let initial: Double = 0
        let width: Double = isExpanded ? 10 : 20
        let height: Double = isExpanded
            ? 30
            : 40
        """
        let output = """
        let initial: Double = 0
        let width: Double = if isExpanded { 10 } else { 20 }
        let height: Double =
            if isExpanded {
                30
            } else {
                40
            }
        """
        testFormatting(for: input, [output], rules: [.ifExpressions, .wrapMultilineConditionalAssignment, .indent],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertTernaryInAssignments() {
        let input = """
        func update() {
            width = isExpanded ? 10 : 20
            model.width = isExpanded ? 10 : 20
            widths[0] = isExpanded ? 10 : 20
        }
        """
        let output = """
        func update() {
            width = if isExpanded { 10 } else { 20 }
            model.width = if isExpanded { 10 } else { 20 }
            widths[0] = if isExpanded { 10 } else { 20 }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveSingleLineTernaryInAssignment() {
        let input = """
        let width: Double = isExpanded ? 10 : 20
        model.width = isExpanded ? 10 : 20
        """
        let options = FormatOptions(singleLineTernary: .preserve, swiftVersion: "5.9")
        testFormatting(for: input, rule: .ifExpressions, options: options)
    }

    func testPreserveTernaryWithoutContextualType() {
        let input = """
        var width = isExpanded ? 10 : 20
        let value: some Equatable = isExpanded ? 10 : 20
        _ = isExpanded ? 10 : 20
        (width, _) = isExpanded ? (10, 0) : (20, 0.5)
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveTernaryAssignmentWithConditionalCastInSwift5_9() {
        let input = """
        let value: String? = isEnabled ? object as? String : nil
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveTernaryInAssignmentsThatCannotUseIfExpressions() {
        let input = """
        var width: Double = isExpanded ? 10 : 20 {
            didSet { update() }
        }

        if let width = isExpanded ? expandedWidth : nil {
            update(width)
        }

        func update(width: Double = isExpanded ? 10 : 20) {
            model.width = adjust(width, isExpanded ? 10 : 20)
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertTernaryWithBlockComments() {
        let input = """
        model.height = isExpanded /* animation target */ ? /* expanded */ 30 /* points */ : /* collapsed */ 40 // Update height
        """
        let output = """
        model.height = if isExpanded /* animation target */ { /* expanded */ 30 /* points */ } else { /* collapsed */ 40 } // Update height
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertTernaryWithLineComments() {
        let input = """
        let width: Double = isExpanded // Use the animation target
            ? // Expanded width
            30 // Points
            : // Collapsed width
            40
        """
        let output = """
        let width: Double =
            if isExpanded // Use the animation target
            {
                // Expanded width
                30 // Points
            } else {
                // Collapsed width
                40
            }
        """
        testFormatting(for: input, [output], rules: [.ifExpressions, .wrapMultilineConditionalAssignment, .indent],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertNestedTernaryWithComments() {
        let input = """
        func width() -> Double {
            return /* points */ isExpanded
                ? /* expanded */ isPortrait ? 30 : 40 /* rotating */
                : 20
        }
        """
        let output = """
        func width() -> Double {
            /* points */ if isExpanded {
                /* expanded */ if isPortrait {
                    30
                } else {
                    40
                } /* rotating */
            } else {
                20
            }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithNamedParameter() {
        let input = """
        func cancellationHandler(for progress: Progress?) -> @Sendable () -> Bool {
            progress.map { progress in
                { @Sendable in progress.isCancelled }
            } ?? isCancelled
        }
        """
        let output = """
        func cancellationHandler(for progress: Progress?) -> @Sendable () -> Bool {
            if let progress {
                { @Sendable in progress.isCancelled }
            } else {
                isCancelled
            }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapInTypedDeclaration() {
        let input = """
        let width: Double = size.map { $0.width * scale } ?? 0
        let height: Double = size.map { $0.height * scale } ?? 0 // scaled
        """
        let output = """
        let width: Double = if let size { size.width * scale } else { 0 }
        let height: Double = if let size { size.height * scale } else { 0 } // scaled
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapInAssignments() {
        let input = """
        title = name.map { "Hello, \\($0)" } ?? "Hello"
        model.title = name.map { "Hello, \\($0)" } ?? "Hello"
        titles[0] = name.map { "Hello, \\($0)" } ?? "Hello"

        switch mode {
        case .formal:
            title = name.map { "Dear \\($0)" } ?? "Dear guest"
        case .informal:
            title = "Hi"
        }
        """
        let output = """
        title = if let name { "Hello, \\(name)" } else { "Hello" }
        model.title = if let name { "Hello, \\(name)" } else { "Hello" }
        titles[0] = if let name { "Hello, \\(name)" } else { "Hello" }

        switch mode {
        case .formal:
            title = if let name { "Dear \\(name)" } else { "Dear guest" }
        case .informal:
            title = "Hi"
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapInFunctionAndSubscriptBodies() {
        let input = """
        func label(for count: Int?) -> String {
            count.map { "\\($0) items" } ?? "No items"
        }

        subscript(key: String?) -> Int {
            key.map { lookup($0) } ?? 0
        }
        """
        let output = """
        func label(for count: Int?) -> String {
            if let count { "\\(count) items" } else { "No items" }
        }

        subscript(key: String?) -> Int {
            if let key { lookup(key) } else { 0 }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapInComputedProperty() {
        let input = """
        var greeting: String {
            name.map { "Hello, \\($0)" } ?? "Hello"
        }
        """
        let output = """
        var greeting: String {
            if let name { "Hello, \\(name)" } else { "Hello" }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapReturnedFromInsideStatements() {
        let input = """
        func value(for key: String?) -> Int {
            guard isEnabled else {
                return key.map { lookup($0) } ?? 0
            }

            for fallbackKey in fallbackKeys {
                return key.map { lookup($0) } ?? lookup(fallbackKey)
            }

            switch mode {
            case .strict:
                return key.map { lookup($0) } ?? -1
            case .lenient:
                return 0
            }
        }
        """
        let output = """
        func value(for key: String?) -> Int {
            guard isEnabled else {
                return if let key { lookup(key) } else { 0 }
            }

            for fallbackKey in fallbackKeys {
                return if let key { lookup(key) } else { lookup(fallbackKey) }
            }

            switch mode {
            case .strict:
                return if let key { lookup(key) } else { -1 }
            case .lenient:
                return 0
            }
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapReturnedFromConditionalCompilationBlock() {
        let input = """
        func value(for key: String?) -> Int {
            log(key)
            #if DEBUG
                return key.map { debugLookup($0) } ?? 0
            #else
                return key.map { lookup($0) } ?? 0
            #endif
        }
        """
        let output = """
        func value(for key: String?) -> Int {
            log(key)
            #if DEBUG
                return if let key { debugLookup(key) } else { 0 }
            #else
                return if let key { lookup(key) } else { 0 }
            #endif
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithParameterNamedAfterReceiver() {
        let input = """
        let size: CGSize = image.map { image in image.size } ?? defaultSize
        """
        let output = """
        let size: CGSize = if let image { image.size } else { defaultSize }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithParameterThatDiffersFromReceiver() {
        let input = """
        let size: CGSize = currentImage.map { image in image.size } ?? defaultSize
        """
        let output = """
        let size: CGSize = if let image = currentImage { image.size } else { defaultSize }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertMultilineOptionalMapWithReturnInClosure() {
        let input = """
        let total: Int = count.map { count in
            return count * 2
        } ?? 0
        """
        let output = """
        let total: Int = if let count {
            count * 2
        } else {
            0
        }
        """
        testFormatting(for: input, output, rule: .ifExpressions,
                       options: FormatOptions(swiftVersion: "5.9"), exclude: [.wrapMultilineConditionalAssignment])
    }

    func testConvertOptionalMapWithLinebreaks() {
        let input = """
        let total: Int = count
            .map { $0 * 2 } ?? 0
        let doubled: Int = count.map { $0 * 2 }
            ?? 0
        """
        let output = """
        let total: Int = if let count { count * 2 } else { 0 }
        let doubled: Int = if let count { count * 2 } else { 0 }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithNestedClosureUsingItsOwnAnonymousArgument() {
        let input = """
        let names: [String] = people.map { $0.map { $0.name.uppercased() } } ?? fallbackNames
        """
        let output = """
        let names: [String] = if let people { people.map { $0.name.uppercased() } } else { fallbackNames }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithLabelAndMemberNamedAfterReceiver() {
        let input = """
        synthesizer = voiceIdentifier.map { Synthesizer(voiceIdentifier: $0) } ?? Synthesizer()
        let total: Int = count.map { $0 * stats.count } ?? 0
        """
        let output = """
        synthesizer = if let voiceIdentifier { Synthesizer(voiceIdentifier: voiceIdentifier) } else { Synthesizer() }
        let total: Int = if let count { count * stats.count } else { 0 }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithOperatorsInFallback() {
        let input = """
        let total: Int = count.map { $0 * 2 } ?? base + 1
        let cached: Int = count.map { $0 * 2 } ?? cachedTotal ?? 0
        """
        let output = """
        let total: Int = if let count { count * 2 } else { base + 1 }
        let cached: Int = if let count { count * 2 } else { cachedTotal ?? 0 }
        """
        testFormatting(for: input, output, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testConvertOptionalMapWithFallbackOnMultipleLines() {
        let input = """
        let total: Int = count.map { $0 * 2 } ?? 0
            + offset
        let greeting: String = name.map { "Hello, \\($0)" } ?? "Hello"
            .uppercased()
        """
        let output = """
        let total: Int = if let count { count * 2 } else { 0
            + offset }
        let greeting: String = if let name { "Hello, \\(name)" } else { "Hello"
            .uppercased() }
        """
        let output2 = """
        let total: Int =
            if let count { count * 2 } else {
                0
                    + offset
            }

        let greeting: String =
            if let name { "Hello, \\(name)" } else {
                "Hello"
                    .uppercased()
            }
        """
        testFormatting(for: input, [output, output2], rules: [.ifExpressions], options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithoutTypeAnnotation() {
        // Without a contextual type, each branch of an if expression is type checked on its own,
        // so `if let minutes { Double(minutes) * 60 } else { 60 * 5 }` wouldn't compile
        let input = """
        let greeting = name.map { "Hello, \\($0)" } ?? "Hello"
        let seconds = minutes.map { Double($0) * 60 } ?? 60 * 5
        let tags = names.map { Set($0) } ?? Set()
        _ = count.map { Double($0) } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithoutNilCoalescing() {
        let input = """
        let size: CGSize? = image.map { scaled($0) }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapOnMemberOptionalChainOrType() {
        let input = """
        let sizes: [CGSize] = images?.map { scaled($0) } ?? []
        let size: CGSize = model.image.map { scaled($0) } ?? .zero
        let id: Int = Registry.map { lookup($0) } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapFollowedByLowerPrecedenceOperator() {
        let input = """
        let isEmpty: Bool = name.map { length($0) } ?? fallback == 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapThatIsNotAWholeStatement() {
        let input = """
        name.map { greet($0) } ?? greetEveryone()
        print(name.map { "Hello, \\($0)" } ?? "Hello")
        let makeTitle = { name.map { "Hello, \\($0)" } ?? "Hello" }
        let total: Int = try count.map { try lookup($0) } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapInsideOtherExpressions() {
        let input = """
        let total: Int = 1 + (count.map { $0 * 2 } ?? 0)
        let fallback: Int = other ?? count.map { $0 * 2 } ?? 0
        let largest: Int = max(count.map { $0 * 2 } ?? 0, 1)
        let next: Int = values.index(after: count.map { $0 * 2 } ?? 0)
        let element: Int = values[count.map { $0 * 2 } ?? 0]
        let elements: [Int] = [count.map { $0 * 2 } ?? 0, 1]
        let pair: (Int, Int) = (count.map { $0 * 2 } ?? 0, 1)
        let totals: [String: Int] = ["total": count.map { $0 * 2 } ?? 0]
        let title: String = "Total: \\(count.map { $0 * 2 } ?? 0)"
        let greeting: String = (name.map { "Hello, \\($0)" } ?? "Hello").uppercased()
        let sign: Int = count.map { $0 > 0 } ?? false ? 1 : -1

        func update(total: Int = count.map { $0 * 2 } ?? 0) {
            print(total)
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWhenBodyReferencesReceiver() {
        let input = """
        let total: Int = count.map { $0 + offset(count) } ?? 0
        let counts: [Int?: Int] = count.map { [count: $0] } ?? [:]
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithClosureThatIsNotASingleExpression() {
        let input = """
        let total: Int = count.map { count in
            print(count)
            return count * 2
        } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithOnlyReturn() {
        let input = """
        let result: Void = value.map { return } ?? ()
        """
        testFormatting(for: input, rule: .ifExpressions,
                       options: FormatOptions(swiftVersion: "5.9"), exclude: [.redundantReturn])
    }

    func testPreserveOptionalMapWithCaptureList() {
        let input = """
        let handler: () -> Void = action.map { [weak self] action in { self?.run(action) } } ?? {}
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithComment() {
        let input = """
        let total: Int = count.map { $0 * 2 /* doubled */ } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapWithOpaqueTypeOrResultBuilder() {
        let input = """
        var body: some View {
            title.map { Text($0) } ?? Text("Untitled")
        }

        let label: some View = title.map { Text($0) } ?? Text("Untitled")

        @StringBuilder
        func title() -> String {
            name.map { "Hello, \\($0)" } ?? "Hello"
        }

        struct TitleView: View {
            var body: Text {
                title.map { Text($0) } ?? Text("Untitled")
            }
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapReturnedFromClosure() {
        let input = """
        let greetings = names.map { name in
            print(name)
            return name.map { "Hello, \\($0)" } ?? "Hello"
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapInDeclarationsThatCannotUseIfExpressions() {
        let input = """
        var title: String = name.map { "Hello, \\($0)" } ?? "Hello" {
            didSet { update() }
        }

        if isEnabled,
           let greeting: String = name.map { "Hello, \\($0)" } ?? fallback
        {
            print(greeting)
        }
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveOptionalMapBeforeSwift5_9() {
        let input = """
        let width: Double = size.map { $0.width * scale } ?? 0
        """
        testFormatting(for: input, rule: .ifExpressions, options: FormatOptions(swiftVersion: "5.8"))
    }
}
