//
//  PreferIfElseExpressionsTests.swift
//  SwiftFormatTests
//
//  Created by Nacho Soto on 12/22/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class PreferIfElseExpressionsTests: XCTestCase {
    private let input = """
    func title(_ preserve: Bool, _ original: String?, _ fallback: String) -> String {
        if preserve, let original {
            return original
        }
        return fallback
    }
    """

    func testInsertElse() {
        let output = """
        func title(_ preserve: Bool, _ original: String?, _ fallback: String) -> String {
            if preserve, let original {
                return original
            } else {
                return fallback
            }
        }
        """
        testFormatting(for: input, output, rule: .preferIfElseExpressions,
                       options: FormatOptions(swiftVersion: "5.9"), exclude: [.redundantReturn])
    }

    func testImplicitReturn() {
        let output = """
        func title(_ preserve: Bool, _ original: String?, _ fallback: String) -> String {
            if preserve, let original {
                original
            } else {
                fallback
            }
        }
        """
        testFormatting(for: input, [output], rules: [.preferIfElseExpressions, .redundantReturn, .conditionalAssignment],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testOldSwift() {
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.8"))
    }

    func testPreserveEarlyExits() {
        let input = """
        func value() -> Int {
            if ready {
                log()
                return 1
            }
            return 2
        }

        func other() -> Int {
            if ready {
                return 1
            }
            log()
            return 2
        }

        func another() -> Int {
            if ready {
                return 1
            }
            // Explain the fallback.
            return 2
        }

        let closure = {
            if ready {
                return 1
            }
            return 2
        }
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }
}
