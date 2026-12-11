//
//  GitFileInfoTests.swift
//  SwiftFormatTests
//
//  Created by waterdoog on 11/12/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class GitFileInfoTests: XCTestCase {
    func testShellSyntaxInFilenameIsNotExecuted() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        func git(_ args: [String]) throws {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            process.arguments = args
            process.currentDirectoryURL = temp
            try process.run()
            process.waitUntilExit()
            XCTAssertEqual(process.terminationStatus, 0, "git \(args) failed")
        }
        try git(["init", "-q"])
        try git(["config", "user.name", "Tester"])
        try git(["config", "user.email", "tester@example.test"])
        let name = "$(touch marker).swift"
        let file = temp.appendingPathComponent(name)
        try Data("let x = 1\n".utf8).write(to: file)
        try git(["add", name])
        try git(["commit", "-qm", "add file"])

        _ = GitFileInfo(url: file)

        XCTAssertFalse(FileManager.default.fileExists(atPath: temp.appendingPathComponent("marker").path))
    }
}
