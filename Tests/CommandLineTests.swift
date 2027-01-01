//
//  CommandLineTests.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 10/01/2017.
//  Copyright 2017 Nick Lockwood
//
//  Distributed under the permissive MIT license
//  Get the latest version from here:
//
//  https://github.com/nicklockwood/SwiftFormat
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

import XCTest
@testable import SwiftFormat

private func createTmpFile(
    _ path: String,
    contents: String,
    in baseDirectory: URL = URL(fileURLWithPath: NSTemporaryDirectory())
) throws -> URL {
    let url = baseDirectory.appendingPathComponent(path)
    let directory = url.deletingLastPathComponent()
    if !FileManager.default.fileExists(atPath: directory.path) {
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }
    try contents.write(to: url, atomically: true, encoding: .utf8)
    return url
}

private func withTmpFile(_ path: String? = nil, contents: String, fn: (URL) -> Void) throws {
    let path = path ?? (UUID().uuidString + ".swift")
    try withTmpDirectory([path: contents]) { directory in
        fn(directory.appendingPathComponent(path))
    }
}

private func withTmpFiles(_ files: [String: String], fn: (URL) throws -> Void) throws {
    try withTmpDirectory(files) { directory in
        for path in files.keys {
            let url = directory.appendingPathComponent(path)
            if ["swift", "md"].contains(url.pathExtension) {
                try fn(url)
            }
        }
    }
}

private func withTmpDirectory(_ files: [String: String], fn: (URL) throws -> Void) throws {
    let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for (path, contents) in files {
        _ = try createTmpFile(path, contents: contents, in: directory)
    }
    try fn(directory)
}

private func readSourceIndexes(at url: URL) throws -> [String: SourceFileIndex] {
    struct Cache: Decodable { let sourceIndexes: [String: SourceFileIndex] }
    var result = [String: SourceFileIndex]()
    let manager = FileManager.default
    let tables = projectIndexTablesURL(for: url)
    for context in (try? manager.contentsOfDirectory(at: tables, includingPropertiesForKeys: nil)) ?? [] {
        let manifest = try JSONDecoder().decode(ProjectIndexSnapshotCache.Manifest.self, from: Data(contentsOf: context.appendingPathComponent("manifest.json")))
        for snapshot in manifest.partitions.values {
            let sources = try JSONDecoder().decode([String: SourceFileIndex].self, from: Data(contentsOf: context.appendingPathComponent(snapshot.generation).appendingPathComponent("sources.json")))
            for (path, index) in sources {
                let prefix = path.commonPrefix(with: url.deletingLastPathComponent().path)
                result[String(path.dropFirst(prefix.count))] = index
            }
        }
    }
    for file in (try? manager.contentsOfDirectory(at: projectIndexFilesURL(for: url), includingPropertiesForKeys: nil)) ?? [] {
        try result.merge(JSONDecoder().decode(Cache.self, from: Data(contentsOf: file)).sourceIndexes) { _, local in local }
    }
    return result
}

private struct TestSnapshot: Decodable {
    let version: Int
    let files: [String: String]
}

private func readSnapshot(at url: URL) throws -> TestSnapshot {
    try JSONDecoder().decode(TestSnapshot.self, from: Data(contentsOf: url))
}

final class CommandLineTests: XCTestCase {
    func testByteOrderMark() {
        XCTAssertEqual(Unicode.Scalar.byteOrderMark, "\u{FEFF}")
    }

    func testHasLeadingByteOrderMark() {
        let bom = String(Unicode.Scalar.byteOrderMark)
        XCTAssertTrue(bom.hasLeadingByteOrderMark)
        XCTAssertTrue((bom + "let x = 1").hasLeadingByteOrderMark)
        XCTAssertFalse(("x" + bom).hasLeadingByteOrderMark)
        XCTAssertFalse("".hasLeadingByteOrderMark)
    }

    func testReadSourceFileReturnsContiguousUTF8() throws {
        let text = String(repeating: "let word = \"café🎉\"\n", count: 64)
        let url = try createTestFile("Unicode.swift", contents: text)
        let source = try readSourceFile(at: url)
        XCTAssertTrue(source.isContiguousUTF8)
        XCTAssertEqual(Array(source.utf8), Array(text.utf8))
    }

    func testReadSourceFilePreservesBytesAndHash() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString + ".swift")
        defer { try? FileManager.default.removeItem(at: url) }
        let text = "let café = \"☕️\"\r\n"
        let utf8BOM = Data([0xEF, 0xBB, 0xBF])
        let samples = [
            Data(), Data(text.utf8), utf8BOM, utf8BOM + Data(text.utf8),
            utf8BOM + utf8BOM + Data(text.utf8),
            Data([0xFF, 0xFE, 0x61, 0]), Data([0xFF, 0xFE, 0, 0, 0x61, 0, 0, 0]),
            Data([0x61, 0, 0x62]), Data([0xC0, 0x80]), Data([0xA9]),
        ]
        for data in samples {
            try data.write(to: url)
            try assertSourceFileMatchesFoundation(at: url)
        }
    }

    private func assertSourceFileMatchesFoundation(at url: URL) throws {
        if let expected = try? String(contentsOf: url) {
            let actual = try readSourceFile(at: url)
            XCTAssertEqual(Array(actual.utf8), Array(expected.utf8))
            XCTAssertEqual(computeHash(actual), computeHash(expected))
        } else {
            XCTAssertThrowsError(try readSourceFile(at: url))
        }
    }

    #if os(macOS)
        func testReadSourceFilePreservesEncodingMetadata() throws {
            let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString + ".swift")
            defer { try? FileManager.default.removeItem(at: url) }
            let samples = [
                // The same bytes are valid in both UTF-8 and ISO Latin 1.
                (Data("let café = 1\n".utf8), "iso-8859-1;513"),
                // The encoding attribute conflicts with the UTF-16 byte order mark.
                (Data([0xFF, 0xFE, 0x61, 0]), "utf-8;134217984"),
            ]
            for (data, encoding) in samples {
                try data.write(to: url, options: .atomic)
                let result = encoding.withCString {
                    setxattr(url.path, "com.apple.TextEncoding", $0, strlen($0), 0, 0)
                }
                if result != 0, errno == ENOTSUP {
                    throw XCTSkip("The temporary volume does not support extended attributes.")
                }
                XCTAssertEqual(result, 0)
                try assertSourceFileMatchesFoundation(at: url)
            }
        }
    #endif

    private let temporaryDirectory = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent(UUID().uuidString)

    private func createTestFile(_ path: String, contents: String) throws -> URL {
        try createTmpFile(path, contents: contents, in: temporaryDirectory)
    }

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: temporaryDirectory.path) {
            try FileManager.default.removeItem(at: temporaryDirectory)
        }
        try super.tearDownWithError()
    }

    // MARK: stdin

    func testStdin() {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, "func foo() {\n    bar()\n}\n")
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo()\n"
            case 2:
                return "{\n"
            case 3:
                return "bar()\n"
            case 4:
                return "}"
            default:
                return nil
            }
        }
        _ = processArguments([""], in: "")
        readCount = 0
        _ = processArguments(["", "stdin"], in: "")
    }

    func testStdinOutputTokens() {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, """
                {"tokens":[\
                {"string":"func","type":"keyword"},\
                {"string":" ","type":"space"},\
                {"string":"foo","type":"identifier"},\
                {"string":"(","type":"startOfScope"},\
                {"string":")","type":"endOfScope"},\
                {"string":" ","type":"space"},\
                {"string":"{","type":"startOfScope"},\
                {"originalLine":2,"string":"\\n","type":"linebreak"},\
                {"string":"    ","type":"space"},\
                {"string":"bar","type":"identifier"},\
                {"string":"(","type":"startOfScope"},\
                {"string":")","type":"endOfScope"},\
                {"string":" ","type":"space"},\
                {"operatorType":"infix","string":"+","type":"operator"},\
                {"string":" ","type":"space"},\
                {"string":"baaz","type":"identifier"},\
                {"string":"(","type":"startOfScope"},\
                {"string":")","type":"endOfScope"},\
                {"string":" ","type":"space"},\
                {"operatorType":"infix","string":"+","type":"operator"},\
                {"string":" ","type":"space"},\
                {"numberType":"integer","string":"25","type":"number"},\
                {"originalLine":3,"string":"\\n","type":"linebreak"},\
                {"string":"}","type":"endOfScope"},\
                {"originalLine":4,"string":"\\n","type":"linebreak"}\
                ],"version":"\(swiftFormatVersion)"}
                """)
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo()\n"
            case 2:
                return "{\n"
            case 3:
                return "bar() + baaz() + 25\n"
            case 4:
                return "}"
            default:
                return nil
            }
        }

        _ = processArguments(["", "stdin", "--outputtokens"], in: "")
    }

    func testExcludeStdinPath() throws {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, "func foo() {\n}\n")
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo() {\n"
            case 2:
                return "}\n"
            default:
                return nil
            }
        }
        try withTmpFile(contents: "") { url in
            _ = processArguments([
                "",
                "stdin",
                "--stdinpath", url.path,
                "--exclude", url.path,
            ], in: "")
        }
    }

    func testExcludeStdinPath2() throws {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, "func foo() {\n}\n")
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo() {\n"
            case 2:
                return "}\n"
            default:
                return nil
            }
        }
        try withTmpFiles([
            ".swiftformat": "--exclude *",
            "foo.swift": "",
        ]) { url in
            _ = processArguments([
                "",
                "stdin",
                "--stdinpath", url.path,
            ], in: "")
        }
    }

    func testExcludeStdinPath3() throws {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, "func foo() {\n}\n")
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo() {\n"
            case 2:
                return "}\n"
            default:
                return nil
            }
        }
        try withTmpFiles([
            ".swiftformat": "--exclude foo",
            "foo/bar/baz.swift": "",
        ]) { url in
            _ = processArguments([
                "",
                "stdin",
                "--stdinpath", url.path,
            ], in: "")
        }
    }

    func testUnexcludeStdinPath() throws {
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                XCTAssertEqual(message, "func foo() {}\n")
            case .error, .warning:
                XCTFail()
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo() {\n"
            case 2:
                return "}\n"
            default:
                return nil
            }
        }
        try withTmpFiles([
            ".swiftformat": """
            --exclude foo
            --unexclude **/baz.*
            """,
            "foo/bar/baz.swift": "",
        ]) { url in
            _ = processArguments([
                "",
                "stdin",
                "--stdinpath", url.path,
            ], in: "")
        }
    }

    func testUnchangedFormattingCacheIsNotRewritten() throws {
        try withTmpDirectory(["Input.swift": "let input = 1\n"]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Input.swift --rules indent --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let original = try Data(contentsOf: cacheURL)
            let timestamp = Date(timeIntervalSince1970: 1_000_000)
            try FileManager.default.setAttributes([.modificationDate: timestamp], ofItemAtPath: cacheURL.path)

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try Data(contentsOf: cacheURL), original)
            XCTAssertEqual(
                try FileManager.default.attributesOfItem(atPath: cacheURL.path)[.modificationDate] as? Date,
                timestamp
            )
        }
    }

    // MARK: help

    func testOptionsHelpText() {
        for option in Descriptors.all {
            XCTAssertFalse(
                option.help.contains("\n"),
                "Help for option --\(option.argumentName) contains linebreak"
            )
        }
    }

    func testHelpOptionsImplemented() {
        CLI.print = { message, _ in
            if message.hasPrefix("--") {
                let name = String(message["--".endIndex ..< message.endIndex]).components(separatedBy: " ")[0]
                XCTAssertTrue(commandLineArguments.contains(name), name)
            }
        }
        printHelp(as: .content)
    }

    func testHelpOptionsDocumented() {
        var arguments = Set(commandLineArguments).subtracting(deprecatedArguments)
        CLI.print = { allHelpMessage, _ in
            allHelpMessage
                .components(separatedBy: "\n")
                .forEach { message in
                    if message.hasPrefix("--") {
                        let name = String(message["--".endIndex ..< message.endIndex]).components(separatedBy: " ")[0]
                        XCTAssert(arguments.contains(name), "Unknown option --\(name) in help")
                        arguments.remove(name)
                    }
                }
        }
        printHelp(as: .content)
        printOptions(as: .content)
        XCTAssert(arguments.isEmpty, "\(arguments.joined(separator: ",")) not listed in help")
    }

    func testRedundantDefaultsInHelpOptionsDescriptions() {
        var descriptions = [String]()
        CLI.print = { message, _ in
            descriptions += message
                .components(separatedBy: "\n")
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        printOptions(as: .content)
        for description in descriptions {
            XCTAssertFalse(description.contains("\"default\"") && description.contains("(default)"),
                           "Found both 'default' and '(default)' in option description: \(description)")
        }
    }

    func testHelpOptionFormatting() {
        let shortOption = OptionDescriptor(
            argumentName: "option",
            displayName: "option",
            help: "Short option description",
            keyPath: \.fragment
        )

        let mediumOption = OptionDescriptor(
            argumentName: "option-medium",
            displayName: "option-medium",
            help: "Option with a medium name and description length",
            keyPath: \.fragment
        )

        let optionWithArgs = OptionDescriptor(
            argumentName: "option-with-args",
            displayName: "option-with-args",
            help: "Option description with arguments:",
            keyPath: \.fragment
        )

        let longOption = OptionDescriptor(
            argumentName: "option-with-longer-name",
            displayName: "option-with-longer-name",
            help: """
            This is a longer option with a name over the original 16 character limit, \
            and a help text over the original 80 character limit.
            """,
            keyPath: \.fragment
        )

        CLI.print = { output, _ in
            guard !output.isEmpty else { return }
            XCTAssertEqual(output, """
            --option           Short option description
            --option-medium    Option with a medium name and description length
            --option-with-args Option description with arguments: "true" or "false" (default)
            --option-with-longer-name
                               This is a longer option with a name over the original 16 character limit, and a help text over the original 80 character limit.
            """)
        }

        printOptions([shortOption, mediumOption, optionWithArgs, longOption], as: .content)
    }

    // MARK: cache

    func testDefaultCacheLocationIsSharedByTargetedFilesAndDirectories() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "struct Input {}",
        ]) { directory in
            let cacheDirectory = directory.appendingPathComponent("Caches")
            let location = CacheLocation.projectScoped(cacheDirectory)
            let sourceDirectory = directory.appendingPathComponent("Sources/App")
            let sourceFile = sourceDirectory.appendingPathComponent("Input.swift")

            XCTAssertEqual(
                location.url(for: projectRoot(for: sourceFile)),
                location.url(for: projectRoot(for: sourceDirectory))
            )
        }
    }

    func testDefaultCacheLocationDiffersBetweenProjects() {
        let cacheDirectory = URL(fileURLWithPath: "/Caches")
        let firstRoot = ProjectRoot(
            url: URL(fileURLWithPath: "/Projects/First"),
            kind: .gitRepository
        )
        let secondRoot = ProjectRoot(
            url: URL(fileURLWithPath: "/Projects/Second"),
            kind: .gitRepository
        )

        XCTAssertNotEqual(
            CacheLocation.projectScoped(cacheDirectory).url(for: firstRoot),
            CacheLocation.projectScoped(cacheDirectory).url(for: secondRoot)
        )
    }

    func testUnclassifiedProjectsShareDefaultCacheLocation() {
        let cacheDirectory = URL(fileURLWithPath: "/Caches")
        let firstRoot = ProjectRoot(
            url: URL(fileURLWithPath: "/Projects/First"),
            kind: .directory
        )
        let secondRoot = ProjectRoot(
            url: URL(fileURLWithPath: "/Projects/Second"),
            kind: .directory
        )

        XCTAssertEqual(
            CacheLocation.projectScoped(cacheDirectory).url(for: firstRoot),
            CacheLocation.projectScoped(cacheDirectory).url(for: secondRoot)
        )
    }

    func testProjectScopedCacheWritesOneFilePerProject() throws {
        try withTmpDirectory([
            "First/Package.swift": "// Package marker",
            "First/Sources/App/Input.swift": "struct First {}\n",
            "Second/Package.swift": "// Package marker",
            "Second/Sources/App/Input.swift": "struct Second {}\n",
        ]) { directory in
            let cacheDirectory = directory.appendingPathComponent("Caches")
            try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
            let inputURLs = ["First", "Second"].map {
                directory.appendingPathComponent("\($0)/Sources/App/Input.swift")
            }
            CLI.print = { _, _ in }

            let (_, errors) = processInput(
                inputURLs,
                andWriteToOutput: nil,
                options: Options(
                    fileOptions: .default,
                    formatOptions: .default,
                    rules: ["indent"]
                ),
                overrides: [:],
                lineRange: nil,
                verbose: false,
                dryrun: false,
                lint: false,
                lenient: false,
                cacheLocation: .projectScoped(cacheDirectory),
                projectIndexMode: .disabled,
                snapshotMode: .discover(defaultURL: nil),
                reporter: nil
            )

            XCTAssertTrue(errors.isEmpty)
            let cacheFiles = try FileManager.default.contentsOfDirectory(
                at: cacheDirectory,
                includingPropertiesForKeys: nil
            )
            XCTAssertEqual(cacheFiles.count, 2)
            XCTAssertTrue(cacheFiles.allSatisfy {
                $0.lastPathComponent.hasPrefix(projectCacheFilePrefix) && $0.pathExtension == "cache"
            })
        }
    }

    func testUnchangedCacheIsNotRewritten() throws {
        for mode in ["auto", "disabled"] {
            try withTmpDirectory([
                "Package.swift": """
                // Package marker
                """,
                "Other.swift": """
                public struct Foo {}
                """,
                "Input.swift": """
                extension Foo {
                    public func bar() {}
                }
                """,
            ]) { directory in
                let cacheURL = directory.appendingPathComponent("swiftformat.cache")
                let arguments = "Input.swift --rules redundantPublic --project-index \(mode) --cache \(cacheURL.path) --quiet"
                CLI.print = { _, _ in }
                XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
                // Warm the cache after any formatting changes in the first run.
                XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
                let indexURL = projectIndexCacheURL(for: cacheURL)
                let indexContents = try? Data(contentsOf: indexURL)
                let contents = try Data(contentsOf: cacheURL)
                let timestamp = Date(timeIntervalSince1970: 1_000_000)
                try FileManager.default.setAttributes([.modificationDate: timestamp], ofItemAtPath: cacheURL.path)

                if indexContents != nil {
                    try FileManager.default.setAttributes([.modificationDate: timestamp], ofItemAtPath: indexURL.path)
                }
                XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)

                if let indexContents {
                    XCTAssertEqual(try Data(contentsOf: indexURL), indexContents)
                    XCTAssertEqual(
                        try FileManager.default.attributesOfItem(atPath: indexURL.path)[.modificationDate] as? Date,
                        timestamp
                    )
                }
                XCTAssertEqual(try Data(contentsOf: cacheURL), contents)
                XCTAssertEqual(
                    try FileManager.default.attributesOfItem(atPath: cacheURL.path)[.modificationDate] as? Date,
                    timestamp
                )
                let cache = try XCTUnwrap(JSONSerialization.jsonObject(with: contents) as? [String: Any])
                XCTAssertNil(cache["isDirty"])
            }
        }
    }

    func testFormattingWithoutIndexRequestsLeavesIndexCacheUnloaded() throws {
        try withTmpDirectory([
            "Input.swift": """
            func foo() {
            print(1)
            }
            """,
        ]) { directory in
            let inputURL = directory.appendingPathComponent("Input.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let indexURL = projectIndexCacheURL(for: cacheURL)
            // Loading an obsolete index would invalidate and rewrite it, even if no summaries were added.
            let obsoleteIndex = """
            {"projectIndexVersion":0,"sourceIndexes":{}}
            """
            try obsoleteIndex.write(to: indexURL, atomically: true, encoding: .utf8)
            CLI.print = { _, _ in }
            for mode in ["auto", "disabled"] {
                let input = """
                func foo() {
                print(1)
                }
                """
                try input.write(to: inputURL, atomically: true, encoding: .utf8)
                // No overload candidates: even the file-local index must remain lazy.
                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "Input.swift --rules indent,redundantOverload --project-index \(mode) --cache \(cacheURL.path) --quiet"
                ), .ok)
                XCTAssertNotEqual(try String(contentsOf: inputURL), input)
                XCTAssertEqual(try String(contentsOf: indexURL), obsoleteIndex)
                let cache = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any])
                XCTAssertNil(cache["sourceIndexes"])
            }
        }
    }

    func testCombinedCacheIsReplacedWithFormattingOnlyCache() throws {
        try withTmpDirectory([
            "Input.swift": """
            struct Foo {}
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let legacyCache: [String: Any] = [
                "swiftFormatVersion": swiftFormatVersion,
                "projectIndexVersion": SourceFileIndex.cacheVersion,
                "formatting": [:],
                "projectIndexDependencies": [:],
                "sourceIndexes": ["unused": ["contentHash": "old"]],
            ]
            try JSONSerialization.data(withJSONObject: legacyCache).write(to: cacheURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Input.swift --rules indent --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any])
            XCTAssertEqual(cache["cacheVersion"] as? Int, 1)
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: projectIndexCacheURL(for: cacheURL).path))
        }
    }

    func testInvalidProjectIndexCacheIsRebuilt() throws {
        try withTmpDirectory([
            "Package.swift": """
            // Package marker
            """,
            "Type.swift": """
            public struct Foo {}
            """,
            "Input.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let indexURL = projectIndexCacheURL(for: cacheURL)
            CLI.print = { _, _ in }
            for contents in [
                """
                {"projectIndexVersion":0,"sourceIndexes":{}}
                """,
                """
                invalid JSON
                """,
            ] {
                try? FileManager.default.removeItem(at: projectIndexTablesURL(for: cacheURL))
                try contents.write(to: indexURL, atomically: true, encoding: .utf8)
                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "Input.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
                ), .ok)
                let indexes = try readSourceIndexes(at: cacheURL)
                XCTAssertTrue(indexes.keys.contains { $0.hasSuffix("/Type.swift") })
                XCTAssertFalse(FileManager.default.fileExists(atPath: indexURL.path))
            }
        }
    }

    func testCacheVersionChangesAreSavedWithoutFormattingUpdates() throws {
        try withTmpDirectory([
            "Input.swift": """
            func foo() {
            print(1)
            }
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }
            for key in ["swiftFormatVersion", "projectIndexVersion"] {
                var cache: [String: Any] = [
                    "cacheVersion": 1,
                    "swiftFormatVersion": swiftFormatVersion,
                    "projectIndexVersion": SourceFileIndex.cacheVersion,
                    "formatting": [:],
                    "projectIndexDependencies": [:],
                ]
                cache[key] = key == "swiftFormatVersion" ? "old" : 0
                try JSONSerialization.data(withJSONObject: cache).write(to: cacheURL)

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "Input.swift --dry-run --rules indent --project-index disabled --cache \(cacheURL.path) --quiet"
                ), .ok)

                cache = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any])
                XCTAssertEqual(cache["swiftFormatVersion"] as? String, swiftFormatVersion)
                XCTAssertEqual(cache["projectIndexVersion"] as? Int, SourceFileIndex.cacheVersion)
                XCTAssertEqual((cache["formatting"] as? [String: Any])?.count, 0)
            }
        }
    }

    func testChangedProjectIndexIsSaved() throws {
        try withTmpDirectory([
            "Package.swift": """
            // Package marker
            """,
            "Input.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
            "Other.swift": """
            public struct Foo {}
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Input.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let previous = try readSourceIndexes(at: cacheURL)
            let updatedSource = """
            struct Foo {}
            """
            try updatedSource.write(to: directory.appendingPathComponent("Other.swift"), atomically: true, encoding: .utf8)

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)

            let indexes = try readSourceIndexes(at: cacheURL)
            XCTAssertNotEqual(indexes, previous)
            let index = try XCTUnwrap(indexes.first { $0.key.hasSuffix("/Other.swift") }?.value)
            XCTAssertEqual(index.contentHash, computeHash(updatedSource))
        }
    }

    func testHashIsFasterThanFormatting() throws {
        let sourceFile = URL(fileURLWithPath: #file)
        let source = try String(contentsOf: sourceFile, encoding: .utf8)
        let hash = computeHash(source + ";")

        let hashTime = timeEvent { _ = computeHash(source) == hash }
        let formatTime = try timeEvent { _ = try format(source) }
        XCTAssertLessThan(hashTime, formatTime)
    }

    func testCacheHit() {
        let input = "let foo = bar"
        XCTAssertEqual(computeHash(input), computeHash(input))
    }

    func testCacheMiss() {
        let input = "let foo = bar"
        let output = "let foo = bar\n"
        XCTAssertNotEqual(computeHash(input), computeHash(output))
    }

    func testCachePotentialFalsePositive() {
        let input = "let foo = bar;"
        let output = "let foo = bar\n"
        XCTAssertNotEqual(computeHash(input), computeHash(output))
    }

    func testCachePotentialFalsePositive2() {
        let input = """
        import Foo
        import Bar

        """
        let output = """
        import Bar
        import Foo

        """
        XCTAssertNotEqual(computeHash(input), computeHash(output))
    }

    func testUnsupportedCacheFormatIsDiscarded() throws {
        try withTmpDirectory([
            "Input.swift": "let foo = bar\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            try JSONEncoder().encode(["legacy-entry": "legacy-value"]).write(to: cacheURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Input.swift --rules indent --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertEqual(cache["swiftFormatVersion"] as? String, swiftFormatVersion)
            XCTAssertEqual(cache["projectIndexVersion"] as? Int, SourceFileIndex.cacheVersion)
            let formatting = try XCTUnwrap(cache["formatting"] as? [String: Any])
            XCTAssertEqual(formatting.count, 1)
            XCTAssertNil(formatting["legacy-entry"])
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testCacheSupportsMultipleConfigurationsInOneProject() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/First/.swiftformat": "--indent 2",
            "Sources/First/Input.swift": "func first() {\nprint(1)\n}\n",
            "Sources/Second/.swiftformat": "--indent 4",
            "Sources/Second/Input.swift": "func second() {\nprint(2)\n}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/First/Input.swift Sources/Second/Input.swift --rules indent --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            let formatting = try XCTUnwrap(cache["formatting"] as? [String: [String: String]])
            XCTAssertEqual(formatting.count, 2)
            XCTAssertEqual(formatting.values.flatMap(\.keys).count, 2)
        }
    }

    func testCachePrunesPreviousConfigurationsOnlyForSelectedFile() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "public struct Foo {}",
            "Sources/App/First.swift": """
            extension Foo {
                public func first() {}
            }
            """,
            "Sources/App/Second.swift": """
            extension Foo {
                public func second() {}
            }
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/First.swift Sources/App/Second.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
            ), .ok)

            var cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            var formatting = try XCTUnwrap(cache["formatting"] as? [String: [String: String]])
            let firstConfiguration = try XCTUnwrap(formatting.first {
                $0.value.keys.contains { $0.hasSuffix("/First.swift") }
            })
            let firstPath = try XCTUnwrap(firstConfiguration.value.keys.first)
            let secondPath = try XCTUnwrap(formatting.values.flatMap(\.keys).first { $0.hasSuffix("/Second.swift") })
            var dependencies = try XCTUnwrap(cache["projectIndexDependencies"] as? [String: [String: Any]])
            XCTAssertEqual(dependencies.count, 2)

            // A decoded cache may contain more than one previous configuration for a file.
            formatting["stale-configuration"] = firstConfiguration.value
            dependencies["stale-configuration"] = dependencies[firstConfiguration.key]
            cache["formatting"] = formatting
            cache["projectIndexDependencies"] = dependencies
            try JSONSerialization.data(withJSONObject: cache).write(to: cacheURL)

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/First.swift --rules indent --indent 2 --cache \(cacheURL.path) --quiet"
            ), .ok)

            cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            formatting = try XCTUnwrap(cache["formatting"] as? [String: [String: String]])
            dependencies = try XCTUnwrap(cache["projectIndexDependencies"] as? [String: [String: Any]])
            XCTAssertEqual(formatting.values.flatMap(\.keys).sorted(), [firstPath, secondPath].sorted())
            XCTAssertNil(formatting[firstConfiguration.key])
            XCTAssertNil(formatting["stale-configuration"])
            XCTAssertEqual(dependencies.values.flatMap(\.keys), [secondPath])
            XCTAssertEqual(Set(cache.keys), [
                "cacheVersion", "swiftFormatVersion", "projectIndexVersion", "formatting", "projectIndexDependencies",
            ])
        }
    }

    func testProjectIndexSnapshotBypassesSourceSummaryCache() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "public struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let sourceCacheURL = projectIndexCacheURL(for: cacheURL)
            let arguments = "Sources/App/Extension.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let tablesURL = projectIndexTablesURL(for: cacheURL)
            let urls = try XCTUnwrap(FileManager.default.enumerator(at: tablesURL, includingPropertiesForKeys: nil))
                .allObjects.compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
            let originalTables = try urls.map { try Data(contentsOf: $0) }
            // Force formatting to run, while retaining the validated query tables.
            try FileManager.default.removeItem(at: cacheURL)
            try Data("corrupt source summaries".utf8).write(to: sourceCacheURL)
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: sourceCacheURL), "corrupt source summaries")
            XCTAssertEqual(try urls.map { try Data(contentsOf: $0) }, originalTables)
            XCTAssertTrue(try String(contentsOf: directory.appendingPathComponent("Sources/App/Extension.swift"))
                .contains("public func bar"))
        }
    }

    func testProjectIndexReusesCachedSourceSummaryForUnchangedFile() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "public struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Extension.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)

            var sourceIndexes = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(readSourceIndexes(at: cacheURL))) as? [String: Any])
            var cache: [String: Any] = ["projectIndexVersion": SourceFileIndex.cacheVersion]
            let typeKey = try XCTUnwrap(sourceIndexes.keys.first(where: { $0.hasSuffix("/Type.swift") }))
            var sourceIndex = try XCTUnwrap(sourceIndexes[typeKey] as? [String: Any])
            XCTAssertNil(sourceIndex["schemaVersion"])
            var declarations = try XCTUnwrap(sourceIndex["typeDeclarations"] as? [[String: Any]])
            declarations[0]["visibility"] = "internal"
            sourceIndex["typeDeclarations"] = declarations
            sourceIndexes[typeKey] = sourceIndex
            cache["sourceIndexes"] = sourceIndexes
            try JSONSerialization.data(withJSONObject: cache).write(to: projectIndexCacheURL(for: cacheURL))
            try FileManager.default.removeItem(at: projectIndexTablesURL(for: cacheURL))

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), """
            extension Foo {
                func bar() {}
            }
            """)
        }
    }

    func testProjectIndexOmitsFunctionReferencesWhenUnused() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Functions.swift": """
            public struct Worker {}
            func perform(value: Int) {}
            """,
            "Sources/App/Use.swift": """
            extension Worker {
                public func bar() {}
            }
            let callback = perform(value:)
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantPublic,linebreakAtEndOfFile --cache \(cacheURL.path) --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            extension Worker {
                public func bar() {}
            }
            let callback = perform(value:)

            """)

            let sourceIndexes = try readSourceIndexes(at: cacheURL)
            XCTAssertFalse(sourceIndexes.isEmpty)
            for index in sourceIndexes.values {
                XCTAssertFalse(index.includesFunctionReferences)
                XCTAssertTrue(index.functionReferences.isEmpty)
            }
        }
    }

    func testProjectIndexUpdatesFunctionReferenceRequirements() throws {
        let input = """
        struct Worker {
            func perform(value: Int, count: Int) {}

            func perform(value: Int) {
                perform(value: value, count: 1)
            }
        }
        """
        let output = """
        struct Worker {
            func perform(value: Int, count: Int = 1) {}
        }

        """
        for projectIndexMode in ["auto", "disabled"] {
            try withTmpDirectory([
                "Package.swift": "// Package marker",
                "Sources/App/Overloads.swift": input,
                "Sources/App/Marker.swift": """
                public struct Marker {}
                """,
                "Sources/App/Extension.swift": """
                extension Marker {
                    public func marker() {}
                }
                """,
                "Sources/App/References.swift": """
                let callback = Worker().perform(value:)
                """,
            ]) { directory in
                let overloadsURL = directory.appendingPathComponent("Sources/App/Overloads.swift")
                let referencesURL = directory.appendingPathComponent("Sources/App/References.swift")
                let cacheURL = directory.appendingPathComponent("swiftformat.cache")
                let arguments = "Sources/App/Overloads.swift --cache \(cacheURL.path) --quiet"
                CLI.print = { _, _ in }

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "\(arguments) Sources/App/Extension.swift --rules redundantPublic,linebreakAtEndOfFile --project-index \(projectIndexMode)"
                ), .ok)
                let partialIndexes = try readSourceIndexes(at: cacheURL)
                XCTAssertEqual(partialIndexes.isEmpty, projectIndexMode == "disabled")
                XCTAssertTrue(partialIndexes.values.allSatisfy { !$0.includesFunctionReferences })

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "\(arguments) --rules redundantOverload"
                ), .ok)
                XCTAssertEqual(try String(contentsOf: overloadsURL), input + "\n")

                try """
                let number = 1
                """.write(to: referencesURL, atomically: true, encoding: .utf8)

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "\(arguments) --rules redundantOverload"
                ), .ok)
                XCTAssertEqual(try String(contentsOf: overloadsURL), output)
                let completeIndexes = try readSourceIndexes(at: cacheURL)
                XCTAssertTrue(completeIndexes.values.allSatisfy(\.includesFunctionReferences))

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "\(arguments) --rules redundantPublic"
                ), .ok)
                let refreshedIndexes = try readSourceIndexes(at: cacheURL)
                XCTAssertTrue(refreshedIndexes.values.allSatisfy(\.includesFunctionReferences))
                XCTAssertEqual(Set(refreshedIndexes.keys), Set(completeIndexes.keys))
                XCTAssertEqual(CLI.run(in: directory.path, with: "\(arguments) --rules redundantPublic"), .ok)
                XCTAssertEqual(try readSourceIndexes(at: cacheURL), refreshedIndexes)
            }
        }
    }

    func testProjectIndexFunctionReferencesUseEffectiveRules() throws {
        let input = """
        struct Worker {
            func perform(value: Int, count: Int) {}

            func perform(value: Int) {
                perform(value: value, count: 1)
            }
        }
        """
        let configurations = [
            [
                ".swiftformat": "--rules redundantPublic",
                "Sources/App/Selected/.swiftformat": "--enable redundantOverload",
            ],
            [
                ".swiftformat": """
                --rules redundantPublic

                [Selected]
                --filter **/Selected/*.swift
                --enable redundantOverload
                """,
            ],
        ]
        for configuration in configurations {
            let files = configuration.merging([
                "Package.swift": "// Package marker",
                "Sources/App/First.swift": """
                let number = 1
                """,
                "Sources/App/Selected/Overloads.swift": input,
                "Sources/App/References.swift": """
                let callback = Worker().perform(value:)
                """,
            ]) { _, value in value }
            try withTmpDirectory(files) { directory in
                let overloadsURL = directory.appendingPathComponent("Sources/App/Selected/Overloads.swift")
                let cacheURL = directory.appendingPathComponent("swiftformat.cache")
                CLI.print = { _, _ in }

                XCTAssertEqual(CLI.run(
                    in: directory.path,
                    with: "Sources/App/First.swift Sources/App/Selected/Overloads.swift --cache \(cacheURL.path) --quiet"
                ), .ok)
                XCTAssertEqual(try String(contentsOf: overloadsURL), input)
                let indexes = try readSourceIndexes(at: cacheURL)
                XCTAssertFalse(indexes.isEmpty)
                XCTAssertTrue(indexes.values.allSatisfy(\.includesFunctionReferences))
                XCTAssertTrue(indexes.values.contains { index in
                    index.functionReferences.contains { $0.name == "perform" }
                })
            }
        }
    }

    func testProjectIndexIsNotBuiltWhenEnabledRulesDoNotUseIt() throws {
        try withTmpDirectory([
            "Sources/App/Input.swift": "struct Foo {}\n",
            "Sources/App/Other.swift": "struct Bar {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules indent --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            let formatting = try XCTUnwrap(cache["formatting"] as? [String: Any])
            XCTAssertEqual(formatting.count, 1)
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testConcurrentWarmCacheProjectIndexRequestsDoNotStarveBuild() throws {
        var files = [
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "public struct Foo {}\n",
        ]
        for index in 0 ..< 80 {
            files["Sources/App/Extensions/Extension\(index).swift"] = """
            extension Foo {
                public func value\(index)() {}
            }
            """
        }

        try withTmpDirectory(files) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App --rules redundantPublic --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
        }
    }

    func testProjectIndexIsNotBuiltUntilAProjectAwareRuleNeedsIt() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "let value = 1\n",
            "Sources/App/Other.swift": "struct Other {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantPublic,redundantSelf,trailingClosures --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
            XCTAssertEqual((cache["projectIndexDependencies"] as? [String: Any])?.count, 0)

            try "struct Updated {}\n".write(
                to: directory.appendingPathComponent("Sources/App/Other.swift"),
                atomically: true,
                encoding: .utf8
            )
            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantPublic,redundantSelf,trailingClosures --cache \(cacheURL.path) --quiet"
            ), .ok)
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexIsNotBuiltForRedundantSelfInFragmentMode() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "self.value = value\n",
            "Sources/App/Other.swift": "struct Other {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantSelf --fragment true --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexIsNotBuiltForFileScopedCommonTypos() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "private let retrievedValue = 1\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules commonTypos --typo-visibility file --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexIsNotBuiltForFileScopedAcronyms() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "private let userID = 1\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules acronyms --acronym-visibility file --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexPreservesClassSubclassedInAnotherFile() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Parent.swift": "class Parent {}\n",
            "Sources/App/Child.swift": "class Child: Parent {}\n",
        ]) { directory in
            let parentURL = directory.appendingPathComponent("Sources/App/Parent.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Parent.swift --rules preferFinalClasses --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: parentURL), "class Parent {}\n")
        }
    }

    func testSubclassChangeInvalidatesPreferFinalClassesCache() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Parent.swift": "class Parent {}\n",
            "Sources/App/Child.swift": "class Child: Parent {}\n",
        ]) { directory in
            let parentURL = directory.appendingPathComponent("Sources/App/Parent.swift")
            let childURL = directory.appendingPathComponent("Sources/App/Child.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Parent.swift --rules preferFinalClasses --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: parentURL), "class Parent {}\n")

            try "class Unrelated {}\n".write(to: childURL, atomically: true, encoding: .utf8)

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: parentURL), "final class Parent {}\n")
        }
    }

    func testPrivatePreferFinalClassCandidateDoesNotBuildProjectIndex() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "private class Example {}\n",
            "Sources/App/Other.swift": "class Other {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules preferFinalClasses --cache \(cacheURL.path) --quiet"
            ), .ok)
            // Formatting a private class does not require an index.
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testFileScopedRedundantOverloadCachesOnlyCurrentFileIndex() throws {
        let input = """
        private struct Example {
            func foo(bar _: Int, baz _: Int) -> Int {
                5
            }

            func foo(bar: Int) -> Int {
                foo(bar: bar, baz: 0)
            }

            func test() {
                let baz: Int? = 7
                _ = baz.map(foo)
            }
        }
        """
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": input,
            "Sources/App/Other.swift": "struct Other {}\n",
        ]) { directory in
            let inputURL = directory.appendingPathComponent("Sources/App/Input.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantOverload --overload-visibility file --cache \(cacheURL.path) --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: inputURL), input)

            let sourceIndexes = try readSourceIndexes(at: cacheURL)
            XCTAssertEqual(sourceIndexes.count, 1)
            XCTAssertTrue(try XCTUnwrap(readSourceIndexes(at: cacheURL).values.first).includesFunctionReferences)
        }
    }

    func testFileInputWithStdoutOutputPrintsFormattedSource() throws {
        let input = "func foo() {\n print(1)\n}\n"
        try withTmpDirectory(["foo.swift": input]) { directory in
            var rawOutput = [String]()
            var warnings = [String]()
            CLI.print = { message, type in
                switch type {
                case .raw: rawOutput.append(message)
                case .warning: warnings.append(message)
                default: break
                }
            }
            XCTAssertEqual(
                CLI.run(in: directory.path, with: "foo.swift --output stdout --rules indent --cache ignore"),
                .ok
            )
            XCTAssertEqual(rawOutput, ["func foo() {\n    print(1)\n}\n"])
            XCTAssert(warnings.contains { $0.contains("No Swift version was specified") })
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("foo.swift")), input)
        }
    }

    func testPreparedInputsPreserveNestedOptionsAndOutputPaths() throws {
        let input = """
        func foo() {
         print(1)
        }
        """
        try withTmpDirectory([
            "Input/.swiftformat": "--indent 2\n--exclude Ignored.swift",
            "Input/A.swift": input,
            "Input/Ignored.swift": "invalid source {",
            "Input/Nested/.swiftformat": "--indent 3",
            "Input/Nested/B.swift": input,
        ]) { directory in
            var configurations = [String]()
            CLI.print = { message, _ in
                if message.contains("Reading config file") {
                    configurations.append(message)
                }
            }
            XCTAssertEqual(CLI.run(in: directory.path, with: "Input --output Output --rules indent --cache ignore"), .ok)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Input/A.swift")), input)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Output/A.swift")), """
            func foo() {
              print(1)
            }
            """)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Output/Nested/B.swift")), """
            func foo() {
               print(1)
            }
            """)
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("Output/Ignored.swift").path))
            XCTAssertEqual(configurations.count, 2)
        }
    }

    func testFileLocalIndexDoesNotReadOrRewriteLegacyCache() throws {
        let input = """
        private struct Example {
            func foo(bar _: Int, baz _: Int) -> Int { 5 }
            func foo(bar: Int) -> Int { foo(bar: bar, baz: 0) }
            func test() { let callback = foo(bar:); _ = callback }
        }
        """
        try withTmpDirectory(["A.swift": input, "B.swift": input]) { directory in
            let cacheURL = directory.appendingPathComponent("cache")
            let legacyURL = projectIndexCacheURL(for: cacheURL)
            try Data("invalid legacy cache".utf8).write(to: legacyURL)
            let arguments = ". --rules redundantOverload --overload-visibility file --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let files = try FileManager.default.contentsOfDirectory(at: projectIndexFilesURL(for: cacheURL), includingPropertiesForKeys: nil)
            XCTAssertEqual(files.count, 2)
            let contents = try Dictionary(uniqueKeysWithValues: files.map { try ($0, Data(contentsOf: $0)) })
            let timestamp = Date(timeIntervalSince1970: 1_000_000)
            for file in files {
                try FileManager.default.setAttributes([.modificationDate: timestamp], ofItemAtPath: file.path)
            }
            try (input + "\n// Changed\n").write(to: directory.appendingPathComponent("A.swift"), atomically: true, encoding: .utf8)
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let unchanged = try files.filter { try Data(contentsOf: $0) == contents[$0] }
            XCTAssertEqual(unchanged.count, 1)
            XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: XCTUnwrap(unchanged.first).path)[.modificationDate] as? Date, timestamp)
            XCTAssertEqual(try String(contentsOf: legacyURL), "invalid legacy cache")
            XCTAssertFalse(FileManager.default.fileExists(atPath: projectIndexTablesURL(for: cacheURL).path))
        }
    }

    func testClearCacheRemovesAllDefaultIndexFormats() throws {
        try withTmpDirectory([
            "swiftformat.cache": "legacy",
            "swiftformat-project.cache": "formatting",
            "swiftformat-project.cache.index": "summaries",
            "swiftformat-project.cache.index-tables/context/table.json": "tables",
            "swiftformat-project.cache.index-files/file.json": "local",
            "unrelated.cache": "keep",
            "custom.cache.index-files/file.json": "keep",
        ]) { directory in
            XCTAssertTrue(clearCache(in: directory).isEmpty)
            XCTAssertEqual(try Set(FileManager.default.contentsOfDirectory(atPath: directory.path)), ["unrelated.cache", "custom.cache.index-files"])
        }
    }

    func testFileScopedRedundantOverloadDoesNotIndexFileWithoutCandidates() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "struct Input {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantOverload --overload-visibility file --cache \(cacheURL.path) --quiet"
            ), .ok)
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexIsNotBuiltForDefaultUnusedDeclarationVisibility() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Input.swift": "internal func unused() {}\n",
        ]) { directory in
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules unusedDeclarations --cache \(cacheURL.path) --quiet"
            ), .ok)

            let cache = try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(contentsOf: cacheURL)) as? [String: Any]
            )
            XCTAssertNil(cache["sourceIndexes"])
            XCTAssertTrue(try readSourceIndexes(at: cacheURL).isEmpty)
        }
    }

    func testProjectIndexRemovesOnlyUnreferencedInternalDeclarations() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Declarations.swift": """
            internal func used() {}
            internal func unused() {}
            """,
            "Sources/App/References.swift": "used()\n",
        ]) { directory in
            let declarationsURL = directory.appendingPathComponent("Sources/App/Declarations.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Declarations.swift --rules unusedDeclarations --unused-visibility internal --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: declarationsURL), "internal func used() {}\n")
        }
    }

    func testProjectIndexCanBeDisabled() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            let input = try String(contentsOf: extensionURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Extension.swift --rules redundantPublic --project-index disabled --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), input)
        }
    }

    func testProjectIndexIncludesFilesNotBeingFormatted() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Extension.swift --rules redundantPublic --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), """
            extension Foo {
                func bar() {}
            }
            """)
        }
    }

    func testProjectIndexDoesNotCombineSwiftPackageTargets() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/Library/Type.swift": "struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            let input = try String(contentsOf: extensionURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Extension.swift --rules redundantPublic --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), input)
        }
    }

    func testProjectIndexUsesXcodeTargetMembership() throws {
        try withTmpDirectory([
            "App/Type.swift": "struct Foo {}\n",
            "App/Extension.swift": "extension Foo { public func bar() {} }\n",
            "Library/Type.swift": "public struct Foo {}\n",
            "Example.xcodeproj/project.pbxproj": """
            // !$*UTF8*$!
            {
                objects = {
                    APP_TYPE_REF = { isa = PBXFileReference; path = Type.swift; sourceTree = "<group>"; };
                    APP_EXTENSION_REF = { isa = PBXFileReference; path = Extension.swift; sourceTree = "<group>"; };
                    LIBRARY_TYPE_REF = { isa = PBXFileReference; path = Type.swift; sourceTree = "<group>"; };
                    APP_TYPE_BUILD = { isa = PBXBuildFile; fileRef = APP_TYPE_REF; };
                    APP_EXTENSION_BUILD = { isa = PBXBuildFile; fileRef = APP_EXTENSION_REF; };
                    LIBRARY_TYPE_BUILD = { isa = PBXBuildFile; fileRef = LIBRARY_TYPE_REF; };
                    ROOT_GROUP = {
                        isa = PBXGroup;
                        children = (APP_GROUP, LIBRARY_GROUP,);
                        sourceTree = "<group>";
                    };
                    APP_GROUP = {
                        isa = PBXGroup;
                        children = (APP_TYPE_REF, APP_EXTENSION_REF,);
                        path = App;
                        sourceTree = "<group>";
                    };
                    LIBRARY_GROUP = {
                        isa = PBXGroup;
                        children = (LIBRARY_TYPE_REF,);
                        path = Library;
                        sourceTree = "<group>";
                    };
                    APP_SOURCES = {
                        isa = PBXSourcesBuildPhase;
                        files = (APP_TYPE_BUILD, APP_EXTENSION_BUILD,);
                    };
                    LIBRARY_SOURCES = {
                        isa = PBXSourcesBuildPhase;
                        files = (LIBRARY_TYPE_BUILD,);
                    };
                    APP_TARGET = { isa = PBXNativeTarget; buildPhases = (APP_SOURCES,); name = App; };
                    LIBRARY_TARGET = { isa = PBXNativeTarget; buildPhases = (LIBRARY_SOURCES,); name = Library; };
                };
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("App/Extension.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "App/Extension.swift --rules redundantPublic --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), "extension Foo { func bar() {} }\n")
        }
    }

    func testProjectIndexConvertsLabeledTrailingClosureForKnownSignature() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Functions.swift": "func perform(value: Int, completion: () -> Void) {}\n",
            "Sources/App/Call.swift": "perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), "perform(value: 1) {}\n")
        }
    }

    func testProjectIndexCorrectsKnownInternalTypoReference() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Declaration.swift": "struct Reciever {}\n",
            "Sources/App/Use.swift": "let receiver = Reciever()\n",
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules commonTypos --typo-visibility internal --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), "let receiver = Receiver()\n")
        }
    }

    func testProjectIndexCapitalizesKnownInternalAcronymReference() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Declaration.swift": "struct UrlRouter {}\n",
            "Sources/App/Use.swift": "let router = UrlRouter()\n",
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules acronyms --acronym-visibility internal --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), "let router = URLRouter()\n")
        }
    }

    func testProjectIndexConvertsLabeledTrailingClosureForKnownMemberSignature() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Worker.swift": """
            struct Worker {
                func perform(value: Int, completion: () -> Void) {}
            }
            """,
            "Sources/App/Extension.swift": """
            extension Worker {
                func test() {
                    perform(value: 1, completion: {})
                }
            }
            """,
        ]) { directory in
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Extension.swift --rules trailingClosures --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), """
            extension Worker {
                func test() {
                    perform(value: 1) {}
                }
            }
            """)
        }
    }

    func testProjectIndexDoesNotUseMemberSignatureForQualifiedCallWithUnknownReceiver() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Worker.swift": """
            struct Worker {
                func perform(value: Int, completion: () -> Void) {}
            }
            """,
            "Sources/App/Call.swift": "external.perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            let input = try String(contentsOf: callURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), input)
        }
    }

    func testProjectIndexDoesNotConvertAmbiguousLabeledTrailingClosure() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Functions.swift": """
            func perform(value: Int, completion: () -> Void) {}
            func perform(value: Int, handler: () -> Void) {}
            """,
            "Sources/App/Call.swift": "perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            let input = try String(contentsOf: callURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), input)
        }
    }

    func testProjectIndexDoesNotConvertTrailingClosureForSignatureInAnotherModule() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/Library/Functions.swift": "func perform(value: Int, completion: () -> Void) {}\n",
            "Sources/App/Call.swift": "perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            let input = try String(contentsOf: callURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), input)
        }
    }

    func testDisabledProjectIndexDoesNotConvertKnownLabeledTrailingClosure() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Functions.swift": "func perform(value: Int, completion: () -> Void) {}\n",
            "Sources/App/Call.swift": "perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            let input = try String(contentsOf: callURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --project-index disabled --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), input)
        }
    }

    func testNeverTrailingOverridesKnownProjectSignature() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Functions.swift": "func perform(value: Int, completion: () -> Void) {}\n",
            "Sources/App/Call.swift": "perform(value: 1, completion: {})\n",
        ]) { directory in
            let callURL = directory.appendingPathComponent("Sources/App/Call.swift")
            let input = try String(contentsOf: callURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Call.swift --rules trailingClosures --never-trailing perform --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: callURL), input)
        }
    }

    func testLocalFunctionIndexRetainsModulesFromOnDemandProjectIndex() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "struct Example {}\n",
            "Sources/App/Input.swift": """
            extension Example {
                public func bar() {}
            }

            private struct Worker {
                func perform(value _: Int, count _: Int) {}

                func perform(value: Int) {
                    perform(value: value, count: 1)
                }
            }
            """,
        ]) { directory in
            let inputURL = directory.appendingPathComponent("Sources/App/Input.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Input.swift --rules redundantOverload,redundantPublic --overload-visibility file --cache \(cacheURL.path) --quiet"
            ), .ok)

            let inputIndex = try XCTUnwrap(readSourceIndexes(at: cacheURL).first { key, _ in
                key.hasSuffix("/Input.swift")
            }?.value)
            XCTAssertFalse(inputIndex.moduleIdentifiers.isEmpty)
            XCTAssertTrue(inputIndex.includesFunctionReferences)
            XCTAssertTrue(try String(contentsOf: inputURL).contains("func perform(value _: Int, count _: Int = 1)"))
        }
    }

    func testProjectIndexChangeInvalidatesFormattingCache() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "public struct Foo {}",
            "Sources/App/Extension.swift": """
            extension Foo {
                public func bar() {}
            }
            """,
        ]) { directory in
            let typeURL = directory.appendingPathComponent("Sources/App/Type.swift")
            let extensionURL = directory.appendingPathComponent("Sources/App/Extension.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Extension.swift --rules redundantPublic --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), """
            extension Foo {
                public func bar() {}
            }
            """)

            let originalIndexes = try readSourceIndexes(at: cacheURL)

            try "struct Foo {}".write(to: typeURL, atomically: true, encoding: .utf8)

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: extensionURL), """
            extension Foo {
                func bar() {}
            }
            """)

            // Persist the new source snapshot after formatting changed the extension itself.
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            let updatedIndexes = try readSourceIndexes(at: cacheURL)
            XCTAssertEqual(Set(updatedIndexes.keys), Set(originalIndexes.keys))
            let packageKey = try XCTUnwrap(originalIndexes.keys.first(where: { $0.hasSuffix("/Package.swift") }))
            XCTAssertEqual(updatedIndexes[packageKey], originalIndexes[packageKey])
            for fileURL in [typeURL, extensionURL] {
                let key = try XCTUnwrap(updatedIndexes.keys.first(where: { $0.hasSuffix("/" + fileURL.lastPathComponent) }))
                XCTAssertEqual(updatedIndexes[key]?.contentHash, try computeHash(String(contentsOf: fileURL)))
            }
        }
    }

    func testProjectIndexPreservesSelfInProjectAutoclosureCall() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Autoclosure.swift": """
            func verify(_ expression: @autoclosure () -> Bool) {}
            """,
            "Sources/App/Use.swift": """
            class Foo {
                let value = true
                func run() {
                    verify(self.value)
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let input = try String(contentsOf: useURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --swift-version 5.4 --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), input)
        }
    }

    func testProjectIndexDoesNotPreserveSelfForAutoclosureInAnotherModule() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/Library/Autoclosure.swift": """
            func verify(_ expression: @autoclosure () -> Bool) {}
            """,
            "Sources/App/Use.swift": """
            class Foo {
                let value = true
                func run() {
                    verify(self.value)
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --swift-version 5.4 --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            class Foo {
                let value = true
                func run() {
                    verify(value)
                }
            }
            """)
        }
    }

    func testDisabledProjectIndexDoesNotPreserveSelfInProjectAutoclosureCall() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Autoclosure.swift": """
            func verify(_ expression: @autoclosure () -> Bool) {}
            """,
            "Sources/App/Use.swift": """
            class Foo {
                let value = true
                func run() {
                    verify(self.value)
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --swift-version 5.4 --project-index disabled --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            class Foo {
                let value = true
                func run() {
                    verify(value)
                }
            }
            """)
        }
    }

    func testProjectIndexPreservesSelfInCallsToWarnUnqualifiedAccessFunctions() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Base.swift": """
            class Base {
                @warn_unqualified_access
                func foo() {}

                @warn_unqualified_access
                static func bar() {}
            }
            """,
            "Sources/App/Sub.swift": """
            class Sub: Base {
                func test() {
                    self.foo()
                }

                static func test() {
                    Self.bar()
                }
            }
            """,
        ]) { directory in
            let baseURL = directory.appendingPathComponent("Sources/App/Base.swift")
            let subURL = directory.appendingPathComponent("Sources/App/Sub.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Sub.swift --rules redundantSelf,redundantStaticSelf " +
                "--swift-version 5.4 --cache \(cacheURL.path) --quiet"
            let input = try String(contentsOf: subURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: subURL), input)

            // Removing the attributes invalidates the cached result
            try String(contentsOf: baseURL)
                .replacingOccurrences(of: "@warn_unqualified_access", with: "@discardableResult")
                .write(to: baseURL, atomically: true, encoding: .utf8)
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: subURL), """
            class Sub: Base {
                func test() {
                    foo()
                }

                static func test() {
                    bar()
                }
            }
            """)
        }
    }

    func testProjectIndexInsertsSelfForMembersDeclaredInOtherFiles() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": """
            struct Foo {
                var value = 0
                static var shared = 0
                func update() {}
            }
            """,
            "Sources/App/Members.swift": """
            extension Foo {
                func extensionMethod() {}
            }
            """,
            "Sources/App/Use.swift": """
            var globalValue = 0
            func globalFunction() {}

            extension Foo {
                mutating func run() {
                    value += 1
                    update()
                    extensionMethod()
                    globalValue += 1
                    globalFunction()
                }

                static func reset() {
                    shared = 0
                }

                func shadowed() {
                    let value = 1
                    print(value)
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --self insert --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            var globalValue = 0
            func globalFunction() {}

            extension Foo {
                mutating func run() {
                    self.value += 1
                    self.update()
                    self.extensionMethod()
                    globalValue += 1
                    globalFunction()
                }

                static func reset() {
                    self.shared = 0
                }

                func shadowed() {
                    let value = 1
                    print(value)
                }
            }
            """)
        }
    }

    func testProjectIndexInsertsSelfInQualifiedExtension() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": """
            struct Outer {
                struct Inner {
                    var value = 0
                }
            }
            """,
            "Sources/App/Use.swift": """
            extension Outer.Inner {
                mutating func update() {
                    value = 1
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --self insert --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            extension Outer.Inner {
                mutating func update() {
                    self.value = 1
                }
            }
            """)
        }
    }

    func testProjectIndexDoesNotInsertSelfForMemberInAnotherModule() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/Library/Type.swift": "struct Foo { var value = 0 }",
            "Sources/App/Use.swift": """
            extension Foo {
                func update() {
                    value = 1
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let input = try String(contentsOf: useURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --self insert --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), input)
        }
    }

    func testDisabledProjectIndexDoesNotInsertSelfForMemberInOtherFile() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "struct Foo { var value = 0 }",
            "Sources/App/Use.swift": """
            extension Foo {
                func update() {
                    value = 1
                }
            }
            """,
        ]) { directory in
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let input = try String(contentsOf: useURL)
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources/App/Use.swift --rules redundantSelf --self insert --project-index disabled --cache ignore --quiet"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), input)
        }
    }

    func testProjectMemberChangeInvalidatesFormattingCache() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Type.swift": "struct Foo {}",
            "Sources/App/Use.swift": """
            extension Foo {
                func update() {
                    value = 1
                }
            }
            """,
        ]) { directory in
            let typeURL = directory.appendingPathComponent("Sources/App/Type.swift")
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Use.swift --rules redundantSelf --self insert --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            extension Foo {
                func update() {
                    value = 1
                }
            }
            """)

            try "struct Foo { var value = 0 }".write(to: typeURL, atomically: true, encoding: .utf8)

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            extension Foo {
                func update() {
                    self.value = 1
                }
            }
            """)
        }
    }

    func testAutoclosureChangeInvalidatesFormattingCache() throws {
        try withTmpDirectory([
            "Package.swift": "// Package marker",
            "Sources/App/Autoclosure.swift": """
            func verify(_ expression: @autoclosure () -> Bool) {}
            """,
            "Sources/App/Use.swift": """
            class Foo {
                let value = true
                func run() {
                    verify(self.value)
                }
            }
            """,
        ]) { directory in
            let autoclosureURL = directory.appendingPathComponent("Sources/App/Autoclosure.swift")
            let useURL = directory.appendingPathComponent("Sources/App/Use.swift")
            let cacheURL = directory.appendingPathComponent("swiftformat.cache")
            let arguments = "Sources/App/Use.swift --rules redundantSelf --swift-version 5.4 --cache \(cacheURL.path) --quiet"
            CLI.print = { _, _ in }

            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            try "func verify(_ expression: () -> Bool) {}".write(
                to: autoclosureURL,
                atomically: true,
                encoding: .utf8
            )
            XCTAssertEqual(CLI.run(in: directory.path, with: arguments), .ok)
            XCTAssertEqual(try String(contentsOf: useURL), """
            class Foo {
                let value = true
                func run() {
                    verify(value)
                }
            }
            """)
        }
    }

    func testCreatesSnapshotWithoutFormattingFiles() throws {
        let firstInput = """
        let foo=bar
        """
        let secondInput = """
        let baz=quux
        """
        try withTmpDirectory([
            "Sources/z.swift": secondInput,
            "Sources/a.swift": firstInput,
        ]) { directory in
            let firstInputURL = directory.appendingPathComponent("Sources/a.swift")
            let secondInputURL = directory.appendingPathComponent("Sources/z.swift")
            let snapshotURL = directory.appendingPathComponent(".swiftformat-snapshot")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--snapshot",
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .ok)

            XCTAssertEqual(try String(contentsOf: firstInputURL), firstInput)
            XCTAssertEqual(try String(contentsOf: secondInputURL), secondInput)
            let snapshotJSON = try String(contentsOf: snapshotURL)
            XCTAssertEqual(snapshotJSON, """
            {
              "files" : {
                "Sources/a.swift" : "\(computeHash(firstInput))",
                "Sources/z.swift" : "\(computeHash(secondInput))"
              },
              "version" : 1
            }
            """)
            let snapshot = try readSnapshot(at: snapshotURL)
            XCTAssertEqual(snapshot.version, 1)
            XCTAssertEqual(snapshot.files, [
                "Sources/a.swift": computeHash(firstInput),
                "Sources/z.swift": computeHash(secondInput),
            ])
        }
    }

    func testDefaultSnapshotUsesCommonInputRoot() throws {
        let sourceInput = """
        let foo = bar
        """
        let testInput = """
        let baz = quux
        """
        try withTmpDirectory([
            "Sources/foo.swift": sourceInput,
            "Tests/foo.swift": testInput,
        ]) { directory in
            let sourcesURL = directory.appendingPathComponent("Sources")
            let testsURL = directory.appendingPathComponent("Tests")
            let snapshotURL = directory.appendingPathComponent(".swiftformat-snapshot")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", sourcesURL.path, testsURL.path,
                "--snapshot",
                "--project-index", "disabled",
                "--cache", "ignore",
            ], in: ""), .ok)
            XCTAssertEqual(try readSnapshot(at: snapshotURL).files, [
                "Sources/foo.swift": computeHash(sourceInput),
                "Tests/foo.swift": computeHash(testInput),
            ])
        }
    }

    func testDefaultSnapshotForFileUsesContainingDirectory() throws {
        let input = """
        let foo = bar
        """
        try withTmpDirectory(["Sources/foo.swift": input]) { directory in
            let inputURL = directory.appendingPathComponent("Sources/foo.swift")
            let snapshotURL = directory.appendingPathComponent("Sources/.swiftformat-snapshot")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", inputURL.path,
                "--snapshot",
                "--project-index", "disabled",
                "--cache", "ignore",
            ], in: ""), .ok)
            XCTAssertEqual(try readSnapshot(at: snapshotURL).files, [
                "foo.swift": computeHash(input),
            ])
        }
    }

    func testAutomaticallyDetectsAndLogsSnapshot() throws {
        let input = """
        let foo=bar
        """
        try withTmpDirectory([
            "foo.swift": input,
            ".swiftformat-snapshot": """
            {"version":1,"files":{"foo.swift":"\(computeHash(input))"}}
            """,
        ]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent(".swiftformat-snapshot")
            var messages = [String]()
            CLI.print = { message, _ in messages.append(message) }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .ok)
            XCTAssertEqual(try String(contentsOf: inputURL), input)
            XCTAssertTrue(messages.contains("Reading snapshot file at \(snapshotURL.path)"))
        }
    }

    func testClosestSnapshotIsUsedWithoutBeingUpdated() throws {
        let nestedInput = """
        let nested=value
        """
        let nestedOutput = """
        let nested = value
        """
        let rootSnapshot = """
        {"version":1,"files":{"Nested/nested.swift":"root-value"}}
        """
        let nestedSnapshot = """
        {"version":1,"files":{"nested.swift":"old-value"}}
        """
        try withTmpDirectory([
            "Nested/nested.swift": nestedInput,
            ".swiftformat-snapshot": rootSnapshot,
            "Nested/.swiftformat-snapshot": nestedSnapshot,
        ]) { directory in
            let nestedInputURL = directory.appendingPathComponent("Nested/nested.swift")
            let rootSnapshotURL = directory.appendingPathComponent(".swiftformat-snapshot")
            let nestedSnapshotURL = directory.appendingPathComponent("Nested/.swiftformat-snapshot")
            var messages = [String]()
            CLI.print = { message, _ in messages.append(message) }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .ok)
            XCTAssertEqual(try String(contentsOf: nestedInputURL), nestedOutput)
            XCTAssertEqual(try readSnapshot(at: rootSnapshotURL).files, [
                "Nested/nested.swift": "root-value",
            ])
            XCTAssertEqual(try readSnapshot(at: nestedSnapshotURL).files, [
                "nested.swift": "old-value",
            ])
            XCTAssertEqual(try String(contentsOf: rootSnapshotURL), rootSnapshot)
            XCTAssertEqual(try String(contentsOf: nestedSnapshotURL), nestedSnapshot)
            XCTAssertTrue(messages.contains("Reading snapshot file at \(rootSnapshotURL.path)"))
            XCTAssertTrue(messages.contains("Reading snapshot file at \(nestedSnapshotURL.path)"))
        }
    }

    func testInvalidAutomaticallyDetectedSnapshotPreventsFormatting() throws {
        let rootInput = """
        let root=value
        """
        let nestedInput = """
        let nested=value
        """
        try withTmpDirectory([
            "root.swift": rootInput,
            "Nested/nested.swift": nestedInput,
            "Nested/.swiftformat-snapshot": "not json",
        ]) { directory in
            let rootInputURL = directory.appendingPathComponent("root.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .error)
            XCTAssertEqual(try String(contentsOf: rootInputURL), rootInput)
        }
    }

    func testCreatesEmptySnapshotWhenThereAreNoEligibleFiles() throws {
        try withTmpDirectory([:]) { directory in
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--cache", "ignore",
            ], in: ""), .ok)
            XCTAssertEqual(try readSnapshot(at: snapshotURL).files, [:])
        }
    }

    func testSnapshotFormatsChangedAndNewFilesWithoutUpdatingHashes() throws {
        let original = """
        let foo = bar
        """
        let changed = """
        let foo=bar
        """
        let formatted = """
        let foo = bar
        """
        let new = """
        let baz=quux
        """
        let formattedNew = """
        let baz = quux
        """
        try withTmpDirectory(["foo.swift": original]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let newInputURL = directory.appendingPathComponent("new.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            let arguments = [
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ]
            CLI.print = { _, _ in }
            XCTAssertEqual(processArguments(arguments, in: ""), .ok)

            try changed.write(to: inputURL, atomically: true, encoding: .utf8)
            try new.write(to: newInputURL, atomically: true, encoding: .utf8)
            XCTAssertEqual(processArguments(arguments, in: ""), .ok)

            XCTAssertEqual(try String(contentsOf: inputURL), formatted)
            XCTAssertEqual(try String(contentsOf: newInputURL), formattedNew)
            let snapshot = try readSnapshot(at: snapshotURL)
            XCTAssertEqual(snapshot.files, [
                "foo.swift": computeHash(original),
            ])
        }
    }

    func testSnapshotDoesNotRecordLintFailures() throws {
        let original = """
        let foo = bar
        """
        let changed = """
        let foo=bar
        """
        try withTmpDirectory(["foo.swift": original]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            let arguments = [
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ]
            CLI.print = { _, _ in }
            XCTAssertEqual(processArguments(arguments, in: ""), .ok)

            try changed.write(to: inputURL, atomically: true, encoding: .utf8)
            XCTAssertEqual(processArguments(arguments + ["--lint"], in: ""), .lintFailure)
            XCTAssertEqual(try String(contentsOf: inputURL), changed)
            XCTAssertEqual(try readSnapshot(at: snapshotURL).files, [
                "foo.swift": computeHash(original),
            ])
        }
    }

    func testInvalidSnapshotPreventsFormatting() throws {
        let input = """
        let foo=bar
        """
        try withTmpDirectory([
            "foo.swift": input,
            "snapshot.json": "not json",
        ]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .error)
            XCTAssertEqual(try String(contentsOf: inputURL), input)
        }
    }

    func testUnsupportedSnapshotVersionPreventsFormatting() throws {
        let input = """
        let foo=bar
        """
        try withTmpDirectory([
            "foo.swift": input,
            "snapshot.json": #"{"version":2,"files":{}}"#,
        ]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--cache", "ignore",
                "--rules", "spaceAroundOperators",
            ], in: ""), .error)
            XCTAssertEqual(try String(contentsOf: inputURL), input)
        }
    }

    func testDryRunDoesNotUpdateSnapshot() throws {
        let original = """
        let foo = bar
        """
        let changed = """
        let baz = quux
        """
        try withTmpDirectory(["foo.swift": original]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            let arguments = [
                "", directory.path,
                "--snapshot", snapshotURL.path,
                "--project-index", "disabled",
                "--cache", "ignore",
            ]
            CLI.print = { _, _ in }
            XCTAssertEqual(processArguments(arguments, in: ""), .ok)

            try changed.write(to: inputURL, atomically: true, encoding: .utf8)
            XCTAssertEqual(processArguments(arguments + ["--dry-run"], in: ""), .ok)
            XCTAssertEqual(try readSnapshot(at: snapshotURL).files, [
                "foo.swift": computeHash(original),
            ])
        }
    }

    func testSnapshotCannotBeCombinedWithOutputOrLineRange() throws {
        let input = """
        let foo = bar
        """
        try withTmpDirectory(["foo.swift": input]) { directory in
            let inputURL = directory.appendingPathComponent("foo.swift")
            let snapshotURL = directory.appendingPathComponent("snapshot.json")
            let outputURL = directory.appendingPathComponent("output.swift")
            CLI.print = { _, _ in }

            XCTAssertEqual(processArguments([
                "", inputURL.path,
                "--snapshot", snapshotURL.path,
                "--output", outputURL.path,
            ], in: ""), .error)
            XCTAssertEqual(processArguments([
                "", inputURL.path,
                "--snapshot", snapshotURL.path,
                "--line-range", "1,1",
            ], in: ""), .error)
        }
    }

    // MARK: rules

    func testRulesNotMarkedAsDisabled() {
        CLI.print = { message, _ in
            XCTAssert(!message.contains("(disabled by default)") ||
                FormatRules.disabledByDefault.contains(where: { message.contains($0.name) }))
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--rules"), .ok)
    }

    func testEnableOverridesDisableAll() {
        CLI.print = { message, _ in
            XCTAssertFalse(message.contains("wrap (disabled)"))
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path,
                               with: "--disable all --enable wrap --rules"), .ok)
    }

    func testRulesAnnotations() throws {
        var messages = [String]()
        CLI.print = { message, _ in
            messages.append(message)
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--rules"), .ok)
        for name in FormatRules.all.map(\.name) {
            let rule = try XCTUnwrap(FormatRules.byName[name])
            let matchingMessage = messages.first(where: { $0.contains(name) })
            XCTAssertNotNil(matchingMessage, "Rule \(name) should appear in --rules output")
            if rule.isDeprecated {
                XCTAssert(matchingMessage?.contains("(deprecated)") == true,
                          "Rule \(name) should be marked (deprecated)")
            } else if rule.disabledByDefault {
                XCTAssert(matchingMessage?.contains("(disabled by default)") == true,
                          "Rule \(name) should be marked (disabled by default)")
            } else {
                XCTAssert(matchingMessage?.contains("(enabled by default)") == true,
                          "Rule \(name) should be marked (enabled by default)")
            }
        }
    }

    // MARK: quiet mode

    func testQuietModeNoOutput() {
        CLI.print = { message, _ in
            XCTFail(message)
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--quiet --dry-run"), .ok)
    }

    func testQuietModeAllowsContent() {
        CLI.print = { message, type in
            XCTAssertEqual(type, .content, message)
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--quiet --help"), .ok)
    }

    func testQuietModeAllowsErrors() {
        CLI.print = { message, type in
            XCTAssertEqual(type, .error, message)
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "foobar.swift --quiet"), .error)
    }

    // MARK: color

    func testColorModeIsSetWhileRunning() {
        var colorMode: CLI.ColorMode?
        CLI.print = { _, _ in
            colorMode = CLI.colorMode
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--color always --help"), .ok)
        XCTAssertEqual(colorMode, .always)
        XCTAssertEqual(CLI.colorMode, .auto)
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--color never --help"), .ok)
        XCTAssertEqual(colorMode, .never)
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--help"), .ok)
        XCTAssertEqual(colorMode, .auto)
    }

    func testInvalidColorModeIsAnError() {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "--color sometimes --help"), .error)
        XCTAssertEqual(errors, ["error: Unsupported --color value 'sometimes'. Valid options are \"auto\", \"always\" or \"never\"."])
    }

    // MARK: split input paths

    func testSplitInputPaths() {
        CLI.print = { message, type in
            XCTAssertEqual(type, .error, message)
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "Sources --dry-run Tests --rules indent"), .error)
    }

    // MARK: file list

    func testParseFileList() throws {
        let source = """
        #foo
        Package.swift #bar

        #baz
        Sources/FormatRule.swift
        CommandLineTool/*.swift
        """
        let files = try parseFileList(source, in: projectDirectory.path)
        XCTAssertTrue(files.allSatisfy(\.isFileURL))
        // Directory enumeration may return canonically equivalent paths with different URL encodings.
        XCTAssertEqual(files.map(\.path), [
            "\(projectDirectory.path)/Package.swift",
            "\(projectDirectory.path)/Sources/FormatRule.swift",
            "\(projectDirectory.path)/CommandLineTool/main.swift",
        ])
    }

    #if os(macOS)
        func testFileListGlobBelowSymlinkMatchesLiteralPath() throws {
            try withTmpDirectory(["Project/Sources/Nested/Input.swift": ""]) { root in
                let link = root.appendingPathComponent("Current")
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("Project"))
                let directory = link.appendingPathComponent("Sources").path
                let literal = try parseFileList("Nested/Input.swift", in: directory)
                XCTAssertEqual(try parseFileList("**/Input*.swift", in: directory).map(\.path), literal.map(\.path))
            }
        }

        func testExcludeFileInDirectoryMatchedBelowSymlink() throws {
            try checkExclusionBelowSymlink("Current/Sources/Nested/Skip.swift")
        }

        func testExcludeResolvedPathInDirectoryMatchedBelowSymlink() throws {
            try checkExclusionBelowSymlink("Project/Sources/Nested/Skip.swift")
            try checkExclusionBelowSymlink("Project/Sources/**/Sk*.swift")
        }

        func testUnexcludeFileBelowSymlinkWithEitherPath() throws {
            try checkExclusionBelowSymlink("**/Skip.swift", unexclude: "Current/Sources/Nested/Skip.swift")
            try checkExclusionBelowSymlink("**/Skip.swift", unexclude: "Project/Sources/Nested/Skip.swift")
        }

        func testUnexcludedFileBelowSymlinkUsesNestedConfig() throws {
            CLI.print = { _, _ in }
            try withTmpDirectory([
                "Project/Sources/Nested/Input.swift": "let x=1\n",
                "Project/Sources/Nested/.swiftformat": "--min-version 99.0.0\n",
            ]) { root in
                let link = root.appendingPathComponent("Current")
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("Project"))
                let file = "Current/Sources/Nested/Input.swift"
                XCTAssertEqual(processArguments([
                    "", file, "--exclude", "Project/Sources", "--unexclude", file, "--cache", "ignore",
                ], in: root.path), .error)
                XCTAssertEqual(try String(contentsOf: root.appendingPathComponent(file)), "let x=1\n")
            }
        }

        func testUnexcludedFileBelowSymlinkUsesNestedSwiftVersion() throws {
            for (file, contents) in [(".swift-version", "5.9\n"), ("Package.swift", "// swift-tools-version:5.9\n")] {
                try withTmpDirectory([
                    "Project/Sources/Nested/Input.swift": "let x=1\n",
                    "Project/Sources/Nested/\(file)": contents,
                ]) { root in
                    let link = root.appendingPathComponent("Current")
                    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("Project"))
                    let path = "Current/Sources/Nested/Input.swift"
                    var options = try Options(["exclude": "Project/Sources", "unexclude": path], in: root.path)
                    options.formatOptions = .default
                    try gatherOptions(&options, for: root.appendingPathComponent(path), with: nil)
                    XCTAssertEqual(options.formatOptions?.swiftVersion, "5.9", file)
                }
            }
        }

        func testExcludedDirectoryDoesNotCacheMissingSwiftVersion() throws {
            try withTmpDirectory([
                "Nested/.swiftformat": "--exclude .\n",
                "Nested/.swift-version": "5.9\n",
                "Nested/Input.swift": "let x=1\n",
            ]) { root in
                let input = root.appendingPathComponent("Nested/Input.swift")
                var excluded = Options.default
                try gatherOptions(&excluded, for: input, with: nil)
                XCTAssertTrue(excluded.shouldSkipFile(input))
                XCTAssertEqual(excluded.formatOptions?.swiftVersion, .undefined)

                var included = Options.default
                try included.addArguments(["unexclude": "Nested/Input.swift"], in: root.path)
                try gatherOptions(&included, for: input, with: nil)
                XCTAssertFalse(included.shouldSkipFile(input))
                XCTAssertEqual(included.formatOptions?.swiftVersion, "5.9")

                // An explicit config bypasses the local exclusion even after both visits.
                var explicit = Options.default
                explicit.configURLs = [root.appendingPathComponent("Other.swiftformat")]
                try gatherOptions(&explicit, for: input, with: nil)
                XCTAssertFalse(explicit.shouldSkipFile(input))
                XCTAssertEqual(explicit.formatOptions?.swiftVersion, "5.9")
            }
        }

        func testSwiftVersionPreservesExclusionsInPathWithComma() throws {
            CLI.print = { _, _ in }
            try withTmpDirectory([
                "Parent/With,Comma/.swiftformat": "--exclude Skip.swift\n",
                "Parent/With,Comma/.swift-version": "5.9\n",
                "Parent/With,Comma/Skip.swift": "let x=1\n",
                "Parent/With,Comma/Input.swift": "let x=1\n",
            ]) { root in
                XCTAssertEqual(processArguments([
                    "", "Parent", "--rules", "spaceAroundOperators", "--cache", "ignore",
                ], in: root.path), .ok)
                let folder = root.appendingPathComponent("Parent/With,Comma")
                XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("Skip.swift")), "let x=1\n")
                XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("Input.swift")), "let x = 1\n")
            }
        }

        private func checkExclusionBelowSymlink(_ exclude: String, unexclude: String? = nil) throws {
            CLI.print = { _, _ in }
            try withTmpDirectory([
                "Project/Sources/Nested/Input.swift": "let x=1\n",
                "Project/Sources/Nested/Skip.swift": "let x=1\n",
            ]) { root in
                let link = root.appendingPathComponent("Current")
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("Project"))
                var arguments = ["", "Current/Sources/Nes*", "--exclude", exclude,
                                 "--rules", "spaceAroundOperators", "--cache", "ignore"]
                if let unexclude {
                    arguments += ["--unexclude", unexclude]
                }
                XCTAssertEqual(processArguments(arguments, in: root.path), .ok)
                let nested = link.appendingPathComponent("Sources/Nested")
                XCTAssertEqual(try String(contentsOf: nested.appendingPathComponent("Input.swift")), "let x = 1\n")
                let expected = unexclude == nil ? "let x=1\n" : "let x = 1\n"
                XCTAssertEqual(try String(contentsOf: nested.appendingPathComponent("Skip.swift")), expected, exclude)
            }
        }

        func testFileListAndExclusionsUseSamePathUnderPrivateDirectory() throws {
            try withTmpDirectory(["Input.swift": ""]) { directory in
                let path = try XCTUnwrap(directory.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath)
                let input = directory.appendingPathComponent("Input.swift").standardizedFileURL
                for pattern in ["Input.swift", "*.swift"] {
                    let globs = expandGlobs(pattern, in: path)
                    XCTAssertTrue(FileOptions(excludedGlobs: globs).shouldSkipFile(input))
                    XCTAssertEqual(try matchGlobs(globs, in: directory.standardizedFileURL.path).map(\.path), [input.path])
                    XCTAssertEqual(try parseFileList(pattern, in: path).map(\.path), [input.path])
                }
            }
        }
    #endif

    func testFileListGlobInUnicodeDirectory() throws {
        CLI.print = { _, _ in }
        try withTmpFiles([
            "Café/Input.swift": "let x=1\n",
            "Café/files.txt": "Input*.swift\n",
        ]) { url in
            let fileList = url.deletingLastPathComponent().appendingPathComponent("files.txt")
            let arguments = ["", "--filelist", fileList.path, "--rules", "spaceAroundOperators", "--cache", "ignore"]
            XCTAssertEqual(processArguments(arguments, in: ""), .ok)
            XCTAssertEqual(try String(contentsOf: url), "let x = 1\n")
        }
    }

    // MARK: script input files

    func testParseScriptInput() throws {
        let result = try parseScriptInput(from: [
            "SCRIPT_INPUT_FILE_COUNT": "2",
            "SCRIPT_INPUT_FILE_0": "\(projectDirectory.path)/File1.swift",
            "SCRIPT_INPUT_FILE_1": "\(projectDirectory.path)/File2.swift",
        ])
        XCTAssertEqual(
            result,
            [
                URL(fileURLWithPath: "\(projectDirectory.path)/File1.swift"),
                URL(fileURLWithPath: "\(projectDirectory.path)/File2.swift"),
            ]
        )
    }

    // MARK: config

    func testBadConfigFails() {
        var error = ""
        CLI.print = { message, type in
            if type == .error {
                error += message + "\n"
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "Tests/BadConfig/Test.swift --unexclude Tests/BadConfig --config Tests/BadConfig/.swiftformat --lint"), .error)
        XCTAssert(error.contains("'ifdef' is not a formatting rule"), error)
    }

    func testMaxConcurrentFilesOption() throws {
        try withTmpDirectory([
            "Sources/First.swift": "let first = 1;\n",
            "Sources/Nested/Second.swift": "let second = 2;\n",
        ]) { directory in
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(
                in: directory.path,
                with: "Sources --max-concurrent-files 1 --timeout 2.5 --rules semicolons --cache ignore"
            ), .ok)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/First.swift")), "let first = 1\n")
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Nested/Second.swift")), "let second = 2\n")
        }
    }

    func testConcurrentPerformLimitsConcurrency() {
        let lock = NSLock()
        var running = 0, maxRunning = 0, completed = Set<Int>()
        concurrentPerform(iterations: 50, maxConcurrency: 2) { index in
            lock.lock()
            running += 1
            maxRunning = max(maxRunning, running)
            lock.unlock()
            Thread.sleep(forTimeInterval: 0.001)
            lock.lock()
            running -= 1
            completed.insert(index)
            lock.unlock()
        }
        XCTAssertEqual(completed, Set(0 ..< 50))
        XCTAssertLessThanOrEqual(maxRunning, 2)
    }

    func testInvalidMaxConcurrentFilesOptionFails() {
        var error = ""
        CLI.print = { message, type in
            if type == .error {
                error += message + "\n"
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "Sources/EnumAssociable.swift --max-concurrent-files 0 --lint"), .error)
        XCTAssert(error.contains("--max-concurrent-files option expects a positive integer"), error)
    }

    func testBadConfigFails2() {
        var error = ""
        CLI.print = { message, type in
            if type == .error {
                error += message + "\n"
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "Tests/BadConfig/Test.swift --unexclude Tests/BadConfig --lint"), .error)
        XCTAssert(error.contains("'ifdef' is not a formatting rule"), error)
    }

    func testWarnIfOptionsSpecifiedForDisabledRule() {
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            return readCount == 1 ? "let foo = bar\n" : nil
        }
        var warnings = [String]()
        CLI.print = { message, type in
            if type == .warning {
                warnings.append(message)
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "stdin --lint --rules indent --header foo"), .ok)
        XCTAssertEqual(warnings, ["warning: --header option has no effect when fileHeader rule is disabled"])
    }

    func testNoWarnIfOptionsSpecifiedForRuleEnabledInConfigFile() throws {
        try withTmpFiles([
            ".swiftformat": "--enable wrapClosureBodies",
            "test.swift": "let foo = bar\n",
        ]) { url in
            var warnings = [String]()
            CLI.print = { message, type in
                if type == .warning {
                    warnings.append(message)
                }
            }
            let testDir = url.deletingLastPathComponent().path
            XCTAssertEqual(CLI.run(in: testDir, with: "test.swift --lint --wrap-closure-bodies always --cache ignore"), .ok)
            XCTAssertFalse(warnings.contains(where: { $0.contains("has no effect") }), "\(warnings)")
        }
    }

    func testNoWarnIfOptionsSpecifiedForRuleEnabledInConfigFileWithStdinPath() throws {
        try withTmpFiles([
            ".swiftformat": "--enable wrapClosureBodies",
            "test.swift": "let foo = bar\n",
        ]) { url in
            var readCount = 0
            CLI.readLine = {
                readCount += 1
                return readCount == 1 ? "let foo = bar\n" : nil
            }
            var warnings = [String]()
            CLI.print = { message, type in
                if type == .warning {
                    warnings.append(message)
                }
            }
            let testDir = url.deletingLastPathComponent().path
            XCTAssertEqual(CLI.run(in: testDir, with: "stdin --stdin-path \(url.path) --lint --wrap-closure-bodies always"), .ok)
            XCTAssertFalse(warnings.contains(where: { $0.contains("has no effect") }), "\(warnings)")
        }
    }

    func testWarnIfOptionsSpecifiedForRuleEnabledInConfigFileButDisabledOnCommandLine() throws {
        try withTmpFiles([
            ".swiftformat": "--enable wrapClosureBodies",
            "test.swift": "let foo = bar\n",
        ]) { url in
            var warnings = [String]()
            CLI.print = { message, type in
                if type == .warning {
                    warnings.append(message)
                }
            }
            let testDir = url.deletingLastPathComponent().path
            XCTAssertEqual(CLI.run(in: testDir, with: "test.swift --lint --disable wrapClosureBodies --wrap-closure-bodies always --cache ignore --project-index disabled"), .ok)
            XCTAssert(warnings.contains("warning: --wrap-closure-bodies option has no effect when wrapClosureBodies rule is disabled"), "\(warnings)")
        }
    }

    func testWarnIfEnableUsedForDefaultRule() {
        CLI.readLine = { nil }
        var warnings = [String]()
        CLI.print = { message, type in
            if type == .warning {
                warnings.append(message)
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "stdin --lint --enable redundantSelf"), .ok)
        XCTAssert(warnings.contains(where: { $0.contains("--enable redundantSelf is redundant") }))
        XCTAssert(warnings.contains(where: { $0.contains("--rules") }))
    }

    func testNoWarnIfRulesUsedForDefaultRule() {
        CLI.readLine = { nil }
        var warnings = [String]()
        CLI.print = { message, type in
            if type == .warning {
                warnings.append(message)
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "stdin --lint --rules redundantSelf"), .ok)
        XCTAssertEqual(warnings.count, 0)
    }

    func testWarnIfDisableUsedForOptInRule() {
        CLI.readLine = { nil }
        var warnings = [String]()
        CLI.print = { message, type in
            if type == .warning {
                warnings.append(message)
            }
        }
        XCTAssertEqual(CLI.run(in: projectDirectory.path, with: "stdin --lint --disable isEmpty"), .ok)
        XCTAssert(warnings.contains(where: { $0.contains("--disable isEmpty is redundant") }))
        XCTAssert(warnings.contains(where: { $0.contains("--rules") }))
    }

    func testMultipleConfigFiles() throws {
        try withTmpFiles([
            "config1.swiftformat": """
            --indent 2
            --rules trailingCommas
            --rules redundantSelf
            """,
            "config2.swiftformat": """
            --indent 4
            --disable trailingCommas
            """,
            "test.swift": """
            func foo() {
                let array = [1, 2, 3,]
                self.bar()
            }
            """,
        ]) { url in
            guard url.pathExtension == "swift" else { return }
            let testDir = url.deletingLastPathComponent().path

            CLI.print = { _, _ in }

            XCTAssertEqual(
                CLI.run(in: testDir, with: "test.swift --config config1.swiftformat --config config2.swiftformat --project-index disabled"),
                .ok
            )

            let output = try String(contentsOf: url, encoding: .utf8)

            XCTAssertEqual(output, """
            func foo() {
                let array = [1, 2, 3,]
                bar()
            }
            """)
        }
    }

    func testMultipleConfigFilesWithCommaDelimitedPaths() throws {
        try withTmpFiles([
            "config1.swiftformat": """
            --indent 2
            --rules trailingCommas
            --rules redundantSelf
            """,
            "config2.swiftformat": """
            --indent 4
            --disable trailingCommas
            """,
            "test.swift": """
            func foo() {
                let array = [1, 2, 3,]
                self.bar()
            }
            """,
        ]) { url in
            guard url.pathExtension == "swift" else { return }
            let testDir = url.deletingLastPathComponent().path

            CLI.print = { _, _ in }

            XCTAssertEqual(
                CLI.run(in: testDir, with: "test.swift --config config1.swiftformat,config2.swiftformat --project-index disabled"),
                .ok
            )

            let output = try String(contentsOf: url, encoding: .utf8)

            XCTAssertEqual(output, """
            func foo() {
                let array = [1, 2, 3,]
                bar()
            }
            """)
        }
    }

    func testConfigFileIsReadOnceWhenGatheringOptionsConcurrently() throws {
        try withTmpFiles([
            ".swiftformat": """
            --rules indent
            """,
            "File.swift": """
            let value = 0
            """,
        ]) { url in
            guard url.pathExtension == "swift" else { return }

            let configFile = url.deletingLastPathComponent().appendingPathComponent(".swiftformat")
            var logMessages = [String]()
            var errors = [Error]()
            let logQueue = DispatchQueue(label: "swiftformat.test.config-log")

            DispatchQueue.concurrentPerform(iterations: 50) { _ in
                var options = Options.default
                do {
                    try gatherOptions(&options, for: url, with: Logger { message, type in
                        if type == .info {
                            logQueue.sync { logMessages.append(message) }
                        }
                    })
                } catch {
                    logQueue.sync { errors.append(error) }
                }
            }

            let messages = logMessages.filter { $0 == "Reading config file at \(configFile.path)" }
            XCTAssertEqual(messages.count, 1, "\(messages)")
            XCTAssertTrue(errors.isEmpty, "\(errors)")
        }
    }

    func testLintFilesAfterEndOfOptions() throws {
        let input = """
        let foo=bar
        """
        try withTmpDirectory(["--help.swift": input, "-v.swift": input]) { directory in
            var errors = [String]()
            let lock = NSLock()
            CLI.print = { message, type in
                if type == .error {
                    lock.lock()
                    errors.append(message)
                    lock.unlock()
                }
            }
            XCTAssertEqual(processArguments([
                "", "--cache", "ignore", "--rules", "spaceAroundOperators",
                "--lint", "--", "--help.swift", "-v.swift",
            ], in: directory.path), .lintFailure)
            for name in ["--help.swift", "-v.swift"] {
                XCTAssertTrue(errors.contains { $0.contains(name) && $0.contains("spaceAroundOperators") }, errors.joined(separator: "\n"))
                XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent(name)), input)
            }
        }
    }

    func testLintCommandOutputsOrganizeDeclarationOrderingViolations() {
        var output: [String] = []
        CLI.print = { message, _ in
            output.append(message)
        }

        let input = """
        struct Test {
            func test() {
                print("Test")
            }
            var foo: Foo
            func bar() {
                print("Bar")
            }
        }
        """

        let lines = input.components(separatedBy: "\n").map { $0 + "\n" }

        var readCount = 0
        CLI.readLine = {
            guard readCount < lines.count else { return nil }
            defer { readCount += 1 }
            return lines[readCount]
        }

        _ = processArguments(["", "stdin", "--lint", "--rules", "organizeDeclarations"], in: "")

        XCTAssertEqual(output, [
            "Running SwiftFormat...",
            "(lint mode - no files will be changed.)",
            ":2:1: error: (organizeDeclarations) Organize declarations within class, struct, enum, actor, and extension bodies.",
            ":5:1: error: (organizeDeclarations) Organize declarations within class, struct, enum, actor, and extension bodies.",
            "Source input did not pass lint check.",
        ])
    }

    func testTrailingCommasCollectionsOnlyDoesNotTriggerDeprecationWarning_issue_2141() throws {
        var warnings = [String]()
        CLI.print = { message, type in
            if type == .warning {
                warnings.append(message)
            }
        }

        try withTmpFiles(["foo/bar/baz.swift": ""]) { url in
            _ = processArguments([
                "", url.path, "--trailing-commas", "collections-only", "--swift-version", "6.0",
                "--project-index", "disabled", "--cache", "ignore",
            ], in: "")
        }

        // Should not contain the deprecation warning about --commas
        XCTAssertEqual(warnings, [])
    }

    func testFilterMatchingFileNameAppliesPerFileWithinDirectory() throws {
        CLI.print = { _, _ in }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --rules indent
        --indent 1
        """)

        let testsConfigURL = try createTestFile("Test/tests.swiftformat", contents: """
        --filter **Tests.swift
        --indent 4
        """)

        let sourceFile = try createTestFile("Test/Foo/Foo.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        let testFile = try createTestFile("Test/Foo/FooTests.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--config", configURL.path,
            "--config", testsConfigURL.path,
        ], in: "")

        XCTAssertEqual(try String(contentsOf: sourceFile, encoding: .utf8), """
        func foo() {
         print("bar")
        }
        """)

        XCTAssertEqual(try String(contentsOf: testFile, encoding: .utf8), """
        func foo() {
            print("bar")
        }
        """)
    }

    func testConfigFilesWithFilter() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --rules indent
        --rules braces
        --indent 1
        """)

        let testsConfigURL = try createTestFile("Test/tests.swiftformat", contents: """
        --filter **/Tests/**
        --indent 2
        --enable linebreakAtEndOfFile
        """)

        let toolsConfigURL = try createTestFile("Test/tools.swiftformat", contents: """
        --filter **/Tools/**
        --indent 3
        --disable braces
        """)

        let nonTestFile = try createTestFile("Test/Foo/Sources/Foo.swift", contents: """
        func foo()
        {
        print("bar")
        }
        """)

        let testFile = try createTestFile("Test/Foo/Tests/FooTests.swift", contents: """
        func foo()
        {
        print("bar")
        }
        """)

        let toolsFile = try createTestFile("Test/Tools/MyTool/FooTool.swift", contents: """
        func foo()
        {
        print("bar")
        }
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--config", configURL.path,
            "--config", testsConfigURL.path,
            "--config", toolsConfigURL.path,
        ], in: "")

        XCTAssertEqual(try String(contentsOf: nonTestFile, encoding: .utf8), """
        func foo() {
         print("bar")
        }
        """)

        XCTAssertEqual(try String(contentsOf: testFile, encoding: .utf8), """
        func foo() {
          print("bar")
        }

        """)

        XCTAssertEqual(try String(contentsOf: toolsFile, encoding: .utf8), """
        func foo()
        {
           print("bar")
        }
        """)

        let tempFiles = [configURL, testsConfigURL, toolsConfigURL, nonTestFile, testFile, toolsFile]
        for tempFile in tempFiles {
            try FileManager.default.removeItem(at: tempFile)
        }

        XCTAssertEqual(errors, [])
    }

    func testSingleConfigFileWithFilters() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --indent 1

        [Tests]
        --filter **/Tests/**
        --indent 2

        [Tools Directory]
        --filter **/Tools/**
        --indent 3
        """)

        let nonTestFile = try createTestFile("Test/Foo/Sources/Foo.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        let testFile = try createTestFile("Test/Foo/Tests/FooTests.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        let toolsFile = try createTestFile("Test/Tools/MyTool/FooTool.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--config", configURL.path,
            "--project-index", "disabled",
        ], in: "")

        XCTAssertEqual(try String(contentsOf: nonTestFile, encoding: .utf8), """
        func foo() {
         print("bar")
        }

        """)

        XCTAssertEqual(try String(contentsOf: testFile, encoding: .utf8), """
        func foo() {
          print("bar")
        }

        """)

        XCTAssertEqual(try String(contentsOf: toolsFile, encoding: .utf8), """
        func foo() {
           print("bar")
        }

        """)

        let tempFiles = [configURL, nonTestFile, testFile, toolsFile]
        for tempFile in tempFiles {
            try FileManager.default.removeItem(at: tempFile)
        }

        XCTAssertEqual(errors, [])
    }

    func testConfigFileWithHeaderCreationDateFilter() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --swift-version 6.0

        [New test files]
        --filter **/Tests/**,header-creation-date-after:2026-08-31
        --enable preferSwiftTesting
        """)

        let testCase = """
        final class MyFeatureTests: XCTestCase {
            func testMyFeatureHasNoBugs() {
                let myFeature = MyFeature()
                XCTAssertFalse(myFeature.hasBugs)
            }
        }
        """

        let newTestFile = try createTestFile("Test/Tests/NewTests.swift", contents: """
        //  Created on 9/1/26.

        import XCTest

        \(testCase)
        """)

        let oldTestFile = try createTestFile("Test/Tests/OldTests.swift", contents: """
        //  Created on 8/30/26.

        import XCTest

        \(testCase)
        """)

        let undatedTestFile = try createTestFile("Test/Tests/UndatedTests.swift", contents: """
        import XCTest

        \(testCase)
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--config", configURL.path,
            "--project-index", "disabled",
        ], in: "")

        // Created after 8/31/26, so is converted to Swift Testing
        XCTAssertEqual(try String(contentsOf: newTestFile, encoding: .utf8), """
        //  Created on 9/1/26.

        import Foundation
        import Testing

        final class MyFeatureTests {
            @Test func myFeatureHasNoBugs() {
                let myFeature = MyFeature()
                #expect(!myFeature.hasBugs)
            }
        }

        """)

        // Created before 8/31/26, so keeps using XCTest
        XCTAssertEqual(try String(contentsOf: oldTestFile, encoding: .utf8), """
        //  Created on 8/30/26.

        import XCTest

        \(testCase)

        """)

        // Has no creation date, so doesn't match the filter
        XCTAssertEqual(try String(contentsOf: undatedTestFile, encoding: .utf8), """
        import XCTest

        \(testCase)

        """)

        for tempFile in [configURL, newTestFile, oldTestFile, undatedTestFile] {
            try FileManager.default.removeItem(at: tempFile)
        }

        XCTAssertEqual(errors, [])
    }

    func testConfigFileWithInvalidHeaderCreationDateFilter() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --filter header-creation-date-after:tomorrowish
        --indent 2
        """)

        let file = try createTestFile("Test/Foo/Foo.swift", contents: """
        func foo() {}
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--config", configURL.path,
        ], in: "")

        XCTAssert(
            errors.contains(where: { $0.contains("Invalid date 'tomorrowish'") }),
            "\(errors)"
        )

        for tempFile in [configURL, file] {
            try FileManager.default.removeItem(at: tempFile)
        }
    }

    func testBaseConfigFileWithFilters() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --indent 1

        [Tests]
        --filter **/Tests/**
        --indent 2

        [Tools Directory]
        --filter **/Tools/**
        --indent 3
        """)

        let nonTestFile = try createTestFile("Test/Foo/Sources/Foo.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        let testFile = try createTestFile("Test/Foo/Tests/FooTests.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        let toolsFile = try createTestFile("Test/Tools/MyTool/FooTool.swift", contents: """
        func foo() {
        print("bar")
        }
        """)

        _ = processArguments([
            "",
            configURL.deletingLastPathComponent().path,
            "--base-config", configURL.path,
            "--project-index", "disabled",
        ], in: "")

        XCTAssertEqual(try String(contentsOf: nonTestFile, encoding: .utf8), """
        func foo() {
         print("bar")
        }

        """)

        XCTAssertEqual(try String(contentsOf: testFile, encoding: .utf8), """
        func foo() {
          print("bar")
        }

        """)

        XCTAssertEqual(try String(contentsOf: toolsFile, encoding: .utf8), """
        func foo() {
           print("bar")
        }

        """)

        let tempFiles = [configURL, nonTestFile, testFile, toolsFile]
        for tempFile in tempFiles {
            try FileManager.default.removeItem(at: tempFile)
        }

        XCTAssertEqual(errors, [])
    }

    func testDirectoryConfigFileWithFilters() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo() {
        print("bar")
        }
        """

        try withTmpDirectory([
            ".swiftformat": """
            --indent 1

            [Tests]
            --filter **/Tests/**
            --indent 2
            """,
            "Sources/Foo.swift": input,
            "Tests/FooTests.swift": input,
        ]) { directory in
            _ = processArguments(["", directory.path, "--project-index", "disabled"], in: "")

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift"), encoding: .utf8), """
            func foo() {
             print("bar")
            }

            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Tests/FooTests.swift"), encoding: .utf8), """
            func foo() {
              print("bar")
            }

            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testNestedDirectoryConfigFilesWithFilters() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo() {
        print("bar")
        }
        """

        // Relative filters match paths relative to the directory containing the config file
        try withTmpDirectory([
            ".swiftformat": """
            --indent 1

            [Tests]
            --filter Tests/**
            --indent 2
            """,
            "Module/.swiftformat": """
            [Tests]
            --filter Tests/**
            --indent 3
            """,
            "Sources/Foo.swift": input,
            "Tests/FooTests.swift": input,
            "Module/Sources/Bar.swift": input,
            "Module/Tests/BarTests.swift": input,
        ]) { directory in
            _ = processArguments(["", directory.path, "--project-index", "disabled"], in: "")

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift"), encoding: .utf8), """
            func foo() {
             print("bar")
            }

            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Tests/FooTests.swift"), encoding: .utf8), """
            func foo() {
              print("bar")
            }

            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Module/Sources/Bar.swift"), encoding: .utf8), """
            func foo() {
             print("bar")
            }

            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Module/Tests/BarTests.swift"), encoding: .utf8), """
            func foo() {
               print("bar")
            }

            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testDirectoryConfigFileFiltersAreAppliedInOrder() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo() {
        print("bar")
        }
        """

        try withTmpDirectory([
            ".swiftformat": """
            --indent 1

            [Tests]
            --filter **/Tests/**
            --indent 2
            --disable linebreakAtEndOfFile

            [Feature tests]
            --filter **/FeatureTests.swift
            --indent 3
            """,
            "Sources/Foo.swift": input,
            "Tests/FooTests.swift": input,
            "Tests/FeatureTests.swift": input,
        ]) { directory in
            _ = processArguments(["", directory.path, "--project-index", "disabled"], in: "")

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift"), encoding: .utf8), """
            func foo() {
             print("bar")
            }

            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Tests/FooTests.swift"), encoding: .utf8), """
            func foo() {
              print("bar")
            }
            """)

            // Both sections match, so the later section's indent wins
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Tests/FeatureTests.swift"), encoding: .utf8), """
            func foo() {
               print("bar")
            }
            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testSwiftVersionFileWithOnlyFilteredConfigSections() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo(
            foo: Foo,
            bar: Bar
        ) {}
        """

        try withTmpDirectory([
            ".swift-version": "6.1",
            ".swiftformat": """
            [Tests]
            --filter **/Tests/**
            --indent 2
            """,
            "Sources/Foo.swift": input,
            "Tests/FooTests.swift": input,
        ]) { directory in
            _ = processArguments([
                "", directory.path, "--rules", "trailingCommas,indent", "--project-index", "disabled",
            ], in: "")

            // The .swift-version applies to all files, not just those matching the filter
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift"), encoding: .utf8), """
            func foo(
                foo: Foo,
                bar: Bar,
            ) {}
            """)

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Tests/FooTests.swift"), encoding: .utf8), """
            func foo(
              foo: Foo,
              bar: Bar,
            ) {}
            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testStdinPathFileSpecificPath() throws {
        var output = [String]()
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                output.append(message)
            case .error, .warning:
                XCTFail(message)
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo()\n"
            case 2:
                return "{\n"
            case 3:
                return "bar()\n"
            case 4:
                return "}"
            default:
                return nil
            }
        }

        let configURL = try createTestFile("Test/config.swiftformat", contents: """
        --indent 1

        [Tests]
        --filter **/Tests/**
        --indent 2
        """)

        let testFile = try createTestFile("Test/MyModule/Tests/Foo.swift", contents: """
        func foo()
        {
        print("bar")
        }
        """)

        _ = processArguments([
            "",
            "stdin",
            "--stdin-path", testFile.path,
            "--config", configURL.path,
        ], in: "")

        XCTAssertEqual(output, ["""
        func foo() {
          bar()
        }

        """])

        let tempFiles = [configURL, testFile]
        for tempFile in tempFiles {
            try FileManager.default.removeItem(at: tempFile)
        }
    }

    func testStdinPathWithNonExistingFile() {
        var output = [String]()
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                output.append(message)
            case .error, .warning:
                XCTFail(message)
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo()\n"
            case 2:
                return "{\n"
            case 3:
                return "bar()\n"
            case 4:
                return "}"
            default:
                return nil
            }
        }

        // Use a path that doesn't exist
        let nonExistingPath = "/tmp/deleted_file_\(UUID().uuidString).swift"

        _ = processArguments([
            "",
            "stdin",
            "--stdin-path", nonExistingPath,
        ], in: "")

        // Should still format the input, despite file not existing
        XCTAssertEqual(output, ["""
        func foo() {
            bar()
        }

        """])
    }

    func testStdinPathWithNonExistingFileExcluded() {
        var output = [String]()
        CLI.print = { message, type in
            switch type {
            case .raw, .content:
                output.append(message)
            case .error, .warning:
                XCTFail(message)
            case .info, .success:
                break
            }
        }
        var readCount = 0
        CLI.readLine = {
            readCount += 1
            switch readCount {
            case 1:
                return "func foo()\n"
            case 2:
                return "{\n"
            case 3:
                return "bar()\n"
            case 4:
                return "}"
            default:
                return nil
            }
        }

        // Use a path that doesn't exist but matches exclusion pattern
        let nonExistingPath = "/tmp/excluded/deleted_file.swift"

        _ = processArguments([
            "",
            "stdin",
            "--stdin-path", nonExistingPath,
            "--exclude", "/tmp/excluded",
        ], in: "")

        // Should NOT format because the path is excluded
        XCTAssertEqual(output, ["func foo()\n{\nbar()\n}"])
    }

    func testSwiftVersionFileWithNoConfigFile() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        try withTmpFiles([
            ".swift-version": """
            6.1
            """,
            "Test.swift": """
            func foo(
                foo: Foo,
                bar: Bar
            ) {}
            """,
        ]) { url in
            guard url.pathExtension == "swift" else { return }
            _ = processArguments(["", url.path, "--rules", "trailingCommas"], in: "")

            XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), """
            func foo(
                foo: Foo,
                bar: Bar,
            ) {}
            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testSwiftVersionFileWithConfigFile() throws {
        var errors = [String]()

        CLI.print = { message, type in
            print(message)
            if type == .error {
                errors.append(message)
            }
        }

        try withTmpFiles([
            ".swift-version": """
            6.1
            """,
            ".swiftformat": """
            --rules trailingCommas
            --rules indent
            --indent 2
            """,
            "Test.swift": """
            func foo(
                foo: Foo,
                bar: Bar
            ) {}
            """,
        ]) { url in
            guard url.pathExtension == "swift" else { return }
            _ = processArguments(["", url.path], in: "")

            XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), """
            func foo(
              foo: Foo,
              bar: Bar,
            ) {}
            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testSwiftVersionNotReadFromExcludedDirectory() throws {
        var logMessages: [String] = []

        CLI.print = { message, _ in
            print(message)
            logMessages.append(message)
        }

        // .swift-version should NOT be read from a directory that ends up excluded.
        // The build/.swiftformat excludes itself via "--exclude ." so no files inside
        // it will be formatted, making the .swift-version there irrelevant.
        try withTmpFiles([
            "main.swift": "let x = 1\n",
            "build/.swiftformat": "--exclude .\n",
            "build/.swift-version": "5.9\n",
        ]) { url in
            let rootDir = url.deletingLastPathComponent()
            _ = processArguments(["", rootDir.path, "--project-index", "disabled"], in: rootDir.path)

            let buildVersionMsgs = logMessages.filter {
                $0.contains("swift-version") && $0.contains("build")
            }
            XCTAssertTrue(
                buildVersionMsgs.isEmpty,
                "Expected no swift-version messages from excluded build directory, got: \(buildVersionMsgs)"
            )
        }

        logMessages.removeAll()

        // .swift-version should also NOT be read from a directory excluded by
        // the root .swiftformat file via "--exclude build".
        try withTmpFiles([
            ".swiftformat": "--exclude build\n",
            "main.swift": "let x = 1\n",
            "build/.swift-version": "5.9\n",
        ]) { url in
            let rootDir = url.deletingLastPathComponent()
            _ = processArguments(["", rootDir.path, "--project-index", "disabled"], in: rootDir.path)

            let buildVersionMsgs = logMessages.filter {
                $0.contains("swift-version") && $0.contains("build")
            }
            XCTAssertTrue(
                buildVersionMsgs.isEmpty,
                "Expected no swift-version messages from build directory excluded by root config, got: \(buildVersionMsgs)"
            )
        }
    }

    func testSwiftVersionReadFromPackageManifest() throws {
        var errors = [String]()
        var logMessages = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
            logMessages.append(message)
        }

        let input = """
        func foo(
            foo: Foo,
            bar: Bar
        ) {}
        """

        try withTmpDirectory([
            "A/Package.swift": "// swift-tools-version:6.1\n",
            "A/Sources/Foo.swift": input,
            "B/Package.swift": "// swift-tools-version: 6.0\nimport PackageDescription\n",
            "B/Sources/Foo.swift": input,
        ]) { directory in
            _ = processArguments([
                "", directory.path, "--rules", "trailingCommas", "--project-index", "disabled",
            ], in: "")

            // Trailing commas in parameter lists require Swift 6.1
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("A/Sources/Foo.swift"), encoding: .utf8), """
            func foo(
                foo: Foo,
                bar: Bar,
            ) {}
            """)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("B/Sources/Foo.swift"), encoding: .utf8), input)

            for (path, version) in [("A/Package.swift", "6.1"), ("B/Package.swift", "6.0")] {
                let manifest = directory.appendingPathComponent(path).path
                let message = "Reading swift-tools-version from \(manifest) (version \(version))"
                XCTAssert(logMessages.contains(message), "\(logMessages)")
            }
        }

        XCTAssertEqual(errors, [])
    }

    func testSwiftVersionFromPackageManifestUsesLowestVersionSpecificManifest() throws {
        var errors = [String]()
        var logMessages = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
            logMessages.append(message)
        }

        let input = """
        func foo(
            foo: Foo,
            bar: Bar
        ) {}
        """
        let output = """
        func foo(
            foo: Foo,
            bar: Bar,
        ) {}
        """

        try withTmpDirectory([
            "Package.swift": "// swift-tools-version:6.1\n",
            "Package@swift-6.2.swift": "// swift-tools-version:6.2\n",
            "Sources/Foo.swift": input,
        ]) { directory in
            let file = directory.appendingPathComponent("Sources/Foo.swift")
            _ = processArguments(["", file.path, "--rules", "trailingCommas", "--project-index", "disabled"], in: "")
            XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), output)
        }

        // A manifest for an older compiler lowers the version
        try withTmpDirectory([
            "Package.swift": "// swift-tools-version:6.1\n",
            "Package@swift-6.0.swift": "// swift-tools-version:6.0\n",
            "Sources/Foo.swift": input,
        ]) { directory in
            let file = directory.appendingPathComponent("Sources/Foo.swift")
            _ = processArguments(["", file.path, "--rules", "trailingCommas", "--project-index", "disabled"], in: "")
            XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), input)

            let manifest = directory.appendingPathComponent("Package@swift-6.0.swift").path
            XCTAssert(logMessages.contains("Reading swift-tools-version from \(manifest) (version 6.0)"), "\(logMessages)")
        }

        XCTAssertEqual(errors, [])
    }

    func testSwiftVersionFromPackageManifestDoesNotOverrideSpecifiedVersion() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo(
            foo: Foo,
            bar: Bar
        ) {}
        """

        try withTmpDirectory([
            "A/.swift-version": "6.0",
            "A/Package.swift": "// swift-tools-version:6.1\n",
            "A/Foo.swift": input,
            "B/.swiftformat": "--swift-version 6.0",
            "B/Package.swift": "// swift-tools-version:6.1\n",
            "B/Foo.swift": input,
            "C/.swiftformat": "--swift-version 6.0",
            "C/Packages/Foo/Package.swift": "// swift-tools-version:6.1\n",
            "C/Packages/Foo/Foo.swift": input,
            "D/Package.swift": "// swift-tools-version:6.1\n",
            "D/Sub/.swiftformat": "--swift-version 6.0",
            "D/Sub/Pkg/Package.swift": "// swift-tools-version:6.1\n",
            "D/Sub/Pkg/Foo.swift": input,
        ]) { directory in
            _ = processArguments([
                "", directory.path, "--rules", "trailingCommas", "--project-index", "disabled",
            ], in: "")

            for path in ["A/Foo.swift", "B/Foo.swift", "C/Packages/Foo/Foo.swift", "D/Sub/Pkg/Foo.swift"] {
                XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent(path), encoding: .utf8), input, path)
            }
        }

        XCTAssertEqual(errors, [])
    }

    func testPackageManifestNotReadWhenSwiftVersionSpecifiedOnCommandLine() throws {
        var errors = [String]()
        var logMessages = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
            logMessages.append(message)
        }

        try withTmpDirectory([
            "Package.swift": "// swift-tools-version:6.1\n",
            "Sources/Foo.swift": "let foo = 5\n",
        ]) { directory in
            _ = processArguments([
                "", directory.path, "--swift-version", "6.0", "--project-index", "disabled",
            ], in: "")

            XCTAssertFalse(logMessages.contains { $0.contains("swift-tools-version") }, "\(logMessages)")
        }

        XCTAssertEqual(errors, [])
    }

    func testPackageManifestNotReadFromExcludedDirectory() throws {
        var logMessages = [String]()
        CLI.print = { message, _ in
            logMessages.append(message)
        }

        try withTmpDirectory([
            "main.swift": "let x = 1\n",
            "Vendor/.swiftformat": "--exclude .\n",
            "Vendor/Package.swift": "// swift-tools-version:6.1\n",
        ]) { directory in
            _ = processArguments(["", directory.path, "--project-index", "disabled"], in: "")

            XCTAssertFalse(logMessages.contains { $0.contains("swift-tools-version") }, "\(logMessages)")
        }
    }

    func testNestedPackageUsesItsOwnManifestVersion() throws {
        var errors = [String]()
        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        let input = """
        func foo(
            foo: Foo,
            bar: Bar
        ) {}
        """

        try withTmpDirectory([
            "Package.swift": "// swift-tools-version:6.1\n",
            "Sources/Foo.swift": input,
            "Examples/Package.swift": "// swift-tools-version:6.0\n",
            "Examples/Foo.swift": input,
        ]) { directory in
            _ = processArguments([
                "", directory.path, "--rules", "trailingCommas", "--project-index", "disabled",
            ], in: "")

            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift"), encoding: .utf8), """
            func foo(
                foo: Foo,
                bar: Bar,
            ) {}
            """)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Examples/Foo.swift"), encoding: .utf8), input)
        }

        XCTAssertEqual(errors, [])
    }

    func testParseSwiftToolsVersion() {
        XCTAssertEqual(parseSwiftToolsVersion("// swift-tools-version:5.9\n"), "5.9")
        XCTAssertEqual(parseSwiftToolsVersion("// swift-tools-version: 6.0\nimport PackageDescription"), "6.0")
        XCTAssertEqual(parseSwiftToolsVersion("//swift-tools-version:5.7.1"), "5.7.1")
        XCTAssertEqual(parseSwiftToolsVersion("\n// swift-tools-version:5.10\n"), "5.10")
        XCTAssertNil(parseSwiftToolsVersion("import PackageDescription\n"))
        XCTAssertNil(parseSwiftToolsVersion("// swift-tools-version 5.9\n"))
        XCTAssertNil(parseSwiftToolsVersion("// swift-tools-version:\n"))
        XCTAssertNil(parseSwiftToolsVersion("/* swift-tools-version:5.9 */\n"))
        XCTAssertNil(parseSwiftToolsVersion("// Package manifest\n"))
    }

    func testBuildDirectoriesExcludedByDefault() throws {
        try withTmpDirectory([
            "Sources/Foo.swift": "let foo = 5;\n",
            "Build/Foo.swift": "let foo = 5;\n",
            ".build/Foo.swift": "let foo = 5;\n",
            "DerivedData/Foo.swift": "let foo = 5;\n",
            "Example/Build/Foo.swift": "let foo = 5;\n",
        ]) { directory in
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: ". --rules semicolons --cache ignore --quiet"), .ok)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Sources/Foo.swift")), "let foo = 5\n")
            for path in ["Build/Foo.swift", ".build/Foo.swift", "DerivedData/Foo.swift", "Example/Build/Foo.swift"] {
                XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent(path)), "let foo = 5;\n", path)
            }
        }
    }

    func testBuildDirectoryFormattedWhenUnexcluded() throws {
        try withTmpDirectory([
            ".swiftformat": "--unexclude Build\n",
            "Build/Foo.swift": "let foo = 5;\n",
        ]) { directory in
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: ". --rules semicolons --cache ignore --quiet"), .ok)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Build/Foo.swift")), "let foo = 5\n")
        }
    }

    func testBuildDirectoryFormattedWhenPassedAsInput() throws {
        try withTmpDirectory([
            "Build/Foo.swift": "let foo = 5;\n",
        ]) { directory in
            CLI.print = { _, _ in }
            XCTAssertEqual(CLI.run(in: directory.path, with: "Build --rules semicolons --cache ignore --quiet"), .ok)
            XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent("Build/Foo.swift")), "let foo = 5\n")
        }
    }

    // MARK: Markdown

    func testFormatMarkdownFile() throws {
        CLI.print = { message, type in
            if type == .error {
                XCTFail(message)
            }
        }

        try withTmpFiles([
            "README.md": """
            # Sample README

            This is a nice project with lots of cool APIs to know about, including:

            ```swift
            func foo(
            bar: Bar,
            baaz: Baaz
            ) -> Foo { ... }
            ```

              ```swift --indent 2
              func foo(
              bar: Bar,
              baaz: Baaz
              ) -> Foo { ... }
              ```

            ```swift --disable indent
            print( "foo" )
              print( "bar" )
                print( "baaz" )
            ```

            ```swift --disable spaceInsideParens
            print( "foo" )
              print( "bar" )
                print( "baaz" )
            ```

            ```swift --enable organizeDeclarations
            class Foo {
                init() {}
                func bar() {}
            }
            ```

            ```swift
            --markdownfiles format-lenient ignores blocks that can't be parsed:
            print("Foo
            ```

            Thanks for reading!
            """,
        ]) { url in
            _ = processArguments([
                "",
                url.path,
                "--markdownfiles", "format-lenient",
                "--rules", "indent",
                "--rules", "braces",
                "--rules", "spaceInsideParens",
                "--rules", "linebreakAtEndOfFile",
            ], in: "")

            let updatedReadme = try String(contentsOf: url, encoding: .utf8)

            // The Swift code blocks should be indented correctly:
            XCTAssertEqual(updatedReadme, """
            # Sample README

            This is a nice project with lots of cool APIs to know about, including:

            ```swift
            func foo(
                bar: Bar,
                baaz: Baaz
            ) -> Foo { ... }
            ```

              ```swift --indent 2
              func foo(
                bar: Bar,
                baaz: Baaz
              ) -> Foo { ... }
              ```

            ```swift --disable indent
            print("foo")
              print("bar")
                print("baaz")
            ```

            ```swift --disable spaceInsideParens
            print( "foo" )
            print( "bar" )
            print( "baaz" )
            ```

            ```swift --enable organizeDeclarations
            class Foo {

                // MARK: Lifecycle

                init() {}

                // MARK: Internal

                func bar() {}
            }
            ```

            ```swift
            --markdownfiles format-lenient ignores blocks that can't be parsed:
            print("Foo
            ```

            Thanks for reading!
            """)
        }
    }

    func testStrictMarkdownFormatting() throws {
        var errors = [String]()

        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        try withTmpFiles([
            "README.md": """
            # Sample README

            This is a nice project with lots of cool APIs to know about, including:

            ```swift
            --markdownfiles format-strict fails if there are parsing errors:
            print("Foo
            ```

            ```swift no-format
            This block is ignored
            print("Foo
            ```

            Thanks for reading!
            """,
        ]) { url in
            _ = processArguments([
                "",
                url.path,
                "--markdownfiles", "format-strict",
                "--rules", "indent",
            ], in: "")
        }

        XCTAssertEqual(errors.count, 1)
        XCTAssert(errors[0].contains("Unexpected end of file at 7:11"))
    }

    func testDoesntFormatSwiftBlockInDiffBlock() throws {
        var errors = [String]()

        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        try withTmpFiles([
            "README.md": """
            ````diff
              ```swift
            - func    foo(   ) {    }
            + func foo() {    }
              ```
            ````

            ```swift
            func    foo(   ) {    }
            ```

            ```swift
            ```
            """,
        ]) { url in
            _ = processArguments([
                "",
                url.path,
                "--markdownfiles", "format-strict",
                "--rules", "consecutiveSpaces",
                "--rules", "spaceInsideBrackets",
                "--rules", "spaceInsideParens",
            ], in: "")

            let updatedReadme = try String(contentsOf: url, encoding: .utf8)
            XCTAssertEqual(updatedReadme, """
            ````diff
              ```swift
            - func    foo(   ) {    }
            + func foo() {    }
              ```
            ````

            ```swift
            func foo() { }
            ```

            ```swift
            ```
            """)
        }

        XCTAssertEqual(errors, [])
    }

    func testUnbalancedCodeBlockTokens() throws {
        var errors = [String]()

        CLI.print = { message, type in
            if type == .error {
                errors.append(message)
            }
        }

        try withTmpFiles([
            "README.md": """
            # Sample README

            This markdown file has unbalanced code block tokens:

            ```swift
            print("Hello, world!")
            // Missing closing ```

            This should cause an error in strict mode.
            """,
        ]) { url in
            _ = processArguments([
                "",
                url.path,
                "--markdownfiles", "format-strict",
                "--rules", "indent",
            ], in: "")
        }

        XCTAssertEqual(errors.count, 1)
        XCTAssert(errors[0].contains("Unbalanced code block delimiters in markdown"))
    }

    // MARK: Reporters

    func testRelativePathInsideDirectory() {
        let directory = URL(fileURLWithPath: "/bar", isDirectory: true)
        XCTAssertEqual(relativePath("/bar/Sources/foo.swift", to: directory), "Sources/foo.swift")
    }

    func testRelativePathOutsideDirectory() {
        let directory = URL(fileURLWithPath: "/bar", isDirectory: true)
        XCTAssertEqual(relativePath("/baz/foo.swift", to: directory), "/baz/foo.swift")
        XCTAssertEqual(relativePath("/barbaz/foo.swift", to: directory), "/barbaz/foo.swift")
    }

    func testRelativePathStandardizesDotSegments() {
        let directory = URL(fileURLWithPath: "/bar/", isDirectory: true)
        XCTAssertEqual(relativePath("/bar/Sources/../foo.swift", to: directory), "foo.swift")
    }

    func testDefaultReporterUsesAbsolutePathsByDefault() throws {
        _ = try createTestFile("Sources/foo.swift", contents: """
        func foo() {
        }
        """)
        var messages = [String]()
        CLI.print = { message, type in
            if type == .error, message.contains("(emptyBraces)") {
                messages.append(message)
            }
        }
        _ = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore", "Sources",
        ], environment: ["PWD": temporaryDirectory.path], in: temporaryDirectory.path)
        XCTAssertEqual(messages.count, 1)
        let message = try XCTUnwrap(messages.first)
        XCTAssert(message.hasPrefix("/"), message)
        XCTAssert(message.hasSuffix("/Sources/foo.swift:1:1: error: (emptyBraces) \(FormatRule.emptyBraces.help)"), message)
    }

    func testDefaultReporterWithRelativePaths() throws {
        _ = try createTestFile("Sources/foo.swift", contents: """
        func foo() {
        }
        """)
        var messages = [String]()
        CLI.print = { message, type in
            if type == .error, message.contains("(emptyBraces)") {
                messages.append(message)
            }
        }
        _ = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore", "--relative-paths", "Sources",
        ], environment: ["PWD": temporaryDirectory.path], in: temporaryDirectory.path)
        XCTAssertEqual(messages, ["Sources/foo.swift:1:1: error: (emptyBraces) \(FormatRule.emptyBraces.help)"])
    }

    func testWrite() throws {
        let reporter = GithubActionsLogReporter(environment: ["GITHUB_WORKSPACE": "/bar"])
        let rule = FormatRule.consecutiveSpaces
        reporter.report([
            .init(line: 1, rule: rule, filePath: "/bar/foo.swift", isMove: false),
            .init(line: 2, rule: rule, filePath: "/bar/foo.swift", isMove: false),
        ])
        let expectedOutput = """
        ::warning file=foo.swift,line=1::\(rule.help) (\(rule.name))
        ::warning file=foo.swift,line=2::\(rule.help) (\(rule.name))

        """
        let output = try XCTUnwrap(reporter.write())
        let outputString = String(decoding: output, as: UTF8.self)
        XCTAssertEqual(outputString, expectedOutput)
    }

    func testJSONReporterEndToEnd() throws {
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { message, type in
                switch type {
                case .raw:
                    XCTAssert(message.contains("\"rule_id\" : \"emptyBraces\""))
                case .error, .warning:
                    break
                case .info, .success:
                    break
                case .content:
                    XCTFail()
                }
            }
            _ = processArguments([
                "",
                "--lint",
                "--reporter", "json",
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
    }

    func testJSONReporterWithRelativePaths() throws {
        _ = try createTestFile("Sources/foo.swift", contents: """
        func foo() {
        }
        """)
        var output: String?
        CLI.print = { message, type in
            if type == .raw {
                output = message
            }
        }
        _ = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore",
            "--reporter", "json", "--relative-paths", "Sources",
        ], environment: ["PWD": temporaryDirectory.path], in: temporaryDirectory.path)

        let data = try Data(XCTUnwrap(output).utf8)
        let items = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        XCTAssertEqual(items.map { $0["file"] as? String }, ["Sources/foo.swift"])
    }

    func testJSONReporterInferredFromURL() throws {
        let outputURL = try createTestFile("report.json", contents: "")
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { _, _ in }
            _ = processArguments([
                "",
                "--lint",
                "--report", outputURL.path,
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
        let output = try String(contentsOf: outputURL)
        XCTAssert(output.contains("\"rule_id\" : \"emptyBraces\""))
    }

    func testCodeClimateReporterEndToEnd() throws {
        _ = try createTestFile("Sources/foo.swift", contents: """
        import Foundation

        func foo() {
        }

        func bar() {
        }

        """)
        var output: String?
        CLI.print = { message, type in
            if type == .raw {
                output = message
            }
        }
        let result = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore",
            "--reporter", "codeclimate", ".",
        ], environment: ["PWD": temporaryDirectory.path], in: temporaryDirectory.path)
        XCTAssertEqual(result, .lintFailure)

        let data = try Data(XCTUnwrap(output).utf8)
        let issues = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        XCTAssertEqual(issues.count, 2)
        var lines = Set<Int>()
        var fingerprints = Set<String>()
        for issue in issues {
            XCTAssertEqual(issue["type"] as? String, "issue")
            XCTAssertEqual(issue["check_name"] as? String, "SwiftFormat/emptyBraces")
            XCTAssertEqual(issue["description"] as? String, FormatRule.emptyBraces.help)
            XCTAssertEqual(issue["categories"] as? [String], ["Style"])
            XCTAssertEqual(issue["severity"] as? String, "minor")
            let location = try XCTUnwrap(issue["location"] as? [String: Any])
            XCTAssertEqual(location["path"] as? String, "Sources/foo.swift")
            let range = try XCTUnwrap(location["lines"] as? [String: Int])
            let begin = try XCTUnwrap(range["begin"])
            XCTAssertEqual(range["end"], begin)
            lines.insert(begin)
            let fingerprint = try XCTUnwrap(issue["fingerprint"] as? String)
            XCTAssertFalse(fingerprint.isEmpty)
            fingerprints.insert(fingerprint)
        }
        XCTAssertEqual(lines, [3, 6])
        XCTAssertEqual(fingerprints.count, 2)
    }

    func testCodeClimateReporterWritesEmptyReportForCleanInput() throws {
        let file = try createTestFile("foo.swift", contents: """
        func foo() {}

        """)
        let outputURL = temporaryDirectory.appendingPathComponent("report.json")
        CLI.print = { _, _ in }
        let result = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore",
            "--reporter", "codeclimate", "--report", outputURL.path, file.path,
        ], in: temporaryDirectory.path)
        XCTAssertEqual(result, .ok)

        let data = try Data(contentsOf: outputURL)
        let issues = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [Any])
        XCTAssertTrue(issues.isEmpty)
    }

    func testGithubActionsLogReporterEndToEnd() throws {
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { message, type in
                switch type {
                case .raw:
                    XCTAssert(message.hasPrefix("::warning file=foo.swift,line=1::"))
                case .error, .warning:
                    break
                case .info, .success:
                    break
                case .content:
                    XCTFail()
                }
            }
            _ = processArguments([
                "",
                "--lint",
                "--reporter", "github-actions-log",
                "--project-index", "disabled",
                url.path,
            ],
            environment: ["GITHUB_WORKSPACE": url.deletingLastPathComponent().path],
            in: "")
        }
    }

    func testGithubActionsLogReporterMisspelled() throws {
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { message, type in
                switch type {
                case .raw, .warning, .info:
                    break
                case .error:
                    XCTAssert(message.contains("Did you mean 'github-actions-log'?"))
                case .content, .success:
                    XCTFail()
                }
            }
            _ = processArguments([
                "",
                "--lint",
                "--reporter", "github-action-log",
                url.path,
            ], in: "")
        }
    }

    func testXMLReporterEndToEnd() throws {
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { message, type in
                switch type {
                case .raw:
                    XCTAssert(message.contains("<error line=\"1\" column=\"0\" severity=\"warning\""))
                case .error, .warning:
                    break
                case .info, .success:
                    break
                case .content:
                    XCTFail()
                }
            }
            _ = processArguments([
                "",
                "--lint",
                "--reporter", "xml",
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
    }

    func testXMLReporterWithRelativePaths() throws {
        _ = try createTestFile("Sources/foo.swift", contents: """
        func foo() {
        }
        """)
        var output: String?
        CLI.print = { message, type in
            if type == .raw {
                output = message
            }
        }
        _ = processArguments([
            "", "--lint", "--rules", "emptyBraces", "--cache", "ignore",
            "--reporter", "xml", "--relative-paths", "Sources",
        ], environment: ["PWD": temporaryDirectory.path], in: temporaryDirectory.path)

        XCTAssert(try XCTUnwrap(output).contains("<file name=\"Sources/foo.swift\">"))
    }

    func testXMLReporterInferredFromURL() throws {
        let outputURL = try createTestFile("report.xml", contents: "")
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { _, _ in }
            _ = processArguments([
                "",
                "--lint",
                "--report", outputURL.path,
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
        let output = try String(contentsOf: outputURL)
        XCTAssert(output.contains("<error line=\"1\" column=\"0\" severity=\"warning\""))
    }

    func testTemporaryFileHelperRemovesItsDirectory() throws {
        var temporaryDirectory: URL?
        try withTmpFile("Nested/Input.swift", contents: "") { url in
            temporaryDirectory = url.deletingLastPathComponent().deletingLastPathComponent()
            XCTAssert(FileManager.default.fileExists(atPath: url.path))
        }
        XCTAssertFalse(try FileManager.default.fileExists(atPath: XCTUnwrap(temporaryDirectory).path))
    }

    func testTemporaryFilesHelperRemovesItsDirectoryAfterError() throws {
        enum TestError: Error { case expected }
        var temporaryDirectory: URL?
        XCTAssertThrowsError(try withTmpFiles(["Nested/Input.swift": ""]) { url in
            temporaryDirectory = url.deletingLastPathComponent().deletingLastPathComponent()
            throw TestError.expected
        })
        XCTAssertFalse(try FileManager.default.fileExists(atPath: XCTUnwrap(temporaryDirectory).path))
    }

    func testSARIFReporterEndToEnd() throws {
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { message, type in
                switch type {
                case .raw:
                    XCTAssert(message.contains("\"ruleId\" : \"emptyBraces\""))
                case .error, .warning:
                    break
                case .info, .success:
                    break
                case .content:
                    XCTFail()
                }
            }
            _ = processArguments([
                "",
                "--lint",
                "--reporter", "sarif",
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
    }

    func testSARIFReporterInferredFromURL() throws {
        let outputURL = try createTestFile("report.sarif", contents: "")
        try withTmpFiles([
            "foo.swift": "func foo() {\n}\n",
        ]) { url in
            CLI.print = { _, _ in }
            _ = processArguments([
                "",
                "--lint",
                "--report", outputURL.path,
                "--project-index", "disabled",
                url.path,
            ], in: "")
        }
        let output = try String(contentsOf: outputURL)
        XCTAssert(output.contains("\"ruleId\" : \"emptyBraces\""))
    }

    // MARK: Rule info

    func testRuleInfo() {
        CLI.print = { _, _ in }
        for rule in FormatRules.all {
            do {
                try printRuleInfo(for: rule.name, as: .content)
            } catch {
                XCTFail("RuleInfo for \(rule.name) threw error: \(error)")
            }
        }
    }

    func testRuleInfoShowsEnabledByDefault() throws {
        var output = ""
        CLI.print = { message, _ in output += message + "\n" }
        // Find a rule that is enabled by default
        let defaultRule = try XCTUnwrap(FormatRules.default.first)
        try? printRuleInfo(for: defaultRule.name, as: .content)
        XCTAssert(output.contains("(enabled by default)"), "Expected '(enabled by default)' in output for \(defaultRule.name)")
    }

    func testRuleInfoShowsOptIn() throws {
        var output = ""
        CLI.print = { message, _ in output += message + "\n" }
        // Find an opt-in rule that is not deprecated
        let optInRule = try XCTUnwrap(FormatRules.disabledByDefault.first { !$0.isDeprecated })
        try? printRuleInfo(for: optInRule.name, as: .content)
        XCTAssert(output.contains("(disabled by default)"), "Expected '(disabled by default)' in output for \(optInRule.name)")
    }

    func testRuleInfoShowsDeprecated() throws {
        var output = ""
        CLI.print = { message, _ in output += message + "\n" }
        let deprecatedRule = try XCTUnwrap(FormatRules.deprecated.first)
        try? printRuleInfo(for: deprecatedRule.name, as: .content)
        XCTAssert(output.contains("(deprecated:"), "Expected '(deprecated:' in output for \(deprecatedRule.name)")
        XCTAssertFalse(output.contains("(enabled by default)"))
        XCTAssertFalse(output.contains("(disabled by default)"))
    }

    // MARK: line range

    func testLineRangeSkipsEditThatEndsOutsideRange() throws {
        CLI.print = { _, _ in }
        let input = "if foo {\n    if bar { baaz() }\n}\nif foo {\n    if bar { baaz() }\n}"
        try withTmpFiles(["foo.swift": input]) { url in
            for (lineRange, output) in [
                ("1,2", input),
                ("2,6", "if foo {\n    if bar { baaz() }\n}\nif foo, bar { baaz() }"),
            ] {
                let arguments = ["", url.path, "--line-range", lineRange, "--rules", "nestedIf", "--cache", "ignore"]
                XCTAssertEqual(processArguments(arguments, in: ""), .ok)
                XCTAssertEqual(try String(contentsOf: url), output)
            }
        }
    }
}
