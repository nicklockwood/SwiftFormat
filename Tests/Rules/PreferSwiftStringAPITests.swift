//
//  PreferSwiftStringAPITests.swift
//  SwiftFormatTests
//
//  Created by Sutheesh Sukumaran on 05/04/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation
import XCTest
@testable import SwiftFormat

final class PreferSwiftStringAPITests: XCTestCase {
    func testReplacingOccurrences() {
        let input = """
        str.replacingOccurrences(of: "foo", with: "bar")
        """

        let output = """
        str.replacing("foo", with: "bar")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, output, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesOnOptionalChain() {
        let input = """
        str?.replacingOccurrences(of: "foo", with: "bar")
        """

        let output = """
        str?.replacing("foo", with: "bar")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, output, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesMultiline() {
        let input = """
        str.replacingOccurrences(
            of: "foo",
            with: "bar"
        )
        """

        let output = """
        str.replacing(
            "foo",
            with: "bar"
        )
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, output, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesWithEmptyPatternNotTransformed() {
        let input = """
        str.replacingOccurrences(of: "", with: "-")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesNotTransformedBeforeSwift5_7() {
        let input = """
        str.replacingOccurrences(of: "foo", with: "bar")
        """

        let options = FormatOptions(swiftVersion: "5.6")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesWithOptionsNotTransformed() {
        let input = """
        str.replacingOccurrences(of: "foo", with: "bar", options: [.caseInsensitive])
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesWithRangeNotTransformed() {
        let input = """
        str.replacingOccurrences(of: "foo", with: "bar", options: [], range: str.startIndex...)
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesNotTransformedWhenNoVersionSet() {
        let input = """
        str.replacingOccurrences(of: "foo", with: "bar")
        """

        testFormatting(for: input, rule: .preferSwiftStringAPI)
    }

    func testFreestandingReplacingOccurrencesNotTransformed() {
        let input = """
        replacingOccurrences(of: "foo", with: "bar")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesOnNSStringNotTransformed() {
        let input = """
        let foo = (path as NSString).replacingOccurrences(of: "/", with: "-")
        let bar = (value as? NSString)?.replacingOccurrences(of: "/", with: "-")
        let baz = (value as! NSString).replacingOccurrences(of: "/", with: "-")
        let quux = NSString(string: path).replacingOccurrences(of: "/", with: "-")
        let corge = NSMutableString(string: path).replacingOccurrences(of: "/", with: "-")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesOnValueDeclaredAsNSStringNotTransformed() {
        let input = """
        let title: NSString = "foo"
        print(title.replacingOccurrences(of: "foo", with: "bar"))

        func dashed(_ path: NSString, _ fallback: NSString?) -> String? {
            fallback?.replacingOccurrences(of: "/", with: "-")
                ?? path.replacingOccurrences(of: "/", with: "-")
        }
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesOnStringReturnedByNSString() {
        let input = """
        let foo = (path as NSString).standardizingPath.replacingOccurrences(of: "/", with: "-")
        let bar = NSString.path(withComponents: components).replacingOccurrences(of: "/", with: "-")
        let baz = (path as String).replacingOccurrences(of: "/", with: "-")
        """

        let output = """
        let foo = (path as NSString).standardizingPath.replacing("/", with: "-")
        let bar = NSString.path(withComponents: components).replacing("/", with: "-")
        let baz = (path as String).replacing("/", with: "-")
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, output, rule: .preferSwiftStringAPI, options: options)
    }

    func testReplacingOccurrencesOnStringWithSameNameAsNSStringInOtherScope() {
        let input = """
        func foo(_ path: NSString) -> String {
            path.replacingOccurrences(of: "/", with: "-")
        }

        func bar(_ path: String) -> String {
            path.replacingOccurrences(of: "/", with: "-")
        }
        """

        let output = """
        func foo(_ path: NSString) -> String {
            path.replacingOccurrences(of: "/", with: "-")
        }

        func bar(_ path: String) -> String {
            path.replacing("/", with: "-")
        }
        """

        let options = FormatOptions(swiftVersion: "5.7")
        testFormatting(for: input, output, rule: .preferSwiftStringAPI, options: options)
    }
}
