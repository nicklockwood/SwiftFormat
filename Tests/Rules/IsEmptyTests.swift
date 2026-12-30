//
//  IsEmptyTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 12/15/18.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class IsEmptyTests: XCTestCase {
    // count == 0

    func testCountEqualsZero() {
        let input = """
        if foo.count == 0 {}
        """
        let output = """
        if foo.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testFunctionCountEqualsZero() {
        let input = """
        if foo().count == 0 {}
        """
        let output = """
        if foo().isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testExpressionCountEqualsZero() {
        let input = """
        if foo || bar.count == 0 {}
        """
        let output = """
        if foo || bar.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCompoundIfCountEqualsZero() {
        let input = """
        if foo, bar.count == 0 {}
        """
        let output = """
        if foo, bar.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testOptionalCountEqualsZero() {
        let input = """
        if foo?.count == 0 {}
        """
        let output = """
        if foo?.isEmpty == true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testOptionalChainCountEqualsZero() {
        let input = """
        if foo?.bar.count == 0 {}
        """
        let output = """
        if foo?.bar.isEmpty == true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCompoundIfOptionalCountEqualsZero() {
        let input = """
        if foo, bar?.count == 0 {}
        """
        let output = """
        if foo, bar?.isEmpty == true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testTernaryCountEqualsZero() {
        let input = """
        foo ? bar.count == 0 : baz.count == 0
        """
        let output = """
        foo ? bar.isEmpty : baz.isEmpty
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    // count != 0

    func testCountNotEqualToZero() {
        let input = """
        if foo.count != 0 {}
        """
        let output = """
        if !foo.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testFunctionCountNotEqualToZero() {
        let input = """
        if foo().count != 0 {}
        """
        let output = """
        if !foo().isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testExpressionCountNotEqualToZero() {
        let input = """
        if foo || bar.count != 0 {}
        """
        let output = """
        if foo || !bar.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCompoundIfCountNotEqualToZero() {
        let input = """
        if foo, bar.count != 0 {}
        """
        let output = """
        if foo, !bar.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    // count > 0

    func testCountGreaterThanZero() {
        let input = """
        if foo.count > 0 {}
        """
        let output = """
        if !foo.isEmpty {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountExpressionGreaterThanZero() {
        let input = """
        if a.count - b.count > 0 {}
        """
        testFormatting(for: input, rule: .isEmpty)
    }

    // optional count

    func testOptionalCountNotEqualToZero() {
        let input = """
        if foo?.count != 0 {}
        """ // nil evaluates to true
        let output = """
        if foo?.isEmpty != true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testOptionalChainCountNotEqualToZero() {
        let input = """
        if foo?.bar.count != 0 {}
        """ // nil evaluates to true
        let output = """
        if foo?.bar.isEmpty != true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCompoundIfOptionalCountNotEqualToZero() {
        let input = """
        if foo, bar?.count != 0 {}
        """
        let output = """
        if foo, bar?.isEmpty != true {}
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    // edge cases

    func testTernaryCountNotEqualToZero() {
        let input = """
        foo ? bar.count != 0 : baz.count != 0
        """
        let output = """
        foo ? !bar.isEmpty : !baz.isEmpty
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountEqualsZeroAfterOptionalOnPreviousLine() {
        let input = """
        _ = foo?.bar
        bar.count == 0 ? baz() : quux()
        """
        let output = """
        _ = foo?.bar
        bar.isEmpty ? baz() : quux()
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountEqualsZeroAfterOptionalCallOnPreviousLine() {
        let input = """
        foo?.bar()
        bar.count == 0 ? baz() : quux()
        """
        let output = """
        foo?.bar()
        bar.isEmpty ? baz() : quux()
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountEqualsZeroAfterTrailingCommentOnPreviousLine() {
        let input = """
        foo?.bar() // foobar
        bar.count == 0 ? baz() : quux()
        """
        let output = """
        foo?.bar() // foobar
        bar.isEmpty ? baz() : quux()
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountGreaterThanZeroAfterOpenParen() {
        let input = """
        foo(bar.count > 0)
        """
        let output = """
        foo(!bar.isEmpty)
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testCountGreaterThanZeroAfterArgumentLabel() {
        let input = """
        foo(bar: baz.count > 0)
        """
        let output = """
        foo(bar: !baz.isEmpty)
        """
        testFormatting(for: input, output, rule: .isEmpty)
    }

    func testSelfCountPreservedInIsEmptyImplementation() {
        let input = """
        extension Stack {
            var isEmpty: Bool {
                self.count == 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testOtherCountsReplacedInTypeImplementingIsEmpty() {
        let input = """
        extension Stack {
            var isEmpty: Bool {
                self.items.count == 0
            }

            var hasItems: Bool {
                self.count > 0
            }
        }
        """
        let output = """
        extension Stack {
            var isEmpty: Bool {
                self.items.isEmpty
            }

            var hasItems: Bool {
                !self.isEmpty
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInTypeWithoutIsEmpty() {
        let input = """
        struct CounterView: View {
            @State private var count = 0

            var body: some View {
                Button("Reset", action: self.reset)
                    .disabled(self.count == 0)
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testMemberCountReplacedInTypeWithoutIsEmpty() {
        let input = """
        struct Counter {
            var count = 0
            var items: [String] = []

            var hasItems: Bool {
                self.count != 0 || self.items.count != 0
            }
        }
        """
        let output = """
        struct Counter {
            var count = 0
            var items: [String] = []

            var hasItems: Bool {
                self.count != 0 || !self.items.isEmpty
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInTypeInheritingCountWithoutIsEmpty() {
        let input = """
        protocol Countable {
            var count: Int { get }
        }

        extension Countable {
            var hasStarted: Bool {
                self.count > 0
            }
        }

        struct Counter: Countable {
            let count: Int

            var isReset: Bool {
                self.count == 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountReplacedInCollection() {
        let input = """
        struct Stack {
            var count: Int {
                self.items.count
            }

            var hasItems: Bool {
                self.count > 0
            }
        }

        extension Stack: RandomAccessCollection {}
        """
        let output = """
        struct Stack {
            var count: Int {
                self.items.count
            }

            var hasItems: Bool {
                !self.isEmpty
            }
        }

        extension Stack: RandomAccessCollection {}
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountReplacedInTypeInheritingIsEmpty() {
        let input = """
        extension Container {
            var isEmpty: Bool {
                self.count == 0
            }
        }

        struct Stack: Container {
            let count: Int

            var hasItems: Bool {
                self.count > 0
            }
        }
        """
        let output = """
        extension Container {
            var isEmpty: Bool {
                self.count == 0
            }
        }

        struct Stack: Container {
            let count: Int

            var hasItems: Bool {
                !self.isEmpty
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedWhenOtherTypeWithSameNameHasIsEmpty() {
        let input = """
        enum Clicks {
            struct Counter {
                var count = 0

                var hasStarted: Bool {
                    self.count > 0
                }
            }
        }

        enum Words {
            struct Counter: Collection {
                var count = 0

                var hasStarted: Bool {
                    self.count > 0
                }
            }
        }
        """
        let output = """
        enum Clicks {
            struct Counter {
                var count = 0

                var hasStarted: Bool {
                    self.count > 0
                }
            }
        }

        enum Words {
            struct Counter: Collection {
                var count = 0

                var hasStarted: Bool {
                    !self.isEmpty
                }
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testStaticSelfCountReplacedInTypeWithStaticIsEmpty() {
        let input = """
        struct Counter {
            static var count = 0
            static var isEmpty = true
            let count: Int

            static func hasCounters() -> Bool {
                self.count > 0
            }

            func hasStarted() -> Bool {
                self.count > 0
            }
        }
        """
        let output = """
        struct Counter {
            static var count = 0
            static var isEmpty = true
            let count: Int

            static func hasCounters() -> Bool {
                !self.isEmpty
            }

            func hasStarted() -> Bool {
                self.count > 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInExtensionOfGenericTypeWithoutIsEmpty() {
        let input = """
        struct Counter<Value> {
            var count = 0
        }

        extension Counter<Int> {
            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInExtensionOfGenericTypeWithClosureArgument() {
        let input = """
        struct Counter<Value> {
            var count = 0
        }

        extension Counter<() -> Void> {
            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedWhenSuperclassHasPrivateIsEmpty() {
        let input = """
        class Root {
            private var isEmpty: Bool {
                true
            }
        }

        class Counter: Root {
            let count = 0

            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInNestedTypeInheritingPrivateCount() {
        let input = """
        class Root {
            private var count = 0

            class Counter: Root {
                var hasStarted: Bool {
                    self.count > 0
                }
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInGenericExtensionWhenOtherTypeWithSameNameHasIsEmpty() {
        let input = """
        enum Clicks {
            struct Counter<Value> {
                var count = 0
            }
        }

        enum Words {
            struct Counter: Collection {}
        }

        extension Clicks.Counter<Int> {
            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, rule: .isEmpty, options: options)
    }

    func testSelfCountReplacedInTypeWithPrivateIsEmpty() {
        let input = """
        class Root {
            fileprivate var isEmpty: Bool {
                true
            }
        }

        class Counter: Root {
            let count = 0

            var hasStarted: Bool {
                self.count > 0
            }
        }

        struct Stack {
            let count = 0
            private var isEmpty: Bool {
                true
            }

            var hasItems: Bool {
                self.count > 0
            }
        }
        """
        let output = """
        class Root {
            fileprivate var isEmpty: Bool {
                true
            }
        }

        class Counter: Root {
            let count = 0

            var hasStarted: Bool {
                !self.isEmpty
            }
        }

        struct Stack {
            let count = 0
            private var isEmpty: Bool {
                true
            }

            var hasItems: Bool {
                !self.isEmpty
            }
        }
        """
        let options = FormatOptions(explicitSelf: .insert)
        testFormatting(for: input, output, rule: .isEmpty, options: options)
    }

    func testSelfCountPreservedInExtensionOfTypeInOtherFileWithoutIsEmpty() throws {
        let input = """
        extension Counter {
            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        XCTAssertEqual(try applyIsEmpty(to: input, otherFiles: [
            ("struct Counter { var count = 0 }", modules: ["App"]),
        ]), input)
    }

    func testSelfCountPreservedWhenSuperclassInOtherFileHasInaccessibleIsEmpty() throws {
        let input = """
        class Counter: Root {
            let count = 0

            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        for root in [
            "class Root { private var isEmpty: Bool { true } }",
            "class Root { fileprivate var isEmpty: Bool { true } }",
            "class Root {}\nprivate extension Root { var isEmpty: Bool { true } }",
        ] {
            XCTAssertEqual(try applyIsEmpty(to: input, otherFiles: [(root, modules: ["App"])]), input)
        }
        XCTAssertEqual(
            try applyIsEmpty(to: input, otherFiles: [("class Root { var isEmpty: Bool { true } }", modules: ["App"])]),
            input.replacingOccurrences(of: "self.count > 0", with: "!self.isEmpty")
        )
    }

    func testSelfCountPreservedInFileOfTwoModulesWhenOneHasNoIsEmpty() throws {
        let input = """
        extension Counter {
            var hasStarted: Bool {
                self.count > 0
            }
        }
        """
        XCTAssertEqual(try applyIsEmpty(to: input, modules: ["App", "Widget"], otherFiles: [
            ("struct Counter { var count = 0 }", modules: ["App"]),
            ("struct Counter { var count = 0; var isEmpty = true }", modules: ["Widget"]),
        ]), input)
    }

    /// Applies the rule to a file in a project with other files
    private func applyIsEmpty(
        to input: String,
        modules: Set<String> = ["App"],
        otherFiles: [(String, modules: Set<String>)]
    ) throws -> String {
        _ = FormatRules.all
        let fileURL = URL(fileURLWithPath: "/Project/Sources/Input.swift")
        var files = [fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: modules)]
        for (index, file) in otherFiles.enumerated() {
            files["/Project/Sources/Other\(index).swift"] = makeSourceFileIndex(
                from: file.0, moduleIdentifiers: file.modules
            )
        }
        let result = try applyRules(
            [.isEmpty],
            to: tokenize(input),
            with: .default,
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: ProjectIndex(files: files))
        )
        return sourceCode(for: result.tokens)
    }
}
