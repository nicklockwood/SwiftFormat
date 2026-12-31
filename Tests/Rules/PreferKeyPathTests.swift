//
//  PreferKeyPathTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 7/29/20.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class PreferKeyPathTests: XCTestCase {
    func testMapPropertyToKeyPath() {
        let input = """
        let foo = bar.map { $0.foo }
        """
        let output = """
        let foo = bar.map(\\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options)
    }

    func testCompactMapPropertyToKeyPath() {
        let input = """
        struct Item {
            let foo: Int?
        }

        let bar: [Item] = []
        let foo = bar.compactMap { $0.foo }
        """
        let output = """
        struct Item {
            let foo: Int?
        }

        let bar: [Item] = []
        let foo = bar.compactMap(\\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options)
    }

    func testFlatMapPropertyToKeyPath() {
        let input = """
        struct Item {
            let foo: Int?
        }

        let bar: [Item] = []
        let foo = bar.flatMap { $0.foo }
        """
        let output = """
        struct Item {
            let foo: Int?
        }

        let bar: [Item] = []
        let foo = bar.flatMap(\\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options)
    }

    func testMapNestedPropertyWithSpacesToKeyPath() {
        let input = """
        let foo = bar.map { $0 . foo . bar }
        """
        let output = """
        let foo = bar.map(\\ . foo . bar)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options, exclude: [.spaceAroundOperators])
    }

    func testMultilineMapPropertyToKeyPath() {
        let input = """
        let foo = bar.map {
            $0.foo
        }
        """
        let output = """
        let foo = bar.map(\\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options)
    }

    func testParenthesizedMapPropertyToKeyPath() {
        let input = """
        let foo = bar.map({ $0.foo })
        """
        let output = """
        let foo = bar.map(\\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath,
                       options: options)
    }

    func testNoMapSelfToKeyPath() {
        let input = """
        let foo = bar.map { $0 }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNoMapPropertyToKeyPathForSwiftLessThan5_2() {
        let input = """
        let foo = bar.map { $0.foo }
        """
        let options = FormatOptions(swiftVersion: "5.1")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNoMapPropertyToKeyPathForFunctionCalls() {
        let input = """
        let foo = bar.map { $0.foo() }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNoMapPropertyToKeyPathForCompoundExpressions() {
        let input = """
        let foo = bar.map { $0.foo || baz }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNoMapPropertyToKeyPathForOptionalChaining() {
        let input = """
        let foo = bar.map { $0?.foo }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNoMapPropertyToKeyPathForTrailingContains() {
        let input = """
        let foo = bar.contains { $0.foo }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testMapPropertyToKeyPathForContainsWhere() {
        let input = """
        let foo = bar.contains(where: { $0.foo })
        """
        let output = """
        let foo = bar.contains(where: \\.foo)
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, output, rule: .preferKeyPath, options: options)
    }

    func testMultipleTrailingClosuresNotConvertedToKeyPath() {
        let input = """
        foo.map { $0.bar } reverse: { $0.bar }
        """
        let options = FormatOptions(swiftVersion: "5.2")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testSelfNotConvertedToKeyPathBeforeSwift6() {
        // https://bugs.swift.org/browse/SR-12897
        let input = """
        let foo = bar.compactMap { $0 }
        """
        let options = FormatOptions(swiftVersion: "5.10")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testSelfConvertedToKeyPath() {
        let input = """
        let bar: [Int?] = []
        let foo = bar.compactMap { $0 }
        """
        let output = """
        let bar: [Int?] = []
        let foo = bar.compactMap(\\.self)
        """
        let options = FormatOptions(swiftVersion: "6")
        testFormatting(for: input, output, rule: .preferKeyPath, options: options)
    }

    func testSelfNotConvertedToKeyPathOnArrayLiteral() {
        // https://github.com/nicklockwood/SwiftFormat/issues/2971
        // The element type is only inferred through the closure, so `\.self` doesn't compile
        let input = """
        let a: [P.Type] = [
            A.self,
            {
                if flag {
                    A.self
                } else {
                    nil
                }
            }(),
        ]
        .compactMap { $0 }
        """
        let options = FormatOptions(swiftVersion: "6")
        testFormatting(for: input, rule: .preferKeyPath, options: options)
    }

    func testNonOptionalAndUnknownPropertiesKeepClosures() {
        let input = """
        struct Item {
            let foo: Int
        }

        let items: [Item] = []
        let a = items.compactMap { $0.foo }
        let b = items.flatMap { $0.foo }
        let c = unknown.compactMap { $0.foo }
        let d = unknown.flatMap { $0.foo }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testFlatMapCollectionProperty() {
        let input = """
        struct Item {
            let values: [Int]
        }

        let items: [Item] = []
        let a = items.flatMap { $0.values }
        let b = items.compactMap { $0.values }
        let item: Item? = nil
        let c = item.flatMap { $0.values }
        """
        let output = """
        struct Item {
            let values: [Int]
        }

        let items: [Item] = []
        let a = items.flatMap(\\.values)
        let b = items.compactMap { $0.values }
        let item: Item? = nil
        let c = item.flatMap { $0.values }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testNestedOptionalPropertyFromProjectIndex() throws {
        let declarations = """
        struct Item {
            let detail: Detail
        }
        struct Detail {
            let value: Int?
        }
        """
        let input = """
        let items: [Item] = []
        let a = items.compactMap { $0.detail.value }
        let b = items.compactMap({ $0.detail.value })
        """
        let output = """
        let items: [Item] = []
        let a = items.compactMap(\\.detail.value)
        let b = items.compactMap(\\.detail.value)
        """
        _ = FormatRules.all
        let fileURL = URL(fileURLWithPath: "/Project/Call.swift")
        let project = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.preferKeyPath], to: tokenize(input), with: FormatOptions(swiftVersion: "5.2"),
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testRunsAfterRedundantCompactMap() {
        _ = FormatRules.all
        XCTAssertLessThan(
            FormatRule.redundantCompactMap.index,
            FormatRule.preferKeyPath.index
        )
    }

    func testAmbiguousAndGenericPropertyTypesKeepClosures() {
        let input = """
        struct Item<T> {
            let value: T
        }

        func values<T>(items: [Item<T>]) {
            let result = items.compactMap { $0.value }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testPropertyTypeChangesInvalidateIndex() {
        let input = """
        struct Item { let value: Int? }
        """
        let output = """
        struct Item { let value: Int }
        """
        let first = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let second = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: output, moduleIdentifiers: ["App"]),
        ])
        XCTAssertNotEqual(first.fingerprint(for: [.declarations]), second.fingerprint(for: [.declarations]))
    }

    func testTypedFunctionArgument() {
        let input = """
        struct Item {
            var value: Int? {
                nil
            }
        }

        func values(items: [Item]) -> [Int] {
            items.compactMap { $0.value }
        }
        """
        let output = """
        struct Item {
            var value: Int? {
                nil
            }
        }

        func values(items: [Item]) -> [Int] {
            items.compactMap(\\.value)
        }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testShadowedReceiverKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        let items: [Item] = []
        let result = other.map { items in
            items.compactMap { $0.value }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testNonOptionalIdentityKeepsClosure() {
        let input = """
        let items: [Int] = []
        let result = items.compactMap { $0 }
        let unknown = other.compactMap { $0 }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "6"))
    }

    func testTupleBindingShadowsReceiver() {
        let input = """
        struct Item {
            let value: Int?
        }

        let items: [Item] = []
        do {
            let (items, _) = other
            let result = items.compactMap { $0.value }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testReceiverFromUnrelatedScopeIsNotUsed() {
        let input = """
        struct Item {
            let value: Int?
        }

        func first(items: [Item]) {
            print(items)
        }

        func second() {
            let result = items.compactMap { $0.value }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testReceiverSharingNameWithMemberInExtensionKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        let items: [Item] = []

        struct Container {
            func values() -> [Int] {
                items.compactMap { $0.value }
            }
        }

        extension Container {
            var items: [Other] {
                []
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testReceiverSharingNameWithVariableOfSameTypeNameKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        let items: [Item] = []

        struct Container {
            struct Item {
                let value: Int
            }

            func values(items: [Item]) -> [Int] {
                items.compactMap { $0.value }
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testClosureArgumentShadowingFunctionArgumentKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        func values(items: [Item]) {
            let result = other.map { items in
                items.compactMap { $0.value }
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testReceiverSharingNameWithVariableOfOtherTypeKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        func values(items: [Other]) {
            do {
                let items: [Item] = items.compactMap { $0.value }
                print(items)
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testMemberSharingNameWithVariableKeepsClosure() {
        let input = """
        struct Item {
            let value: Int?
        }

        let items: [Item] = []
        let result = other.items.compactMap { $0.value }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testUnwrappedReceiverIsNotTreatedAsOptional() {
        let input = """
        struct Group {
            let value: Int?
        }

        let group: Group? = nil
        let a = group.flatMap { $0.value }
        let b = group?.compactMap { $0.value }
        """
        let output = """
        struct Group {
            let value: Int?
        }

        let group: Group? = nil
        let a = group.flatMap(\\.value)
        let b = group?.compactMap { $0.value }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testNoKeyPathInsideSwiftTestingExpectations() {
        let input = """
        @Test func values() throws {
            #expect(values.allSatisfy { $0.isFinite })
            #expect(!values.contains(where: { $0.isNaN }))
            try #require(values.allSatisfy { $0.isFinite })
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testKeyPathOutsideSwiftTestingExpectations() {
        let input = """
        @Test func values() {
            let allFinite = values.allSatisfy { $0.isFinite }
            #expect(allFinite)
            #expect(throws: Never.self) {
                _ = values.map { $0.isFinite }
            }
        }
        """
        let output = """
        @Test func values() {
            let allFinite = values.allSatisfy(\\.isFinite)
            #expect(allFinite)
            #expect(throws: Never.self) {
                _ = values.map(\\.isFinite)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfProtocolTypeKeepsClosure() {
        let input = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let name: String
        }

        let list: [Proto.Type] = []
        let optionalList: [any Proto.Type]? = nil
        let items: [Item] = []
        let a = list.map { $0.name }
        let b = optionalList?.map { $0.name }
        let c = items.map { $0.name }
        """
        let output = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let name: String
        }

        let list: [Proto.Type] = []
        let optionalList: [any Proto.Type]? = nil
        let items: [Item] = []
        let a = list.map { $0.name }
        let b = optionalList?.map { $0.name }
        let c = items.map(\\.name)
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfProtocolTypeWithUnknownReceiverKeepsClosure() {
        let input = """
        protocol Command {
            static var configuration: Configuration { get }
        }

        extension Command {
            static var name: String {
                configuration.name ?? "command"
            }
        }

        func names(of commands: [Command.Type]) {
            let parents = commands.dropLast()
            let a = parents.map { $0.name }
            let b = commands.reversed().map { $0.configuration.version }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfProtocolTypeSharingNameWithInstancePropertyKeepsClosure() {
        let input = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let name: String
        }

        func names(lists: [[Proto.Type]], values: [String: Proto.Type]) {
            let types = [Foo.self as Proto.Type]
            let a = types.map { $0.name }
            let b = lists[0].map { $0.name }
            let c = values.values.map { $0.name }
            let d = allTypes().map { $0.name }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfProtocolTypeInExtensionMemberKeepsClosure() {
        let input = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let name: String
        }

        let items: [Item] = []

        struct Container {
            func names() -> [String] {
                items.map { $0.name }
            }
        }

        extension Container {
            var items: [Proto.Type] {
                []
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfTypealiasedProtocolTypeKeepsClosure() {
        let input = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let name: String
        }

        typealias ProtoType = Proto.Type

        func names(of types: [ProtoType]) -> [String] {
            types.map { $0.name }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfNestedProtocolTypeKeepsClosure() {
        let input = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let type: Proto.Type
            let detail: Detail
        }

        struct Detail {
            let name: String
        }

        let items: [Item] = []
        let a = items.map { $0.type.name }
        let b = items.map { $0.detail.name }
        """
        let output = """
        protocol Proto {
            static var name: String { get }
        }

        struct Item {
            let type: Proto.Type
            let detail: Detail
        }

        struct Detail {
            let name: String
        }

        let items: [Item] = []
        let a = items.map { $0.type.name }
        let b = items.map(\\.detail.name)
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfPrivateProtocolTypeKeepsClosure() {
        let input = """
        private protocol Proto {
            static var name: String { get }
        }

        let names = allTypes().map { $0.name }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testMetatypeReceiverFromUnrelatedScopeIsNotUsed() {
        let input = """
        func names(of values: [Proto.Type]) -> [String] {
            values.map { $0.name }
        }

        func names(of values: [Item]) -> [String] {
            values.map { $0.name }
        }
        """
        let output = """
        func names(of values: [Proto.Type]) -> [String] {
            values.map { $0.name }
        }

        func names(of values: [Item]) -> [String] {
            values.map(\\.name)
        }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testMetatypeReceiverSharingNameWithOtherVariableKeepsClosure() {
        let input = """
        func names(of values: [Proto.Type]) {
            do {
                let values: [String] = values.map { $0.name }
                print(values)
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testUnwrappedMetatypeReceiverKeepsClosure() {
        let input = """
        func names(of values: [Proto.Type]?, items: [Item]?) {
            let a = values?.map { $0.name }
            let b = values!.map { $0.name }
            let c = items?.map { $0.name }
        }
        """
        let output = """
        func names(of values: [Proto.Type]?, items: [Item]?) {
            let a = values?.map { $0.name }
            let b = values!.map { $0.name }
            let c = items?.map(\\.name)
        }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testMetatypeReceiverSharingNameWithClosureArgumentKeepsClosure() {
        let input = """
        func names(of values: [Proto.Type]) -> [String] {
            values.map { $0.name }
        }

        let result = other.map { values in
            values.map { $0.name }
        }
        """
        let output = """
        func names(of values: [Proto.Type]) -> [String] {
            values.map { $0.name }
        }

        let result = other.map { values in
            values.map(\\.name)
        }
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testMetatypeMemberReceiverKeepsClosure() {
        let input = """
        struct Registry {
            static let values: [Proto.Type] = []

            func names() -> [String] {
                Self.values.map { $0.name }
            }
        }
        """
        testFormatting(for: input, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfConcreteTypeDoesNotPreventKeyPath() {
        let input = """
        enum Constants {
            static let count = 5
        }

        let a = values.map { $0.count }
        """
        let output = """
        enum Constants {
            static let count = 5
        }

        let a = values.map(\\.count)
        """
        testFormatting(for: input, output, rule: .preferKeyPath, options: FormatOptions(swiftVersion: "5.2"))
    }

    func testStaticMemberOfProtocolTypeFromProjectIndex() throws {
        let declarations = """
        protocol Reporter {
            static var name: String { get }
            static var fileExtension: String { get }
        }
        enum Reporters {
            static let all: [Reporter.Type] = []
        }
        struct Rule {
            let name: String
        }
        """
        let input = """
        let a = Reporters.all.map { $0.name }
        let b = reporters.map { $0.fileExtension }
        let rules: [Rule] = []
        let c = rules.map { $0.name }
        """
        let output = """
        let a = Reporters.all.map { $0.name }
        let b = reporters.map { $0.fileExtension }
        let rules: [Rule] = []
        let c = rules.map(\\.name)
        """
        _ = FormatRules.all
        let fileURL = URL(fileURLWithPath: "/Project/Call.swift")
        let project = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.preferKeyPath], to: tokenize(input), with: FormatOptions(swiftVersion: "5.2"),
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }
}
