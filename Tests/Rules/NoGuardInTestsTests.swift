//
//  NoGuardInTestsTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 6/12/25.
//  Copyright © 2025 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class NoGuardInTestsTests: XCTestCase {
    // MARK: - XCTest tests

    func testReplaceGuardXCTFailWithXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testReplaceGuardXCTFailWithMessageWithXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue else {
                    XCTFail("Expected value to be non-nil")
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue, "Expected value to be non-nil")
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testDoesNotReplaceNonTestFunction() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func helper() {
                guard let value = optionalValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.testSuiteAccessControl, .validateTestCases])
    }

    func testPreserveGuardWithCleanupAfterXCTFail() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testLoading() {
                guard let value = optionalValue else {
                    XCTFail("Missing value")
                    resetCache()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceGuardWithDifferentElseBlock() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue else {
                    print("no value")
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testReplacesGuardWithDifferentExpression() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = getDifferentValue() else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(getDifferentValue())
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testDoesNotReplaceInClosure() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                doSomething {
                    guard let value = optionalValue else {
                        XCTFail()
                        return
                    }
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceInNestedFunc() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                func doSomething() {
                    guard let value = optionalValue else {
                        XCTFail()
                        return
                    }
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testPreservesExistingThrows() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                guard let value = optionalValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testHandlesAsyncFunction() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                let optionalValue = await function()
                guard let value = optionalValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async throws {
                let optionalValue = await function()
                let value = try XCTUnwrap(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testReplaceGuardReturnWithXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue else {
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testMultipleGuardStatements() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value1 = optionalValue1 else {
                    XCTFail()
                    return
                }
                guard let value2 = optionalValue2 else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value1 = try XCTUnwrap(optionalValue1)
                let value2 = try XCTUnwrap(optionalValue2)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testPreserveFailMessage() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value1 = optionalValue1 else {
                    XCTFail("Failed")
                    return
                }
                guard optionalValue2 != nil else {
                    XCTFail("Value was nil")
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value1 = try XCTUnwrap(optionalValue1, "Failed")
                XCTAssert(optionalValue2 != nil, "Value was nil")
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testPreserveFailMessageWithInterpolations() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard optionalValue2 == nil else {
                    XCTFail("Value was \\(String(describing: optionalValue2))")
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssert(optionalValue2 == nil, "Value was \\(String(describing: optionalValue2))")
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testNoMangleNontrivialGuardBody() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard optionalValue2 == nil else {
                    let value = optionalValue2 ?? ""
                    XCTFail("Value was \\(value)")
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testReplaceGuardWithMultipleConditionsXCTest() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue,
                      let other = otherValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                let other = try XCTUnwrap(otherValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testDoesNotReplaceAllConditionsInMultipleGuard() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard someCondition,
                      let value = optionalValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssert(someCondition)
                let value = try XCTUnwrap(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testReplaceMultipleGuardConditionsWithMixedPatterns() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue,
                      someCondition,
                      let other = otherValue else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                XCTAssert(someCondition)
                let other = try XCTUnwrap(otherValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testSimpleMultipleConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue, condition else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                XCTAssert(condition)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testSimpleMultipleConditions2() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard condition, 
                    let value = optionalValue
                else { XCTFail()
                    return }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssert(condition)
                let value = try XCTUnwrap(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert), exclude: [.wrapConditionalBodies])
    }

    func testHandlesFiveConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value1 = optional1,
                      let value2 = optional2,
                      let value3 = optional3,
                      let value4 = optional4,
                      let value5 = optional5 else {
                    XCTFail()
                    return
                }
                print(value1, value2, value3, value4, value5)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value1 = try XCTUnwrap(optional1)
                let value2 = try XCTUnwrap(optional2)
                let value3 = try XCTUnwrap(optional3)
                let value4 = try XCTUnwrap(optional4)
                let value5 = try XCTUnwrap(optional5)
                print(value1, value2, value3, value4, value5)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesTenConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value1 = optional1,
                      let value2 = optional2,
                      let value3 = optional3,
                      let value4 = optional4,
                      let value5 = optional5,
                      let value6 = optional6,
                      let value7 = optional7,
                      let value8 = optional8,
                      let value9 = optional9,
                      let value10 = optional10 else {
                    XCTFail()
                    return
                }
                print(value1, value2, value3, value4, value5, value6, value7, value8, value9, value10)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value1 = try XCTUnwrap(optional1)
                let value2 = try XCTUnwrap(optional2)
                let value3 = try XCTUnwrap(optional3)
                let value4 = try XCTUnwrap(optional4)
                let value5 = try XCTUnwrap(optional5)
                let value6 = try XCTUnwrap(optional6)
                let value7 = try XCTUnwrap(optional7)
                let value8 = try XCTUnwrap(optional8)
                let value9 = try XCTUnwrap(optional9)
                let value10 = try XCTUnwrap(optional10)
                print(value1, value2, value3, value4, value5, value6, value7, value8, value9, value10)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesMixedComplexConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard condition1,
                      let value1 = optional1,
                      condition2,
                      let value2 = optional2,
                      let value3 = optional3,
                      condition3,
                      let value4 = optional4,
                      let value5 = optional5,
                      condition4,
                      let value6 = optional6,
                      condition5 else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssert(condition1)
                let value1 = try XCTUnwrap(optional1)
                XCTAssert(condition2)
                let value2 = try XCTUnwrap(optional2)
                let value3 = try XCTUnwrap(optional3)
                XCTAssert(condition3)
                let value4 = try XCTUnwrap(optional4)
                let value5 = try XCTUnwrap(optional5)
                XCTAssert(condition4)
                let value6 = try XCTUnwrap(optional6)
                XCTAssert(condition5)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    // MARK: - Swift Testing tests

    func testReplaceGuardReturnWithRequire() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue else {
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testDoesNotReplaceNonTestFunctionSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            func helper() {
                guard let value = optionalValue else {
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.testSuiteAccessControl, .validateTestCases])
    }

    func testPreserveGuardWithCleanupAfterIssueRecord() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func loading() {
                guard let value = optionalValue else {
                    Issue.record("Missing value")
                    resetCache()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceGuardWithDifferentElseBlockSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue else {
                    print("no value")
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceInClosureSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                doSomething {
                    guard let value = optionalValue else {
                        return
                    }
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testSwiftTestingAddsThrows() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testSwiftTestingPreservesExistingThrows() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                guard let value = optionalValue else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testSwiftTestingAsyncFunction() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() async {
                let optionalValue = await function()
                guard let value = optionalValue else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() async throws {
                let optionalValue = await function()
                let value = try #require(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testSwiftTestingMultipleGuardStatements() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value1 = optionalValue1 else {
                    return
                }
                guard let value2 = optionalValue2 else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value1 = try #require(optionalValue1)
                let value2 = try #require(optionalValue2)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testReplaceGuardWithMultipleConditionsSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue,
                      someCondition else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                try #require(someCondition)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testReplaceMultipleOptionalBindingsSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue,
                      let other = otherValue else {
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                let other = try #require(otherValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testReplaceGuardIssueRecordWithRequire() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue else {
                    Issue.record()
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testReplaceGuardIssueRecordWithMessageWithRequire() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let value = optionalValue else {
                    Issue.record("Expected value to be non-nil")
                    return
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue, "Expected value to be non-nil")
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests)
    }

    func testNonUnwrapConditionsDontInsertThrows() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard condition, optionalValue != nil else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssert(condition)
                XCTAssert(optionalValue != nil)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    // MARK: - Variable shadowing tests

    func testDoesNotReplaceWhenVariableShadowing() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let foo: String? = ""
                guard let foo else {
                    XCTFail()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceWhenVariableShadowingWithReturn() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let value: String? = ""
                guard let value else {
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testHandlesGuardLetShorthand() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            private var optionalValue: String?

            func test_something() {
                guard let optionalValue else {
                    XCTFail()
                    return
                }
                print(optionalValue)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            private var optionalValue: String?

            func test_something() throws {
                let optionalValue = try XCTUnwrap(optionalValue)
                print(optionalValue)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesGuardLetShorthandSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something(value: String?) {
                guard let value else {
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something(value: String?) throws {
                let value = try #require(value)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesExplicitTypeAnnotation() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard var foo: Foo = getFoo() else {
                    XCTFail()
                    return
                }
                foo = otherFoo
                print(foo)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                var foo: Foo = try XCTUnwrap(getFoo())
                foo = otherFoo
                print(foo)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesExplicitTypeAnnotationWithShorthand() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let foo, let bar: Bar else {
                    XCTFail()
                    return
                }
                print(foo, bar)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let foo = try XCTUnwrap(foo)
                let bar: Bar = try XCTUnwrap(bar)
                print(foo, bar)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesComplexTypeAnnotation() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value: [String: Any] = getDictionary() else {
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value: [String: Any] = try XCTUnwrap(getDictionary())
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testHandlesTypeAnnotationSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard let result: Result<String, Error> = getResult() else {
                    return
                }
                print(result)
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let result: Result<String, Error> = try #require(getResult())
                print(result)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testPreservesDependentConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let result = sut.contentAsGalleryMediaItems.first
                guard let result, let image = result.image else {
                    XCTFail("gallery media item expected to be an image type")
                    return
                }
                print(image)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testConvertsBooleanConditionsToXCTAssert() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard someCondition,
                      let value = optionalValue else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssert(someCondition)
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert), exclude: [.blankLinesAfterGuardStatements])
    }

    func testConvertsBooleanConditionsToRequire() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard someCondition,
                      let value = optionalValue else {
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                try #require(someCondition)
                let value = try #require(optionalValue)
                print(value)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testConvertsMultipleBooleanConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard condition1,
                      condition2,
                      let value = optionalValue,
                      condition3 else {
                    XCTFail()
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssert(condition1)
                XCTAssert(condition2)
                let value = try XCTUnwrap(optionalValue)
                XCTAssert(condition3)
            }
        }
        """
        testFormatting(for: input, output, rule: .noGuardInTests, options: FormatOptions(booleanGuardsInTests: .convert))
    }

    func testPreservesBooleanGuardWithOptionDisabled() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard polygons.count > 1 else {
                    return
                }

                let a = Set(polygons[0].vertices)
            }
        }
        """
        let options = FormatOptions(booleanGuardsInTests: .preserve)
        testFormatting(for: input, rule: .noGuardInTests, options: options)
    }

    func testPreservesBooleanGuardWithOptionDisabledSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard polygons.count > 1 else {
                    return
                }

                let a = Set(polygons[0].vertices)
            }
        }
        """
        let options = FormatOptions(booleanGuardsInTests: .preserve)
        testFormatting(for: input, rule: .noGuardInTests, options: options)
    }

    func testPreservesGuardWithMixedConditionsWithOptionDisabled() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard someCondition,
                      let value = optionalValue else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        let options = FormatOptions(booleanGuardsInTests: .preserve)
        testFormatting(for: input, rule: .noGuardInTests, options: options, exclude: [.blankLinesAfterGuardStatements, .wrapMultilineStatementBraces])
    }

    func testStillConvertsOptionalBindingGuardWithOptionDisabled() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let value = optionalValue else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(booleanGuardsInTests: .preserve)
        testFormatting(for: input, output, rule: .noGuardInTests, options: options, exclude: [.blankLinesAfterGuardStatements])
    }

    func testStillConvertsTrailingIfWithOptionDisabled() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true, booleanGuardsInTests: .preserve)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testPreservesGuardWithShadowedVariable() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let foo = "existing"
                guard someCondition,
                      let foo = optionalFoo else {
                    XCTFail()
                    return
                }
                print(foo)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements, .wrapMultilineStatementBraces])
    }

    func testPreservesGuardWithAnyShadowing() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let bar = "existing"
                guard someCondition,
                      let foo = optionalFoo,
                      let bar = optionalBar else {
                    XCTFail()
                    return
                }
                print(foo, bar)
            }
        }
        """
        // Since bar is shadowed, we preserve the entire guard
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements, .wrapMultilineStatementBraces])
    }

    func testPreservesGuardWithMixedCasePattern() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard let foo = optionalFoo,
                      case .success(let value) = result else {
                    XCTFail()
                    return
                }
                print(foo, value)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements, .hoistPatternLet, .wrapMultilineStatementBraces])
    }

    // MARK: - Await tests

    func testPreservesGuardWithAwaitInCondition() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                guard let value = await getAsyncValue() else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testPreservesGuardWithAwaitInConditionSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() async {
                guard let value = await getAsyncValue() else {
                    return
                }
                print(value)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements])
    }

    func testPreservesGuardWithAwaitInMultipleConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                guard let value1 = optionalValue,
                      let value2 = await getAsyncValue() else {
                    XCTFail()
                    return
                }
                print(value1, value2)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements, .wrapMultilineStatementBraces])
    }

    func testPreservesGuardWithAvailableCondition() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard #available(iOS 26, *) else {
                    XCTFail()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testPreservesGuardWithAvailableConditionSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                guard #available(iOS 26, *) else {
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testPreservesGuardWithUnavailableCondition() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard #unavailable(iOS 26) else {
                    XCTFail()
                    return
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testPreservesGuardWithAvailableAmongMultipleConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                guard #available(iOS 26, *),
                      let value = optionalValue else {
                    XCTFail()
                    return
                }
                print(value)
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.blankLinesAfterGuardStatements, .wrapMultilineStatementBraces])
    }

    // MARK: - No import tests

    func testDoesNothingWithoutImport() {
        let input = """
        func test_something() {
            guard let value = optionalValue else {
                return
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    // MARK: - If statement tests

    func testReplaceTrailingIfLetWithXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let optionalValue: Int? = 42
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let optionalValue: Int? = 42
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetShorthandWithXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let optionalValue {
                    print(optionalValue)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let optionalValue = try XCTUnwrap(optionalValue)
                print(optionalValue)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetWithRequire() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                let optionalValue: Int? = 42
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let optionalValue: Int? = 42
                let value = try #require(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetWithMultipleConditions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue, let other = optionalOther {
                    print(value, other)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                let other = try XCTUnwrap(optionalOther)
                print(value, other)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetWithBooleanCondition() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue, value > 0 {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceIfLetNotAtEnd() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue {
                    print(value)
                }
                doSomethingElse()
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceIfLetWithElse() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue {
                    print(value)
                } else {
                    print("no value")
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceIfLetInClosure() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                doSomething {
                    if let value = optionalValue {
                        print(value)
                    }
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testDoesNotReplaceIfLetWithVariableShadowing() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let value: Int? = 42
                if let value {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testReplaceTrailingIfLetWithMultipleBodyStatements() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testContentTextRangeExcludesPrefix() {
                let textView = UITextView()
                textView.text = "$100"

                let optionalRange = textView.contentTextRange(prefix: "$", suffix: nil)
                XCTAssertNotNil(optionalRange)
                if let range = optionalRange {
                    let startOffset = textView.offset(from: textView.beginningOfDocument, to: range.start)
                    let endOffset = textView.offset(from: textView.beginningOfDocument, to: range.end)
                    XCTAssertEqual(startOffset, 1)
                    XCTAssertEqual(endOffset, 4)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testContentTextRangeExcludesPrefix() throws {
                let textView = UITextView()
                textView.text = "$100"

                let optionalRange = textView.contentTextRange(prefix: "$", suffix: nil)
                XCTAssertNotNil(optionalRange)
                let range = try XCTUnwrap(optionalRange)
                let startOffset = textView.offset(from: textView.beginningOfDocument, to: range.start)
                let endOffset = textView.offset(from: textView.beginningOfDocument, to: range.end)
                XCTAssertEqual(startOffset, 1)
                XCTAssertEqual(endOffset, 4)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testDoesNotReplaceIfLetWithPatternMatching() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if case .some(let value) = optionalValue {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.hoistPatternLet])
    }

    func testDoesNotReplaceIfLetWithAwait() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                if let value = await optionalValue {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testReplaceTrailingIfLetSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                if let value = optionalValue {
                    #expect(value > 0)
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                #expect(value > 0)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetWithBooleanConditionSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                if let value = optionalValue, value > 0 {
                    print(value)
                }
            }
        }
        """
        let output = """
        import Testing

        struct SomeTests {
            @Test
            func something() throws {
                let value = try #require(optionalValue)
                try #require(value > 0)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testReplaceTrailingIfLetPreservesExistingThrows() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testDoesNotReplaceNonTestIfLet() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func helper() {
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests, exclude: [.testSuiteAccessControl, .validateTestCases])
    }

    func testReplaceTrailingIfLetWithTypeAnnotation() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value: String = optionalValue {
                    print(value)
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let value: String = try XCTUnwrap(optionalValue)
                print(value)
            }
        }
        """
        let options = FormatOptions(guardLikeIfStatements: true)
        testFormatting(for: input, [output], rules: [.noGuardInTests, .indent], options: options)
    }

    func testPreservesTrailingIfLetByDefault() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                if let value = optionalValue {
                    print(value)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }

    func testPreservesTrailingIfLetByDefaultSwiftTesting() {
        let input = """
        import Testing

        struct SomeTests {
            @Test
            func something() {
                if let value = optionalValue {
                    #expect(value > 0)
                }
            }
        }
        """
        testFormatting(for: input, rule: .noGuardInTests)
    }
}
