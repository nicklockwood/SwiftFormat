//
//  PreferForLoopTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 8/12/23.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class PreferForLoopTests: XCTestCase {
    func testUnsafeForEach() {
        let input = """
        unsafe children.forEach { child in
            unsafe child.gatherStatistics(level.descend(), &stats)
        }
        """
        let output = """
        for unsafe child in unsafe children {
            unsafe child.gatherStatistics(level.descend(), &stats)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testUnsafeAnonymousForEach() {
        let input = """
        unsafe $0.children.forEach {
            unsafe $0.gatherStatistics(level.descend(), &stats)
        }
        """
        let output = """
        for unsafe child in unsafe $0.children {
            unsafe child.gatherStatistics(level.descend(), &stats)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testUnsafeParenthesizedForEachReceiver() {
        let input = """
        unsafe (children).forEach { child in
            print(child)
        }
        """
        let output = """
        for unsafe child in unsafe (children) {
            print(child)
        }
        """
        let outputWithoutParens = """
        for unsafe child in unsafe children {
            print(child)
        }
        """
        testFormatting(for: input, [output, outputWithoutParens], rules: [.preferForLoop])
    }

    func testUnsafeArrayLiteralForEachReceiver() {
        let input = """
        unsafe [1, 2].forEach { value in
            print(value)
        }
        """
        let output = """
        for unsafe value in unsafe [1, 2] {
            print(value)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testUnsafeForEachPreservesComments() {
        let input = """
        unsafe /* audited */ children.forEach { child in
            print(child)
        }
        """
        let output = """
        for unsafe child in unsafe /* audited */ children {
            print(child)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testUnsafeForEachUsedAsExpressionNotConverted() {
        let input = """
        let result = unsafe children.forEach { child in
            print(child)
        }

        return unsafe children.forEach { child in
            print(child)
        }

        try unsafe children.forEach { child in
            print(child)
        }
        """
        testFormatting(for: input, rule: .preferForLoop, exclude: [.redundantProperty])
    }

    func testForEachWithUnsafeIdentifier() {
        let input = """
        unsafe.forEach { unsafe in
            print(unsafe)
        }
        """
        let output = """
        for unsafe in unsafe {
            print(unsafe)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testForEachAfterUnsafeIdentifier() {
        let input = """
        unsafe
        children.forEach { child in
            print(child)
        }
        """
        let output = """
        unsafe
        for child in children {
            print(child)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testConvertForEachWithExplicitReturnTypeToForLoop() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach { string -> Void in
            print(string)
        }

        placeholderStrings.forEach { (string: String) -> Void in
            print(string)
        }
        """

        let output = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        for string in placeholderStrings {
            print(string)
        }

        for string in placeholderStrings {
            print(string)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testIgnoreForEachWithEmptyArgumentList() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach { () in
            print("x")
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testConvertSimpleForEachToForLoop() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach { string in
            print(string)
        }

        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach { (string: String) in
            print(string)
        }
        """

        let output = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        for string in placeholderStrings {
            print(string)
        }

        let placeholderStrings = ["foo", "bar", "baaz"]
        for string in placeholderStrings {
            print(string)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testConvertAnonymousForEachToForLoop() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach {
            print($0)
        }

        potatoes.forEach({ $0.bake() })
        """

        let output = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        for placeholderString in placeholderStrings {
            print(placeholderString)
        }

        potatoes.forEach({ $0.bake() })
        """

        testFormatting(for: input, output, rule: .preferForLoop, exclude: [.trailingClosures])
    }

    func testNoConvertAnonymousForEachToForLoop() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach {
            print($0)
        }

        potatoes.forEach({ $0.bake() })
        """

        let options = FormatOptions(preserveAnonymousForEach: true, preserveSingleLineForEach: false)
        testFormatting(for: input, rule: .preferForLoop, options: options, exclude: [.trailingClosures])
    }

    func testConvertSingleLineForEachToForLoop() {
        let input = """
        potatoes.forEach({ item in item.bake() })
        """
        let output = """
        for item in potatoes { item.bake() }
        """

        let options = FormatOptions(preserveSingleLineForEach: false)
        testFormatting(for: input, output, rule: .preferForLoop, options: options,
                       exclude: [.wrapLoopBodies])
    }

    func testConvertSingleLineAnonymousForEachToForLoop() {
        let input = """
        potatoes.forEach({ $0.bake() })
        """
        let output = """
        for potato in potatoes { potato.bake() }
        """

        let options = FormatOptions(preserveSingleLineForEach: false)
        testFormatting(for: input, output, rule: .preferForLoop, options: options,
                       exclude: [.wrapLoopBodies])
    }

    func testConvertNestedForEach() {
        let input = """
        let nestedArrays = [[1, 2], [3, 4]]
        nestedArrays.forEach {
            $0.forEach {
                $0.forEach {
                    print($0)
                }
            }
        }
        """

        let output = """
        let nestedArrays = [[1, 2], [3, 4]]
        for nestedArray in nestedArrays {
            for item in nestedArray {
                for item in item {
                    print(item)
                }
            }
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testDefaultNameAlreadyUsedInLoopBody() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach {
            let placeholderString = $0.uppercased()
            print(placeholderString, $0)
        }
        """

        let output = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        for item in placeholderStrings {
            let placeholderString = item.uppercased()
            print(placeholderString, item)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testDefaultNameForSubjectNamedS() {
        let input = """
        s.forEach {
            print($0)
        }
        """
        let output = """
        for item in s {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testNameForSubjectStartingWithAll() {
        let input = """
        allocations.forEach {
            print($0)
        }
        """
        let output = """
        for allocation in allocations {
            print(allocation)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testPreserveForEachWithGlobalActor() {
        let input = """
        views.forEach { @MainActor view in
            view.setNeedsLayout()
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testPreserveForEachWithAttributedCaptureList() {
        let input = """
        items.forEach { @MainActor [weak self] item in
            self?.show(item)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testIgnoreLoopsWithCaptureListForNow() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach { [someCapturedValue = fooBar] in
            print($0, someCapturedValue)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testRemoveAllPrefixFromLoopIdentifier() {
        let input = """
        allWindows.forEach {
            print($0)
        }
        """

        let output = """
        for window in allWindows {
            print(window)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testDoesNotConvertForEachWithReturnInNestedForLoop() {
        let input = """
        items.forEach { item in
            for tag in tags {
                if tag == item.tag {
                    return
                }
                print(tag)
            }
            print(item)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testDoesNotConvertForEachWithReturnInNestedWhileLoop() {
        let input = """
        items.forEach { item in
            while true {
                if item.isReady {
                    return
                }
                item.advance()
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testDoesNotConvertForEachWithReturnInNestedRepeatLoop() {
        let input = """
        items.forEach { item in
            repeat {
                if item.isReady {
                    return
                }
            } while item.advance()
            print(item)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testConvertsReturnAfterNestedLoopToContinue() {
        let input = """
        items.forEach { item in
            repeat {
                item.advance()
            } while !item.isReady
            while item.isBusy {
                item.wait()
            }
            if item.isHidden {
                return
            }
            print(item)
        }
        """
        let output = """
        for item in items {
            repeat {
                item.advance()
            } while !item.isReady
            while item.isBusy {
                item.wait()
            }
            if item.isHidden {
                continue
            }
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testConvertsReturnInSwitchToContinue() {
        let input = """
        items.forEach { item in
            switch item.kind {
            case .hidden:
                return
            default:
                print(item)
            }
        }
        """
        let output = """
        for item in items {
            switch item.kind {
            case .hidden:
                continue
            default:
                print(item)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testConvertsReturnToContinue() {
        let input = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        placeholderStrings.forEach {
            func capitalize(_ value: String) -> String {
                return value.uppercased()
            }

            if $0 == "foo" {
                return
            } else {
                print(capitalize($0))
            }
        }
        """

        let output = """
        let placeholderStrings = ["foo", "bar", "baaz"]
        for placeholderString in placeholderStrings {
            func capitalize(_ value: String) -> String {
                return value.uppercased()
            }

            if placeholderString == "foo" {
                continue
            } else {
                print(capitalize(placeholderString))
            }
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnChainedProperties() {
        let input = """
        let bar = foo.bar
        bar.baaz.quux.strings.forEach {
            print($0)
        }
        """

        let output = """
        let bar = foo.bar
        for string in bar.baaz.quux.strings {
            print(string)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnFunctionCallResult() {
        let input = """
        let bar = foo.bar
        foo.item().bar[2].baazValues(option: true).forEach {
            print($0)
        }
        """

        let output = """
        let bar = foo.bar
        for baazValue in foo.item().bar[2].baazValues(option: true) {
            print(baazValue)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnSubscriptResult() {
        let input = """
        let bar = foo.bar
        foo.item().bar[2].dictionary["myValue"].forEach {
            print($0)
        }
        """

        let output = """
        let bar = foo.bar
        for item in foo.item().bar[2].dictionary["myValue"] {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnArrayLiteral() {
        let input = """
        let quux = foo.bar.baaz.quux
        ["foo", "bar", "baaz", quux].forEach {
            print($0)
        }
        """

        let output = """
        let quux = foo.bar.baaz.quux
        for item in ["foo", "bar", "baaz", quux] {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnCurriedFunctionWithSubscript() {
        let input = """
        let quux = foo.bar.baaz.quux
        foo(bar)(baaz)["item"].forEach {
            print($0)
        }
        """

        let output = """
        let quux = foo.bar.baaz.quux
        for item in foo(bar)(baaz)["item"] {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testHandlesForEachOnArrayLiteralInParens() {
        let input = """
        let quux = foo.bar.baaz.quux
        (["foo", "bar", "baaz", quux]).forEach {
            print($0)
        }
        """

        let output = """
        let quux = foo.bar.baaz.quux
        for item in (["foo", "bar", "baaz", quux]) {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop, exclude: [.redundantParens])
    }

    func testPreservesForEachAfterMultilineChain() {
        let input = """
        placeholderStrings
            .filter { $0.style == .fooBar }
            .map { $0.uppercased() }
            .forEach { print($0) }

        placeholderStrings
            .filter({ $0.style == .fooBar })
            .map({ $0.uppercased() })
            .forEach({ print($0) })
        """
        testFormatting(for: input, rule: .preferForLoop, exclude: [.trailingClosures])
    }

    func testPreservesChainWithClosure() {
        let input = """
        // Converting this to a for loop would result in unusual looking syntax like
        // `for string in strings.map { $0.uppercased() } { print($0) }`
        // which causes a warning to be emitted: "trailing closure in this context is
        // confusable with the body of the statement; pass as a parenthesized argument
        // to silence this warning".
        strings.map { $0.uppercased() }.forEach { print($0) }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForLoopVariableNotUsedIfClashesWithKeyword() {
        let input = """
        Foo.allCases.forEach {
            print($0)
        }
        """
        let output = """
        for item in Foo.allCases {
            print(item)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testTryNotRemovedInThrowingForEach() {
        let input = """
        try list().forEach {
            print($0)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testOptionalTryNotRemovedInThrowingForEach() {
        let input = """
        try? list().forEach {
            print($0)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testAwaitNotRemovedInAsyncForEach() {
        let input = """
        await list().forEach {
            print($0)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForEachOverDictionary() {
        let input = """
        let dict = ["a": "b"]

        dict.forEach { (header: (key: String, value: String)) in
            print(header.key)
            print(header.value)
        }
        """

        let output = """
        let dict = ["a": "b"]

        for header in dict {
            print(header.key)
            print(header.value)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testConvertsForEachWithGuardElseReturn() {
        let input = """
        strings.forEach { string in
            guard !string.isEmpty else { return }
            print(string)
        }
        """

        let output = """
        for string in strings {
            guard !string.isEmpty else { continue }
            print(string)
        }
        """

        testFormatting(for: input, output, rule: .preferForLoop, exclude: [.wrapConditionalBodies, .blankLinesAfterGuardStatements])
    }

    func testDollarPrefixedElement() {
        let input = """
        @propertyWrapper
        struct Wrapper<Value> {
            let wrappedValue: Value

            init(wrappedValue: Value) {
                self.wrappedValue = wrappedValue
            }

            init(projectedValue: Wrapper<Value>) {
                wrappedValue = projectedValue.wrappedValue
            }

            var projectedValue: Wrapper {
                self
            }
        }

        extension Wrapper: Sequence where Value: Sequence {
            func makeIterator() -> LazyMapSequence<Value, Wrapper<Value.Element>>.Iterator {
                wrappedValue.lazy
                    .map { value in
                        Wrapper<Value.Element>(wrappedValue: value)
                    }
                    .makeIterator()
            }
        }

        func run() {
            @Wrapper var sequence = [1, 2, 3]
            $sequence.forEach { $element in
                print($element)
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForEachUsedAsExpressionNotConverted() {
        let input = """
        func foo() -> Bool {
            let result = strings.forEach { string in
                print(string)
            }
            _ = !strings.forEach { string in
                print(string)
            }
            bar(strings.forEach { string in
                print(string)
            })
            return !strings.forEach { string in
                print(string)
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop, exclude: [.redundantProperty])
    }

    func testCustomForEachMethodNotConverted() {
        let input = """
        struct Origin {
            private var elements: Set<Int> = []

            func forEach(_ body: (Int) -> Void) {
                elements.forEach(body)
            }
        }

        func printAll(in origin: Origin) {
            origin.forEach {
                print($0)
            }
        }

        func printAll(in origin: [Int]) {
            origin.forEach {
                print($0)
            }
        }
        """
        let output = """
        struct Origin {
            private var elements: Set<Int> = []

            func forEach(_ body: (Int) -> Void) {
                elements.forEach(body)
            }
        }

        func printAll(in origin: Origin) {
            origin.forEach {
                print($0)
            }
        }

        func printAll(in origin: [Int]) {
            for item in origin {
                print(item)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testCustomForEachMethodOnGenericInoutParameterNotConverted() {
        let input = """
        struct Stack<Element> {
            private var elements: [Element] = []

            func forEach(do body: (Element) -> Void) {
                elements.forEach(body)
            }
        }

        func printAll(in stack: inout Stack<Int>) {
            stack.forEach {
                print($0)
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testCustomForEachMethodOnPropertyUsedInExtensionNotConverted() {
        let input = """
        final class Pool<T> {
            private var items: [T] = []

            func forEach(_ body: (T) -> Void) {
                items.forEach(body)
            }
        }

        final class DatabasePool {
            private var readerPool: Pool<Int>?
        }

        extension DatabasePool {
            func printReaders() {
                guard let readerPool else { return }

                readerPool.forEach { reader in
                    print(reader)
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForEachOnArrayConvertedWhenCustomForEachMethodExists() {
        let input = """
        struct Origin {
            func forEach(_ body: (Int) -> Void) {
                body(0)
            }
        }

        func printAll(in origins: [Origin]) {
            origins.forEach { origin in
                print(origin)
            }
        }
        """
        let output = """
        struct Origin {
            func forEach(_ body: (Int) -> Void) {
                body(0)
            }
        }

        func printAll(in origins: [Origin]) {
            for origin in origins {
                print(origin)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testCustomForEachMethodInOtherFileNotConverted() throws {
        let declarations = """
        struct Origin {
            private var elements: Set<Int> = []
        }

        extension Origin {
            func forEach(_ body: (Int) -> Void) {
                elements.forEach(body)
            }
        }
        """
        let input = """
        func printAll(in origin: Origin) {
            origin.forEach {
                print($0)
            }
        }
        """
        _ = FormatRules.all
        let fileURL = URL(fileURLWithPath: "/Project/Call.swift")
        let project = ProjectIndex(files: [
            "/Project/Origin.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.preferForLoop], to: tokenize(input), with: .default,
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), input)
    }

    func testForEachOnArrayLiteralOfImplicitlyUnwrappedOutletsNotConverted() {
        let input = """
        final class ViewController: UIViewController {
            @IBOutlet private var oneLabel: UILabel!
            @IBOutlet private weak var twoLabel: UILabel!
            @IBOutlet private var threeLabel: UILabel!

            func hideLabels() {
                [oneLabel, twoLabel, threeLabel].forEach { label in
                    label.isHidden = true
                }

                [self.oneLabel, self.twoLabel].forEach { label in
                    label.isHidden = true
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop, exclude: [.strongOutlets, .redundantSelf])
    }

    func testForEachOnArrayLiteralOfImplicitlyUnwrappedVariablesNotConverted() {
        let input = """
        var a: String! = "a"
        var b: String! = "b"

        [a, b].forEach { str in
            print(str.capitalized)
        }

        [a, "c"].reversed().forEach { str in
            print(str.capitalized)
        }

        ["key": a].forEach { key, value in
            print(key, value.capitalized)
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForEachOnArrayLiteralOfImplicitlyUnwrappedParametersNotConverted() {
        let input = """
        func show(_ first: UIView!, _ second: UIView!) {
            [first, second].forEach { view in
                view.isHidden = false
            }
        }
        """
        testFormatting(for: input, rule: .preferForLoop)
    }

    func testForEachOnArrayLiteralOfImplicitlyUnwrappedPropertiesInOtherFileNotConverted() throws {
        let declarations = """
        final class ViewController: UIViewController {
            @IBOutlet weak var oneLabel: UILabel!
            @IBOutlet weak var twoLabel: UILabel!
        }
        """
        let input = """
        extension ViewController {
            func hideLabels() {
                [oneLabel, twoLabel].forEach { label in
                    label.isHidden = true
                }
            }
        }
        """
        _ = FormatRules.all
        let fileURL = URL(fileURLWithPath: "/Project/ViewController+Labels.swift")
        let project = ProjectIndex(files: [
            "/Project/ViewController.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.preferForLoop], to: tokenize(input), with: .default,
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), input)
    }

    func testForEachOnImplicitlyUnwrappedArrayConverted() {
        let input = """
        var labels: [UILabel]!
        var a: String! = "a"
        let b: String? = "b"

        labels.forEach { label in
            label.isHidden = true
        }

        [a!, b].forEach { str in
            print(str)
        }

        [a.uppercased(), "c"].forEach { str in
            print(str)
        }

        values[a].forEach { value in
            print(value)
        }
        """
        let output = """
        var labels: [UILabel]!
        var a: String! = "a"
        let b: String? = "b"

        for label in labels {
            label.isHidden = true
        }

        for str in [a!, b] {
            print(str)
        }

        for str in [a.uppercased(), "c"] {
            print(str)
        }

        for value in values[a] {
            print(value)
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }

    func testForEachOnArrayLiteralWithShadowedImplicitlyUnwrappedNameConverted() {
        let input = """
        var label: UILabel!

        func hide(label: UILabel, other: UILabel) {
            [label, other].forEach { view in
                view.isHidden = true
            }
        }
        """
        let output = """
        var label: UILabel!

        func hide(label: UILabel, other: UILabel) {
            for view in [label, other] {
                view.isHidden = true
            }
        }
        """
        testFormatting(for: input, output, rule: .preferForLoop)
    }
}
