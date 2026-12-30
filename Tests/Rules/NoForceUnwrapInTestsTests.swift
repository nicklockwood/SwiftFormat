// Created by Cal Stephens on 2025-09-16.
// Copyright © 2025 Airbnb Inc. All rights reserved.

import XCTest
@testable import SwiftFormat

final class NoForceUnwrapInTestsTests: XCTestCase {
    func testNestedForceUnwrapsInAssignmentSubscript() {
        let input = """
        import Testing

        @Test func link() {
            source[Range(sourceText.range(of: "@alice")!, in: source)!].link = URL(string: "https://example.com/@alice")!
        }
        """
        let output = """
        import Testing

        @Test func link() throws {
            source[Range(try #require(sourceText.range(of: "@alice")), in: source)!].link = try #require(URL(string: "https://example.com/@alice"))
        }
        """
        let hoistedOutput = """
        import Testing

        @Test func link() throws {
            try source[Range(#require(sourceText.range(of: "@alice")), in: source)!].link = try #require(URL(string: "https://example.com/@alice"))
        }
        """
        let options = FormatOptions(literalForceUnwraps: [])
        testFormatting(for: input, [output, hoistedOutput], rules: [.noForceUnwrapInTests], options: options)
    }

    func testForceUnwrapInsideExistingRequireUnchanged() {
        let input = """
        import Testing

        @Test func something() throws {
            let value = try #require(makeValue(optional!))
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapContainingExistingRequireUnchanged() {
        let input = """
        import Testing

        @Test func something() throws {
            let value = try makeValue(#require(optional))!
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testSimpleForceUnwrapInXCTest() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let result = myOptional!.with.nested!.property!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let result = try XCTUnwrap(myOptional?.with.nested?.property)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfLiteralInAssignment() {
        let input = #"""
        import XCTest

        class TestCase: XCTestCase {
            func test_literals() {
                let xmlData = "<UIView><macro name=\"foo\" value=\"foo\"/><UILabel text=\"{foo}\"/></UIView>".data(using: .utf8)!
                var first = [1, 2, 3].first!
                first = [4, 5, 6].first!
                let sum = [1, 2, 3].first! + other!
            }
        }
        """#
        let output = #"""
        import XCTest

        class TestCase: XCTestCase {
            func test_literals() throws {
                let xmlData = try XCTUnwrap("<UIView><macro name=\"foo\" value=\"foo\"/><UILabel text=\"{foo}\"/></UIView>".data(using: .utf8))
                var first = try XCTUnwrap([1, 2, 3].first)
                first = try XCTUnwrap([4, 5, 6].first)
                let sum = try XCTUnwrap([1, 2, 3].first) + XCTUnwrap(other)
            }
        }
        """#
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.preferNonfailableStringConversions])
    }

    func testForceUnwrapInKeyPathNotConverted() {
        let input = #"""
        import XCTest

        class TestCase: XCTestCase {
            func test_keyPaths() {
                let elementStore = pathStore.scope(\.[id: 0]!, action: \.[id: 0])
                let nickname = user[keyPath: \User.nickname!]
                let first = users[keyPath: \.first]!
            }
        }
        """#
        let output = #"""
        import XCTest

        class TestCase: XCTestCase {
            func test_keyPaths() throws {
                let elementStore = pathStore.scope(\.[id: 0]!, action: \.[id: 0])
                let nickname = user[keyPath: \User.nickname!]
                let first = try XCTUnwrap(users[keyPath: \.first])
            }
        }
        """#
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfImplicitMemberNotConverted() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_implicitMembers() {
                XCTAssertEqual(.init(rawValue: "foo")!, Kind.foo)
                XCTAssertEqual(.shared!, Kind.foo)
                XCTAssertEqual(Kind(rawValue: "foo")!, Kind.foo)
                XCTAssertEqual(Kind.shared!, Kind.foo)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_implicitMembers() {
                XCTAssertEqual(.init(rawValue: "foo")!, Kind.foo)
                XCTAssertEqual(.shared!, Kind.foo)
                XCTAssertEqual(Kind(rawValue: "foo"), Kind.foo)
                XCTAssertEqual(Kind.shared, Kind.foo)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfImplicitMemberNotConvertedInSwiftTesting() {
        let input = """
        import Testing

        @Test func implicitMembers() {
            #expect(.init(rawValue: "foo")! == Kind.foo)
            #expect(Kind.shared! == Kind.foo)
        }
        """
        let output = """
        import Testing

        @Test func implicitMembers() {
            #expect(.init(rawValue: "foo")! == Kind.foo)
            #expect(Kind.shared == Kind.foo)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfLiteralInAssignmentInSwiftTesting() {
        let input = """
        import Testing

        @Test func literals() {
            let data = "hello".data(using: .utf8)!
            let sum = [1, 2, 3].first! + other!
        }
        """
        let output = """
        import Testing

        @Test func literals() throws {
            let data = try #require("hello".data(using: .utf8))
            let sum = try #require([1, 2, 3].first) + #require(other)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.preferNonfailableStringConversions])
    }

    func testSimpleForceCast() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let result = fooBar(foo as! Foo)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let result = fooBar(try XCTUnwrap(foo as? Foo))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testSimpleForceUnwrapInSwiftTesting() {
        let input = """
        import Testing

        struct TestCase {
            @Test func something() {
                let result = myOptional!.with.nested!.property!
            }
        }
        """
        let output = """
        import Testing

        struct TestCase {
            @Test func something() throws {
                let result = try #require(myOptional?.with.nested?.property)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInAssignment() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_assignment() {
                let foo = someOptional!
                var bar = anotherOptional!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_assignment() throws {
                let foo = try XCTUnwrap(someOptional)
                var bar = try XCTUnwrap(anotherOptional)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInFunctionCallArguments() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_functionCall() {
                someFunction(myOptional!, anotherOptional!)
                XCTAssertEqual(result!.property, "expected")
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_functionCall() throws {
                someFunction(try XCTUnwrap(myOptional), try XCTUnwrap(anotherOptional))
                XCTAssertEqual(result?.property, "expected")
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testForceUnwrapInIfStatement() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_ifStatement() {
                if
                    foo!.bar(),
                    myOptional!.value == someValue
                {
                    // do something
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_ifStatement() throws {
                if
                    try XCTUnwrap(foo?.bar()),
                    myOptional?.value == someValue
                {
                    // do something
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInIfStatementWithMultipleOperators() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_ifStatement() {
                if (myOptional!.value + 10) == (someValue!.bar + 12) {
                    // do something
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_ifStatement() throws {
                if (try XCTUnwrap(myOptional?.value) + 10) == (try XCTUnwrap(someValue?.bar) + 12) {
                    // do something
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testForceUnwrapInGuardStatement() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_guardStatement() {
                guard
                    foo!.bar(),
                    myOptional!.value == someValue
                else {
                    return
                }
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_guardStatement() throws {
                guard
                    try XCTUnwrap(foo?.bar()),
                    myOptional?.value == someValue
                else {
                    return
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInArraySubscript() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_arraySubscript() {
                let element = array[myOptional!]
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_arraySubscript() throws {
                let element = array[try XCTUnwrap(myOptional)]
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testForceUnwrapInReturnStatement() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_return() {
                return myOptional!.array!.first(where: { foo.bar == baaz })
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_return() throws {
                return try XCTUnwrap(myOptional?.array?.first(where: { foo.bar == baaz }))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testMultipleForceUnwrapsInExpression() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_multipleForceUnwraps() {
                let result = myOptional! + anotherOptional!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_multipleForceUnwraps() throws {
                let result = try XCTUnwrap(myOptional) + XCTUnwrap(anotherOptional)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOnOperatorRHS() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_rhs() throws {
                let sum = 1 + value! * other!
                let existingTry = try getValue() + value!
                let nested = 1 + (2 * value!)
                XCTAssertEqual(1 + value!, 3)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_rhs() throws {
                let sum = try 1 + XCTUnwrap(value) * XCTUnwrap(other)
                let existingTry = try getValue() + XCTUnwrap(value)
                let nested = 1 + (try 2 * XCTUnwrap(value))
                XCTAssertEqual(try 1 + XCTUnwrap(value), 3)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testForceUnwrapOnOperatorRHSInSwiftTesting() {
        let input = """
        import Testing

        @Test func example() {
            #expect(1 + value! == 3)
            let negated = flag == !value!
            let optional = try? getValue() + value!
            let commented = 1 + /* value */ value!
        }
        """
        let output = """
        import Testing

        @Test func example() throws {
            #expect(try 1 + #require(value) == 3)
            let negated = try flag == !#require(value)
            let optional = try? getValue() + #require(value)
            let commented = try 1 + /* value */ #require(value)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapWithPropertyAccess() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_propertyAccess() {
                let result = object!.property!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_propertyAccess() throws {
                let result = try XCTUnwrap(object?.property)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testNonTestFunctionIsNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func something() {
                let result = myOptional!
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests, exclude: [.testSuiteAccessControl, .validateTestCases])
    }

    func testForceUnwrapInClosureIsNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testReturnValue() -> Bool {
                foo!.bar!
            }

            func notATest() {
                print(foo!.bar!)
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests, exclude: [.testSuiteAccessControl, .validateTestCases])
    }

    func testForceUnwrapInStringInterpolationIsNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_closure() {
                // Can't be try since string interpolation is a non-throwing autoclosure
                print("foo \\(bar!)")
                print("foo \\(foo!.bar!.baaz == quux)")
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInNestedFunctionIsNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_nestedFunction() {
                func helper() {
                    let result = myOptional!
                }
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapInDeferIsNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_defer() {
                // Can't be try since errors can't be thrown out of a defer body
                defer { let result = myOptional! }
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testAlreadyThrowingFunction() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_alreadyThrowing() throws {
                let result = myOptional!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_alreadyThrowing() throws {
                let result = try XCTUnwrap(myOptional)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testAsyncThrowingFunction() {
        let input = """
        import Testing

        struct TestCase {
            @Test func asyncTest() async {
                let myOptional = await function()
                let result = myOptional!
            }
        }
        """
        let output = """
        import Testing

        struct TestCase {
            @Test func asyncTest() async throws {
                let myOptional = await function()
                let result = try #require(myOptional)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testComplexExpression() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_complexExpression() {
                XCTAssertEqual(
                    myDictionary["key"]!.processedValue(with: parameter!),
                    expectedResult
                )
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_complexExpression() throws {
                XCTAssertEqual(
                    myDictionary["key"]?.processedValue(with: try XCTUnwrap(parameter)),
                    expectedResult
                )
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testSwiftTestingWithMultipleAttributes() {
        let input = """
        import Testing

        struct TestCase {
            @Test
            @available(iOS 14, *)
            func multipleAttributes() {
                let result = myOptional!
            }
        }
        """
        let output = """
        import Testing

        struct TestCase {
            @Test
            @available(iOS 14, *)
            func multipleAttributes() throws {
                let result = try #require(myOptional)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testImplicitlyUnwrappedOptionalTypesAreNotModified() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_implicitlyUnwrappedOptionals() {
                let foo: String! = "test"
                var bar: Int! = 42
                let result = foo! + "suffix"
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_implicitlyUnwrappedOptionals() throws {
                let foo: String! = "test"
                var bar: Int! = 42
                let result = try XCTUnwrap(foo) + "suffix"
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceCastExpressions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_forceCasts() {
                XCTAssertEqual(route.query as! [String: String], ["a": "b"])
                XCTAssert((foo! as! Bar).baaz!)
                XCTAssert((foo! as! Bar).baaz)
            }

            func testMoreComplexForceCasts() throws {
                XCTAssert(((foo! as! Bar).baaz as! Baaz)())
                XCTAssert((foo as! [String: Any])["bar"])
                XCTAssert(foo!.baaz! is Bar)
                XCTAssert(foo!.baaz! as Bar)
                XCTAssertTrue((font.attributeDictionary[NSAttributedString.Key.font] as! UIFont).pointSize > 20)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_forceCasts() throws {
                XCTAssertEqual(route.query as? [String: String], ["a": "b"])
                XCTAssert(try XCTUnwrap((foo as? Bar)?.baaz))
                XCTAssert(try XCTUnwrap((foo as? Bar)?.baaz))
            }

            func testMoreComplexForceCasts() throws {
                XCTAssert(try XCTUnwrap(((foo as? Bar)?.baaz as? Baaz)?()))
                XCTAssert(try XCTUnwrap((foo as? [String: Any])?["bar"]))
                XCTAssert(try XCTUnwrap(foo?.baaz) is Bar)
                XCTAssert(try XCTUnwrap(foo?.baaz) as Bar)
                XCTAssertTrue(try XCTUnwrap((font.attributeDictionary[NSAttributedString.Key.font] as? UIFont)?.pointSize) > 20)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceTryExpressions() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_force_try() {
                let foo = try! foo.bar() // preserved
                let bar = try! bar!.baaz()!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_force_try() throws {
                let foo = try! foo.bar() // preserved
                let bar = try XCTUnwrap(try bar?.baaz())
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.noForceTryInTests])
    }

    func testForceUnwrapInAssignmentLHS() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrapInAssignment() {
                foo!.bar!.baaz = quux
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrapInAssignment() {
                foo?.bar?.baaz = quux
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapWithPrefixOperator() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrapWithPrefixOperator() throws {
                let foo = !foo!.bar!.boolean
                let bar: URL = .init(string: "foo.com")!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrapWithPrefixOperator() throws {
                let foo = !(try XCTUnwrap(foo?.bar?.boolean))
                let bar: URL = try XCTUnwrap(.init(string: "foo.com"))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry, .propertyTypes])
    }

    func testForceUnwrapInForceUnwrappedMethodCall() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_alreadyThrowing() throws {
                let foo = foo!(bar: (foo as! Bar).quux)
                    .baaz["quux"](baaz: baaz!)
                    .quux[quux!]!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_alreadyThrowing() throws {
                let foo = try XCTUnwrap(foo?(bar: try XCTUnwrap((foo as? Bar)?.quux))
                    .baaz["quux"](baaz: try XCTUnwrap(baaz))
                    .quux[try XCTUnwrap(quux)])
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testTestHelperIsNotUpdated() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_helper(arg: Bool) {
                let result = myOptional!.with.nested!.property! && arg
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests, exclude: [.testSuiteAccessControl])
    }

    func testDisableRule() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                // swiftformat:disable:next noForceUnwrapInTests
                let result = myOptional!.with.nested!.property!
            }
        }
        """

        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrappedMethodCallBase() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrappedMethodCallBase() throws {
                foo!.prepareA()
                foo!.prepareB()
                XCTAssertNotNil(foo!.bar)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testForceUnwrappedMethodCallBase() throws {
                foo?.prepareA()
                foo?.prepareB()
                XCTAssertNotNil(try XCTUnwrap(foo?.bar))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testXCTAssertEqual_KeepsForceUnwrapsAsOptionalChaining() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(foo!.bar, baaz!.quux)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(foo?.bar, baaz?.quux)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testXCTAssertNil_KeepsForceUnwrapsAsOptionalChaining() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertNil(foo!.bar)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertNil(foo?.bar)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testEqualityComparison_KeepsForceUnwrapsAsOptionalChaining() {
        let input = """
        import Testing

        @Test func something() {
            #expect(foo!.bar == baaz)
        }
        """
        let output = """
        import Testing

        @Test func something() {
            #expect(foo?.bar == baaz)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testEqualityComparisonWithNil_KeepsForceUnwrapsAsOptionalChaining() {
        let input = """
        import Testing

        @Test func something() {
            #expect(foo!.bar == nil)
        }
        """
        let output = """
        import Testing

        @Test func something() {
            #expect(foo?.bar == nil)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testXCTAssertEqualWithAccuracy_RequiresXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(foo!.value, 3.14, accuracy: 0.01)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssertEqual(try XCTUnwrap(foo?.value), 3.14, accuracy: 0.01)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testXCTAssertEqualWithCast_makesCastOptional() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(buffer.readInteger()! as UInt8, 1)
                XCTAssertEqual(NSData.fromDatabaseValue(value)! as Data, data)
                XCTAssertEqual(foo!.bars[index]! as Set<Bar>, bars)
                XCTAssertEqual(foo! as Bar?, bar)
                XCTAssertNil(foo!.bar as Bar)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(buffer.readInteger() as UInt8?, 1)
                XCTAssertEqual(NSData.fromDatabaseValue(value) as Data?, data)
                XCTAssertEqual(foo?.bars[index] as Set<Bar>?, bars)
                XCTAssertEqual(foo as Bar?, bar)
                XCTAssertNil(foo?.bar as Bar?)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testXCTAssertEqualWithCastInLargerExpression_RequiresXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(buffer.readInteger()! as Int + 1, 2)
                XCTAssertEqual(value! as Double, 1, accuracy: 0.1)
                XCTAssertNil(foo! as any Fooable)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                XCTAssertEqual(try XCTUnwrap(buffer.readInteger()) as Int + 1, 2)
                XCTAssertEqual(try XCTUnwrap(value) as Double, 1, accuracy: 0.1)
                XCTAssertNil(try XCTUnwrap(foo) as any Fooable)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapWithOperatorFollowing_RequiresXCTUnwrap() {
        let input = """
        import Testing

        @Test func something() {
            #expect(foo!.bar + 2 == 3)
        }
        """
        let output = """
        import Testing

        @Test func something() throws {
            #expect(try #require(foo?.bar) + 2 == 3)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapAfterOtherConvertedForceUnwraps() {
        let input = """
        import Testing

        @Test func something() {
            let foo = foo!.bar!.baaz!
            let bar = bar!.baaz!.quux!
            #expect(baaz! + 1 == 2)
        }
        """
        let output = """
        import Testing

        @Test func something() throws {
            let foo = try #require(foo?.bar?.baaz)
            let bar = try #require(bar?.baaz?.quux)
            #expect(try #require(baaz) + 1 == 2)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOnBothSidesOfOperator() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testCharacterDescription() {
                XCTAssertEqual(Consumer<String>
                    .character(in: UnicodeScalar(11)! ... UnicodeScalar(17)!).description, "U+000B – U+0011")
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testCharacterDescription() throws {
                XCTAssertEqual(Consumer<String>
                    .character(in: try XCTUnwrap(UnicodeScalar(11)) ... XCTUnwrap(UnicodeScalar(17))).description, "U+000B – U+0011")
            }
        }
        """
        let options = FormatOptions(literalForceUnwraps: [])
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, options: options, exclude: [.hoistTry])
    }

    func testForceUnwrapOnRightOfOperator() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let all = foo! + bar! * baaz!
                let sum = try foo() + bar!.baaz
                XCTAssert(try foo() && !bar!)
                let product = (try foo() + bar!) * 2
                let grouped = try (1 + 2) + bar!
                let negated = try -(1 + 2) + bar!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let all = try XCTUnwrap(foo) + XCTUnwrap(bar) * XCTUnwrap(baaz)
                let sum = try foo() + XCTUnwrap(bar?.baaz)
                XCTAssert(try foo() && !XCTUnwrap(bar))
                let product = (try foo() + XCTUnwrap(bar)) * 2
                let grouped = try (1 + 2) + XCTUnwrap(bar)
                let negated = try -(1 + 2) + XCTUnwrap(bar)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testForceUnwrapOnRightOfOperatorInSwiftTesting() {
        let input = """
        import Testing

        @Test func something() {
            #expect(foo! + bar! == 3)
            #expect(try flag() && !foo! || bar!)
            let nested = 1 + (foo!)!
        }
        """
        let output = """
        import Testing

        @Test func something() throws {
            #expect(try #require(foo) + #require(bar) == 3)
            #expect(try flag() && !#require(foo) || #require(bar))
            let nested = 1 + (try #require(foo))!
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry, .redundantParens])
    }

    func testForceUnwrapOnRightOfOperatorWithDifferentTryScopes() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let sum = foo + bar!
                let foo = try bar()
                (1 + 2) + baaz!
                let multiline = try foo
                    + bar!
                let cast = try 1
                    as Int + bar!
                let optional = try? bar() + baaz!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let sum = try foo + XCTUnwrap(bar)
                let foo = try bar()
                try (1 + 2) + XCTUnwrap(baaz)
                let multiline = try foo
                    + XCTUnwrap(bar)
                let cast = try 1
                    as Int + XCTUnwrap(bar)
                let optional = try? bar() + XCTUnwrap(baaz)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOnRightOfOperatorInUnsupportedExpressionUnchanged() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                let quux = condition ? foo! : bar
                let cast = try foo + bar! as! Baaz
                let ternary = try 1 + (flag ? foo : bar)!
                let nested = try 1 + foo!!
                let nestedCast = try 1 + (foo as! Int?)!
                let awaited = try 1 + (await bar())!
                let awaitedExpression = try await foo() + bar()!
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testImplicitlyUnwrappedOptionalCastTypeUnchanged() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                XCTAssertEqual(try expression.evaluate() as Double!, 1)
                let value = try foo() as Int!
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOnRightOfRequireUnchangedInSwiftTesting() {
        let input = """
        import Testing

        @Test func something() throws {
            let first = try 1 + #require(foo).first!
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOnRightOfOperatorWithHoistTryInSwiftTesting() {
        let input = """
        import Testing

        @Test func something() {
            let value = try first() + makeValue(optional!).number!
        }
        """
        let output = """
        import Testing

        @Test func something() throws {
            let value = try first() + makeValue(#require(optional)).number!
        }
        """
        testFormatting(for: input, [output], rules: [.noForceUnwrapInTests, .hoistTry])
    }

    func testLiteralForceUnwrapsPreserved() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testLiterals() {
                let url = URL(string: "https://example.com")!
                let scalar = UnicodeScalar("a")!
                XCTAssertEqual(URL(string: "https://example.com/path")!.path, "/path")
                XCTAssertEqual(Consumer<String>
                    .character(in: UnicodeScalar(11)! ... UnicodeScalar(17)!).description, "U+000B – U+0011")
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testLiteralForceUnwrapsPreservedInSwiftTesting() {
        let input = """
        import Testing

        @Test func literals() {
            let url = URL(string: "https://example.com")!
            #expect(UnicodeScalar(0x1F600)!.properties.isEmoji)
            #expect(Unicode.Scalar(0x1F600)!.properties.isEmoji)
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfCallWithNonLiteralArgumentsConverted() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testURLs() {
                let first = URL(string: path)!
                let second = URL(string: "https://\\(host)")!
                let third = URL(string: "https://example.com" + path)!
                let fourth = URL(string: "https://example.com")!.host!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testURLs() throws {
                let first = try XCTUnwrap(URL(string: path))
                let second = try XCTUnwrap(URL(string: "https://\\(host)"))
                let third = try XCTUnwrap(URL(string: "https://example.com" + path))
                let fourth = try XCTUnwrap(URL(string: "https://example.com")!.host)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapOfOtherCallWithLiteralArgumentsConverted() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testOtherCalls() {
                let image = UIImage(named: "icon")!
                let link = page.URL(string: "https://example.com")!
                let value = makeValue().URL(string: "https://example.com")!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testOtherCalls() throws {
                let image = try XCTUnwrap(UIImage(named: "icon"))
                let link = try XCTUnwrap(page.URL(string: "https://example.com"))
                let value = try XCTUnwrap(makeValue().URL(string: "https://example.com"))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testLiteralForceUnwrapInsideLongerExpressionPreserved() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func testHosts() {
                let first = (URL(string: "https://example.com")!).host!
                let second = [URL(string: "https://example.com")!][0].host!
                let third = (URL(string: "https://example.com")! as URL).host!
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func testHosts() throws {
                let first = try XCTUnwrap((URL(string: "https://example.com")!).host)
                let second = try XCTUnwrap([URL(string: "https://example.com")!][0].host)
                let third = try XCTUnwrap((URL(string: "https://example.com")! as URL).host)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testLiteralForceUnwrapInsideLongerExpressionPreservedInSwiftTesting() {
        let input = """
        import Testing

        @Test func hosts() {
            let url = [URL(string: "https://example.com")!].first!
        }
        """
        let output = """
        import Testing

        @Test func hosts() throws {
            let url = try #require([URL(string: "https://example.com")!].first)
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testCustomLiteralForceUnwraps() {
        let input = #"""
        import XCTest

        class TestCase: XCTestCase {
            func testVersions() {
                let a = Version("1.2.3")!
                let b = Version(major: 1, minor: -2, beta: true)!
                let c = Version(#"1.0"#, 0x1F, 1000, 1.5)!
                let d = Version("""
                1.0
                """)!
                let e = Unicode.Scalar(0x1F600)!
                let f = Version()!
                let g = Version(major: count)!
                let h = Version(nil)!
            }
        }
        """#
        let output = #"""
        import XCTest

        class TestCase: XCTestCase {
            func testVersions() throws {
                let a = Version("1.2.3")!
                let b = Version(major: 1, minor: -2, beta: true)!
                let c = Version(#"1.0"#, 0x1F, 1000, 1.5)!
                let d = Version("""
                1.0
                """)!
                let e = Unicode.Scalar(0x1F600)!
                let f = try XCTUnwrap(Version())
                let g = try XCTUnwrap(Version(major: count))
                let h = try XCTUnwrap(Version(nil))
            }
        }
        """#
        let options = FormatOptions(literalForceUnwraps: ["Version", "Unicode.Scalar"])
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, options: options)
    }

    func testAwaitedForceUnwrapNotWrappedInXCTUnwrap() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async throws {
                let value = await client!.fetch()
                let response = try await middleware!.handle(request)
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testAsyncLetForceUnwrapUnchanged() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                async let value = client!.fetch()
                await print(value)
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testAsyncLetForceUnwrapUnchangedInSwiftTesting() {
        let input = """
        import Testing

        struct TestCase {
            @Test func something() async {
                async let value = client!.fetch()
                await print(value)
            }
        }
        """
        testFormatting(for: input, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrapNearAwaitConverted() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async {
                await client!.run()
                let value = await process(foo!.bar)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() async throws {
                await client?.run()
                let value = await process(try XCTUnwrap(foo?.bar))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }

    func testAwaitedForceUnwrapWrappedInRequire() {
        let input = """
        import Testing

        struct TestCase {
            @Test func something() async {
                let value = await client!.fetch()
            }
        }
        """
        let output = """
        import Testing

        struct TestCase {
            @Test func something() async throws {
                let value = try #require(await client?.fetch())
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testOptionalPropertyForceUnwrappedLater() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let pet = owner!.pet
                XCTAssertEqual(pet!.name, "Whiskers")
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let pet = owner?.pet
                XCTAssertEqual(pet?.name, "Whiskers")
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testOptionalPropertyComparedWithNilLater() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let error = result!.error
                let warning = result!.warning
                XCTAssertNil(error)
                XCTAssertTrue(warning == nil)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let error = result?.error
                let warning = result?.warning
                XCTAssertNil(error)
                XCTAssertTrue(warning == nil)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testOptionalPropertyComparedWithNilLaterInSwiftTesting() {
        let input = """
        import Testing

        struct TestCase {
            @Test func something() {
                let error = result!.error
                #expect(error == nil)
            }
        }
        """
        let output = """
        import Testing

        struct TestCase {
            @Test func something() {
                let error = result?.error
                #expect(error == nil)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrappedValueOfProperty() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let pet = owner!
                XCTAssertEqual(pet.name, "Whiskers")
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let pet = try XCTUnwrap(owner)
                XCTAssertEqual(pet.name, "Whiskers")
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testForceUnwrappedValueOfPropertyComparedWithNilLater() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let error = errorsByID["foo"]!
                XCTAssertNil(error)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let error = try XCTUnwrap(errorsByID["foo"])
                XCTAssertNil(error)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testPropertyWithSameNameAsUnwrappedMember() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let pet = owner!.pet
                let name = other.pet?.name
                print(pet, name)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let pet = try XCTUnwrap(owner?.pet)
                let name = other.pet?.name
                print(pet, name)
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests)
    }

    func testOperandInValueOfOptionalProperty() {
        let input = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() {
                let count = pets!.count + extra
                print(count!)
            }
        }
        """
        let output = """
        import XCTest

        class TestCase: XCTestCase {
            func test_something() throws {
                let count = try XCTUnwrap(pets?.count) + extra
                print(try XCTUnwrap(count))
            }
        }
        """
        testFormatting(for: input, output, rule: .noForceUnwrapInTests, exclude: [.hoistTry])
    }
}
