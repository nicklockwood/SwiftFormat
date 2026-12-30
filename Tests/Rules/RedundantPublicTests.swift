//
//  RedundantPublicTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 5/30/2025.
//  Copyright © 2025 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantPublicTests: XCTestCase {
    func testRemovesPublicFromPropertyInInternalStruct() {
        let input = """
        struct Foo {
            public let bar: Bar
        }
        """
        let output = """
        struct Foo {
            let bar: Bar
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testRemovesPublicFromMethodInInternalClass() {
        let input = """
        class Example {
            public func doSomething() {}
        }
        """
        let output = """
        class Example {
            func doSomething() {}
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testDoesNotRemovePublicFromMethodInInternalClassWithSPI() {
        let input = """
        class Example {
            @_spi(Example)
            public func doSomething() {}
        }
        """
        testFormatting(for: input, rules: [.redundantPublic])
    }

    func testRemovesPublicFromMultipleDeclarationsInInternalType() {
        let input = """
        struct Container {
            public let value: Int
            public var name: String
            public func calculate() -> Int { 42 }
            public init(value: Int, name: String) {
                self.value = value
                self.name = name
            }
        }
        """
        let output = """
        struct Container {
            let value: Int
            var name: String
            func calculate() -> Int { 42 }
            init(value: Int, name: String) {
                self.value = value
                self.name = name
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.redundantMemberwiseInit, .wrapFunctionBodies])
    }

    func testDoesNotRemovePublicFromPublicType() {
        let input = """
        public struct PublicStruct {
            public let value: String
            public func getValue() -> String { value }
        }
        """
        testFormatting(for: input, rules: [.redundantPublic], exclude: [.wrapFunctionBodies])
    }

    func testRemovesPublicFromExplicitlyInternalType() {
        let input = """
        internal struct InternalStruct {
            public var count: Int
            public func increment() { count += 1 }
        }
        """
        let output = """
        internal struct InternalStruct {
            var count: Int
            func increment() { count += 1 }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.redundantInternal, .wrapFunctionBodies])
    }

    func testRemovesPublicFromPrivateType() {
        let input = """
        private struct PrivateStruct {
            public let value: String
        }
        """
        let output = """
        private struct PrivateStruct {
            let value: String
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testRemovesPublicFromFileprivateType() {
        let input = """
        fileprivate class Helper {
            public func help() {}
        }
        """
        let output = """
        fileprivate class Helper {
            func help() {}
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.redundantFileprivate])
    }

    func testRemovesPublicFromNestedTypeInInternalParent() {
        let input = """
        struct Outer {
            struct Inner {
                public var value: Int
            }
        }
        """
        let output = """
        struct Outer {
            struct Inner {
                var value: Int
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.enumNamespaces])
    }

    func testPreservesPublicInExtension() {
        let input = """
        extension Array {
            public var isNotEmpty: Bool { !isEmpty }
        }
        """
        testFormatting(for: input, rules: [.redundantPublic], exclude: [.wrapPropertyBodies])
    }

    func testPreservesPublicInTypeInPublicExtension() {
        let input = """
        public extension Foo {
            struct Bar {
                public var baaz: Baaz
            }
        }
        """
        testFormatting(for: input, rules: [.redundantPublic])
    }

    func testRemovesPublicInExtensionOfInternalTypeInSameFile() {
        let input = """
        struct InternalType {}

        extension InternalType {
            public func foo() {}
            public func bar() {}

            #if DEBUG
                public func baaz() {}
            #endif
        }
        """

        let output = """
        struct InternalType {}

        extension InternalType {
            func foo() {}
            func bar() {}

            #if DEBUG
                func baaz() {}
            #endif
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testRemovesPublicInExtensionOfNestedInternalType() {
        let input = """
        enum OuterType {
            public struct InnerType {
                let num: Int
            }
        }

        extension OuterType.InnerType {
            public func calculate() -> Int { num * 2 }
        }
        """

        let output = """
        enum OuterType {
            struct InnerType {
                let num: Int
            }
        }

        extension OuterType.InnerType {
            func calculate() -> Int { num * 2 }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.wrapFunctionBodies])
    }

    func testRemovesPublicInTypeInExtension() {
        let input = """
        extension Foo {
            struct Bar {
                public var baaz: Int
            }
        }
        """

        let output = """
        extension Foo {
            struct Bar {
                var baaz: Int
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testRemovesPublicFromEnumCasesInInternalEnum() {
        let input = """
        enum State {
            public static let initialValue = 0
            case idle
            case loading
        }
        """
        let output = """
        enum State {
            static let initialValue = 0
            case idle
            case loading
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testHandlesConditionalCompilation() {
        let input = """
        struct Container {
            #if DEBUG
            public let debugValue: String
            #else
            public let releaseValue: String
            #endif
        }
        """
        let output = """
        struct Container {
            #if DEBUG
            let debugValue: String
            #else
            let releaseValue: String
            #endif
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic], exclude: [.indent])
    }

    func testPreservesInternalModifierWhenRemovingPublic() {
        let input = """
        struct Foo {
            public internal(set) var value: Int
        }
        """
        let output = """
        struct Foo {
            internal(set) var value: Int
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testPreservesPublicInConditionalCompilationInsideExtension() {
        let input = """
        extension Foo {
            #if DEBUG
                public var publicProperty: Int { 10 }

            #if OTHER_CONDITION
                public var otherPublicProperty: Int { 10 }
            #endif
            #endif
        }
        """
        testFormatting(for: input, rules: [.redundantPublic], exclude: [.indent, .wrapPropertyBodies])
    }

    func testPreservesPublicInNestedTypeInsidePublicExtension() {
        let input = """
        public extension Foo {
            struct Bar {
                private var foo: Int
                private let bar: Int

                public var foobar: (Int, Int) {
                    (foo, bar)
                }

                public init(foo: Int, bar: Int) {
                    self.foo = foo
                    self.bar = bar
                }
            }
        }
        """
        testFormatting(for: input, rules: [.redundantPublic])
    }

    func testPreservesPublicInProtocolExtension() {
        // A method in an extension of an internal protocol may actually be publicly accessible
        // via some public type that implements the protocol.
        let input = """
        protocol Foo {}

        extension Foo {
            public func bar() {}
        }
        """
        testFormatting(for: input, rules: [.redundantPublic])
    }

    func testTreatsTypeInPublicExtensionAsPublic() {
        let input = """
        public enum Foo {}

        public extension Foo {
            enum Bar {}
        }

        extension Foo {
            enum Baaz {}
        }

        extension Foo.Bar: CustomStringConvertible {
            public var description: String {
                ""
            }
        }

        extension Foo.Baaz: CustomStringConvertible {
            public var description: String {
                ""
            }
        }
        """

        let output = """
        public enum Foo {}

        public extension Foo {
            enum Bar {}
        }

        extension Foo {
            enum Baaz {}
        }

        extension Foo.Bar: CustomStringConvertible {
            public var description: String {
                ""
            }
        }

        extension Foo.Baaz: CustomStringConvertible {
            var description: String {
                ""
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantPublic)
    }

    func testTreatsTypeInPackageExtensionAsPackage() {
        let input = """
        package enum Foo {}

        package extension Foo {
            enum Bar {}
        }

        extension Foo.Bar: CustomStringConvertible {
            public var description: String {
                ""
            }
        }
        """
        testFormatting(for: input, rule: .redundantPublic)
    }

    func testPreservesPublicInNestedTypeInsidePackageExtension() {
        let input = """
        package extension Foo {
            struct Bar {
                public var baaz: Baaz
            }
        }
        """
        testFormatting(for: input, rule: .redundantPublic)
    }

    func testRemovesPublicFromComplexPrivateStruct() {
        let input = """
        private struct Example {
            public var value: Int
            public func test() {}
        }
        """
        let output = """
        private struct Example {
            var value: Int
            func test() {}
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testPreservesPublicInUsableFromInlineType() {
        let input = """
        @usableFromInline
        struct IssueContext: Sendable {
            @TaskLocal public static var current: Self?
            @usableFromInline let line: UInt
        }
        """
        testFormatting(for: input, rules: [.redundantPublic])
    }

    func testPreservesPublicInExtensionOfUsableFromInlineType() {
        let input = """
        extension HTTPField {
            @usableFromInline
            struct Value: Sendable {}
        }

        extension HTTPField.Value: Codable {
            public func encode(to encoder: Encoder) throws {}
            public init(from decoder: Decoder) throws {}
        }
        """
        testFormatting(for: input, rules: [.redundantPublic], exclude: [.unusedArguments])
    }

    func testRemovesPublicFromInternalTypeNestedInUsableFromInlineType() {
        let input = """
        @usableFromInline
        struct Foo {
            struct Bar {
                public var baaz: Int
            }
        }
        """
        let output = """
        @usableFromInline
        struct Foo {
            struct Bar {
                var baaz: Int
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantPublic])
    }

    func testPreservesPublicInExtensionOfUsableFromInlineTypeInOtherFile() throws {
        let input = """
        extension Value: Codable {
            public func encode(to encoder: Encoder) throws {}
        }
        """
        let otherFile = """
        @usableFromInline
        struct Value {}
        """
        try testProjectFormatting(for: input, otherFile: otherFile)
    }

    func testPreservesPublicInExtensionOfTypeInPublicExtensionInOtherFile() throws {
        let input = """
        extension Foo.Bar {
            public func baaz() {}
        }
        """
        let otherFile = """
        public extension Foo {
            struct Bar {}
        }
        """
        try testProjectFormatting(for: input, otherFile: otherFile)
    }

    func testPreservesPublicInExtensionOfInternalProtocolInOtherFile() throws {
        let input = """
        extension Foo {
            public func bar() {}
        }
        """
        let otherFile = """
        protocol Foo {}
        """
        try testProjectFormatting(for: input, otherFile: otherFile)
    }

    private func testProjectFormatting(for input: String, otherFile: String) throws {
        _ = FormatRules.all
        let inputURL = URL(fileURLWithPath: "/Project/Sources/App/Input.swift")
        let otherURL = URL(fileURLWithPath: "/Project/Sources/App/Other.swift")
        let projectIndex = ProjectIndex(files: [
            inputURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            otherURL.path: makeSourceFileIndex(from: otherFile, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.redundantPublic],
            to: tokenize(input),
            with: .default,
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: inputURL, projectIndex: projectIndex)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), input)
    }
}
