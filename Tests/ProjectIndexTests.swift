//
//  ProjectIndexTests.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 01/10/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

private func withProjectIndexTmpDirectory(
    _ files: [String: String],
    fn: (URL) throws -> Void
) throws {
    let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    for (path, contents) in files {
        let fileURL = directory.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try contents.write(to: fileURL, atomically: true, encoding: .utf8)
    }
    try fn(directory)
}

final class ProjectIndexTests: XCTestCase {
    func testClosureTypealiasesInCurrentFile() {
        let formatter = Formatter(tokenize("""
        import typealias Library.Item
        typealias Callback = () -> Void
        typealias Transform<T> = (T) -> T
        typealias Pair = (Int) -> (Int, Int)
        typealias Wrapped = ((Int) -> (Int, Int))
        typealias Maybe = ((Int) -> Int)?
        typealias OptionalCallback = Callback?
        typealias Callbacks = [Callback]
        typealias Count = Int
        func run() {
            typealias Local = Transform<Int>
        }
        """))
        XCTAssertEqual(
            formatter.projectIndexOrCurrentFile().closureTypealiasNames,
            ["Callback", "Transform", "Pair", "Wrapped", "Local"]
        )
    }

    func testIndexedTypealiasIncludesCallingConvention() throws {
        let target = "@convention(swift) (Int) -> Int"
        let input = """
        typealias Op = \(target)
        """
        let file = makeSourceFileIndex(from: input, moduleIdentifiers: ["App"])
        let alias = try XCTUnwrap(file.typealiases.first)
        XCTAssertEqual(alias.target, target)
        XCTAssertTrue(alias.isClosure)
    }

    func testIndexedTypealiasTargetsAndAccessControl() {
        let input = """
        public typealias Handler<T> = (T) -> Void
        fileprivate typealias Local = Handler<Int>
        private enum Operations {
            typealias Nested = Handler<String>
        }
        func run() {
            typealias Inline = Local
        }
        """
        let typealiases = makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]).typealiases
        XCTAssertEqual(typealiases.map(\.name), ["Handler", "Local", "Nested", "Inline"])
        XCTAssertEqual(typealiases.map(\.target), ["(T) -> Void", "Handler<Int>", "Handler<String>", "Local"])
        XCTAssertEqual(typealiases.map(\.accessControlLevel), ["public", "fileprivate", "private", "private"])
    }

    func testClosureTypealiasCyclesAcrossConditionalBranches() {
        let formatter = Formatter(tokenize("""
        #if DEBUG
        typealias First = Second
        typealias Second = () -> Void
        #else
        typealias Second = First
        typealias First = () -> Void
        #endif
        """))
        XCTAssertEqual(formatter.projectIndexOrCurrentFile().closureTypealiasNames, ["First", "Second"])
    }

    func testClosureTypealiasesRespectFileAndModuleBoundaries() {
        let input = """
        private typealias Local = Intermediate
        """
        let fileURL = URL(fileURLWithPath: "/Project/Use.swift")
        let aliases = """
        #if swift(>=5.0)
        private struct Marker {}
        enum Operations {
            typealias Transform<T> = (T) -> T
        }
        #endif
        private typealias Hidden = () -> Void
        """
        let intermediate = """
        typealias Intermediate = Operations.Transform<Int>
        """
        let other = """
        typealias Other = () -> Void
        """
        let project = ProjectIndex(partitions: [
            "0": ProjectIndex(files: [
                fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
                "/Project/Op.swift": makeSourceFileIndex(from: intermediate, moduleIdentifiers: ["App"]),
            ]),
            "1": ProjectIndex(files: [
                "/Project/Aliases.swift": makeSourceFileIndex(from: aliases, moduleIdentifiers: ["App"]),
                "/Project/Other.swift": makeSourceFileIndex(from: other, moduleIdentifiers: ["Library"]),
            ]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        XCTAssertEqual(formatter.projectIndexOrCurrentFile().closureTypealiasNames, ["Transform", "Intermediate", "Local"])
    }

    func testRenamedClosureAliasesStayLocalToTheFormattingContext() {
        let input = """
        private typealias UrlOp = () -> Void
        """
        let fileURL = URL(fileURLWithPath: "/Project/Alias.swift")
        let index = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let provider = ProjectIndexProvider { _ in index }
        let context = FormattingContext(currentFileURL: fileURL, projectIndexProvider: provider)
        let formatter = Formatter(tokenize(input), context: context)
        XCTAssertEqual(formatter.projectIndexOrCurrentFile().closureTypealiasNames, ["UrlOp"])
        formatter.renameIdentifiersAndComments(upTo: .file) { $0 == "UrlOp" ? "URLOp" : $0 }

        let nextPass = Formatter(formatter.tokens, context: context)
        _ = nextPass.projectIndex(requiring: [.functionReferences])
        XCTAssertEqual(nextPass.projectIndexOrCurrentFile().closureTypealiasNames, ["UrlOp", "URLOp"])

        let otherContext = FormattingContext(currentFileURL: fileURL, projectIndexProvider: provider)
        let independent = Formatter(tokenize(input), context: otherContext)
        XCTAssertEqual(independent.projectIndexOrCurrentFile().closureTypealiasNames, ["UrlOp"])
    }

    func testRulesRecognizeRenamedClosureAliasesAfterOptionsDirective() throws {
        let input = """
        // swiftformat:options --indent 2
        private func apply(_ value: Int, _ transform: (Int) -> Int) -> Int {
            transform(value)
        }
        private func rank(_ values: [Int], op: UrlOp<Int>) -> Int? {
            values.map { apply($0, op) }.max()
        }
        func run<T: Sendable>(_: UrlOp<T>) {}
        """
        let output = """
        // swiftformat:options --indent 2
        private func apply(_ value: Int, _ transform: (Int) -> Int) -> Int {
            transform(value)
        }
        private func rank(_ values: [Int], op: URLOp<Int>) -> Int? {
            values.map { apply($0, op) }.max()
        }
        func run<T: Sendable>(_: URLOp<T>) {}
        """
        try checkRenamedAliases(input, output, aliasName: "UrlOp")
    }

    func testStandaloneRenamesDoNotBuildAnIndexBeforeUpdatingTokens() {
        let input = """
        private typealias UrlOp = () -> Void
        """
        _ = FormatRules.all
        var options = FormatOptions()
        options.enabledRules = [FormatRule.preferLazyMap.name, FormatRule.acronyms.name]
        let context = FormattingContext(currentFileURL: URL(fileURLWithPath: "/Project/App.swift"))
        let formatter = Formatter(tokenize(input), options: options, context: context)

        formatter.renameIdentifiersAndComments(upTo: .file) { $0 == "UrlOp" ? "URLOp" : $0 }
        XCTAssertNil(formatter.derivedCaches.currentFileProjectIndex)
        XCTAssertEqual(formatter.projectIndexOrCurrentFile().closureTypealiasNames, ["URLOp"])
    }

    func testRulesRecognizeRenamedIndirectClosureAliasesAcrossFiles() throws {
        let input = """
        private typealias RetreiveUrl<T> = UrlOp<T>
        private func rank(_ values: [Int], op: RetreiveUrl<Int>) -> Int? {
            values.map { op($0) }.max()
        }
        func run<T: Sendable>(_: UrlOp<T>) {}
        """
        let output = """
        private typealias RetrieveURL<T> = URLOp<T>
        private func rank(_ values: [Int], op: RetrieveURL<Int>) -> Int? {
            values.map { op($0) }.max()
        }
        func run<T: Sendable>(_: URLOp<T>) {}
        """
        try checkRenamedAliases(input, output, aliasName: "UrlOp")
    }

    func testClosureAliasAndNestedTypeRenamedToSameSpelling() throws {
        let input = """
        enum Operations { private struct RetreiveURL {} }
        func run<T: Sendable>(_: RetrieveUrl<T>) {}
        """
        let output = """
        enum Operations { private struct RetrieveURL {} }
        func run<T: Sendable>(_: RetrieveURL<T>) {}
        """
        try checkRenamedAliases(input, output, aliasName: "RetrieveUrl")
    }

    func testClosureAliasAndEscapedIdentifierRenamedDifferently() throws {
        let input = """
        func run<T: Sendable>(_: UrlId<T>) {}
        enum Operations { private static func `UrlId`() {} }
        """
        let output = """
        func run<T: Sendable>(_: URLID<T>) {}
        enum Operations { private static func `URLId`() {} }
        """
        try checkRenamedAliases(input, output, aliasName: "UrlId")
    }

    func testRenamedAutoclosuresKeepEffectKeywordsAndExplicitSelf() throws {
        let declarations = """
        func checkUrl(_ expression: @autoclosure () async -> Int) async { _ = await expression() }
        func tryUrl(_ expression: @autoclosure () throws -> Int) { _ = try? expression() }
        enum UrlVerifier {
            static func verify(isUrl expression: @autoclosure @escaping () -> Bool) {}
        }
        """
        let input = """
        func lookup() async -> Int { 42 }
        func throwing() throws -> Int { 42 }
        class Loader {
            var value = true
            func run() async {
                await checkUrl(await lookup())
                tryUrl(try throwing())
                UrlVerifier.verify(isUrl: self.value)
            }
        }
        """
        try checkRenamedDeclarations(
            input, declarations: declarations, rules: [.acronyms, .hoistAwait, .hoistTry, .redundantSelf]
        )
    }

    func testRenamedTypesKeepOwnershipAndInheritance() throws {
        let declarations = """
        struct UrlHandle: ~Copyable {}
        class Child: UrlLoader {}
        """
        let input = """
        class UrlLoader {
            func read(_ handle: borrowing UrlHandle) {}
        }
        """
        try checkRenamedDeclarations(
            input, declarations: declarations, rules: [.acronyms, .noExplicitOwnership, .preferFinalClasses]
        )
    }

    func testFileScopedRenamedMethodPreservesStaticSelf() throws {
        let input = """
        enum Loader {
            @warn_unqualified_access
            private static func checkUrl() {}

            static func run() { Self.checkUrl() }
        }
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .redundantStaticSelf],
            options: FormatOptions(acronymVisibility: .file)
        )
    }

    func testRenamedMethodPreservesUnqualifiedAccessWarning() throws {
        let declarations = """
        class Loader {
            @warn_unqualified_access
            func checkUrl() {}
        }
        """
        let input = """
        class Sub: Loader {
            func verify() { self.checkUrl() }
        }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedPrivateOverloadDoesNotMakeCompactMapRedundant() throws {
        let input = """
        enum Loader {
            static func parseUrl(_ i: Int) -> Int { i }
        }
        private extension Loader {
            static func parseUrl(_ s: String) -> Int? { Int(s) }
        }
        let result = ["1", "x"].compactMap { Loader.parseUrl($0) }
        """
        try checkRenamedDeclarations(input, rules: [.acronyms, .redundantCompactMap])
    }

    func testRenamedOptionalTypealiasShadowingConcreteTypeKeepsCompactMap() throws {
        let input = """
        struct UrlValue {}
        enum Values {
            typealias UrlValue = Int?
            static let items = [0, 1].compactMap { n -> UrlValue in n == 0 ? nil : n }
        }
        """
        try checkRenamedDeclarations(input, rules: [.acronyms, .redundantCompactMap])
    }

    func testRenamedFunctionDoesNotReintroduceOldTypeName() throws {
        let input = """
        struct UrlValue {}
        func consumeUrl(_: UrlValue) {}
        func run() { consumeUrl(.init()) }
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .implicitMemberExpressions],
            options: FormatOptions(initTypes: .always)
        )
    }

    func testRenamedOverloadsKeepDisambiguatingLabel() throws {
        let input = """
        func openUrl(success: () -> Void) {}
        private func openUrl(failure: () -> Void) {}
        func run() { openUrl(success: {}) }
        """
        try checkRenamedDeclarations(input, rules: [.acronyms, .trailingClosures])
    }

    func testFileScopedTypealiasRenameInsideConditionalCompilation() throws {
        let input = """
        #if DEBUG
        private struct Marker {}
        typealias UrlOp<T> = (T) -> Void
        func run<T: Equatable>(_: UrlOp<T>) {}
        #endif
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .opaqueGenericParameters],
            options: FormatOptions(acronymVisibility: .file, swiftVersion: "5.7")
        )
    }

    func testRenamedAutoclosureReceiverWithMultipleSpellings() throws {
        let declarations = """
        enum UrlId {
            static func verify(_ value: @autoclosure @escaping () -> Bool) {}
        }
        """
        let input = """
        class Loader {
            var value = true
            func run() { UrlId.verify(self.value) }
        }
        enum Other { private static func `UrlId`() {} }
        """
        let output = """
        class Loader {
            var value = true
            func run() { URLID.verify(self.value) }
        }
        enum Other { private static func `URLId`() {} }
        """
        try checkRenamedDeclarations(input, output, declarations: declarations, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedEscapedAutoclosureKeepsSelf() throws {
        let input = """
        func `checkUrlNow`(_ value: @autoclosure @escaping () -> Bool) {}
        class Loader {
            var value = true
            func run() { `checkUrlNow`(self.value) }
        }
        """
        try checkRenamedDeclarations(input, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedNestedAutoclosureReceiverKeepsSelf() throws {
        let declarations = """
        enum UrlOuter {
            enum Inner {
                static func verify(_ value: @autoclosure @escaping () -> Bool) {}
            }
        }
        """
        let input = """
        class Loader {
            var value = true
            func run() { UrlOuter.Inner.verify(self.value) }
        }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantSelf])
    }

    func testFileScopedRenamedAutoclosureKeepsSelf() throws {
        let input = """
        #if DEBUG
        private struct Marker {}
        func checkUrl(_ value: @autoclosure @escaping () -> Bool) {}
        class Loader {
            var value = true
            func run() { checkUrl(self.value) }
        }
        #endif
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .redundantSelf],
            options: FormatOptions(acronymVisibility: .file)
        )
    }

    func testRenamesApplyToOriginalNamesOnly() {
        var renames = ProjectIndex.IdentifierRenames(fileOnly: false)
        renames.record(.identifier("UrlId"), as: .identifier("URLId"))
        renames.record(.identifier("URLId"), as: .identifier("URLID"))
        var inheritedNames: Set = ["UrlId"]
        renames.renameTypes(&inheritedNames)
        XCTAssertEqual(inheritedNames, ["UrlId", "URLId"])
    }

    func testRenamedAutoclosureReceiverKeepsOriginalEscapedMethod() throws {
        let input = """
        func checkUrl() {}
        enum UrlVerifier {
            static func `checkUrl`(_ x: @autoclosure @escaping () -> Bool) {}
        }
        class Loader {
            var value = true
            func run() { UrlVerifier.`checkUrl`(self.value) }
        }
        """
        let output = input.replacingOccurrences(of: "UrlVerifier", with: "URLVerifier")
            .replacingOccurrences(of: "checkUrl()", with: "checkURL()")
        try checkRenamedDeclarations(input, output, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedPrivateAutoclosureKeepsSelf() throws {
        let input = """
        private func checkUrl(_ value: @autoclosure @escaping () -> Bool) {}
        class Loader {
            var value = true
            func run() { checkUrl(self.value) }
        }
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .redundantSelf],
            options: FormatOptions(acronymVisibility: .file)
        )
    }

    func testRenamedDynamicMemberWithinNestedTypeKeepsSelf() throws {
        let declarations = """
        enum Outer {
            @dynamicMemberLookup
            struct UrlBox {
                subscript(dynamicMember member: String) -> Int { 42 }
            }
        }
        """
        let input = """
        extension Outer.UrlBox { func read() -> Int { self.missing } }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedEscapedSuperclassIsNotFinal() throws {
        let input = """
        class `UrlLoader` {}
        """
        let declarations = """
        class Child: `UrlLoader` {}
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .preferFinalClasses])
    }

    func testUnrelatedRenameKeepsAutoclosureArgumentMatching() throws {
        let input = """
        func verify(expression: @autoclosure () -> Bool, message: String) {}
        let siteUrl = ""
        struct Example {
            var value: Bool
            var message: String
            func run() { verify(expression: self.value, message: self.message) }
        }
        """
        let output = input.replacingOccurrences(of: "siteUrl", with: "siteURL")
            .replacingOccurrences(of: "self.message", with: "message")
        try checkRenamedDeclarations(input, output, rules: [.acronyms, .redundantSelf])
    }

    func testRenamedAutoclosureLabelAcrossDirectiveKeepsSelf() throws {
        let declarations = """
        func verify(isUrl x: @autoclosure @escaping () -> Bool) {}
        """
        let input = """
        class Loader {
            var value = true
            func run() {
                // swiftformat:disable:next acronyms
                verify(
                    isUrl: self.value
                )
            }
        }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantSelf])
    }

    func testOverloadWithRenamedProtocolRequirement() throws {
        let input = """
        struct Worker: WorkerProtocol {
            func checkUrl(value: Int, count: Int) {}

            func checkUrl(value: Int) {
                checkUrl(value: value, count: 1)
            }
        }
        """
        let declarations = """
        protocol WorkerProtocol { func checkUrl(value: Int) }
        """
        try checkRenamedDeclarations(
            input, declarations: declarations, rules: [.acronyms, .redundantOverload],
            options: FormatOptions(overloadVisibility: .internal)
        )
    }

    func testOverloadConformingToProtocolOnRenamedType() throws {
        let input = """
        struct UrlWorker: WorkerProtocol {
            func check(value: Int, count: Int) {}

            func check(value: Int) {
                check(value: value, count: 1)
            }
        }
        """
        let declarations = """
        protocol WorkerProtocol { func check(value: Int) }
        """
        try checkRenamedDeclarations(
            input, declarations: declarations, rules: [.acronyms, .redundantOverload],
            options: FormatOptions(overloadVisibility: .internal)
        )
    }

    func testOverloadWithEscapedFunctionValue() throws {
        let input = """
        struct Worker {
            func `checkUrlNow`(value: Int, count: Int) {}

            func `checkUrlNow`(value: Int) {
                `checkUrlNow`(value: value, count: 1)
            }
        }
        """
        let declarations = """
        let callback = Worker().`checkUrlNow`(value:)
        """
        try checkRenamedDeclarations(
            input, declarations: declarations, rules: [.acronyms, .redundantOverload],
            options: FormatOptions(overloadVisibility: .internal)
        )
    }

    func testOverloadWithPrivateFunctionValue() throws {
        let input = """
        struct Worker {
            private func checkUrl(value: Int, count: Int) {}

            private func checkUrl(value: Int) {
                checkUrl(value: value, count: 1)
            }

            func run() {
                let callback = checkUrl(value:)
                callback(1)
            }
        }
        """
        try checkRenamedDeclarations(
            input, rules: [.acronyms, .redundantOverload],
            options: FormatOptions(overloadVisibility: .internal)
        )
    }

    func testRenamedPrivateTypeKeepsProtocolWitness() throws {
        let input = """
        private struct UrlWorker: WorkerProtocol {
            func check(value: Int, count: Int) {}

            func check(value: Int) {
                check(value: value, count: 1)
            }
        }
        """
        let declarations = """
        protocol WorkerProtocol { func check(value: Int) }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantOverload])
    }

    func testRenamedEscapedTypeKeepsProtocolWitness() throws {
        let input = """
        struct `UrlWorker`: WorkerProtocol {
            func check(value: Int, count: Int) {}

            func check(value: Int) {
                check(value: value, count: 1)
            }
        }
        """
        let declarations = """
        protocol WorkerProtocol { func check(value: Int) }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantOverload])
    }

    func testRenamedTypeKeepsOverloadAcrossDirective() throws {
        let input = """
        struct UrlWorker: WorkerProtocol {
            // swiftformat:disable:next acronyms
            func check(value: Int, count: Int) {}

            func check(value: Int) {
                check(value: value, count: 1)
            }
        }
        """
        let declarations = """
        protocol WorkerProtocol { func check(value: Int) }
        """
        try checkRenamedDeclarations(input, declarations: declarations, rules: [.acronyms, .redundantOverload])
    }

    func testRenamedTypeKeepsCallbackInsideDisabledAcronyms() throws {
        let input = """
        struct UrlWorker {
            // swiftformat:disable acronyms
            func check(value: Int, count: Int) {}

            func check(value: Int) {
                check(value: value, count: 1)
            }

            func run() {
                let callback = check(value:)
                callback(1)
            }
        }
        """
        try checkRenamedDeclarations(input, rules: [.acronyms, .redundantOverload])
    }

    func testRenamedPrivateOverloadIgnoresOtherFiles() throws {
        let input = """
        private struct Example {
            func checkUrl(bar _: Int, baz _: Int) -> Int {
                5
            }

            func checkUrl(bar: Int) -> Int {
                checkUrl(bar: bar, baz: 0)
            }
        }
        """
        let output = """
        private struct Example {
            func checkURL(bar _: Int, baz _: Int = 0) -> Int {
                5
            }
        }
        """
        let declarations = """
        private struct Example {
            func checkUrl(bar: Int) -> Int { bar }
        }

        let callback = Example().checkUrl(bar:)
        """
        try checkRenamedDeclarations(input, output, declarations: declarations, rules: [.acronyms, .redundantOverload])
    }

    func testFileScopedRenameOfSingleFunctionDoesNotLoadProject() throws {
        let file = URL(fileURLWithPath: "/Project/App.swift")
        let provider = ProjectIndexProvider { _ in
            XCTFail("No overloads to check")
            return nil
        }
        _ = FormatRules.all
        let input = """
        enum Namespace {
            private static func checkUrl(_ x: Int?) {
                if case let .some(value) = x { print(value) }
            }
        }
        """
        let formatted = try applyRules(
            [.acronyms, .redundantOverload], to: tokenize(input),
            with: FormatOptions(acronymVisibility: .file), trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: file, projectIndexProvider: provider)
        )
        XCTAssertEqual(sourceCode(for: formatted.tokens), input.replacingOccurrences(of: "checkUrl", with: "checkURL"))
    }

    func testRenamedTypeAloneDoesNotLoadReferences() throws {
        let input = """
        struct UrlWorker {}
        """
        let file = URL(fileURLWithPath: "/Project/App.swift")
        let provider = ProjectIndexProvider { features in
            XCTAssertFalse(features.contains(.symbolReferences))
            XCTAssertFalse(features.contains(.functionReferences))
            return ProjectIndex(files: [
                file.path: makeSourceFileIndex(
                    from: input, moduleIdentifiers: ["App"], includeFunctionReferences: false, includeSymbolReferences: false
                ),
            ])
        }
        _ = FormatRules.all
        let formatted = try applyRules(
            [.acronyms, .unusedDeclarations, .redundantOverload], to: tokenize(input),
            with: FormatOptions(unusedVisibility: .internal), trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: file, projectIndexProvider: provider)
        )
        XCTAssertEqual(sourceCode(for: formatted.tokens), "struct URLWorker {}")
    }

    private func checkRenamedDeclarations(
        _ input: String, _ output: String? = nil, declarations: String = "", rules: [FormatRule],
        options: FormatOptions = FormatOptions(swiftVersion: "5.9"), line: UInt = #line
    ) throws {
        let fileURL = URL(fileURLWithPath: "/Project/Use.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Other.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        _ = FormatRules.all
        let result = try applyRules(
            rules, to: tokenize(input), with: options,
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output ?? input.replacingOccurrences(of: "Url", with: "URL"), line: line)
    }

    private func checkRenamedAliases(_ input: String, _ output: String, aliasName: String) throws {
        let alias = """
        typealias \(aliasName)<T> = Transform<T>
        """
        let transform = """
        typealias Transform<T> = (T) -> T
        """
        let fileURL = URL(fileURLWithPath: "/Project/Use.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Alias.swift": makeSourceFileIndex(from: alias, moduleIdentifiers: ["App"]),
            "/Project/Transform.swift": makeSourceFileIndex(from: transform, moduleIdentifiers: ["App"]),
        ])
        _ = FormatRules.all
        let result = try applyRules(
            [.acronyms, .commonTypos, .preferLazyMap, .opaqueGenericParameters],
            to: tokenize(input), with: FormatOptions(swiftVersion: "5.7"),
            trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testTypealiasTargetAffectsDeclarationFingerprint() {
        func fingerprint(_ name: String) -> String {
            let input = """
            typealias Op = \(name)
            """
            let file = makeSourceFileIndex(from: input, moduleIdentifiers: ["App"])
            return ProjectIndex(files: ["/Project/Op.swift": file]).fingerprint(for: [.declarations])
        }
        XCTAssertNotEqual(fingerprint("First"), fingerprint("Second"))
    }

    func testIncrementalSnapshotsReuseUnchangedPartitions() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let context = projectIndexTablesURL(for: cacheURL).appendingPathComponent(computeHash(""))
            func manifest() throws -> ProjectIndexSnapshotCache.Manifest {
                try JSONDecoder().decode(ProjectIndexSnapshotCache.Manifest.self, from: Data(contentsOf: context.appendingPathComponent("manifest.json")))
            }
            var sources = [String: String]()
            for i in 0 ..< 64 {
                sources[directory.appendingPathComponent("File\(i).swift").path] = """
                struct Type\(i) {
                    func value() -> Int { 1 }
                }
                """
            }
            let file = directory.appendingPathComponent("File0.swift")
            var legacyReads = 0
            var moduleReads = 0
            func load() -> (ProjectIndex, ProjectIndexSnapshotCache) {
                let cache = ProjectIndexSnapshotCache(cacheURL: cacheURL, roots: [])
                let index = cache.index(sources: sources, hashes: sources.mapValues(computeHash), configuration: [:], features: [.declarations], localReferences: [], modules: {
                    moduleReads += 1
                    return sources.mapValues { _ in ["App"] }
                }, legacy: { _ in
                    legacyReads += 1
                    return nil
                })
                return (index, cache)
            }
            let (original, writer) = load()
            XCTAssertTrue(try writer.save())
            let first = try manifest()
            let partition = try XCTUnwrap(first.partitions.first { $0.value.files[file.path] != nil })
            let tableNames = ProjectIndex.tableNames + [ProjectIndex.typeVisibilityTableName(for: "App")]
            let tables = try tableNames.map { try Data(contentsOf: context.appendingPathComponent(partition.value.generation).appendingPathComponent($0 + ".json")) }
            legacyReads = 0
            moduleReads = 0
            let (warm, reader) = load()
            XCTAssertEqual(warm.fingerprints, original.fingerprints)
            XCTAssertFalse(try reader.save())

            sources[file.path] = """
            struct Type0 {
                func value() -> Int { 2 }
            }
            """
            let (body, bodyCache) = load()
            XCTAssertEqual(body.fingerprints, original.fingerprints)
            XCTAssertTrue(try bodyCache.save())
            let afterBody = try manifest()
            XCTAssertEqual(first.partitions.filter { $0.value.generation != afterBody.partitions[$0.key]?.generation }.count, 1)
            let generation = try XCTUnwrap(afterBody.partitions[partition.key]?.generation)
            XCTAssertEqual(try tableNames.map { try Data(contentsOf: context.appendingPathComponent(generation).appendingPathComponent($0 + ".json")) }, tables)
            XCTAssertFalse(FileManager.default.fileExists(atPath: context.appendingPathComponent(partition.value.generation).path))

            sources[file.path] = """
            public struct Type0 {}
            """
            let (changed, changedCache) = load()
            XCTAssertNotEqual(changed.fingerprints, original.fingerprints)
            XCTAssertFalse(changed.isInternalType(named: "Type0", from: file))
            try changedCache.save()
            XCTAssertEqual(moduleReads, 0)
            XCTAssertEqual(legacyReads, 0)

            let added = directory.appendingPathComponent("Added.swift").path
            sources[added] = """
            public struct Type1 {}
            """
            let (addition, additionCache) = load()
            XCTAssertFalse(addition.isInternalType(named: "Type1", from: file))
            try additionCache.save()
            sources[added] = nil
            let (deletion, deletionCache) = load()
            XCTAssertTrue(deletion.isInternalType(named: "Type1", from: file))
            try deletionCache.save()
            XCTAssertEqual(legacyReads, 0)
            XCTAssertEqual(try manifest().partitions.values.flatMap(\.files.keys).count, sources.count)
        }
    }

    func testIncrementalSnapshotRecoveryAndFeatureUpgrade() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let file = directory.appendingPathComponent("File.swift")
            let source = """
            struct Example {
                var value: Int
            }
            func perform() {}
            let callback = perform
            """
            let sources = [file.path: source]
            var moduleReads = 0
            func load(_ features: Set<ProjectContextFeature>, configuration: String = "old") -> (ProjectIndex, ProjectIndexSnapshotCache) {
                let cache = ProjectIndexSnapshotCache(cacheURL: cacheURL, roots: [])
                let index = cache.index(sources: sources, hashes: sources.mapValues(computeHash), configuration: ["project": configuration], features: features, localReferences: [], modules: {
                    moduleReads += 1
                    return [file.path: ["App"]]
                }, legacy: { _ in nil })
                return (index, cache)
            }
            let (_, writer) = load([.declarations])
            try writer.save()
            let (upgraded, upgradeCache) = load([.declarations, .functionReferences, .symbolReferences])
            XCTAssertTrue(upgraded.files[file.path]?.includesFunctionReferences == true)
            XCTAssertTrue(upgraded.containsFunctionReference(named: "perform", argumentLabels: [], declaringType: nil, declaringTypeKind: nil, visibility: .internal, visibleFrom: file))
            try upgradeCache.save()
            let context = projectIndexTablesURL(for: cacheURL).appendingPathComponent(computeHash(""))
            let manifest = try JSONDecoder().decode(ProjectIndexSnapshotCache.Manifest.self, from: Data(contentsOf: context.appendingPathComponent("manifest.json")))
            let generation = try XCTUnwrap(manifest.partitions.values.first?.generation)
            let partition = context.appendingPathComponent(generation)
            try Data("invalid".utf8).write(to: partition.appendingPathComponent("types.json"))
            try Data("invalid".utf8).write(to: partition.appendingPathComponent(ProjectIndex.typeVisibilityTableName(for: "App") + ".json"))
            try Data("invalid".utf8).write(to: partition.appendingPathComponent("sources.json"))
            let (restored, reader) = load([.declarations])
            XCTAssertEqual(restored.propertyDeclarations(), upgraded.propertyDeclarations())
            // Neither validating the manifest nor reading a different table repairs the corrupt type table.
            XCTAssertFalse(try reader.save())
            DispatchQueue.concurrentPerform(iterations: 20) { _ in
                XCTAssertTrue(restored.isInternalType(named: "Example", from: file))
            }
            XCTAssertTrue(try reader.save())
            XCTAssertEqual(restored.fingerprints, upgraded.fingerprints)
            XCTAssertEqual(moduleReads, 1)
            let (changed, changedCache) = load([.declarations], configuration: "changed")
            XCTAssertTrue(changed.containsType(named: "Example", visibleFrom: file))
            XCTAssertTrue(try changedCache.save())
            XCTAssertEqual(moduleReads, 2)
        }
    }

    func testTypeLookupsLoadOnlyTheirModules() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let app = directory.appendingPathComponent("App.swift")
            let other = directory.appendingPathComponent("Other.swift")
            let shared = directory.appendingPathComponent("Shared.swift")
            let original = ProjectIndex(files: [
                app.path: makeSourceFileIndex(from: """
                struct Example {}
                """, moduleIdentifiers: ["App"]),
                other.path: makeSourceFileIndex(from: """
                public struct Example {}
                """, moduleIdentifiers: ["Other"]),
                shared.path: makeSourceFileIndex(from: """
                struct Shared {}
                """, moduleIdentifiers: ["App", "Other"]),
            ])
            try original.writeTables(to: directory)
            for name in ["types", ProjectIndex.typeVisibilityTableName(for: "Other")] {
                try Data("invalid".utf8).write(to: directory.appendingPathComponent(name + ".json"))
            }
            var rebuilds = 0
            let snapshot = ProjectIndexSnapshot(generation: UUID().uuidString, features: [.declarations], configurationHashes: [:], files: original.files, fingerprints: original.fingerprints)
            let index = ProjectIndex(snapshot: snapshot, directory: directory) {
                rebuilds += 1
                return original
            }
            XCTAssertTrue(index.isInternalType(named: "Example", from: app))
            XCTAssertTrue(index.containsType(named: "Example", visibleFrom: app))
            XCTAssertFalse(index.containsType(named: "Missing", visibleFrom: app))
            XCTAssertEqual(rebuilds, 0)
            // Membership in multiple targets requires agreement from all of them.
            XCTAssertFalse(index.isInternalType(named: "Example", from: shared))
            XCTAssertTrue(index.containsType(named: "Example", visibleFrom: shared))
            XCTAssertTrue(index.isInternalType(named: "Shared", from: shared))
            XCTAssertEqual(rebuilds, 1)
        }
    }

    func testTypeLookupsUpgradeCacheWithoutModuleTables() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let file = directory.appendingPathComponent("File.swift")
            let sources = [file.path: """
            struct Example {}
            """]
            func load() -> (ProjectIndex, ProjectIndexSnapshotCache) {
                let cache = ProjectIndexSnapshotCache(cacheURL: cacheURL, roots: [])
                return (cache.index(sources: sources, hashes: sources.mapValues(computeHash), configuration: [:], features: [.declarations], localReferences: [], modules: { [file.path: ["App"]] }, legacy: { _ in nil }), cache)
            }
            let (original, writer) = load()
            try writer.save()
            let context = projectIndexTablesURL(for: cacheURL).appendingPathComponent(computeHash(""))
            let manifest = try JSONDecoder().decode(ProjectIndexSnapshotCache.Manifest.self, from: Data(contentsOf: context.appendingPathComponent("manifest.json")))
            let generation = try XCTUnwrap(manifest.partitions.values.first?.generation)
            try FileManager.default.removeItem(at: context.appendingPathComponent(generation).appendingPathComponent(ProjectIndex.typeVisibilityTableName(for: "App") + ".json"))
            let (migrated, migration) = load()
            XCTAssertFalse(try migration.save())
            XCTAssertTrue(migrated.isInternalType(named: "Example", from: file))
            XCTAssertEqual(migrated.fingerprints, original.fingerprints)
            XCTAssertTrue(try migration.save())
            let (warm, reader) = load()
            XCTAssertTrue(warm.isInternalType(named: "Example", from: file))
            XCTAssertFalse(try reader.save())
        }
    }

    func testIncrementalSnapshotMigratesPreviousQueryTables() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let file = directory.appendingPathComponent("File.swift")
            let source = """
            struct Example {}
            """
            let summary = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"], includeFunctionReferences: false, includeSymbolReferences: false)
            let original = ProjectIndex(files: [file.path: summary])
            let context = projectIndexTablesURL(for: cacheURL).appendingPathComponent(computeHash(""))
            let generation = UUID().uuidString
            let oldDirectory = context.appendingPathComponent(generation)
            try FileManager.default.createDirectory(at: oldDirectory, withIntermediateDirectories: true)
            try original.writeTables(to: oldDirectory)
            let legacy = ProjectIndexSnapshot(generation: generation, features: [.declarations], configurationHashes: [:], files: original.files, fingerprints: original.fingerprints)
            try JSONEncoder().encode(legacy).write(to: context.appendingPathComponent("manifest.json"))
            var reads = 0
            let cache = ProjectIndexSnapshotCache(cacheURL: cacheURL, roots: [])
            let index = cache.index(sources: [file.path: source], hashes: [file.path: computeHash(source)], configuration: [:], features: [.declarations], localReferences: [], modules: { [file.path: ["App"]] }, legacy: { _ in
                reads += 1
                return summary
            })
            XCTAssertTrue(index.isInternalType(named: "Example", from: file))
            XCTAssertEqual(reads, 1)
            XCTAssertTrue(try cache.save())
            XCTAssertFalse(FileManager.default.fileExists(atPath: oldDirectory.path))
            let manifest = try JSONDecoder().decode(ProjectIndexSnapshotCache.Manifest.self, from: Data(contentsOf: context.appendingPathComponent("manifest.json")))
            XCTAssertEqual(manifest.version, 2)
            XCTAssertEqual(manifest.partitions.count, 1)
        }
    }

    func testIncrementalSnapshotUpgradesFeaturesBeforeSaving() throws {
        try withProjectIndexTmpDirectory(["marker": ""]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let file = directory.appendingPathComponent("File.swift")
            let sources = [file.path: """
            struct Example {}
            func perform() {}
            let callback = perform
            """]
            let cache = ProjectIndexSnapshotCache(cacheURL: cacheURL, roots: [])
            func index(_ features: Set<ProjectContextFeature>) -> ProjectIndex {
                cache.index(sources: sources, hashes: sources.mapValues(computeHash), configuration: [:], features: features, localReferences: [], modules: { [file.path: ["App"]] }, legacy: { _ in nil })
            }
            let earlier = index([.declarations])
            let upgraded = index([.declarations, .functionReferences])
            XCTAssertTrue(upgraded.files[file.path]?.includesFunctionReferences == true)
            XCTAssertTrue(earlier.isInternalType(named: "Example", from: file))
            try cache.save()
            XCTAssertTrue(index([.declarations, .functionReferences]).containsFunctionReference(named: "perform", argumentLabels: [], declaringType: nil, declaringTypeKind: nil, visibility: .internal, visibleFrom: file))
            XCTAssertFalse(try cache.save())
        }
    }

    func testInheritedProtocolResultBuilders() {
        let declarations = """
        @resultBuilder enum Custom {}
        protocol Parent {
            @Custom func render()
            @Custom func renderAsync() async throws
            @Custom var content: () { get }
            @Custom subscript(value: Int) -> () { get }
            @Custom static func make()
            @available(*, deprecated) func ordinary()
        }
        protocol Child: Parent {}
        extension Example: Child {}
        """
        let input = """
        struct Example {
            func render() { builder() }
            func renderAsync() async throws { builder() }
            var content: () { builder() }
            subscript(value: Int) -> () { get { builder() } }
            static func make() { builder() }
            func make() { ordinary() }
            func render(value: Int) { ordinary() }
            func ordinary() { ordinary() }
        }
        extension Parent {
            func render() { builder() }
        }
        struct Unrelated {
            func render() { ordinary() }
        }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        formatter.forEach(.identifier("builder")) { index, _ in
            XCTAssertTrue(formatter.isInResultBuilder(at: index), "Expected builder after \(formatter.tokens[..<index].string)")
        }
        formatter.forEach(.identifier("ordinary")) { index, _ in
            XCTAssertFalse(formatter.isInResultBuilder(at: index), "Unexpected builder at token \(index)")
        }
    }

    func testProtocolBuilderProtectsFormattingRules() throws {
        let declarations = """
        @resultBuilder enum Custom {}
        protocol Parent {
            @CustomBuilder func render()
            @Custom func value(_ flag: Bool) -> Int
        }
        protocol Child: Parent {}
        """
        let input = """
        @Custom func number(_ flag: Bool) -> Int {
            if flag { return 1 }
            return 2
        }
        struct Example: Child {
            func value(_ flag: Bool) -> Int {
                if flag { return 1 }
                return 2
            }
            func render() {
                let _ = work()
                if first {
                    if second {
                        work()
                    }
                }
            }
        }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.redundantLet, .nestedIf, .preferIfElseExpressions], to: tokenize(input),
            with: FormatOptions(swiftVersion: "5.9"), trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), input)
    }

    func testProtocolBuildersRespectNamespacesAndModules() {
        let declarations = """
        enum Namespace {
            @resultBuilder enum Custom {}
            protocol Parent {
                @Custom func render()
            }
            protocol Child: Parent {}
        }
        """
        let externalDeclarations = """
        protocol Other {
            @CustomBuilder func render()
        }
        """
        let input = """
        extension Namespace {
            struct Example: Child {
                func render() { builder() }
            }
        }
        struct Unrelated: Other {
            func render() { ordinary() }
        }
        """
        let localDeclarations = """
        protocol Other { func render() }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Builders.swift": makeSourceFileIndex(from: externalDeclarations, moduleIdentifiers: ["OtherModule"]),
            "/Project/Local.swift": makeSourceFileIndex(from: localDeclarations, moduleIdentifiers: ["App"]),
            "/Project/Namespace.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        formatter.forEach(.identifier("builder")) { index, _ in
            XCTAssertTrue(formatter.isInResultBuilder(at: index))
        }
        formatter.forEach(.identifier("ordinary")) { index, _ in
            XCTAssertFalse(formatter.isInResultBuilder(at: index))
        }
    }

    func testProtocolBuilderAttributesAffectFingerprint() throws {
        let ordinary = """
        protocol Example {
            func render()
        }
        """
        let builder = """
        protocol Example {
            @CustomBuilder func render()
        }
        """
        let first = makeSourceFileIndex(from: ordinary, moduleIdentifiers: ["App"])
        let second = makeSourceFileIndex(from: builder, moduleIdentifiers: ["App"])
        XCTAssertEqual(second.protocolDeclarations.first?.attributedRequirements.first?.attributes, ["@CustomBuilder"])
        XCTAssertEqual(try JSONDecoder().decode(SourceFileIndex.self, from: JSONEncoder().encode(second)), second)
        XCTAssertNotEqual(
            ProjectIndex(files: ["/Project/Input.swift": first]).fingerprint(for: [.declarations]),
            ProjectIndex(files: ["/Project/Input.swift": second]).fingerprint(for: [.declarations])
        )
    }

    private func assertProtocolBuilderScopes(
        _ input: String,
        declarations: String,
        file: StaticString = #file,
        line: UInt = #line
    ) {
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        defer { formatter.clearDerivedCaches() }
        var checkedScopes = 0
        formatter.forEach(.identifier) { index, token in
            guard ["builder", "ordinary"].contains(token.string) else { return }
            checkedScopes += 1
            XCTAssertEqual(
                formatter.isInResultBuilder(at: index), token.string == "builder",
                "Unexpected classification after \(formatter.tokens[..<index].string)", file: file, line: line
            )
        }
        XCTAssertGreaterThan(checkedScopes, 0, file: file, line: line)
    }

    func testGenericProtocolBuilderWitnessesAndOverloads() {
        let declarations = """
        protocol Rendering {
            associatedtype Output
            @CustomBuilder func render(_ value: Int) -> Output
            @CustomBuilder static var content: Output { get }
            @CustomBuilder subscript(value: Int) -> Output { get }
        }
        """
        let input = """
        struct Example<T>: Rendering {
            func render(_ value: Int) -> () { builder() }
            func render(label value: Int) -> () { ordinary() }
            func render(_ first: Int, _ second: Int) -> () { ordinary() }
            static func render(_ value: Int) -> () { ordinary() }
            static var content: () { get { builder() } }
            var content: () { ordinary() }
            subscript(value: Int) -> () { builder() }
            subscript(label value: Int) -> () { ordinary() }
        }
        """
        assertProtocolBuilderScopes(input, declarations: declarations)
    }

    func testProtocolBuildersThroughSuperclassAndDiamondInheritance() {
        let declarations = """
        protocol Root {
            @CustomBuilder func render()
        }
        protocol Left: Root {}
        protocol Right: Root {}
        protocol Diamond: Left, Right {}
        class Base: Diamond {}
        """
        let input = """
        class Example: Base {
            func render() { builder() }
            func unrelated() { ordinary() }
        }
        extension Example {
            func render(value: Int) { ordinary() }
        }
        extension Diamond {
            func render() { builder() }
        }
        """
        assertProtocolBuilderScopes(input, declarations: declarations)
    }

    func testProtocolBuilderNamespaceShadowingAndOuterLookup() {
        let declarations = """
        @resultBuilder enum Custom {}
        protocol Rendering { @Custom func render() }
        enum Outer {
            enum Inner {
                enum Custom {}
                protocol Rendering { @Custom func render() }
            }
        }
        """
        let input = """
        extension Outer.Inner {
            struct Shadowed: Rendering {
                func render() { ordinary() }
            }
        }
        extension Outer {
            struct UsesGlobal: Rendering {
                func render() { builder() }
            }
        }
        """
        assertProtocolBuilderScopes(input, declarations: declarations)
    }

    func testProtocolBuilderDoesNotApplyToSetterOrOtherDeclarationKinds() {
        let declarations = """
        protocol Rendering {
            @CustomBuilder var content: () { get }
            @CustomBuilder func render()
        }
        """
        let input = """
        struct Example: Rendering {
            var content: () {
                get { () }
                set { ordinary() }
            }
            init() { ordinary() }
            func render() {
                if condition { builder() }
            }
        }
        func render() { ordinary() }
        """
        assertProtocolBuilderScopes(input, declarations: declarations)
    }

    func testUnknownAndAmbiguousProtocolBuildersRemainUnresolved() {
        let declarations = """
        protocol Duplicate { @CustomBuilder func render() }
        protocol Duplicate { func render() }
        protocol First: Second {}
        protocol Second: First {}
        protocol UnknownAttribute { @ExternalCustom func render() }
        private protocol Hidden { @CustomBuilder func render() }
        """
        let input = """
        struct A: Duplicate { func render() { ordinary() } }
        struct B: First { func render() { ordinary() } }
        struct C: ExternalProtocol { func render() { ordinary() } }
        struct D: UnknownAttribute { func render() { ordinary() } }
        struct E: Hidden { func render() { ordinary() } }
        """
        assertProtocolBuilderScopes(input, declarations: declarations)
    }

    func testProtocolBuilderInAnyTargetProtectsSharedSource() {
        let builder = """
        protocol Rendering { @CustomBuilder func render() }
        """
        let ordinary = """
        protocol Rendering { func render() }
        """
        let input = """
        struct Example: Rendering { func render() { marker() } }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App", "Other"]),
            "/Project/Builder.swift": makeSourceFileIndex(from: builder, moduleIdentifiers: ["App"]),
            "/Project/Ordinary.swift": makeSourceFileIndex(from: ordinary, moduleIdentifiers: ["Other"]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        defer { formatter.clearDerivedCaches() }
        formatter.forEach(.identifier("marker")) { index, _ in
            XCTAssertTrue(formatter.isInResultBuilder(at: index))
        }
        for context in [FormattingContext.empty, FormattingContext(
            currentFileURL: URL(fileURLWithPath: "/Project/Missing.swift"), projectIndex: project
        )] {
            let formatter = Formatter(tokenize(input), context: context)
            defer { formatter.clearDerivedCaches() }
            formatter.forEach(.identifier("marker")) { index, _ in
                XCTAssertFalse(formatter.isInResultBuilder(at: index))
            }
        }
    }

    func testProtocolBuilderQueryRejectsNonWitnessScopes() {
        let declarations = """
        protocol Rendering { @CustomBuilder func render() }
        """
        let input = """
        struct Example: Rendering {
            init() { marker() }
            let callback = { marker() }
            func render() {
                if condition { marker() }
            }
        }
        func unrelated() { marker() }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let formatter = Formatter(tokenize(input))
        defer { formatter.clearDerivedCaches() }
        var checkedScopes = 0
        formatter.forEach(.identifier("marker")) { index, _ in
            guard let scope = formatter.startOfScope(at: index) else {
                return XCTFail("Missing scope")
            }
            checkedScopes += 1
            XCTAssertFalse(project.hasInheritedResultBuilder(at: scope, in: formatter, visibleFrom: fileURL))
        }
        XCTAssertEqual(checkedScopes, 4)
    }

    func testCustomBuilderDefinitionAffectsFingerprint() throws {
        let ordinary = """
        enum Custom {}
        """
        let builder = """
        @resultBuilder enum Custom {}
        """
        let first = makeSourceFileIndex(from: ordinary, moduleIdentifiers: ["App"])
        let second = makeSourceFileIndex(from: builder, moduleIdentifiers: ["App"])
        XCTAssertEqual(first.typeDeclarations.first?.isResultBuilder, false)
        XCTAssertEqual(second.typeDeclarations.first?.isResultBuilder, true)
        XCTAssertEqual(try JSONDecoder().decode(SourceFileIndex.self, from: JSONEncoder().encode(second)), second)
        XCTAssertNotEqual(
            ProjectIndex(files: ["/Project/Input.swift": first]).fingerprint(for: [.declarations]),
            ProjectIndex(files: ["/Project/Input.swift": second]).fingerprint(for: [.declarations])
        )
    }

    func testResultBuilderClosureInference() throws {
        let declarations = """
        struct Ordinary {
            init(value: Int = 0, body: () -> Void) {}
        }
        struct Builder {
            init(@Custom body: () -> Void) {}
        }
        struct Ambiguous {
            init(body: () -> Void) {}
            init(@Custom body: () -> Int) {}
        }
        func perform(body: () -> Void, completion: () -> Void) {}
        func build(@Custom body: () -> Void) {}
        """
        let input = """
        Ordinary {
            let _ = work()
        }
        Ordinary(value: 1, body: {
            let _ = work()
        })
        Builder {
            let _ = work()
        }
        Ambiguous {
            let _ = work()
        }
        Unknown {
            let _ = work()
        }
        perform {
            let _ = work()
        } completion: {
            let _ = work()
        }
        build {
            let _ = work()
        }
        """
        let output = """
        Ordinary {
            _ = work()
        }
        Ordinary(value: 1, body: {
            _ = work()
        })
        Builder {
            let _ = work()
        }
        Ambiguous {
            let _ = work()
        }
        Unknown {
            let _ = work()
        }
        perform {
            _ = work()
        } completion: {
            _ = work()
        }
        build {
            let _ = work()
        }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.redundantLet], to: tokenize(input), with: .default, trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testResultBuilderClosureInferencePreservesUncertainCalls() {
        let declarations = """
        struct Ordinary {
            init(body: () -> Void) {}
        }
        struct Defaults {
            init(first: () -> Void = {}, @Custom last: () -> Void = {}) {}
        }
        """
        let input = """
        func example(Ordinary: (() -> Void) -> Void) {
            Ordinary { marker() }
        }
        Defaults { marker() }
        Unknown { marker() }
        private extension Ordinary {
            init(@Custom body: () -> Int) {}
        }
        Ordinary { marker() }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let formatter = Formatter(tokenize(input), context: FormattingContext(currentFileURL: fileURL, projectIndex: project))
        formatter.forEach(.identifier("marker")) { index, _ in
            XCTAssertTrue(formatter.isInResultBuilder(at: index))
        }
    }

    func testOrdinaryClosureInsideBuilderSupportsNestedIf() throws {
        let declarations = """
        struct Ordinary {
            init(body: () -> Void) {}
        }
        """
        let input = """
        UnknownBuilder {
            Ordinary {
                if first {
                    if second {
                        work()
                    }
                }
            }
        }
        """
        let output = """
        UnknownBuilder {
            Ordinary {
                if first, second {
                    work()
                }
            }
        }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.nestedIf], to: tokenize(input), with: .default, trackChanges: false, range: nil,
            context: FormattingContext(currentFileURL: fileURL, projectIndex: project)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output)
    }

    func testResultBuilderClosureInferenceRequiresEveryModule() {
        let declarations = """
        struct Ordinary {
            init(body: () -> Void) {}
        }
        """
        let input = """
        Ordinary { marker() }
        """
        let fileURL = URL(fileURLWithPath: "/Project/Calls.swift")
        let project = ProjectIndex(files: [
            fileURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App", "Other"]),
            "/Project/Declarations.swift": makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
        ])
        for context in [FormattingContext.empty, FormattingContext(currentFileURL: fileURL, projectIndex: project)] {
            let formatter = Formatter(tokenize(input), context: context)
            formatter.forEach(.identifier("marker")) { index, _ in
                XCTAssertTrue(formatter.isInResultBuilder(at: index))
            }
        }
    }

    func testParameterAttributesAffectDeclarationFingerprint() throws {
        let ordinary = """
        func perform<T>(body: () -> T) {}
        """
        let builder = """
        func perform<T>(@Custom body: () -> T) {}
        """
        let first = makeSourceFileIndex(from: ordinary, moduleIdentifiers: ["App"])
        let second = makeSourceFileIndex(from: builder, moduleIdentifiers: ["App"])
        XCTAssertEqual(first.functionDeclarations.first?.attributedArgumentIndices, [])
        XCTAssertEqual(second.functionDeclarations.first?.attributedArgumentIndices, [0])
        XCTAssertEqual(try JSONDecoder().decode(SourceFileIndex.self, from: JSONEncoder().encode(second)), second)
        XCTAssertNotEqual(
            ProjectIndex(files: ["/Project/Input.swift": first]).fingerprint(for: [.declarations]),
            ProjectIndex(files: ["/Project/Input.swift": second]).fingerprint(for: [.declarations])
        )
    }

    func testIndexesStaticPropertiesAndFailableInitializers() {
        let input = """
        struct Example {
            var instance: String
            static var shared: Int { 1 }
            init!() { instance = "" }
            init?(value: String) { instance = value }
            init(value: Int) { instance = "" }
        }
        """
        let index = makeSourceFileIndex(from: input, moduleIdentifiers: ["App"])
        XCTAssertEqual(index.propertyDeclarations.map(\.isStatic), [false, true])
        XCTAssertEqual(index.propertyDeclarations.map(\.type), ["String", "Int"])
        XCTAssertEqual(index.functionDeclarations.map(\.isFailable), [true, true, false])
    }

    func testProjectIndexProviderBuildsOnDemandAndReusesFeatures() {
        var requestedFeatures = [Set<ProjectContextFeature>]()
        let provider = ProjectIndexProvider { features in
            requestedFeatures.append(features)
            return ProjectIndex(files: [:])
        }

        XCTAssertTrue(requestedFeatures.isEmpty)
        XCTAssertNotNil(provider.index(requiring: [.declarations]))
        XCTAssertEqual(requestedFeatures, [[.declarations]])
        XCTAssertNotNil(provider.index(requiring: [.declarations]))
        XCTAssertEqual(requestedFeatures, [[.declarations]])
        XCTAssertNotNil(provider.index(requiring: [.functionReferences]))
        XCTAssertEqual(requestedFeatures, [
            [.declarations],
            [.declarations, .functionReferences],
        ])
    }

    func testProjectIndexProviderBuildsOutsideRequestingThread() {
        DispatchQueue.concurrentPerform(iterations: 2) { _ in
            let requestingThread = Thread.current
            let provider = ProjectIndexProvider { _ in
                XCTAssertNotEqual(Thread.current, requestingThread)
                return ProjectIndex(files: [:])
            }
            XCTAssertNotNil(provider.index(requiring: [.declarations]))
        }
    }

    func testConcurrentProjectIndexFeatureRequestsAreSatisfied() {
        let file = "/Project/File.swift"
        let source = """
        struct Example {}
        """
        let lock = NSLock()
        var builds = [Set<ProjectContextFeature>]()
        let requests: [Set<ProjectContextFeature>] = [
            [.declarations],
            [.declarations, .functionReferences],
            [.declarations, .functionReferences, .symbolReferences],
        ]
        let provider = ProjectIndexProvider { features in
            lock.lock()
            builds.append(features)
            lock.unlock()
            let summary = makeSourceFileIndex(
                from: source,
                moduleIdentifiers: ["App"],
                includeFunctionReferences: features.contains(.functionReferences),
                includeSymbolReferences: features.contains(.symbolReferences)
            )
            return ProjectIndex(files: [file: summary])
        }
        DispatchQueue.concurrentPerform(iterations: 30) { iteration in
            let features = requests[iteration % requests.count]
            let index = provider.index(requiring: features)
            XCTAssertNotNil(index)
            if features.contains(.functionReferences) {
                XCTAssertTrue(index?.files[file]?.includesFunctionReferences == true)
            }
            if features.contains(.symbolReferences) {
                XCTAssertTrue(index?.files[file]?.includesSymbolReferences == true)
            }
        }
        XCTAssertEqual(builds.last, requests.last)
        XCTAssertLessThanOrEqual(builds.count, requests.count)
        for (previous, next) in zip(builds, builds.dropFirst()) {
            XCTAssertTrue(previous.isStrictSubset(of: next))
        }
    }

    func testProjectIndexProviderCachesUnavailableIndex() {
        var builds = 0
        let provider = ProjectIndexProvider { _ in
            builds += 1
            return nil
        }
        XCTAssertNil(provider.index(requiring: [.declarations]))
        XCTAssertNil(provider.index(requiring: [.declarations]))
        XCTAssertEqual(builds, 1)
        XCTAssertNil(provider.index(requiring: [.functionReferences]))
        XCTAssertEqual(builds, 2)
    }

    func testParameterTypesAffectDeclarationFingerprint() throws {
        let first = """
        func consume(_ value: First) {}
        """
        let second = """
        func consume(_ value: Second) {}
        """
        let file = makeSourceFileIndex(from: first, moduleIdentifiers: ["App"])
        XCTAssertEqual(file.functionDeclarations.first?.argumentTypes, ["First"])
        let encoded = try JSONEncoder().encode(file)
        XCTAssertEqual(try JSONDecoder().decode(SourceFileIndex.self, from: encoded), file)
        XCTAssertNotEqual(
            ProjectIndex(files: ["/Project/Input.swift": file]).fingerprint(for: [.declarations]),
            ProjectIndex(files: ["/Project/Input.swift": makeSourceFileIndex(
                from: second, moduleIdentifiers: ["App"]
            )]).fingerprint(for: [.declarations])
        )
    }

    func testDeclarationFingerprintDoesNotDependOnFunctionReferences() {
        let source = "let callback = perform(value:)"
        let declarationsOnly = ProjectIndex(files: [
            "/Project/Input.swift": makeSourceFileIndex(
                from: source,
                moduleIdentifiers: ["App"],
                includeFunctionReferences: false
            ),
        ])
        let complete = ProjectIndex(files: [
            "/Project/Input.swift": makeSourceFileIndex(
                from: source,
                moduleIdentifiers: ["App"],
                includeFunctionReferences: true
            ),
        ])

        XCTAssertEqual(
            declarationsOnly.fingerprint(for: [.declarations]),
            complete.fingerprint(for: [.declarations])
        )
        XCTAssertNotEqual(declarationsOnly.fingerprint, complete.fingerprint)
    }

    func testConcurrentProjectIndexRequestsShareBuild() {
        let lock = NSLock()
        var buildCount = 0
        let buildStarted = DispatchSemaphore(value: 0)
        let finishBuild = DispatchSemaphore(value: 0)
        let provider = ProjectIndexProvider { _ in
            lock.lock()
            buildCount += 1
            lock.unlock()
            buildStarted.signal()
            finishBuild.wait()
            return ProjectIndex(files: [:])
        }
        let group = DispatchGroup()
        for _ in 0 ..< 8 {
            DispatchQueue.global().async(group: group) {
                _ = provider.index(requiring: [.declarations])
            }
        }

        XCTAssertEqual(buildStarted.wait(timeout: .now() + 1), .success)
        finishBuild.signal()
        XCTAssertEqual(group.wait(timeout: .now() + 1), .success)
        XCTAssertEqual(buildCount, 1)
    }

    func testProjectRootsForFilesAndNestedPackages() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": "",
            "Sources/A.swift": "",
            "Sources/B.swift": "",
            "Nested/Package.swift": "",
            "Nested/File.swift": "",
        ]) { directory in
            let inputs = ["Sources/A.swift", "Sources/B.swift", "Sources", "Nested/File.swift", "Nested"]
                .map { directory.appendingPathComponent($0) }
            let expected = Set(inputs.map { projectRoot(for: $0) })
            XCTAssertEqual(expected.count, 2)
            XCTAssertEqual(findProjectRoots(for: inputs), expected)
            XCTAssertEqual(findProjectRoots(for: []), [])
        }
    }

    func testProjectRootStopsAtFilesystemRoot() {
        let root = projectRoot(for: URL(fileURLWithPath: "/", isDirectory: true))

        XCTAssertEqual(root.url.path, "/")
        XCTAssertEqual(root.kind, .directory)
    }

    func testProjectRootStopsBeforeSharedTemporaryDirectory() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": "// Unrelated project marker",
            "Temporary/Input.swift": "struct Input {}",
        ]) { directory in
            let sourceDirectory = directory.appendingPathComponent("Temporary")
            let root = projectRoot(
                for: sourceDirectory.appendingPathComponent("Input.swift"),
                stoppingAt: [directory]
            )
            XCTAssertEqual(root.url.path, sourceDirectory.path)
            XCTAssertEqual(root.kind, .directory)
        }
    }

    func testProjectRootFindsProjectInsideTemporaryDirectory() throws {
        try withProjectIndexTmpDirectory([
            "Project/Package.swift": "// Package marker",
            "Project/Sources/Input.swift": "struct Input {}",
        ]) { directory in
            let root = projectRoot(
                for: directory.appendingPathComponent("Project/Sources/Input.swift"),
                stoppingAt: [directory]
            )
            XCTAssertEqual(root.url.path, directory.appendingPathComponent("Project").path)
            XCTAssertEqual(root.kind, .swiftPackage)
        }
    }

    func testProjectRootStopsAtResolvedTemporaryDirectory() throws {
        try withProjectIndexTmpDirectory([
            "Temporary/Package.swift": "// Unrelated project marker",
            "Temporary/Files/Input.swift": "struct Input {}",
        ]) { directory in
            let temporaryDirectory = directory.appendingPathComponent("Temporary")
            let alias = directory.appendingPathComponent("Alias")
            try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: temporaryDirectory)
            let sourceDirectory = temporaryDirectory.appendingPathComponent("Files").resolvingSymlinksInPath()
            let root = projectRoot(
                for: sourceDirectory.appendingPathComponent("Input.swift"),
                stoppingAt: [alias]
            )
            XCTAssertEqual(root.url.path, sourceDirectory.path)
            XCTAssertEqual(root.kind, .directory)
        }
    }

    func testProjectRootStopsBeforeCommonUserDirectories() {
        let manager = FileManager.default
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        let directories = [home, home.deletingLastPathComponent()] +
            manager.urls(for: .documentDirectory, in: .userDomainMask) +
            manager.urls(for: .downloadsDirectory, in: .userDomainMask) +
            manager.urls(for: .desktopDirectory, in: .userDomainMask)
        for directory in directories {
            let root = projectRoot(for: directory.appendingPathComponent("SwiftFormat-\(UUID()).swift"))
            XCTAssertEqual(root.url.path, directory.path)
            XCTAssertEqual(root.kind, .directory)
        }
    }

    func testProjectRootDoesNotTreatProjectFolderNamesAsBoundaries() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": "// Package marker",
            "Documents/Input.swift": "struct Input {}",
        ]) { directory in
            let root = projectRoot(for: directory.appendingPathComponent("Documents/Input.swift"))
            XCTAssertEqual(root.url.path, directory.path)
            XCTAssertEqual(root.kind, .swiftPackage)
        }
    }

    func testProjectRootBoundariesIncludeRedirectedEnvironmentDirectories() throws {
        try withProjectIndexTmpDirectory([:]) { directory in
            let names = ["USERPROFILE", "PUBLIC", "ProgramData", "APPDATA", "LOCALAPPDATA",
                         "TEMP", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                         "XDG_STATE_HOME", "XDG_RUNTIME_DIR"]
            let environment = Dictionary(uniqueKeysWithValues: names.map {
                ($0, directory.appendingPathComponent($0).path)
            })
            let paths = Set(projectRootSearchBoundaries(environment: environment).map(\.path))
            for path in environment.values {
                XCTAssert(paths.contains(path), "Missing boundary: \(path)")
            }
        }
    }

    func testProjectRootBoundariesIgnoreRelativeEnvironmentDirectories() {
        let boundaries = projectRootSearchBoundaries(environment: ["XDG_DATA_HOME": "relative", "APPDATA": ""])
        XCTAssertFalse(boundaries.contains { $0.lastPathComponent == "relative" })
    }

    #if os(Linux)
        func testProjectRootBoundariesUseXDGDefaults() {
            let home = URL(fileURLWithPath: "/home/test")
            let paths = Set(projectRootSearchBoundaries(homeDirectory: home, environment: [:]).map(\.path))
            for path in ["/home/test/.config", "/home/test/.local/share", "/home/test/.cache",
                         "/home/test/.local/state", "/etc/xdg", "/usr/local/share", "/usr/share"]
            {
                XCTAssert(paths.contains(path))
            }
        }

        func testProjectRootBoundariesHonorXDGSearchPaths() {
            let paths = Set(projectRootSearchBoundaries(environment: [
                "XDG_CONFIG_DIRS": "/custom/config:/other/config",
                "XDG_DATA_DIRS": "/custom/data:relative",
            ]).map(\.path))
            XCTAssert(paths.contains("/custom/config"))
            XCTAssert(paths.contains("/other/config"))
            XCTAssert(paths.contains("/custom/data"))
            XCTAssertFalse(paths.contains { $0.hasSuffix("/relative") })
        }
    #endif

    #if os(Windows)
        func testProjectRootBoundariesIgnoreWindowsPathCase() throws {
            try withProjectIndexTmpDirectory([
                "Package.swift": "// Unrelated project marker",
                "Files/Input.swift": "struct Input {}",
            ]) { directory in
                let root = projectRoot(
                    for: directory.appendingPathComponent("Files/Input.swift"),
                    stoppingAt: [URL(fileURLWithPath: directory.path.uppercased())]
                )
                XCTAssertEqual(root.kind, .directory)
            }
        }
    #endif

    func testProjectRootFallsBackToInputDirectory() throws {
        try withProjectIndexTmpDirectory([
            "Sources/Input.swift": "struct Input {}",
        ]) { directory in
            let sourceDirectory = directory.appendingPathComponent("Sources")
            let sourceFile = sourceDirectory.appendingPathComponent("Input.swift")
            let fileRoot = projectRoot(for: sourceFile)
            let directoryRoot = projectRoot(for: sourceDirectory)

            XCTAssertEqual(fileRoot.url.path, sourceDirectory.path)
            XCTAssertEqual(fileRoot.kind, .directory)
            XCTAssertEqual(directoryRoot.url.path, sourceDirectory.path)
            XCTAssertEqual(directoryRoot.kind, .directory)
        }
    }

    func testProjectRootIsSharedByTargetedFilesAndDirectories() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "struct Input {}",
        ]) { directory in
            let sourceDirectory = directory.appendingPathComponent("Sources/App")
            let sourceFile = sourceDirectory.appendingPathComponent("Input.swift")
            let fileRoot = projectRoot(for: sourceFile)
            let directoryRoot = projectRoot(for: sourceDirectory)

            XCTAssertEqual(fileRoot.url.path, directory.path)
            XCTAssertEqual(fileRoot.kind, .swiftPackage)
            XCTAssertEqual(directoryRoot.url.path, directory.path)
            XCTAssertEqual(directoryRoot.kind, .swiftPackage)
        }
    }

    func testProjectRootUsesGitRepositoryAsFallback() throws {
        try withProjectIndexTmpDirectory([
            ".git/config": "",
            "Sources/App/Input.swift": "struct Input {}",
        ]) { directory in
            let sourceFile = directory.appendingPathComponent("Sources/App/Input.swift")

            let root = projectRoot(for: sourceFile)

            XCTAssertEqual(root.url.path, directory.path)
            XCTAssertEqual(root.kind, .gitRepository)
        }
    }

    func testSourceFileIndexExtractsFunctionValueReferences() {
        let source = """
        let unlabeled = someMethod(_:)
        let labeled = Type.someMethod(value:options:)
        let call = someMethod(1)
        let keyPath = \\Type.someMethod
        let inferred = values.map(otherMethod)
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.functionReferences, [
            .init(name: "someMethod", argumentLabels: [nil], isUnqualifiedGlobal: true),
            .init(
                name: "someMethod",
                argumentLabels: ["value", "options"]
            ),
            .init(name: "someMethod", argumentLabels: nil),
            .init(name: "otherMethod", argumentLabels: nil, isUnqualifiedGlobal: true),
        ])
    }

    func testSourceFileIndexExtractsClassInheritance() {
        let source = """
        class Child<Element>: Module.Parent<Element>, SomeProtocol {}
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.classInheritances, [
            .init(
                className: "Child",
                inheritedTypes: ["Module.Parent", "Parent", "SomeProtocol"]
            ),
        ])
    }

    func testDeclarationFingerprintIncludesClassInheritance() {
        let base = ProjectIndex(files: [
            "/Project/Input.swift": makeSourceFileIndex(
                from: "class Child: Parent {}",
                moduleIdentifiers: ["App"]
            ),
        ])
        let changed = ProjectIndex(files: [
            "/Project/Input.swift": makeSourceFileIndex(
                from: "class Child: OtherParent {}",
                moduleIdentifiers: ["App"]
            ),
        ])

        XCTAssertNotEqual(
            base.fingerprint(for: [.declarations]),
            changed.fingerprint(for: [.declarations])
        )
    }

    func testSourceFileIndexExtractsTypeConformances() {
        let source = """
        struct Item: Identifiable, Module.Named {
            struct Detail: Hashable {}
        }
        enum Mode: String {}
        class Child: Parent {}
        actor Worker {}
        extension Item: Equatable {}
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.typeConformances, [
            .init(typeName: "Item", conformances: ["Identifiable", "Module.Named", "Named"]),
            .init(typeName: "Item.Detail", conformances: ["Hashable"]),
            .init(typeName: "Mode", conformances: ["String"]),
            .init(typeName: "Child", conformances: ["Parent"]),
            .init(typeName: "Worker", conformances: []),
            .init(typeName: "Item", conformances: ["Equatable"]),
        ])
    }

    func testSourceFileIndexExtractsProtocolInheritance() {
        let source = """
        protocol Refined: Base, Module.Other {}
        public protocol Plain {}
        fileprivate protocol Hidden: Base {}
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.protocolDeclarations, [
            .init(name: "Refined", inheritedProtocols: ["Base", "Module.Other", "Other"]),
            .init(name: "Plain", inheritedProtocols: []),
        ])
        XCTAssertEqual(index.typeConformances, [])
    }

    func testSourceFileIndexRecordsVisibilityOfTypesInExtensionsAndProtocols() {
        let index = makeSourceFileIndex(
            from: """
            public extension Foo {
                struct Inherited {
                    struct Nested {}
                }

                internal struct Explicit {}
            }

            private extension Foo {
                struct Hidden {}
            }

            private protocol Bar {}
            """,
            moduleIdentifiers: ["App"]
        )

        XCTAssertEqual(index.typeDeclarations, [
            .init(name: "Foo.Inherited", visibility: "public", isGeneric: true),
            .init(name: "Foo.Inherited.Nested", visibility: "internal", isGeneric: true),
            .init(name: "Foo.Explicit", visibility: "internal", isGeneric: true),
            .init(name: "Foo.Hidden", visibility: "fileprivate", isGeneric: true),
            .init(name: "Bar", visibility: "private", isProtocol: true),
        ])
    }

    func testSourceFileIndexRoundTripsConformancesThroughCodable() throws {
        let index = makeSourceFileIndex(
            from: """
            struct Item: Named {}
            protocol Named: Base {}
            typealias Action = () -> Void
            """,
            moduleIdentifiers: ["App"]
        )

        XCTAssertEqual(SourceFileIndex.cacheVersion, 17)
        XCTAssertEqual(try JSONDecoder().decode(
            SourceFileIndex.self,
            from: JSONEncoder().encode(index)
        ), index)
    }

    func testDeclarationFingerprintIncludesTypeConformancesAndProtocolInheritance() {
        func fingerprint(_ source: String) -> String {
            ProjectIndex(files: [
                "/Project/Input.swift": makeSourceFileIndex(from: source, moduleIdentifiers: ["App"]),
            ]).fingerprint(for: [.declarations])
        }

        XCTAssertNotEqual(
            fingerprint("extension Item: Named {}"),
            fingerprint("extension Item: Other {}")
        )
        XCTAssertNotEqual(
            fingerprint("protocol Named: Base {}"),
            fingerprint("protocol Named: Other {}")
        )
    }

    private func conformanceRequirementStatus(
        forType typeName: String = "Loader",
        isStatic: Bool = false,
        argumentLabels: [String?] = ["path"],
        in sources: [String]
    ) -> ProjectIndex.ConformanceRequirementStatus {
        let fileURLs = sources.indices.map { URL(fileURLWithPath: "/Project/Sources/App/File\($0).swift") }
        let projectIndex = ProjectIndex(files: Dictionary(uniqueKeysWithValues: zip(fileURLs, sources).map {
            ($0.path, makeSourceFileIndex(from: $1, moduleIdentifiers: ["App"]))
        }))
        return projectIndex.conformanceRequirementStatus(
            forType: typeName,
            functionName: "load",
            isStatic: isStatic,
            argumentLabels: argumentLabels,
            visibleFrom: fileURLs[0]
        )
    }

    func testConformanceRequirementStatusFindsRequirementsInProjectDeclarations() {
        let protocolSource = "protocol Base { func load(path: String) }"

        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Refined {}", protocolSource, "protocol Refined: Base {}",
        ]), .required)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader {}", protocolSource, "extension Loader: Base {}",
        ]), .required)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "class Loader: Child {}", "class Child: Parent {}", "class Parent: Base {}", protocolSource,
        ]), .required)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "class Loader: Parent {}", "class Parent { func load(path: String) {} }",
        ]), .required)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Equatable, Base {}", protocolSource,
        ]), .required)
    }

    func testConformanceRequirementStatusIsNotRequiredForOtherSignatures() {
        let protocolSource = "protocol Base { func load(path: String) }"

        XCTAssertEqual(conformanceRequirementStatus(in: ["struct Loader {}"]), .notRequired)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Base {}", "protocol Base { func reset() }",
        ]), .notRequired)
        XCTAssertEqual(conformanceRequirementStatus(argumentLabels: ["file"], in: [
            "struct Loader: Base {}", protocolSource,
        ]), .notRequired)
        XCTAssertEqual(conformanceRequirementStatus(isStatic: true, in: [
            "struct Loader: Base {}", protocolSource,
        ]), .notRequired)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: First {}", "protocol First: Second {}", "protocol Second: First {}",
        ]), .notRequired)
    }

    func testConformanceRequirementStatusIsUnknownForExternalOrAmbiguousDeclarations() {
        XCTAssertEqual(conformanceRequirementStatus(in: ["struct Loader: Equatable {}"]), .unknown)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Base {}", "protocol Base: Sendable {}",
        ]), .unknown)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Base {}", "protocol Base {}", "protocol Base {}",
        ]), .unknown)
        XCTAssertEqual(conformanceRequirementStatus(in: [
            "struct Loader: Base {}", "private protocol Base { func reset() }",
        ]), .unknown)
    }

    func testSourceFileIndexCanOmitFunctionReferences() throws {
        let source = """
        struct Example {
            var value = 0
            func perform(_ body: @autoclosure () -> Int) {}
        }
        let callback = Example.perform
        """
        let complete = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])
        let partial = makeSourceFileIndex(
            from: source,
            moduleIdentifiers: ["App"],
            includeFunctionReferences: false
        )
        XCTAssertTrue(complete.includesFunctionReferences)
        XCTAssertFalse(complete.functionReferences.isEmpty)
        var expected = complete
        expected.functionReferences = []
        expected.includesFunctionReferences = false
        XCTAssertEqual(partial, expected)
        XCTAssertEqual(try JSONDecoder().decode(
            SourceFileIndex.self,
            from: JSONEncoder().encode(partial)
        ), partial)

        let empty = makeSourceFileIndex(from: "", moduleIdentifiers: [])
        XCTAssertTrue(empty.includesFunctionReferences)
        XCTAssertTrue(empty.functionReferences.isEmpty)
    }

    func testSourceFileIndexHandlesNestedTypesInsideLocalTypes() {
        for nestedDeclaration in ["struct Nested {}", "struct Nested { let nested = 1 }"] {
            let source = """
            func example() {
                struct Local {
                    \(nestedDeclaration)
                    let value = 1
                    func get() -> Int { value }
                }
            }
            """
            let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])
            XCTAssertTrue(index.functionReferences.contains { $0.name == "value" })
        }
    }

    func testSourceFileIndexHandlesConditionalCompilationInsideLocalTypes() {
        for body in ["", "let debugValue = 1"] {
            let source = """
            func example() {
                struct Local {
                    #if DEBUG
                    \(body)
                    #endif
                    let value = 1
                    func get() -> Int { value }
                }
            }
            """
            let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])
            XCTAssertTrue(index.functionReferences.contains { $0.name == "value" })
        }
    }

    func testXcodeProjectModuleIdentifiersUseTargetMembership() throws {
        try withProjectIndexTmpDirectory([
            "App/App.swift": "struct App {}",
            "Shared/Shared.swift": "struct Shared {}",
            "Tests/AppTests.swift": "struct AppTests {}",
            "Example.xcodeproj/project.pbxproj": """
            // !$*UTF8*$!
            {
                objects = {
                    APP_FILE = { isa = PBXFileReference; path = App.swift; sourceTree = "<group>"; };
                    SHARED_FILE = { isa = PBXFileReference; path = Shared.swift; sourceTree = "<group>"; };
                    TEST_FILE = { isa = PBXFileReference; path = AppTests.swift; sourceTree = "<group>"; };
                    APP_BUILD = { isa = PBXBuildFile; fileRef = APP_FILE; };
                    SHARED_APP_BUILD = { isa = PBXBuildFile; fileRef = SHARED_FILE; };
                    SHARED_TEST_BUILD = { isa = PBXBuildFile; fileRef = SHARED_FILE; };
                    TEST_BUILD = { isa = PBXBuildFile; fileRef = TEST_FILE; };
                    ROOT_GROUP = {
                        isa = PBXGroup;
                        children = (APP_GROUP, SHARED_GROUP, TEST_GROUP,);
                        sourceTree = "<group>";
                    };
                    APP_GROUP = { isa = PBXGroup; children = (APP_FILE,); path = App; sourceTree = "<group>"; };
                    SHARED_GROUP = { isa = PBXGroup; children = (SHARED_FILE,); path = Shared; sourceTree = "<group>"; };
                    TEST_GROUP = { isa = PBXGroup; children = (TEST_FILE,); path = Tests; sourceTree = "<group>"; };
                    APP_SOURCES = { isa = PBXSourcesBuildPhase; files = (APP_BUILD, SHARED_APP_BUILD,); };
                    TEST_SOURCES = { isa = PBXSourcesBuildPhase; files = (SHARED_TEST_BUILD, TEST_BUILD,); };
                    APP_TARGET = { isa = PBXNativeTarget; buildPhases = (APP_SOURCES,); name = App; };
                    TEST_TARGET = { isa = PBXNativeTarget; buildPhases = (TEST_SOURCES,); name = AppTests; };
                };
            }
            """,
        ]) { directory in
            let root = ProjectRoot(url: directory, kind: .xcodeProject)
            let fileURLs = discoverSourceFiles(in: root)
            let identifiers = moduleIdentifiers(for: fileURLs, in: root)

            let projectPath = directory.appendingPathComponent("Example.xcodeproj").path
            XCTAssertEqual(
                identifiers[directory.appendingPathComponent("App/App.swift").path],
                ["\(projectPath):APP_TARGET"]
            )
            XCTAssertEqual(
                identifiers[directory.appendingPathComponent("Tests/AppTests.swift").path],
                ["\(projectPath):TEST_TARGET"]
            )
            XCTAssertEqual(
                identifiers[directory.appendingPathComponent("Shared/Shared.swift").path],
                ["\(projectPath):APP_TARGET", "\(projectPath):TEST_TARGET"]
            )

            let cacheURL = directory.appendingPathComponent("cache")
            let cache = ProjectModuleCache(cacheURL: cacheURL, roots: [root])
            try cache.save()
            XCTAssertFalse(FileManager.default.fileExists(atPath: projectIndexTablesURL(for: cacheURL).path))
            XCTAssertEqual(moduleIdentifiers(for: fileURLs, in: root, cache: cache), identifiers)
            try cache.save()
            let context = try XCTUnwrap(FileManager.default.contentsOfDirectory(
                at: projectIndexTablesURL(for: cacheURL), includingPropertiesForKeys: nil
            ).first)
            let modelURL = context.appendingPathComponent("modules.json")
            let timestamp = Date(timeIntervalSince1970: 1_000_000)
            try FileManager.default.setAttributes([.modificationDate: timestamp], ofItemAtPath: modelURL.path)
            let reloaded = ProjectModuleCache(cacheURL: cacheURL, roots: [root])
            XCTAssertEqual(moduleIdentifiers(for: fileURLs, in: root, cache: reloaded), identifiers)
            try reloaded.save()
            XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: modelURL.path)[.modificationDate] as? Date, timestamp)

            // A corrupt or incompatible model is disposable and is rebuilt from the project.
            let stored = try Data(contentsOf: modelURL)
            var incompatible = try XCTUnwrap(JSONSerialization.jsonObject(with: stored) as? [String: Any])
            incompatible["version"] = 0
            for data in try [Data("invalid".utf8), JSONSerialization.data(withJSONObject: incompatible)] {
                try data.write(to: modelURL)
                let recovered = ProjectModuleCache(cacheURL: cacheURL, roots: [root])
                XCTAssertEqual(moduleIdentifiers(for: fileURLs, in: root, cache: recovered), identifiers)
                try recovered.save()
                let rebuilt = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: modelURL)) as? [String: Any])
                XCTAssertEqual(rebuilt["version"] as? Int, 1)
                XCTAssertEqual(rebuilt["formatterVersion"] as? String, swiftFormatVersion)
            }

            let projectURL = directory.appendingPathComponent("Example.xcodeproj/project.pbxproj")
            let contents = try String(contentsOf: projectURL)
            try contents.replacingOccurrences(of: "files = (APP_BUILD, SHARED_APP_BUILD,)", with: "files = (APP_BUILD,)")
                .write(to: projectURL, atomically: true, encoding: .utf8)
            let updated = moduleIdentifiers(for: fileURLs, in: root, cache: reloaded)
            XCTAssertEqual(updated[directory.appendingPathComponent("Shared/Shared.swift").path], ["\(projectPath):TEST_TARGET"])
            try "invalid".write(to: projectURL, atomically: true, encoding: .utf8)
            XCTAssertTrue(moduleIdentifiers(for: fileURLs, in: root, cache: reloaded).isEmpty)
        }
    }

    func testXcodeProjectModuleIdentifiersUseSynchronizedGroupsAndExceptions() throws {
        try withProjectIndexTmpDirectory([
            "Sync/Included.swift": "struct Included {}",
            "Sync/Excluded.swift": "struct Excluded {}",
            "Sync/Shared.swift": "struct Shared {}",
            "Sync/PhaseOnly.swift": "struct PhaseOnly {}",
            "Example.xcodeproj/project.pbxproj": """
            // !$*UTF8*$!
            {
                objects = {
                    APP_EXCEPTIONS = {
                        isa = PBXFileSystemSynchronizedBuildFileExceptionSet;
                        membershipExceptions = (Excluded.swift, ExcludedFolder,);
                        target = APP_TARGET;
                    };
                    TEST_EXCEPTIONS = {
                        isa = PBXFileSystemSynchronizedBuildFileExceptionSet;
                        membershipExceptions = (Shared.swift,);
                        target = TEST_TARGET;
                    };
                    TEST_PHASE_EXCEPTIONS = {
                        isa = PBXFileSystemSynchronizedGroupBuildPhaseMembershipExceptionSet;
                        buildPhase = TEST_SOURCES;
                        membershipExceptions = (PhaseOnly.swift,);
                    };
                    SYNC_GROUP = {
                        isa = PBXFileSystemSynchronizedRootGroup;
                        exceptions = (APP_EXCEPTIONS, TEST_EXCEPTIONS, TEST_PHASE_EXCEPTIONS,);
                        path = Sync;
                        sourceTree = "<group>";
                    };
                    ROOT_GROUP = {
                        isa = PBXGroup;
                        children = (SYNC_GROUP,);
                        sourceTree = "<group>";
                    };
                    APP_SOURCES = { isa = PBXSourcesBuildPhase; files = (); };
                    TEST_SOURCES = { isa = PBXSourcesBuildPhase; files = (); };
                    APP_TARGET = {
                        isa = PBXNativeTarget;
                        buildPhases = (APP_SOURCES,);
                        fileSystemSynchronizedGroups = (SYNC_GROUP,);
                        name = App;
                    };
                    TEST_TARGET = {
                        isa = PBXNativeTarget;
                        buildPhases = (TEST_SOURCES,);
                        name = AppTests;
                    };
                };
            }
            """,
        ]) { directory in
            let root = ProjectRoot(url: directory, kind: .xcodeProject)
            let identifiers = moduleIdentifiers(for: discoverSourceFiles(in: root), in: root)
            let projectPath = directory.appendingPathComponent("Example.xcodeproj").path
            let app = "\(projectPath):APP_TARGET"
            let tests = "\(projectPath):TEST_TARGET"

            XCTAssertEqual(identifiers[directory.appendingPathComponent("Sync/Included.swift").path], [app])
            XCTAssertEqual(identifiers[directory.appendingPathComponent("Sync/Excluded.swift").path], [])
            XCTAssertEqual(identifiers[directory.appendingPathComponent("Sync/Shared.swift").path], [app, tests])
            XCTAssertEqual(identifiers[directory.appendingPathComponent("Sync/PhaseOnly.swift").path], [app, tests])

            let cacheURL = directory.appendingPathComponent("cache")
            let cache = ProjectModuleCache(cacheURL: cacheURL, roots: [root])
            XCTAssertEqual(moduleIdentifiers(for: discoverSourceFiles(in: root), in: root, cache: cache), identifiers)
            try cache.save()
            let added = directory.appendingPathComponent("Sync/Added.swift")
            let excluded = directory.appendingPathComponent("Sync/ExcludedFolder/Added.swift")
            try FileManager.default.createDirectory(at: excluded.deletingLastPathComponent(), withIntermediateDirectories: true)
            for file in [added, excluded] {
                try """
                struct Added {}
                """.write(to: file, atomically: true, encoding: .utf8)
            }
            let reloaded = ProjectModuleCache(cacheURL: cacheURL, roots: [root])
            let updated = moduleIdentifiers(for: discoverSourceFiles(in: root), in: root, cache: reloaded)
            XCTAssertEqual(updated[added.path], [app])
            XCTAssertEqual(updated[excluded.path], [])
            for (path, targets) in identifiers {
                XCTAssertEqual(updated[path], targets)
            }
        }
    }

    func testWorkspaceDiscoveryRetainsExplicitlyReferencedSkippedDirectories() throws {
        try withProjectIndexTmpDirectory([
            "Example.xcworkspace/contents.xcworkspacedata": """
            <Workspace version="1.0">
                <FileRef location="group:.build/Vendor/Vendor.xcodeproj"></FileRef>
                <FileRef location="group:Nested/Nested.xcodeproj"></FileRef>
            </Workspace>
            """,
            ".build/Vendor/Vendor.xcodeproj/project.pbxproj": "{}",
            ".build/Vendor/Vendor.swift": """
            struct Vendor {}
            """,
            "Nested/Nested.xcodeproj/project.pbxproj": "{}",
            "Nested/Nested.swift": """
            struct Nested {}
            """,
        ]) { directory in
            let files = discoverSourceFiles(in: ProjectRoot(url: directory, kind: .xcodeProject))
            XCTAssertEqual(Set(files), Set([".build/Vendor/Vendor.swift", "Nested/Nested.swift"].map { directory.appendingPathComponent($0) }))
            XCTAssertEqual(files.count, 2)
        }
    }

    func testXcodeWorkspaceDiscoversProjectsInNestedGroups() throws {
        try withProjectIndexTmpDirectory([
            "Example.xcworkspace/contents.xcworkspacedata": """
            <?xml version="1.0" encoding="UTF-8"?>
            <Workspace version="1.0">
                <Group location="group:Projects" name="Projects">
                    <FileRef location="group:App/App.xcodeproj"></FileRef>
                </Group>
            </Workspace>
            """,
            "Projects/App/Sources/App.swift": "struct App {}",
            "Projects/App/App.xcodeproj/project.pbxproj": """
            // !$*UTF8*$!
            {
                objects = {
                    APP_FILE = { isa = PBXFileReference; path = App.swift; sourceTree = "<group>"; };
                    APP_BUILD = { isa = PBXBuildFile; fileRef = APP_FILE; };
                    ROOT_GROUP = {
                        isa = PBXGroup;
                        children = (SOURCES_GROUP,);
                        sourceTree = "<group>";
                    };
                    SOURCES_GROUP = {
                        isa = PBXGroup;
                        children = (APP_FILE,);
                        path = Sources;
                        sourceTree = "<group>";
                    };
                    APP_SOURCES = { isa = PBXSourcesBuildPhase; files = (APP_BUILD,); };
                    APP_TARGET = { isa = PBXNativeTarget; buildPhases = (APP_SOURCES,); name = App; };
                };
            }
            """,
        ]) { directory in
            let root = ProjectRoot(url: directory, kind: .xcodeProject)
            let sourceURL = directory.appendingPathComponent("Projects/App/Sources/App.swift")
            let fileURLs = discoverSourceFiles(in: root)
            let identifiers = moduleIdentifiers(for: fileURLs, in: root)
            let projectPath = directory.appendingPathComponent("Projects/App/App.xcodeproj").path

            XCTAssertTrue(fileURLs.contains(sourceURL))
            XCTAssertEqual(identifiers[sourceURL.path], ["\(projectPath):APP_TARGET"])
        }
    }

    func testSwiftPackageModuleIdentifiersUseCustomTargetPaths() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": """
            // swift-tools-version:5.9
            import PackageDescription
            let package = Package(
                name: "Example",
                dependencies: [.package(path: "../Shared")],
                targets: [
                    .target(name: "Example", path: "Sources", exclude: ["Info.plist"]),
                    .executableTarget(name: "Tool", dependencies: ["Example"], path: "./Tool/"),
                    .testTarget(name: "ExampleTests", dependencies: ["Example"]),
                ]
            )
            """,
            "Sources/Formatter.swift": "struct Formatter {}",
            "Sources/Rules/Rule.swift": "struct Rule {}",
            "Tool/main.swift": "print(1)",
            "Tests/ExampleTests/FormatterTests.swift": "struct FormatterTests {}",
            "Scripts/build.swift": "print(1)",
        ]) { directory in
            let root = ProjectRoot(url: directory, kind: .swiftPackage)
            let identifiers = moduleIdentifiers(for: discoverSourceFiles(in: root), in: root)
            func module(_ path: String) -> Set<String>? {
                identifiers[directory.appendingPathComponent(path).standardizedFileURL.path]
            }
            let rootPath = directory.standardizedFileURL.path

            // Files directly under a custom target path and in its subdirectories share one module
            XCTAssertEqual(module("Sources/Formatter.swift"), ["\(rootPath):path:Sources"])
            XCTAssertEqual(module("Sources/Rules/Rule.swift"), ["\(rootPath):path:Sources"])
            XCTAssertEqual(module("Tool/main.swift"), ["\(rootPath):path:Tool"])
            // Targets without a custom path keep the conventional layout
            XCTAssertEqual(module("Tests/ExampleTests/FormatterTests.swift"), ["\(rootPath):Tests:ExampleTests"])
            XCTAssertNil(module("Scripts/build.swift"))
        }
    }

    func testSwiftPackageTargetPathsIgnorePackageDependencies() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": """
            let package = Package(
                name: "Example",
                dependencies: [.package(path: "Vendor/Shared"), .package(path: "../Other")],
                targets: [.target(name: "Example")]
            )
            """,
        ]) { directory in
            XCTAssertEqual(swiftPackageTargetPaths(in: directory), [])
        }
    }

    func testProjectIndexConfigurationHashesIncludePackageManifest() throws {
        try withProjectIndexTmpDirectory([
            "Package.swift": "// manifest",
        ]) { directory in
            let root = ProjectRoot(url: directory, kind: .swiftPackage)
            let manifestPath = directory.appendingPathComponent("Package.swift").standardizedFileURL.path
            XCTAssertEqual(projectIndexConfigurationHashes(for: [root])[manifestPath], computeHash("// manifest"))
        }
    }

    func testSourceFileIndexExtractsTypeMemberNames() {
        let source = """
        class Foo {
            let value = 1
            var computed: Int { value }
            static let shared = Foo()
            private let secret = 1
            fileprivate func hidden() {}
            func run() {}
            class func make() -> Foo { Foo() }

            struct Nested {
                var nestedValue = 1
            }
        }

        extension Foo {
            var extensionValue: Int { value }
            static func extensionFunction() {}
            #if DEBUG
                func debugOnly() {}
            #endif
        }

        private extension Foo {
            func privateExtensionFunction() {}
        }
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.typeMembers, [
            .init(
                typeName: "Foo",
                instanceMembers: ["computed", "run", "value"],
                staticMembers: ["make", "shared"]
            ),
            .init(typeName: "Foo.Nested", instanceMembers: ["nestedValue"], staticMembers: []),
            .init(
                typeName: "Foo",
                instanceMembers: ["debugOnly", "extensionValue"],
                staticMembers: ["extensionFunction"]
            ),
        ])
    }

    func testSourceFileIndexExtractsAutoclosureFunctionSignatures() {
        let source = """
        func expect(_ expression: @autoclosure () -> Bool) {}
        func require(message: String, _ expression: @escaping @autoclosure () async -> Bool) {}
        func evaluate(_ expression: () -> Bool) {}
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.functionDeclarations, [
            .init(name: "expect", argumentLabels: [nil], autoclosureArgumentIndices: [0], argumentTypes: ["@autoclosure () -> Bool"]),
            .init(name: "require", argumentLabels: ["message", nil], autoclosureArgumentIndices: [1],
                  argumentTypes: ["String", "@escaping @autoclosure () async -> Bool"]),
            .init(
                name: "evaluate",
                argumentLabels: [nil],
                closureArgumentIndices: [0],
                autoclosureArgumentIndices: [],
                argumentTypes: ["() -> Bool"]
            ),
        ])
    }

    func testProjectIndexReturnsUnqualifiedAccessWarningFunctionsVisibleFromFile() {
        let source = """
        class Foo {
            @warn_unqualified_access
            func foo() {}

            @warn_unqualified_access @discardableResult
            static func `default`() -> Int { 0 }

            @warn_unqualified_access
            private func bar() {}

            func baz() {}
        }

        private extension Foo {
            @warn_unqualified_access
            func quux() {}
        }
        """
        let fooURL = URL(fileURLWithPath: "/Project/Sources/App/Foo.swift")
        let appURL = URL(fileURLWithPath: "/Project/Sources/App/App.swift")
        let otherURL = URL(fileURLWithPath: "/Project/Sources/Other/Other.swift")
        let projectIndex = ProjectIndex(files: [
            fooURL.path: makeSourceFileIndex(from: source, moduleIdentifiers: ["App"]),
            appURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
            otherURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["Other"]),
        ])

        XCTAssertEqual(
            projectIndex.unqualifiedAccessWarningFunctionNames(visibleFrom: fooURL),
            ["foo", "default", "bar", "quux"]
        )
        XCTAssertEqual(projectIndex.unqualifiedAccessWarningFunctionNames(visibleFrom: appURL), ["foo", "default"])
        XCTAssertEqual(projectIndex.unqualifiedAccessWarningFunctionNames(visibleFrom: otherURL), [])
    }

    func testSourceFileIndexExtractsClosureFunctionSignatures() {
        let source = """
        func perform(value: Int, completion: () -> Void) {}
        func optional(completion: (() -> Void)?) {}
        func evaluate(_ expression: @autoclosure () -> Bool) {}
        func identity(value: Int) -> Int { value }
        struct Worker {
            func run(completion: () -> Void) {}
        }
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.functionDeclarations, [
            .init(
                name: "perform",
                argumentLabels: ["value", "completion"],
                closureArgumentIndices: [1],
                autoclosureArgumentIndices: [],
                argumentTypes: ["Int", "() -> Void"]
            ),
            .init(
                name: "optional",
                argumentLabels: ["completion"],
                closureArgumentIndices: [0],
                autoclosureArgumentIndices: [],
                argumentTypes: ["(() -> Void)?"]
            ),
            .init(name: "evaluate", argumentLabels: [nil], autoclosureArgumentIndices: [0], argumentTypes: ["@autoclosure () -> Bool"]),
            .init(name: "identity", argumentLabels: ["value"], autoclosureArgumentIndices: [], returnType: "Int", argumentTypes: ["Int"]),
            .init(
                name: "run",
                declaringType: "Worker",
                argumentLabels: ["completion"],
                closureArgumentIndices: [0],
                autoclosureArgumentIndices: [],
                argumentTypes: ["() -> Void"]
            ),
        ])
    }

    func testSourceFileIndexExtractsCallableSignatures() {
        let source = """
        public func load(_ path: String, retries: Int = 3) {}
        struct Worker {
            package static func make(configuration: Configuration = .default) -> Worker { Worker() }
            init(value: Int = 0) {}
            subscript(index: Int) -> Int { index }
            private func hidden() {}
            func outer() {
                func local() {}
            }
        }
        private extension Worker {
            func extensionHidden() {}
        }
        """

        let index = makeSourceFileIndex(from: source, moduleIdentifiers: ["App"])

        XCTAssertEqual(index.functionDeclarations, [
            .init(
                name: "load",
                visibility: Visibility.public.rawValue,
                argumentLabels: [nil, "retries"],
                defaultArgumentIndices: [1],
                autoclosureArgumentIndices: [],
                argumentTypes: ["String", "Int"]
            ),
            .init(
                name: "make",
                declaringType: "Worker",
                isStatic: true,
                visibility: Visibility.package.rawValue,
                argumentLabels: ["configuration"],
                defaultArgumentIndices: [0],
                autoclosureArgumentIndices: [],
                returnType: "Worker",
                argumentTypes: ["Configuration"]
            ),
            .init(
                name: "init",
                kind: .initializer,
                declaringType: "Worker",
                argumentLabels: ["value"],
                defaultArgumentIndices: [0],
                autoclosureArgumentIndices: [],
                argumentTypes: ["Int"]
            ),
            .init(
                name: "subscript",
                kind: .subscriptDeclaration,
                declaringType: "Worker",
                argumentLabels: ["index"],
                autoclosureArgumentIndices: [],
                returnType: "Int",
                argumentTypes: ["Int"]
            ),
            .init(
                name: "outer",
                declaringType: "Worker",
                argumentLabels: [],
                autoclosureArgumentIndices: [],
                argumentTypes: []
            ),
        ])
    }

    func testProjectIndexIdentifiesUnambiguousTrailingClosureSignatures() {
        let sourceURL = URL(fileURLWithPath: "/Project/Sources/App/Functions.swift")
        let callURL = URL(fileURLWithPath: "/Project/Sources/App/Call.swift")
        let projectIndex = ProjectIndex(files: [
            sourceURL.path: makeSourceFileIndex(
                from: """
                func perform(value: Int, completion: () -> Void) {}
                func ambiguous(value: Int, completion: () -> Void) {}
                func ambiguous(value: Int, handler: () -> Void) {}
                func evaluate(expression: @autoclosure () -> Bool) {}
                """,
                moduleIdentifiers: ["App"]
            ),
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
        ])

        XCTAssertTrue(projectIndex.supportsTrailingClosure(
            functionNamed: "perform",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["value", "completion"],
            visibleFrom: callURL
        ))
        XCTAssertFalse(projectIndex.supportsTrailingClosure(
            functionNamed: "ambiguous",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["value", "completion"],
            visibleFrom: callURL
        ))
        XCTAssertFalse(projectIndex.supportsTrailingClosure(
            functionNamed: "evaluate",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["expression"],
            visibleFrom: callURL
        ))
    }

    func testProjectIndexResolvesCallsWithDefaultArguments() throws {
        let declarationsURL = URL(fileURLWithPath: "/Project/Sources/App/Functions.swift")
        let callURL = URL(fileURLWithPath: "/Project/Sources/App/Call.swift")
        let projectIndex = ProjectIndex(files: [
            declarationsURL.path: makeSourceFileIndex(
                from: """
                func perform(value: Int = 0, completion: () -> Void) {}
                struct Worker {
                    func run(value: Int = 0, completion: () -> Void) {}
                    static func make(value: Int = 0, completion: () -> Void) {}
                }
                """,
                moduleIdentifiers: ["App"]
            ),
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
        ])

        let freeFunction = try XCTUnwrap(projectIndex.resolveFunctionCall(
            named: "perform",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
        XCTAssertEqual(freeFunction.matches.map(\.parameterIndices), [[1]])

        XCTAssertNotNil(projectIndex.resolveFunctionCall(
            named: "run",
            receiver: .instance(type: "Worker"),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
        XCTAssertNotNil(projectIndex.resolveFunctionCall(
            named: "make",
            receiver: .type("Worker"),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
        XCTAssertNil(projectIndex.resolveFunctionCall(
            named: "run",
            receiver: .type("Worker"),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
    }

    func testProjectIndexDoesNotResolveAmbiguousOverloads() {
        let declarationsURL = URL(fileURLWithPath: "/Project/Sources/App/Functions.swift")
        let callURL = URL(fileURLWithPath: "/Project/Sources/App/Call.swift")
        let projectIndex = ProjectIndex(files: [
            declarationsURL.path: makeSourceFileIndex(
                from: """
                func perform(value: Int, completion: () -> Void) {}
                func perform(value: String, completion: () -> Void) {}
                """,
                moduleIdentifiers: ["App"]
            ),
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
        ])

        XCTAssertNil(projectIndex.resolveFunctionCall(
            named: "perform",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["value", "completion"],
            visibleFrom: callURL
        ))
    }

    func testProjectIndexReturnsTypeMembersFromCurrentModuleOnly() {
        let typeURL = URL(fileURLWithPath: "/Project/Sources/App/Type.swift")
        let extensionURL = URL(fileURLWithPath: "/Project/Sources/App/Extension.swift")
        let libraryURL = URL(fileURLWithPath: "/Project/Sources/Library/Library.swift")
        let projectIndex = ProjectIndex(files: [
            typeURL.path: makeSourceFileIndex(
                from: "struct Foo { var value = 1; static var shared = 2 }",
                moduleIdentifiers: ["App"]
            ),
            extensionURL.path: makeSourceFileIndex(
                from: "extension Foo { func run() {}; static func make() {} }",
                moduleIdentifiers: ["App"]
            ),
            libraryURL.path: makeSourceFileIndex(
                from: "struct Foo { var libraryValue = 1 }",
                moduleIdentifiers: ["Library"]
            ),
        ])

        XCTAssertEqual(
            projectIndex.memberNamesByType(visibleFrom: extensionURL),
            .init(
                instance: ["Foo": ["run", "value"]],
                staticOrClass: ["Foo": ["make", "shared"]]
            )
        )
        XCTAssertEqual(
            projectIndex.memberNamesByType(visibleFrom: libraryURL),
            .init(instance: ["Foo": ["libraryValue"]])
        )
        XCTAssertEqual(
            projectIndex.memberNamesByType(visibleFrom: URL(fileURLWithPath: "/unknown.swift")),
            .empty
        )
    }

    func testProjectIndexReturnsRenameableDeclarationsFromCurrentModuleOnly() throws {
        let callURL = URL(fileURLWithPath: "/Project/Sources/App/Call.swift")
        let appURL = URL(fileURLWithPath: "/Project/Sources/App/App.swift")
        let libraryURL = URL(fileURLWithPath: "/Project/Sources/Library/Library.swift")
        let projectIndex = ProjectIndex(files: [
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
            appURL.path: makeSourceFileIndex(
                from: "struct AppReciever {}",
                moduleIdentifiers: ["App"]
            ),
            libraryURL.path: makeSourceFileIndex(
                from: "struct LibraryReciever {}",
                moduleIdentifiers: ["Library"]
            ),
        ])

        let names = try XCTUnwrap(projectIndex.declarationNames(upTo: .internal, visibleFrom: callURL))
        XCTAssertTrue(names.eligible.contains("AppReciever"))
        XCTAssertFalse(names.declared.contains("LibraryReciever"))
    }

    func testTypesInPublicOrPackageExtensionsAreNotInternal() {
        let callURL = URL(fileURLWithPath: "/Project/Call.swift")
        let projectIndex = ProjectIndex(files: [
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App"]),
            "/Project/Declarations.swift": makeSourceFileIndex(
                from: """
                package struct Outer {}
                public extension Outer {
                    struct PublicInner {}
                }
                package extension Outer {
                    struct PackageInner {}
                }
                extension Outer {
                    struct InternalInner {}
                }
                """,
                moduleIdentifiers: ["App"]
            ),
        ])

        XCTAssertFalse(projectIndex.isInternalType(named: "Outer.PublicInner", from: callURL))
        XCTAssertFalse(projectIndex.isInternalType(named: "Outer.PackageInner", from: callURL))
        XCTAssertTrue(projectIndex.isInternalType(named: "Outer.InternalInner", from: callURL))
    }

    func testProjectIndexRequiresFactsInEveryModuleForSharedFiles() {
        let callURL = URL(fileURLWithPath: "/Project/Shared/Call.swift")
        let appURL = URL(fileURLWithPath: "/Project/App/App.swift")
        let sharedURL = URL(fileURLWithPath: "/Project/Shared/Declarations.swift")
        let projectIndex = ProjectIndex(files: [
            callURL.path: makeSourceFileIndex(from: "", moduleIdentifiers: ["App", "Library"]),
            appURL.path: makeSourceFileIndex(
                from: """
                struct AppType { var appValue = 0 }
                func appVerify(_ expression: @autoclosure () -> Bool) {}
                func appPerform(completion: () -> Void) {}
                """,
                moduleIdentifiers: ["App"]
            ),
            sharedURL.path: makeSourceFileIndex(
                from: """
                struct SharedType { var sharedValue = 0 }
                func sharedVerify(_ expression: @autoclosure () -> Bool) {}
                func sharedPerform(completion: () -> Void) {}
                """,
                moduleIdentifiers: ["App", "Library"]
            ),
        ])

        XCTAssertFalse(projectIndex.isInternalType(named: "AppType", from: callURL))
        XCTAssertTrue(projectIndex.isInternalType(named: "SharedType", from: callURL))
        XCTAssertFalse(projectIndex.supportsTrailingClosure(
            functionNamed: "appPerform",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
        XCTAssertTrue(projectIndex.supportsTrailingClosure(
            functionNamed: "sharedPerform",
            receiver: .unqualified(declaringType: nil, isStatic: false),
            argumentLabels: ["completion"],
            visibleFrom: callURL
        ))
        XCTAssertEqual(
            projectIndex.memberNamesByType(visibleFrom: callURL),
            .init(instance: ["SharedType": ["sharedValue"]])
        )
    }

    func testGenericTypeContextAffectsDeclarationFingerprint() {
        let concrete = """
        struct Transform {}
        """
        let generic = """
        struct Transform<String> {}
        """
        let first = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: concrete, moduleIdentifiers: ["App"]),
        ])
        let second = ProjectIndex(files: [
            "/Project/Types.swift": makeSourceFileIndex(from: generic, moduleIdentifiers: ["App"]),
        ])
        XCTAssertNotEqual(first.fingerprint(for: [.declarations]), second.fingerprint(for: [.declarations]))
    }
}
