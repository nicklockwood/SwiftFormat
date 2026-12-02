//
//  RedundantAvailabilityMinorVersionTests.swift
//  SwiftFormatTests
//
//  Created by Heidi Proske on 12/01/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantAvailabilityMinorVersionTests: XCTestCase {
    func testShortFormAvailability() {
        let input = """
        @available(iOSApplicationExtension 17.0, macOS 14.0, *)
        func foo() {
            if #available(iOS 26.0, macOS 26.1, *) {}
            if #unavailable(iOS 18.0) {}
        }
        """
        let output = """
        @available(iOSApplicationExtension 17, macOS 14, *)
        func foo() {
            if #available(iOS 26, macOS 26.1, *) {}
            if #unavailable(iOS 18) {}
        }
        """
        testFormatting(for: input, output, rule: .redundantAvailabilityMinorVersion)
    }

    func testShortensOnlySelectedVersionLine() throws {
        let input = """
        if #available(
            iOS 26.0,
            macOS 26.0,
            *
        ) {}
        """
        let output = """
        if #available(
            iOS 26,
            macOS 26.0,
            *
        ) {}
        """
        XCTAssertEqual(try format(input, rules: [.redundantAvailabilityMinorVersion], lineRange: 2 ... 2).output, output)
    }

    func testLongFormAvailability() {
        let input = """
        @available(iOS, introduced: 18.0, deprecated: 26.0, obsoleted: 27.0, message: "Use the iOS 27.0 API")
        func foo() {}
        """
        let output = """
        @available(iOS, introduced: 18, deprecated: 26, obsoleted: 27, message: "Use the iOS 27.0 API")
        func foo() {}
        """
        testFormatting(for: input, output, rule: .redundantAvailabilityMinorVersion)
    }

    func testPreservesNonzeroMinorVersions() {
        let input = """
        @available(iOS 26.2, *)
        func shortForm() {}

        @available(iOS, introduced: 26.2, deprecated: 27.1, obsoleted: 28.3)
        func longForm() {
            if #available(iOS 26.2, *) {}
            if #unavailable(iOS 26.2) {}
        }
        """
        testFormatting(for: input, rule: .redundantAvailabilityMinorVersion)
    }

    func testPatchVersions() {
        let input = """
        @available(iOS, introduced: 26.0.1, deprecated: 26.2.0, obsoleted: 27.0.0)
        func foo() {
            if #available(iOS 26.0.1, macOS 26.0.0, *) {}
            if #unavailable(iOS 26.0.1) {}
        }
        """
        testFormatting(for: input, rule: .redundantAvailabilityMinorVersion)
    }

    func testBareRegexAndOtherNonAvailabilityText() {
        let input = """
        let example = /[#available(iOS 26.0, *)]/
        let text = "#available(iOS 26.0, *)"
        let number = 26.0
        // if #available(iOS 26.0, *) {}
        if #available(iOS 26.0, *) {}
        """
        let output = """
        let example = /[#available(iOS 26.0, *)]/
        let text = "#available(iOS 26.0, *)"
        let number = 26.0
        // if #available(iOS 26.0, *) {}
        if #available(iOS 26, *) {}
        """
        testFormatting(for: input, output, rule: .redundantAvailabilityMinorVersion)
    }

    func testLanguageVersionsAndAvailabilityMacros() {
        let input = """
        @available(swift, introduced: 6.0)
        @available(_PackageDescription, introduced: 6.0)
        @available(MyAvailabilityMacro 1.0, *)
        func foo() {}
        """
        testFormatting(for: input, rule: .redundantAvailabilityMinorVersion)
    }

    func testCommentsInAvailabilityVersions() {
        let input = """
        if #available(iOS /* minimum */ 26.0 /* release */, *) {}
        """
        let output = """
        if #available(iOS /* minimum */ 26 /* release */, *) {}
        """
        testFormatting(for: input, output, rule: .redundantAvailabilityMinorVersion)
    }
}
