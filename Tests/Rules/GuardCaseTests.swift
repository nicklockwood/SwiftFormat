//
//  GuardCaseTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 11/30/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class GuardCaseTests: XCTestCase {
    func testGuardCaseFollowedByReturn() {
        let input = """
        private func isLoadingAsyncTitle(_ subtitle: Subtitle?) -> Bool {
            guard case .loading = subtitle?.asyncTitle else { return false }
            return true
        }
        """
        let output = """
        private func isLoadingAsyncTitle(_ subtitle: Subtitle?) -> Bool {
            switch subtitle?.asyncTitle {
            case .loading:
                return true
            default:
                return false
            }
        }
        """
        testFormatting(for: input, output, rule: .guardCase)
    }

    func testGuardCaseFollowedByReturnWithRedundantReturn() {
        let input = """
        private func isLoadingAsyncTitle(_ subtitle: Subtitle?) -> Bool {
            guard case .loading = subtitle?.asyncTitle else { return false }
            return true
        }
        """
        let output = """
        private func isLoadingAsyncTitle(_ subtitle: Subtitle?) -> Bool {
            switch subtitle?.asyncTitle {
            case .loading:
                true
            default:
                false
            }
        }
        """
        testFormatting(for: input, [output], rules: [.guardCase, .redundantReturn], options: FormatOptions(swiftVersion: "5.9"))
    }

    func testGuardCaseWithMultilineElseAndBindingWithRedundantReturn() {
        let input = """
        func value(from result: Result<Int, Error>) -> Int? {
            guard case let .success(value) = result else {
                logFailure()
                return nil
            }
            return value
        }
        """
        let output = """
        func value(from result: Result<Int, Error>) -> Int? {
            switch result {
            case let .success(value):
                return value
            default:
                logFailure()
                return nil
            }
        }
        """
        testFormatting(for: input, [output], rules: [.guardCase, .redundantReturn], options: FormatOptions(swiftVersion: "5.9"))
    }

    func testGuardCaseNotFollowedByReturnUnchanged() {
        let input = """
        func update(_ state: State) {
            guard case let .loaded(value) = state else { return }

            show(value)
        }
        """
        testFormatting(for: input, rule: .guardCase)
    }

    func testGuardCaseWithBreakInLoopUnchanged() {
        let input = """
        func firstLoaded(_ states: [State]) -> Int? {
            for state in states {
                guard case let .loaded(value) = state else { break }

                return value
            }
            return nil
        }
        """
        testFormatting(for: input, rule: .guardCase)
    }

    func testGuardCaseWithFallthroughInSwitchUnchanged() {
        let input = """
        switch value {
        case 1:
            guard case let .foo(result) = kind else {
                if isEnabled {
                    fallthrough
                }
                return 0
            }

            return result

        default:
            return 2
        }
        """
        testFormatting(for: input, rule: .guardCase)
    }

    func testGuardCaseWithFallthroughInLoopUnchanged() {
        let input = """
        switch value {
        case 1:
            guard case let .foo(result) = kind else {
                for item in items where item.isReady {
                    fallthrough
                }
                return 0
            }

            return result

        default:
            return 2
        }
        """
        testFormatting(for: input, rule: .guardCase)
    }

    func testGuardCaseWithNeverReturningElseUnchanged() {
        let input = """
        func value(from result: Result<Int, Error>) -> Int {
            guard case let .success(value) = result else { fatalError() }

            return value
        }
        """
        testFormatting(for: input, rule: .guardCase)
    }
}
