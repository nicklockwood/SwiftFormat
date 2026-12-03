//
//  RedundantExtendedLifetimeTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 2026-08-26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantExtendedLifetimeTests: XCTestCase {
    func testRemovesInlineDeferredLifetimeAtStartOfTest() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func initialLoad() async {
                let store = makeStore()
                defer { withExtendedLifetime(store) {} }

                #expect(store.state.isReady)
                await waitForInitialRequests()
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func initialLoad() async {
                let store = makeStore()

                #expect(store.state.isReady)
                await waitForInitialRequests()
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testRemovesMultilineDeferredLifetimeInNestedScope() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testFeature() {
                if condition {
                    let observer = Observer()
                    defer {
                        withExtendedLifetime(observer) {}
                    }
                    observer.start()
                }
            }
        }
        """
        let output = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testFeature() {
                if condition {
                    let observer = Observer()
                    observer.start()
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testKeepsDeferredClosureBodyDeferred() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    withExtendedLifetime(observer) { subject in
                        subject.stop()
                    }
                }
                observer.start()
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    observer.stop()
                }
                observer.start()
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testKeepsInlineDeferredClosureBodyDeferred() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer { withExtendedLifetime(observer) { $0.stop() } }
                observer.start()
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer { observer.stop() }
                observer.start()
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testRemovesDeferredDiscardWithoutRemovingOtherStatements() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    _ = observer
                    cleanup()
                }
                observer.start()
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    cleanup()
                }
                observer.start()
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testPreservesDeferredLifetimeForOuterScopeVariable() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                observer.start()
                if condition {
                    defer { withExtendedLifetime(observer) {} }
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDeferredLifetimeWhenOtherwiseUnused() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer { withExtendedLifetime(observer) {} }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesInlineDeferredLifetimeWithOtherStatements() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer { withExtendedLifetime(observer) {}; cleanup() }
                observer.start()
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCommentInInlineDefer() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer { /* cleanup */ withExtendedLifetime(observer) {} }
                observer.start()
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCommentInsideDeferredLifetimeClosure() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    withExtendedLifetime(observer) {
                        // Keep this explanation.
                    }
                }
                observer.start()
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesClosingDeferBraceAndTrailingComment() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {
                    withExtendedLifetime(observer) {} } // cleanup
                observer.start()
            }
        }
        """
        let allRulesOutput = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                defer {} // cleanup
                observer.start()
            }
        }
        """
        testFormatting(for: input, [input, allRulesOutput], rules: [.redundantExtendedLifetime])
    }

    func testPreservesUnusedLocalShadowInDefer() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func feature() {
                let observer = Observer()
                observer.start()
                defer {
                    let observer = Observer()
                    withExtendedLifetime(observer) {}
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testRemovesEmptyCallInSwiftTestingTestCase() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
                withExtendedLifetime(observer) {}
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testRemovesEmptyCallInXCTestTestCase() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                XCTAssertTrue(observer.isRunning)
                withExtendedLifetime(observer) {
                }
            }
        }
        """
        let output = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                XCTAssertTrue(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testHoistsClosureBody() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) {
                    observer.start()
                    #expect(observer.isRunning)
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testPreservesCallWhereVariableIsNotOtherwiseReferenced() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer(handler: { XCTFail("unexpected") })
                withExtendedLifetime(observer) {}
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallOnStoredProperty() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            private var observer: Observer!

            func testMyFeature() {
                observer = Observer()
                observer.start()
                withExtendedLifetime(observer) {}
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallInNestedScope() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                DispatchQueue.main.async {
                    withExtendedLifetime(observer) {}
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallOutsideOfTestCase() {
        let input = """
        import XCTest

        final class MyFeatureHelper {
            func startObserving() {
                let observer = Observer()
                observer.start()
                withExtendedLifetime(observer) {}
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallInFileWithNoTestingFramework() {
        let input = """
        final class MyFeatureTests {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                withExtendedLifetime(observer) {}
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testHoistsClosureBodyWithShorthandArgument() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) {
                    $0.start()
                    $0.stop()
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                observer.stop()
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testHoistsClosureBodyWithNamedArgument() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) { observer in
                    observer.start()
                    observer.stop()
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                observer.stop()
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testRenamesDifferentlyNamedClosureArgument() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) { subject in
                    subject.start()
                    #expect(subject.isRunning)
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testPreservesShorthandArgumentOfNestedClosure() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) {
                    $0.start()
                    events.forEach { $0.send() }
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                events.forEach { $0.send() }
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testHoistsClosureBodyWithDiscardedArgument() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) { _ in
                    observer.start()
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }

    func testPreservesClosureWithCaptureList() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                withExtendedLifetime(observer) { [weak observer] in
                    observer?.stop()
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesClosureContainingReturn() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                withExtendedLifetime(observer) {
                    guard observer.isRunning else { return }

                    observer.stop()
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallWithNonVariableArgument() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                withExtendedLifetime(observer.child) {}
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesCallWhoseResultIsUsed() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                let isRunning = withExtendedLifetime(observer) {
                    observer.isRunning
                }
                #expect(isRunning)
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testRemovesMultipleCallsInSameTestCase() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                let subscription = observer.subscribe()
                observer.start()
                #expect(subscription.isActive)
                withExtendedLifetime(observer) {}
                withExtendedLifetime(subscription) {}
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                let subscription = observer.subscribe()
                observer.start()
                #expect(subscription.isActive)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testRemovesDiscardedValueStatement() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
                _ = observer
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementWhereVariableIsNotOtherwiseReferenced() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer(handler: { XCTFail("unexpected") })
                _ = observer
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementOnStoredProperty() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            private var observer: Observer!

            func testMyFeature() {
                observer = Observer()
                observer.start()
                _ = observer
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementInNestedScope() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                DispatchQueue.main.async {
                    _ = observer
                }
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementOutsideOfTestCase() {
        let input = """
        import XCTest

        final class MyFeatureHelper {
            func startObserving() {
                let observer = Observer()
                observer.start()
                _ = observer
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementWithNonVariableValue() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                _ = observer.child
                _ = observer.start()
                _ = try observer.value
                _ = await observer.value
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testRemovesDiscardedValueStatementAndExtendedLifetimeCallInSameTestCase() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                let subscription = observer.subscribe()
                observer.start()
                #expect(subscription.isActive)
                withExtendedLifetime(observer) {}
                _ = subscription
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                let subscription = observer.subscribe()
                observer.start()
                #expect(subscription.isActive)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueStatementWhenVariableIsOnlyReassigned() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                var first: Subscription? = observer.subscribe()
                var second: Subscription? = observer.subscribe()
                waitForObservation()
                first = nil
                second = nil

                _ = first
                _ = second
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesDiscardedValueOfMultilineExpression() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                _ = observer
                    .isRunning
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testPreservesUnrelatedUnderscores() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                for _ in 0 ..< 3 {
                    observer.tick()
                }
                let (_, count) = observer.state
                #expect(count == 3)
            }
        }
        """
        testFormatting(for: input, rule: .redundantExtendedLifetime)
    }

    func testRemovesLeadingCommentAndBlankLine() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)

                // Prevent the observer from being deallocated
                // until the end of the test.
                _ = observer
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testRemovesLeadingCommentOfExtendedLifetimeCall() {
        let input = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                XCTAssertTrue(observer.isRunning)
                // Keep the observer alive until the end of the test
                withExtendedLifetime(observer) {}
            }
        }
        """
        let output = """
        import XCTest

        final class MyFeatureTests: XCTestCase {
            func testMyFeature() {
                let observer = Observer()
                observer.start()
                XCTAssertTrue(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testPreservesTrailingCommentOfPreviousLine() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start() // starts observing
                _ = observer
                #expect(observer.isRunning)
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()
                observer.start() // starts observing
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantExtendedLifetime)
    }

    func testPreservesCommentAboveHoistedClosureBody() {
        let input = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()

                // Keep the observer alive while it's running
                withExtendedLifetime(observer) {
                    observer.start()
                    #expect(observer.isRunning)
                }
            }
        }
        """
        let output = """
        import Testing

        struct MyFeatureTests {
            @Test
            func myFeature() {
                let observer = Observer()

                // Keep the observer alive while it's running
                observer.start()
                #expect(observer.isRunning)
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantExtendedLifetime, .indent])
    }
}
