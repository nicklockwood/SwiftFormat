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

    func testJoinConsecutiveReturns() {
        let input = """
        func title() -> String {
            if let primary {
                return primary
            }
            if let secondary {
                return secondary
            }
            if let subtitle {
                return subtitle
            }
            return "Untitled"
        }
        """
        let output = """
        func title() -> String {
            if let primary {
                return primary
            } else if let secondary {
                return secondary
            } else if let subtitle {
                return subtitle
            } else {
                return "Untitled"
            }
        }
        """
        let allRulesOutput = """
        func title() -> String {
            if let primary {
                primary
            } else if let secondary {
                secondary
            } else if let subtitle {
                subtitle
            } else {
                "Untitled"
            }
        }
        """
        testFormatting(for: input, [output, allRulesOutput], rules: [.preferIfElseExpressions],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testAvoidPartialChainWithExtraWorkOrComments() {
        let input = """
        func value() -> Int {
            if first {
                return 1
            }
            if second {
                return 2
            } else if third {
                log()
                return 3
            }
            return 4
        }

        func missingReturn() -> Int {
            if first {
                return 1
            } else if second {
                log()
            }
            return 2
        }

        func other() -> Int {
            if first {
                return 1
            }
            // Keep this condition separate.
            if second {
                return 2
            }
            return 3
        }
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testDisableInsideFirstBranchPreservesWholeChain() {
        let input = """
        func value(_ first: Bool, _ second: Bool) -> Int {
            if first {
                // swiftformat:disable preferIfElseExpressions
                return 1
            }
            if second {
                return 2
            }
            return 3
        }

        // swiftformat:enable preferIfElseExpressions
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testDisabledLineInLaterBranchPreservesWholeChain() {
        let input = """
        func value(_ first: Bool, _ second: Bool) -> Int {
            if first {
                return 1
            }
            if second {
                // swiftformat:disable:next preferIfElseExpressions
                return 2
            }
            return 3
        }
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testDoNotUsePreviousFunctionReturnType() {
        let input = """
        func value() -> Int {
            1
        }

        func notify() {
            if first {
                return notifyFirst()
            }
            if second {
                return notifySecond()
            }
            return notifyOthers()
        }
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testOldSwift() {
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.8"))
    }

    func testPreserveResultBuilderReturns() {
        let input = """
        @IntBuilder
        func value(_ flag: Bool) -> Int {
            if flag {
                return 1
            }
            return 2
        }

        protocol Number {
            @IntBuilder func value(_ flag: Bool) -> Int
        }

        struct Example: Number {
            func value(_ flag: Bool) -> Int {
                if flag {
                    return 1
                }
                return 2
            }
        }
        """
        testFormatting(for: input, rules: [.preferIfElseExpressions, .redundantReturn, .conditionalAssignment],
                       options: FormatOptions(swiftVersion: "5.9"))
    }

    func testPreserveVoidFunctionAfterValueReturningFunction() {
        let input = """
        func previous() -> Int {
            0
        }

        func action(_ flag: Bool) {
            if flag {
                return print(1)
            }
            return print(2)
        }
        """
        testFormatting(for: input, rule: .preferIfElseExpressions, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testIndentMultilineFallback() {
        let input = """
        func values(_ flag: Bool) -> [Int] {
            if flag {
                return []
            }
            return [
                1,
                2,
            ]
        }
        """
        let output = """
        func values(_ flag: Bool) -> [Int] {
            if flag {
                return []
            } else {
                return [
                    1,
                    2,
                ]
            }
        }
        """
        testFormatting(for: input, output, rule: .preferIfElseExpressions,
                       options: FormatOptions(swiftVersion: "5.9"), exclude: [.redundantReturn])
        // Selecting only the start of the fallback must not reindent the rest of it.
        XCTAssertEqual(try format(input, rules: [.preferIfElseExpressions],
                                  options: FormatOptions(swiftVersion: "5.9"), lineRange: 2 ... 5).output, input)
    }

    func testDisabledReturnKeepsBothReturns() {
        let input = """
        func value(_ flag: Bool) -> Int {
            if flag {
                // swiftformat:disable:next redundantReturn
                return 1
            }
            return 2
        }
        """
        let output = """
        func value(_ flag: Bool) -> Int {
            if flag {
                // swiftformat:disable:next redundantReturn
                return 1
            } else {
                return 2
            }
        }
        """
        testFormatting(for: input, [output], rules: [.preferIfElseExpressions, .redundantReturn, .conditionalAssignment],
                       options: FormatOptions(swiftVersion: "5.9"))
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
