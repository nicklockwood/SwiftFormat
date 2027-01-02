//
//  ExplicitSelfCaptureTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 2026-12-15.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class ExplicitSelfCaptureTests: XCTestCase {
    private let alwaysCapture = FormatOptions(explicitSelfCapture: .always)

    func testAddsCaptureToClosuresWithAndWithoutParameters() {
        let input = """
        run { self.refresh() }
        run { self.refresh($0) }
        run { value in self.refresh(value) }
        run { @MainActor @Sendable (value: Int) in self.refresh(value) }
        """
        let output = """
        run { [self] in self.refresh() }
        run { [self] in self.refresh($0) }
        run { [self] value in self.refresh(value) }
        run { @MainActor @Sendable [self] (value: Int) in self.refresh(value) }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testAddsCaptureToExistingList() {
        let input = """
        run { [/* preserve */ value = getValue()] in
            self.refresh(value)
        }

        run { [] in self.refresh() }
        """
        let output = """
        run { [self, /* preserve */ value = getValue()] in
            self.refresh(value)
        }

        run { [self] in self.refresh() }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testPreservesExistingSelfCaptures() {
        let input = """
        run { [self] in self.refresh() }
        run { [self = self] in self.refresh() }
        run { [weak self] in self?.refresh() }
        run { [unowned(unsafe) self] in self.refresh() }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testDefaultFormattingCountsReferencesInEachClosure() throws {
        let input = """
        run {
            self.refresh()
            run {
                if isReady {
                    self.refresh()
                }
                use(self)
            }
        }
        """
        let output = """
        run {
            self.refresh()
            run { [self] in
                if isReady {
                    self.refresh()
                }
                use(self)
            }
        }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture)
        XCTAssertEqual(try format(input).output, output + "\n")
    }

    func testIgnoresMetatypesAndKeyPathsAndCountsInterpolations() {
        let input = #"""
        run { use(Int.self, \Int.self) }
        run { print("\(self.value)") }
        """#
        let output = #"""
        run { use(Int.self, \Int.self) }
        run { [self] in print("\(self.value)") }
        """#
        testFormatting(for: input, output, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testPreservesNestedUsesOfWeakAndUnownedSelf() {
        let input = """
        run { [weak self] in
            run { self?.refresh() }
        }

        run { [unowned self] in
            run { self.refresh() }
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testPreservesMutableValueTypeSelf() {
        let input = """
        struct Counter: ~Copyable {
            var count: Int

            mutating func increment() {
                run { self.count += 1 }
            }

            consuming func decrement() {
                run { self.count -= 1 }
            }

            lazy var next: Int = {
                self.count += 1
                return self.count
            }()
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testPreservesShadowingSelf() {
        let input = """
        func example() {
            var `self` = 0
            run { use(self) }
            self += 1
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testDoesNotCaptureSelfBoundInsideTheClosure() {
        let input = """
        run {
            guard let self = optionalValue else { return }

            use(self)
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testPreservesMutableSelfBindingInEnclosingScope() {
        let input = """
        class Example {
            func update(_ value: Int?) {
                guard var self = value else { return }

                run { self += 1 }
            }

            func refresh() {
                run { self.update(0) }
            }
        }
        """
        let output = """
        class Example {
            func update(_ value: Int?) {
                guard var self = value else { return }

                run { self += 1 }
            }

            func refresh() {
                run { [self] in self.update(0) }
            }
        }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture, options: alwaysCapture)
    }

    func testIgnoresAccessorsWithAttributesAndModifiers() {
        let input = """
        struct Example {
            var total: Int {
                @inlinable get { self.first + self.second }
                @inlinable set { self.first = newValue - self.second }
            }

            var values: [Int] {
                mutating get { self.load(self.first) }
                nonmutating set { self.store(newValue, self.first) }
                @inline(__always) // comment
                _modify {
                    defer { self.update(self.first) }
                    yield &self.storage
                }
            }

            var loaded: Int {
                @inlinable get async { await self.load(self.first) }
            }

            subscript(index: Int) -> Int {
                @inlinable get { self.values[self.first + index] }
                @inlinable set(value) { self.values[self.first + index] = value }
            }
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture)
    }

    func testCapturesSelfInClosureInsideAccessorWithAttribute() {
        let input = """
        struct Example {
            var total: Int {
                @inlinable get { run { self.first + self.second } }
                @inlinable set { run { self.first = newValue; self.second = 0 } }
            }

            var count: Int {
                mutating get { run { self.first += 1; self.second += 1 } }
            }
        }
        """
        let output = """
        struct Example {
            var total: Int {
                @inlinable get { run { [self] in self.first + self.second } }
                @inlinable set { run { self.first = newValue; self.second = 0 } }
            }

            var count: Int {
                mutating get { run { self.first += 1; self.second += 1 } }
            }
        }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture)
    }

    func testDoesNotCaptureMutableSelfInThrowingMember() {
        let input = """
        struct Example {
            init(values: [Int]) throws {
                values.forEach { self.total += $0; self.count += 1 }
            }

            mutating func update(_ values: [Int]) throws -> Int {
                values.forEach { self.total += $0; self.count += 1 }
                return values.count
            }

            mutating func update(_ body: () throws -> Void) rethrows {
                try body()
                values.forEach { self.total += $0; self.count += 1 }
            }
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture)
    }

    func testDoesNotCaptureNoncopyableSelf() {
        let input = """
        struct Handle: ~Copyable {
            func use() {
                run { self.log(self.id) }
            }
        }

        extension Handle {
            func reuse() {
                run { self.log(self.id) }
            }
        }

        extension Resource where Self: ~Copyable {
            func use() {
                run { self.log(self.id) }
            }
        }

        struct Token: ~Swift.Copyable {
            func use() {
                run { self.log(self.id) }
            }
        }

        typealias File = Handle

        extension File {
            func close() {
                run { self.log(self.id) }
            }
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture)
    }

    func testDoesNotCaptureNoncopyableSelfDeclaredInAnotherFile() throws {
        _ = FormatRules.all
        let input = """
        extension Handle {
            func use() {
                run { self.log(self.id) }
            }
        }

        extension Token {
            func use() {
                run { self.log(self.id) }
            }
        }

        extension File {
            func use() {
                run { self.log(self.id) }
            }
        }

        extension Store.Entry {
            func use() {
                run { self.log(self.id) }
            }
        }
        """
        let declarations = """
        struct Handle: ~Copyable {}
        struct Token: ~Swift.Copyable {}
        typealias File = Handle

        public extension Store {
            struct Entry: ~Copyable {}
        }
        """
        let declarationsURL = URL(fileURLWithPath: "/Project/Sources/App/Declarations.swift")
        let inputURL = URL(fileURLWithPath: "/Project/Sources/App/Input.swift")
        let projectIndex = ProjectIndex(files: [
            declarationsURL.path: makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            inputURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.explicitSelfCapture],
            to: tokenize(input),
            with: .default,
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: inputURL, projectIndex: projectIndex)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), input)
    }

    func testCapturesSelfInClassWithNoncopyableGenericParameter() {
        let input = """
        final class Box<Value: ~Copyable> {
            func use() {
                run { self.log(self.id) }
            }
        }
        """
        let output = """
        final class Box<Value: ~Copyable> {
            func use() {
                run { [self] in self.log(self.id) }
            }
        }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture)
    }

    func testCapturesSelfInExtensionOfClassWithNoncopyableGenericParameter() {
        let input = """
        final class Box<Value: ~Copyable> {}

        extension Box where Value: ~Copyable {
            func use() {
                run { self.log(self.id) }
            }
        }
        """
        let output = """
        final class Box<Value: ~Copyable> {}

        extension Box where Value: ~Copyable {
            func use() {
                run { [self] in self.log(self.id) }
            }
        }
        """
        testFormatting(for: input, output, rule: .explicitSelfCapture)
    }

    func testDoesNotInsertBeforeSwift53() {
        let input = """
        run { self.refresh() }
        """
        testFormatting(for: input, rule: .explicitSelfCapture,
                       options: FormatOptions(explicitSelfCapture: .always, swiftVersion: "5.2"))
    }

    func testRedundantSelfCanRemoveQualifiedReferencesAfterCapture() {
        let input = """
        class Example {
            let value = 1

            func update() {
                run { print(self.value, self.value) }
            }
        }
        """
        let output = """
        class Example {
            let value = 1

            func update() {
                run { [self] in print(value, value) }
            }
        }
        """
        testFormatting(for: input, [output], rules: [.explicitSelfCapture, .redundantSelf],
                       options: FormatOptions(swiftVersion: "5.3"))
    }

    func testDoesNotCaptureSelfInStatementWithConsume() {
        let input = """
        class Example {
            func update(_ value: consuming Value) {
                switch consume value {
                case .foo:
                    self.foo()
                    self.bar()

                case .bar:
                    break
                }
            }
        }
        """
        testFormatting(for: input, rule: .explicitSelfCapture, exclude: [.noExplicitOwnership])
    }
}
