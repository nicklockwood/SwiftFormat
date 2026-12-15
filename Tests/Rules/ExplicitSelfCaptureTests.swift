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
}
