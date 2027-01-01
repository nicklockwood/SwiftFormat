//
//  ParsingHelpersTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 18/12/2019.
//  Copyright © 2019 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class ParsingHelpersTests: XCTestCase {
    func testMemberCallReceiverOnlyCrossesUnwrapsWhenRequested() throws {
        let formatter = Formatter(tokenize("""
        values?.first!.map { $0 }
        """))
        let dot = try XCTUnwrap(formatter.tokens.lastIndex(of: .operator(".", .infix)))
        XCTAssertNil(formatter.startOfMemberCallReceiver(endingAt: dot))
        XCTAssertEqual(formatter.startOfMemberCallReceiver(endingAt: dot, inspectingChain: true), 0)
    }

    func testMemberCallReceiverIgnoresUnwrapOnPreviousStatement() throws {
        let formatter = Formatter(tokenize("""
        _ = first!
        second.map { $0 }
        """))
        let dot = try XCTUnwrap(formatter.tokens.lastIndex(of: .operator(".", .infix)))
        let second = try XCTUnwrap(formatter.tokens.firstIndex(of: .identifier("second")))
        XCTAssertEqual(formatter.startOfMemberCallReceiver(endingAt: dot, inspectingChain: true), second)
    }

    func testMemberCallReceiverStopsAtNegationWhenInspectingChain() throws {
        let formatter = Formatter(tokenize("""
        !values!.contains(1)
        """))
        let dot = try XCTUnwrap(formatter.tokens.lastIndex(of: .operator(".", .infix)))
        XCTAssertNil(formatter.startOfMemberCallReceiver(endingAt: dot))
        XCTAssertEqual(formatter.startOfMemberCallReceiver(endingAt: dot, inspectingChain: true), 1)
    }

    func testMemberCallReceiverStillRejectsAnOrdinaryPrefixOperator() throws {
        let formatter = Formatter(tokenize("""
        -values.count
        """))
        let dot = try XCTUnwrap(formatter.tokens.lastIndex(of: .operator(".", .infix)))
        XCTAssertNil(formatter.startOfMemberCallReceiver(endingAt: dot))
        XCTAssertNil(formatter.startOfMemberCallReceiver(endingAt: dot, inspectingChain: true))
    }

    func testMemberCallReceiverInspectsButCannotPrefixImplicitMember() throws {
        let formatter = Formatter(tokenize("""
        .values?.map { $0 }
        """))
        let dot = try XCTUnwrap(formatter.tokens.lastIndex(of: .operator(".", .infix)))
        XCTAssertNil(formatter.startOfMemberCallReceiver(endingAt: dot))
        XCTAssertEqual(formatter.startOfMemberCallReceiver(endingAt: dot, inspectingChain: true), 0)
    }

    func testParseInlineArrayTypes() {
        for input in [
            """
            [3 of Int]
            """,
            """
            [N of [3 of Int]]?
            """,
            """
            InlineArray<-1, Int>
            """,
        ] {
            let formatter = Formatter(tokenize(input))
            XCTAssertEqual(formatter.parseType(at: 0)?.string, input)
        }
    }

    func testIntegerArrayLiteralIsNotType() {
        let formatter = Formatter(tokenize("""
        [3]
        """))
        XCTAssertNil(formatter.parseType(at: 0))
    }

    func testParseIntegerGenericConstraints() {
        for literal in ["3", "-3", "0xff", "-0b11", "0o7"] {
            let formatter = Formatter(tokenize("""
            where N == \(literal), T: Equatable
            """))
            let (types, range) = formatter.parseGenericTypes(from: 0)
            XCTAssertEqual(types.map(\.name), ["N", "T"])
            XCTAssertEqual(types.first?.conformances.first?.name, literal)
            XCTAssertEqual(range.upperBound, formatter.tokens.count - 1)
        }
    }

    func testParseValueGenericParameters() throws {
        let formatter = Formatter(tokenize("""
        <let N: Int, T, let M: Int>
        """))
        let types = formatter.parseGenericTypes(from: 0).types
        XCTAssertEqual(types.map(\.name), ["N", "T", "M"])
        XCTAssertEqual(types.map(\.isValue), [true, false, true])
        XCTAssertNil(try XCTUnwrap(types.first).asOpaqueParameter(useSomeAny: true))
    }

    func testParseFunctionReturningInlineArray() throws {
        let formatter = Formatter(tokenize("""
        func foo<let N: Int>() -> [N of Int] { fatalError() }
        """))
        let declaration = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 0))
        XCTAssertEqual(declaration.returnType?.string, "[N of Int]")
        XCTAssertNotNil(declaration.bodyRange)
    }

    func testFunctionDeclarationKeywords() {
        for keyword in ["func", "init", "subscript"] {
            XCTAssertTrue(keyword.isFunctionDeclarationKeyword)
            XCTAssertTrue(Token.keyword(keyword).isFunctionDeclarationKeyword)
        }
        XCTAssertFalse("var".isFunctionDeclarationKeyword)
        XCTAssertFalse(Token.keyword("var").isFunctionDeclarationKeyword)
        XCTAssertFalse(Token.identifier("func").isFunctionDeclarationKeyword)
    }

    func testPropertyAccessorKeywords() {
        for keyword in ["get", "set", "willSet", "didSet", "init", "_read", "_modify"] {
            XCTAssertTrue(Token.identifier(keyword).isPropertyAccessorKeyword)
            XCTAssertTrue(Token.keyword(keyword).isPropertyAccessorKeyword)
        }
        XCTAssertFalse(Token.identifier("func").isPropertyAccessorKeyword)
        XCTAssertFalse(Token.stringBody("get").isPropertyAccessorKeyword)
    }

    func testSubscriptAccessorKeywords() {
        for keyword in ["get", "set", "_read", "_modify"] {
            XCTAssertTrue(Token.identifier(keyword).isSubscriptAccessorKeyword)
            XCTAssertTrue(Token.keyword(keyword).isSubscriptAccessorKeyword)
        }
        for keyword in ["willSet", "didSet", "init"] {
            XCTAssertFalse(Token.identifier(keyword).isSubscriptAccessorKeyword)
            XCTAssertFalse(Token.keyword(keyword).isSubscriptAccessorKeyword)
        }
        XCTAssertFalse(Token.identifier("func").isSubscriptAccessorKeyword)
        XCTAssertFalse(Token.stringBody("get").isSubscriptAccessorKeyword)
    }

    // MARK: isStartOfClosure

    // types

    func testStructBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("struct Foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testStructWithProtocolBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("struct Foo: Bar {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
    }

    func testStructWithMultipleProtocolsBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("struct Foo: Bar, Baz {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
    }

    func testClassBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("class Foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testProtocolBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("protocol Foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testEnumBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("enum Foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testExtensionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("extension Foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testTypeWhereBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("class Foo<T> where T: Equatable {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 14))
    }

    func testInitWhereBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init() where T: Equatable {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    // conditional statements

    func testIfBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testIfLetBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if let foo = foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
    }

    func testIfCommaBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if foo, bar {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
    }

    func testIfElseBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if foo {} else {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 9))
    }

    func testIfConditionClosureTreatedAsClosure() {
        let formatter = Formatter(tokenize("""
        if let foo = { () -> Int? in 5 }() {}
        """))
        XCTAssertTrue(formatter.isStartOfClosure(at: 8))
        XCTAssertFalse(formatter.isStartOfClosure(at: 26))
    }

    func testIfConditionClosureTreatedAsClosure2() {
        let formatter = Formatter(tokenize("if !foo { bar } {}"))
        XCTAssertTrue(formatter.isStartOfClosure(at: 5))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testIfConditionWithoutSpaceNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if let foo = bar(){}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testIfTryAndCallBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("if try true && explode() {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testGuardElseBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("guard foo else {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 6))
    }

    func testWhileBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("while foo {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testForInBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("for foo in bar {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
    }

    func testRepeatBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("repeat {} while foo"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 2))
    }

    func testDoCatchBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("do {} catch Foo.error {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 2))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testClosureRecognizedInsideGuardCondition() {
        let formatter = Formatter(tokenize("""
        guard let bar = { nil }() else {
            return nil
        }
        """))
        XCTAssertTrue(formatter.isStartOfClosure(at: 8))
        XCTAssertFalse(formatter.isStartOfClosure(at: 18))
    }

    func testTrailingClosureFollowedByRestOfCondition() {
        for condition in [
            "if foo.contains { $0 }, bar {}",
            "if foo.contains { $0 } && bar {}",
            "if foo.contains { $0 }\n    && bar {}",
            "if foo.first { $0 }! > 1 {}",
            "if foo.first { $0 }?.bar == 1 {}",
            "if foo.first { $0 } is Bar {}",
            "if foo.map { $0 }[0] {}",
            "for bar in foo.map { $0 } + baz {}",
            "for bar in foo.filter { $0 } where bar {}",
        ] {
            let formatter = Formatter(tokenize(condition))
            let braces = formatter.tokens.indices.filter { formatter.tokens[$0] == .startOfScope("{") }
            XCTAssertTrue(formatter.isStartOfClosure(at: braces[0]), condition)
            XCTAssertFalse(formatter.isStartOfClosure(at: braces[1]), condition)
        }
    }

    func testBracesAfterConsumeInStatementNotTreatedAsClosure() {
        for statement in [
            "if consume foo {}",
            "if let foo = consume bar {}",
            "if bar, consume foo {}",
            "while let foo = consume bar {}",
            "for foo in consume bar {}",
            "switch consume foo {}",
        ] {
            let formatter = Formatter(tokenize(statement))
            XCTAssertFalse(formatter.isStartOfClosure(at: formatter.tokens.count - 2), statement)
        }
    }

    func testTrailingClosureAfterConsumeTreatedAsClosure() {
        let formatter = Formatter(tokenize("let foo = consume bar.map { $0 }"))
        XCTAssertTrue(formatter.isStartOfClosure(at: 12))
    }

    func testClosureInIfCondition() {
        let formatter = Formatter(tokenize("""
        if let btn = btns.first { !$0.isHidden } {}
        """))
        XCTAssertTrue(formatter.isStartOfClosure(at: 12))
        XCTAssertFalse(formatter.isStartOfClosure(at: 21))
    }

    func testClosureInIfCondition2() {
        let formatter = Formatter(tokenize("""
        if let foo, let btn = btns.first { !$0.isHidden } {}
        """))
        XCTAssertTrue(formatter.isStartOfClosure(at: 17))
        XCTAssertFalse(formatter.isStartOfClosure(at: 26))
    }

    // functions

    func testFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() { bar = 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 6))
    }

    func testGenericFunctionNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo<T: Equatable>(_: T) {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 16))
    }

    func testNonVoidFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> Int {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
    }

    func testOptionalReturningFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> Int? {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testTupleReturningFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> (Int, Bool) {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 15))
    }

    func testArrayReturningFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> [Int] {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testNonVoidFunctionAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> Int\n{\n    return 5\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
    }

    func testThrowingFunctionBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() throws { bar = 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
    }

    func testThrowingFunctionWithReturnTypeNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() throws -> Bar {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testFunctionWithOpaqueReturnTypeNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo() -> any Bar {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testThrowingFunctionWithGenericReturnTypeNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo<Baz>() throws -> Bar<Baz> {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 18))
    }

    func testFunctionAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo()\n{\n    bar = 5\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 6))
    }

    func testFunctionWithWhereClauseBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo<U, V>() where T == Result<U, V> {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 26))
    }

    func testThrowingFunctionWithWhereClauseBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("func foo<U, V>() throws where T == Result<U, V> {}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 28))
    }

    func testClosureInForInWhereClauseNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("for foo in foos where foo.method() { print(foo) }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 16))
    }

    func testClosureInCaseWhereClause() {
        let formatter = Formatter(tokenize("""
        switch foo {
            case .bar
            where testValues.map(String.init).compactMap { $0 }
            .contains(baz):
                continue
        }
        """))
        XCTAssertTrue(formatter.isStartOfClosure(at: 26))
    }

    func testInitBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init() { foo = 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testGenericInitBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init<T>() { foo = 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
    }

    func testGenericOptionalInitBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init?<T>() { foo = 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
    }

    func testInitAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init()\n{\n    foo = 5\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 4))
    }

    func testOptionalInitNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init?() { return nil }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 5))
    }

    func testOptionalInitAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("init?()\n{\n    return nil\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 5))
    }

    func testDeinitBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("deinit { foo = nil }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 2))
    }

    func testDeinitAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("deinit\n{\n    foo = nil\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 2))
    }

    func testSubscriptBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("subscript(i: Int) -> Int { foo[i] }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testSubscriptAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("subscript(i: Int) -> Int\n{\n    foo[i]\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    // accessors

    func testComputedVarBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int { return 5 }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
    }

    func testComputedVarAllmanBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int\n{\n    return 5\n}"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
    }

    func testVarFollowedByBracesOnNextLineTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int\nfoo { return 5 }"))
        XCTAssert(formatter.isStartOfClosure(at: 9))
    }

    func testVarAssignmentBracesTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo = { return 5 }"))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    func testVarAssignmentBracesTreatedAsClosure2() {
        let formatter = Formatter(tokenize("var foo = bar { return 5 }"))
        XCTAssert(formatter.isStartOfClosure(at: 8))
    }

    func testTypedVarAssignmentBracesTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int = { return 5 }"))
        XCTAssert(formatter.isStartOfClosure(at: 9))
    }

    func testVarDidSetBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int { didSet {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testVarDidSetBracesNotTreatedAsClosure2() {
        let formatter = Formatter(tokenize("var foo = bar { didSet {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    func testVarDidSetBracesNotTreatedAsClosure3() {
        let formatter = Formatter(tokenize("var foo = bar() { didSet {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
        XCTAssertFalse(formatter.isStartOfClosure(at: 14))
    }

    func testVarDidSetWithExplicitParamBracesNotTreatedAsClosure() {
        let formatter = Formatter(tokenize("var foo: Int { didSet(old) {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
        XCTAssertFalse(formatter.isStartOfClosure(at: 14))
    }

    func testVarDidSetWithExplicitParamBracesNotTreatedAsClosure2() {
        let formatter = Formatter(tokenize("var foo: Array<Int> { didSet(old) {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
        XCTAssertFalse(formatter.isStartOfClosure(at: 17))
    }

    func testVarDidSetWithExplicitParamBracesNotTreatedAsClosure3() {
        let formatter = Formatter(tokenize("var foo = bar { didSet(old) {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
        XCTAssertFalse(formatter.isStartOfClosure(at: 15))
    }

    func testVarDidSetWithExplicitParamBracesNotTreatedAsClosure4() {
        let formatter = Formatter(tokenize("var foo = bar() { didSet(old) {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
        XCTAssertFalse(formatter.isStartOfClosure(at: 17))
    }

    func testVarDidSetWithExplicitParamBracesNotTreatedAsClosure5() {
        let formatter = Formatter(tokenize("var foo = [5] { didSet(old) {} }"))
        XCTAssertFalse(formatter.isStartOfClosure(at: 10))
        XCTAssertFalse(formatter.isStartOfClosure(at: 17))
    }

    // chained closures

    func testChainedTrailingClosureInVarChain() {
        let formatter = Formatter(tokenize("var foo = bar.baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 10))
        XCTAssert(formatter.isStartOfClosure(at: 18))
    }

    func testChainedTrailingClosureInVarChain2() {
        let formatter = Formatter(tokenize("var foo = bar().baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 12))
        XCTAssert(formatter.isStartOfClosure(at: 20))
    }

    func testChainedTrailingClosureInVarChain3() {
        let formatter = Formatter(tokenize("var foo = bar.baz() { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 12))
        XCTAssert(formatter.isStartOfClosure(at: 20))
    }

    func testChainedTrailingClosureInLetChain() {
        let formatter = Formatter(tokenize("let foo = bar.baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 10))
        XCTAssert(formatter.isStartOfClosure(at: 18))
    }

    func testChainedTrailingClosureInTypedVarChain() {
        let formatter = Formatter(tokenize("var foo: Int = bar.baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 13))
        XCTAssert(formatter.isStartOfClosure(at: 21))
    }

    func testChainedTrailingClosureInTypedVarChain2() {
        let formatter = Formatter(tokenize("var foo: Int = bar().baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 15))
        XCTAssert(formatter.isStartOfClosure(at: 23))
    }

    func testChainedTrailingClosureInTypedVarChain3() {
        let formatter = Formatter(tokenize("var foo: Int = bar.baz() { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 15))
        XCTAssert(formatter.isStartOfClosure(at: 23))
    }

    func testChainedTrailingClosureInTypedLetChain() {
        let formatter = Formatter(tokenize("let foo: Int = bar.baz { 5 }.quux { 6 }"))
        XCTAssert(formatter.isStartOfClosure(at: 13))
        XCTAssert(formatter.isStartOfClosure(at: 21))
    }

    // async / await

    func testAsyncClosure() {
        let formatter = Formatter(tokenize("{ (foo) async in foo }"))
        XCTAssert(formatter.isStartOfClosure(at: 0))
    }

    func testAsyncClosure2() {
        let formatter = Formatter(tokenize("{ foo async in foo }"))
        XCTAssert(formatter.isStartOfClosure(at: 0))
    }

    func testFunctionNamedAsync() {
        let formatter = Formatter(tokenize("foo = async { bar }"))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    func testAwaitClosure() {
        let formatter = Formatter(tokenize("foo = await { bar }"))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    // edge cases

    func testMultipleNestedTrailingClosures() {
        let repeatCount = 2
        let formatter = Formatter(tokenize("""
        override func foo() {
        bar {
        var baz = 5
        \(String(repeating: """
        fizz {
        buzz {
        fizzbuzz()
        }
        }

        """, count: repeatCount))}
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 8))
        XCTAssert(formatter.isStartOfClosure(at: 12))
        for i in stride(from: 0, to: repeatCount * 16, by: 16) {
            XCTAssert(formatter.isStartOfClosure(at: 24 + i))
            XCTAssert(formatter.isStartOfClosure(at: 28 + i))
        }
    }

    func testWrappedClosureAfterAnIfStatement() {
        let formatter = Formatter(tokenize("""
        if foo {}
        bar
            .baz {}
        """))
        XCTAssert(formatter.isStartOfClosure(at: 13))
    }

    func testWrappedClosureAfterSwitch() {
        let formatter = Formatter(tokenize("""
        switch foo {
        default:
            break
        }
        bar
            .map {
                // baz
            }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 20))
    }

    func testClosureInsideIfCondition() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), { x == y }() {}
        """))
        XCTAssert(formatter.isStartOfClosure(at: 13))
        XCTAssertFalse(formatter.isStartOfClosure(at: 25))
    }

    func testClosureInsideIfCondition2() {
        let formatter = Formatter(tokenize("""
        if foo == bar.map { $0.baz }.sorted() {}
        """))
        XCTAssert(formatter.isStartOfClosure(at: 10))
        XCTAssertFalse(formatter.isStartOfClosure(at: 22))
    }

    func testClosureInsideIfCondition3() {
        let formatter = Formatter(tokenize("""
        if baz, let foo = bar(), { x == y }() {}
        """))
        XCTAssert(formatter.isStartOfClosure(at: 16))
        XCTAssertFalse(formatter.isStartOfClosure(at: 28))
    }

    func testClosureAfterGenericType() {
        let formatter = Formatter(tokenize("let foo = Foo<String> {}"))
        XCTAssert(formatter.isStartOfClosure(at: 11))
    }

    func testAllmanClosureAfterFunction() {
        let formatter = Formatter(tokenize("""
        func foo() {}
        Foo
            .baz
            {
                baz()
            }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 16))
    }

    func testGenericInitializerTrailingClosure() {
        let formatter = Formatter(tokenize("""
        Foo<Bar>(0) { [weak self]() -> Void in }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 8))
    }

    func testParameterBodyAfterStringIsNotClosure() {
        let formatter = Formatter(tokenize("""
        var foo: String = "bar" {
            didSet { print("didSet") }
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 13))
    }

    func testParameterBodyAfterMultilineStringIsNotClosure() {
        let formatter = Formatter(tokenize("""
        var foo: String = \"\""
        bar
        \"\"" {
            didSet { print("didSet") }
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 15))
    }

    func testParameterBodyAfterNumberIsNotClosure() {
        let formatter = Formatter(tokenize("""
        var foo: Int = 10 {
            didSet { print("didSet") }
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 11))
    }

    func testParameterBodyAfterClosureIsNotClosure() {
        let formatter = Formatter(tokenize("""
        var foo: () -> String = { "bar" } {
            didSet { print("didSet") }
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 22))
    }

    func testParameterBodyAfterExecutedClosureIsNotClosure() {
        let formatter = Formatter(tokenize("""
        var foo: String = { "bar" }() {
            didSet { print("didSet") }
        }
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 19))
    }

    func testMainActorClosure() {
        let formatter = Formatter(tokenize("""
        let foo = { @MainActor in () }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    func testThrowingClosure() {
        let formatter = Formatter(tokenize("""
        let foo = { bar throws in bar }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    func testTypedThrowingClosure() {
        let formatter = Formatter(tokenize("""
        let foo = { bar throws(Foo) in bar }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 6))
    }

    func testNestedTypedThrowingClosures() {
        let formatter = Formatter(tokenize("""
        try! str.withCString(encodedAs: UTF8.self) { _ throws(Foo) in
            try! str.withCString(encodedAs: UTF8.self) { _ throws(Foo) in }
        }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 15))
        XCTAssert(formatter.isStartOfClosure(at: 42))
    }

    func testTrailingClosureOnOptionalMethod() {
        let formatter = Formatter(tokenize("""
        foo.bar? { print("") }
        """))
        XCTAssert(formatter.isStartOfClosure(at: 5))
    }

    func testMacroTrailingClosure() throws {
        for input in ["#m { 1 }", "#m(1) { $0 }", "#m<Int>(1) { $0 }", "#m<Int> { 1 }"] {
            let formatter = Formatter(tokenize(input))
            let braceIndex = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
            XCTAssert(formatter.isStartOfClosure(at: braceIndex), input)
        }
    }

    func testBraceAfterMacroInConditionNotTreatedAsClosure() throws {
        for input in ["if #m(1) {}", "while #m {}", "guard #m else {}"] {
            let formatter = Formatter(tokenize(input))
            let braceIndex = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
            XCTAssertFalse(formatter.isStartOfClosure(at: braceIndex), input)
        }
    }

    func testBraceAfterTypedThrows() {
        let formatter = Formatter(tokenize("""
        do throws(Foo) {} catch {}
        """))
        XCTAssertFalse(formatter.isStartOfClosure(at: 7))
        XCTAssertFalse(formatter.isStartOfClosure(at: 12))
    }

    // MARK: isConditionalStatement

    func testIfConditionContainingClosure() {
        let formatter = Formatter(tokenize("""
        if let btn = btns.first { !$0.isHidden } {}
        """))
        XCTAssertTrue(formatter.isConditionalStatement(at: 12))
        XCTAssertTrue(formatter.isConditionalStatement(at: 21))
    }

    func testIfConditionContainingClosure2() {
        let formatter = Formatter(tokenize("""
        if let foo, let btn = btns.first { !$0.isHidden } {}
        """))
        XCTAssertTrue(formatter.isConditionalStatement(at: 17))
        XCTAssertTrue(formatter.isConditionalStatement(at: 26))
    }

    // MARK: isAccessorKeyword

    func testDidSet() {
        let formatter = Formatter(tokenize("var foo: Int { didSet {} }"))
        XCTAssert(formatter.isAccessorKeyword(at: 9))
    }

    func testDidSetWillSet() {
        let formatter = Formatter(tokenize("""
        var foo: Int {
            didSet {}
            willSet {}
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 10))
        XCTAssert(formatter.isAccessorKeyword(at: 16))
    }

    func testGetSet() {
        let formatter = Formatter(tokenize("""
        var foo: Int {
            get { return _foo }
            set { _foo = newValue }
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 10))
        XCTAssert(formatter.isAccessorKeyword(at: 21))
    }

    func testSetGet() {
        let formatter = Formatter(tokenize("""
        var foo: Int {
            set { _foo = newValue }
            get { return _foo }
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 10))
        XCTAssert(formatter.isAccessorKeyword(at: 23))
    }

    func testGenericSubscriptSetGet() {
        let formatter = Formatter(tokenize("""
        subscript<T>(index: Int) -> T {
            set { _foo[index] = newValue }
            get { return _foo[index] }
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 18))
        XCTAssert(formatter.isAccessorKeyword(at: 34))
    }

    func testInit() {
        let formatter = Formatter(tokenize("""
        var foo: Int {
            init {}
            get {}
            set {}
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 10))
        XCTAssert(formatter.isAccessorKeyword(at: 16))
    }

    func testNotGetter() {
        let formatter = Formatter(tokenize("""
        func foo() {
            set { print("") }
        }
        """))
        XCTAssertFalse(formatter.isAccessorKeyword(at: 9))
    }

    func testFunctionInGetterPosition() {
        let formatter = Formatter(tokenize("""
        var foo: Int {
            `get`()
            return 5
        }
        """))
        XCTAssert(formatter.isAccessorKeyword(at: 10, checkKeyword: false))
    }

    func testNotSetterInit() {
        let formatter = Formatter(tokenize("""
        class Foo {
            init() { print("") }
        }
        """))
        XCTAssertFalse(formatter.isAccessorKeyword(at: 7))
    }

    // MARK: isEnumCase

    func testIsEnumCase() {
        let formatter = Formatter(tokenize("""
        enum Foo {
            case foo, bar
            case baz
        }
        """))
        XCTAssert(formatter.isEnumCase(at: 7))
        XCTAssert(formatter.isEnumCase(at: 15))
    }

    func testIsEnumCaseWithValue() {
        let formatter = Formatter(tokenize("""
        enum Foo {
            case foo, bar(Int)
            case baz
        }
        """))
        XCTAssert(formatter.isEnumCase(at: 7))
        XCTAssert(formatter.isEnumCase(at: 18))
    }

    func testIsEnumCaseAfterRawValue() {
        let formatter = Formatter(tokenize("""
        enum Foo: Int {
            case foo = 1
            case bar
        }
        """))
        XCTAssert(formatter.isEnumCase(at: 10))
        XCTAssert(formatter.isEnumCase(at: 19))
    }

    func testIsEnumCaseAfterStringRawValue() {
        let formatter = Formatter(tokenize("""
        enum Foo: String {
            case foo = "FOO"
            case bar = #"BAR"#
            case baz
        }
        """))
        XCTAssert(formatter.isEnumCase(at: 10))
        XCTAssert(formatter.isEnumCase(at: 21))
        XCTAssert(formatter.isEnumCase(at: 32))
    }

    func testIsNotEnumCase() {
        let formatter = Formatter(tokenize("""
        if case let .foo(bar) = baz {}
        """))
        XCTAssertFalse(formatter.isEnumCase(at: 2))
    }

    func testTypoIsNotEnumCase() {
        let formatter = Formatter(tokenize("""
        if let case .foo(bar) = baz {}
        """))
        XCTAssertFalse(formatter.isEnumCase(at: 4))
    }

    func testMixedCaseTypes() {
        let formatter = Formatter(tokenize("""
        enum Foo {
            case foo
            case bar(value: [Int])
        }

        func baz() {
            if case .foo = foo,
               case .bar(let value) = bar,
               value.isEmpty {}
        }
        """))
        XCTAssert(formatter.isEnumCase(at: 7))
        XCTAssert(formatter.isEnumCase(at: 12))
        XCTAssertFalse(formatter.isEnumCase(at: 38))
        XCTAssertFalse(formatter.isEnumCase(at: 49))
    }

    // MARK: modifierOrder

    func testModifierOrder() {
        let options = FormatOptions(modifierOrder: ["convenience", "override"])
        let formatter = Formatter([], options: options)
        XCTAssertEqual(formatter.preferredModifierOrder, [
            "private", "fileprivate", "internal", "package", "public", "open",
            "private(set)", "fileprivate(set)", "internal(set)", "package(set)", "public(set)", "open(set)",
            "final",
            "dynamic",
            "optional", "required",
            "indirect",
            "isolated", "nonisolated", "nonisolated(unsafe)",
            "lazy",
            "weak", "unowned", "unowned(safe)", "unowned(unsafe)",
            "static", "class",
            "borrowing", "consuming", "__consuming", "mutating", "nonmutating",
            "prefix", "infix", "postfix",
            "async",
            "convenience",
            "override",
        ])
    }

    func testModifierOrder2() {
        let options = FormatOptions(modifierOrder: [
            "override", "acl", "setterACL", "dynamic", "mutators",
            "lazy", "final", "required", "convenience", "typeMethods", "owned",
        ])
        let formatter = Formatter([], options: options)
        XCTAssertEqual(formatter.preferredModifierOrder, [
            "override",
            "private", "fileprivate", "internal", "package", "public", "open",
            "private(set)", "fileprivate(set)", "internal(set)", "package(set)", "public(set)", "open(set)",
            "dynamic",
            "indirect",
            "isolated", "nonisolated", "nonisolated(unsafe)",
            "static", "class",
            "borrowing", "consuming", "__consuming", "mutating", "nonmutating",
            "lazy",
            "final",
            "optional", "required",
            "prefix", "infix", "postfix",
            "async",
            "convenience",
            "weak", "unowned", "unowned(safe)", "unowned(unsafe)",
        ])
    }

    // MARK: startOfModifiers

    func testStartOfModifiers() {
        let formatter = Formatter(tokenize("""
        class Foo { @objc public required init() {} }
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 12, includingAttributes: false), 8)
    }

    func testStartOfModifiersIncludingNonisolated() {
        let formatter = Formatter(tokenize("""
        actor Foo { nonisolated public func foo() {} }
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 10, includingAttributes: true), 6)
    }

    func testStartOfModifiersIncludingAttributes() {
        let formatter = Formatter(tokenize("""
        class Foo { @objc public required init() {} }
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 12, includingAttributes: true), 6)
    }

    func testStartOfPropertyModifiers() {
        let formatter = Formatter(tokenize("""
        @objc public class override var foo: Int?
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 6, includingAttributes: true), 0)
    }

    func testStartOfPropertyModifiers2() {
        let formatter = Formatter(tokenize("""
        @objc(SFFoo) public var foo: Int?
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 7, includingAttributes: false), 5)
    }

    func testStartOfPropertyModifiers3() {
        let formatter = Formatter(tokenize("""
        @OuterType.Wrapper var foo: Int?
        """))
        XCTAssertEqual(formatter.startOfModifiers(at: 4, includingAttributes: true), 0)
    }

    func testStartOfModifiersWithModuleSelector() {
        let formatter = Formatter(tokenize("@SwiftUI::State var foo: Int"))
        // @SwiftUI=0, ::=1, State=2, " "=3, var=4
        XCTAssertEqual(formatter.startOfModifiers(at: 4, includingAttributes: true), 0)
    }

    func testStartOfModifiersWithModuleSelectorAndArgs() {
        let formatter = Formatter(tokenize("@SwiftUI::Environment(\\.bar) var bar"))
        // @SwiftUI=0, ::=1, Environment=2, (=3, \=4, .=5, bar=6, )=7, " "=8, var=9
        XCTAssertEqual(formatter.startOfModifiers(at: 9, includingAttributes: true), 0)
    }

    func testStartOfModifiersExcludingModuleSelectorAttribute() {
        let formatter = Formatter(tokenize("@SwiftUI::State var foo: Int"))
        // @SwiftUI=0, ::=1, State=2, " "=3, var=4
        XCTAssertEqual(formatter.startOfModifiers(at: 4, includingAttributes: false), 4)
    }

    func testModifiersForDeclarationWithModuleSelector() {
        let formatter = Formatter(tokenize("@SwiftUI::State var foo: Int"))
        var allModifiers = [String]()
        _ = formatter.modifiersForDeclaration(at: 4, contains: { _, modifier in
            allModifiers.append(modifier)
            return false
        })
        XCTAssertEqual(allModifiers, ["@SwiftUI::State"])
    }

    func testModifiersForDeclarationWithModuleSelectorAndArgs() {
        let formatter = Formatter(tokenize("@SwiftUI::Environment(\\.bar) var bar"))
        var allModifiers = [String]()
        _ = formatter.modifiersForDeclaration(at: 9, contains: { _, modifier in
            allModifiers.append(modifier)
            return false
        })
        XCTAssertEqual(allModifiers, ["@SwiftUI::Environment(\\.bar)"])
    }

    func testModifiersForDeclarationWithModuleSelectorOnFunc() throws {
        let formatter = Formatter(tokenize("@MyModule::MyAttribute(foo, bar) func myFunction() {}"))
        var allModifiers = [String]()
        let funcIndex = try XCTUnwrap(formatter.tokens.firstIndex(of: .keyword("func")))
        _ = formatter.modifiersForDeclaration(at: funcIndex, contains: { _, modifier in
            allModifiers.append(modifier)
            return false
        })
        XCTAssertEqual(allModifiers, ["@MyModule::MyAttribute(foo, bar)"])
    }

    func testStartOfAttributeWithModuleSelector() {
        let formatter = Formatter(tokenize("@SwiftUI::State var foo: Int"))
        // State at index 2 should trace back to @SwiftUI at index 0
        XCTAssertEqual(formatter.startOfAttribute(at: 2), 0)
    }

    func testStartOfAttributeWithGenericArgumentsMissingAttributeName() {
        let formatter = Formatter([.startOfScope("<"), .identifier("Int"), .endOfScope(">")])
        XCTAssertNil(formatter.startOfAttribute(at: 2))
    }

    func testEndOfAttributeWithModuleSelector() {
        let formatter = Formatter(tokenize("@SwiftUI::State var foo: Int"))
        // @SwiftUI at index 0 should extend to State at index 2
        XCTAssertEqual(formatter.endOfAttribute(at: 0), 2)
    }

    func testEndOfAttributeWithModuleSelectorAndArgs() {
        let formatter = Formatter(tokenize("@SwiftUI::Environment(\\.bar) var bar"))
        // @SwiftUI at index 0 should extend to ) at index 7
        XCTAssertEqual(formatter.endOfAttribute(at: 0), 7)
    }

    // MARK: processDeclaredVariables

    func testProcessCommaDelimitedDeclaredVariables() {
        let formatter = Formatter(tokenize("""
        let foo = bar(), x = y, baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "x", "baz"])
        XCTAssertEqual(index, 25)
    }

    func testProcessDeclaredVariablesInIfCondition() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), x == y, let baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 26)
    }

    func testProcessDeclaredVariablesInIfWithParenthetical() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), (x == y), let baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 28)
    }

    func testProcessDeclaredVariablesInIfWithClosure() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), { x == y }(), let baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 32)
    }

    func testProcessDeclaredVariablesInIfWithNamedClosureArgument() {
        let formatter = Formatter(tokenize("""
        if let foo = bar, foo.bar(baz: { $0 }), let baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 32)
    }

    func testProcessDeclaredVariablesInIfAfterCase() {
        let formatter = Formatter(tokenize("""
        if case let .foo(bar, .baz(quux: 5)) = foo, let baz2 = quux2 {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar", "baz2"])
        XCTAssertEqual(index, 33)
    }

    func testProcessDeclaredVariablesInIfWithArrayLiteral() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), [x] == y, let baz = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 28)
    }

    func testProcessDeclaredVariablesInIfLetAs() {
        let formatter = Formatter(tokenize("""
        if let foo = foo as? String, let bar = baz {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "bar"])
        XCTAssertEqual(index, 22)
    }

    func testProcessDeclaredVariablesInIfLetWithPostfixOperator() {
        let formatter = Formatter(tokenize("""
        if let foo = baz?.foo, let bar = baz?.bar {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "bar"])
        XCTAssertEqual(index, 23)
    }

    func testProcessCaseDeclaredVariablesInIfLetCommaCase() {
        let formatter = Formatter(tokenize("""
        if let foo = bar(), case .bar(var baz) = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo", "baz"])
        XCTAssertEqual(index, 25)
    }

    func testProcessCaseDeclaredVariablesInIfCaseLet() {
        let formatter = Formatter(tokenize("""
        if case let .foo(a: bar, b: baz) = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar", "baz"])
        XCTAssertEqual(index, 23)
    }

    func testProcessTupleDeclaredVariablesInIfLetSyntax() {
        let formatter = Formatter(tokenize("""
        if let (bar, a: baz) = quux, let x = y {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["x", "bar", "baz"])
        XCTAssertEqual(index, 25)
    }

    func testProcessTupleDeclaredVariablesInIfLetSyntax2() {
        let formatter = Formatter(tokenize("""
        if let ((a: bar, baz), (x, y)) = quux {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar", "baz", "x", "y"])
        XCTAssertEqual(index, 26)
    }

    func testProcessAwaitVariableInForLoop() {
        let formatter = Formatter(tokenize("""
        for await foo in DoubleGenerator() {
            print(foo)
        }
        """))
        var index = 0
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo"])
        XCTAssertEqual(index, 4)
    }

    func testProcessParametersInInit() {
        let formatter = Formatter(tokenize("""
        init(actor: Int, bar: String) {}
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["actor", "bar"])
        XCTAssertEqual(index, 11)
    }

    func testProcessGuardCaseLetVariables() {
        let formatter = Formatter(tokenize("""
        guard case let Foo.bar(foo) = baz
        else { return }
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo"])
        XCTAssertEqual(index, 15)
    }

    func testProcessLetDictionaryLiteralVariables() {
        let formatter = Formatter(tokenize("""
        let foo = [bar: 1, baz: 2]
        print(foo)
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["foo"])
        XCTAssertEqual(index, 17)
    }

    func testProcessLetStringLiteralFollowedByPrint() {
        let formatter = Formatter(tokenize("""
        let bar = "bar"
        print(bar)
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar"])
        XCTAssertEqual(index, 8)
    }

    func testProcessLetNumericLiteralFollowedByPrint() {
        let formatter = Formatter(tokenize("""
        let bar = 5
        print(bar)
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar"])
        XCTAssertEqual(index, 6)
    }

    func testProcessLetBooleanLiteralFollowedByPrint() {
        let formatter = Formatter(tokenize("""
        let bar = true
        print(bar)
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar"])
        XCTAssertEqual(index, 6)
    }

    func testProcessLetNilLiteralFollowedByPrint() {
        let formatter = Formatter(tokenize("""
        let bar: Bar? = nil
        print(bar)
        """))
        var index = 2
        var names = Set<String>()
        formatter.processDeclaredVariables(at: &index, names: &names)
        XCTAssertEqual(names, ["bar"])
        XCTAssertEqual(index, 10)
    }

    // MARK: parseDeclarations

    func testParseDeclarations() {
        let input = """
        import CoreGraphics
        import Foundation

        let global = 10

        @objc
        @available(iOS 13.0, *)
        @propertyWrapper("parameter")
        weak var multilineGlobal = ["string"]
            .map(\\.count)
        let anotherGlobal = "hello"

        /// Doc comment
        /// (multiple lines)
        func globalFunction() {
            print("hi")
        }

        protocol SomeProtocol {
            var getter: String { get async throws }
            func protocolMethod() -> Bool
        }

        class SomeClass {

            enum NestedEnum {
                /// Doc comment
                case bar
                func test() {}
            }

            /*
             * Block comment
             */

            private(set)
            var instanceVar = "test" // trailing comment

            @_silgen_name("__MARKER_functionWithNoBody")
            func functionWithNoBody(_ x: String) -> Int?

            @objc
            private var computed: String {
                get {
                    "computed string"
                }
            }

        }

        struct EmptyType {}

        struct Test{let foo: String}

        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(
            declarations[0].tokens.string,
            """
            import CoreGraphics

            """
        )

        XCTAssertEqual(
            declarations[1].tokens.string,
            """
            import Foundation


            """
        )

        XCTAssertEqual(
            declarations[2].tokens.string,
            """
            let global = 10


            """
        )

        XCTAssertEqual(
            declarations[3].tokens.string,
            """
            @objc
            @available(iOS 13.0, *)
            @propertyWrapper("parameter")
            weak var multilineGlobal = ["string"]
                .map(\\.count)

            """
        )

        XCTAssertEqual(
            declarations[4].tokens.string,
            """
            let anotherGlobal = "hello"


            """
        )

        XCTAssertEqual(
            declarations[5].tokens.string,
            """
            /// Doc comment
            /// (multiple lines)
            func globalFunction() {
                print("hi")
            }


            """
        )

        XCTAssertEqual(
            declarations[6].tokens.string,
            """
            protocol SomeProtocol {
                var getter: String { get async throws }
                func protocolMethod() -> Bool
            }


            """
        )

        XCTAssertEqual(
            declarations[6].body?[0].tokens.string,
            """
                var getter: String { get async throws }

            """
        )

        XCTAssertEqual(
            declarations[6].body?[1].tokens.string,
            """
                func protocolMethod() -> Bool

            """
        )

        XCTAssertEqual(
            declarations[7].tokens.string,
            """
            class SomeClass {

                enum NestedEnum {
                    /// Doc comment
                    case bar
                    func test() {}
                }

                /*
                 * Block comment
                 */

                private(set)
                var instanceVar = "test" // trailing comment

                @_silgen_name("__MARKER_functionWithNoBody")
                func functionWithNoBody(_ x: String) -> Int?

                @objc
                private var computed: String {
                    get {
                        "computed string"
                    }
                }

            }


            """
        )

        XCTAssertEqual(
            declarations[7].body?[0].tokens.string,
            """
                enum NestedEnum {
                    /// Doc comment
                    case bar
                    func test() {}
                }


            """
        )

        XCTAssertEqual(
            declarations[7].body?[0].body?[0].tokens.string,
            """
                    /// Doc comment
                    case bar

            """
        )

        XCTAssertEqual(
            declarations[7].body?[0].body?[1].tokens.string,
            """
                    func test() {}

            """
        )

        XCTAssertEqual(
            declarations[7].body?[1].tokens.string,
            """
                /*
                 * Block comment
                 */

                private(set)
                var instanceVar = "test" // trailing comment


            """
        )

        XCTAssertEqual(
            declarations[7].body?[2].tokens.string,
            """
                @_silgen_name(\"__MARKER_functionWithNoBody\")
                func functionWithNoBody(_ x: String) -> Int?


            """
        )

        XCTAssertEqual(
            declarations[7].body?[3].tokens.string,
            """
                @objc
                private var computed: String {
                    get {
                        "computed string"
                    }
                }


            """
        )

        XCTAssertEqual(
            declarations[8].tokens.string,
            """
            struct EmptyType {}


            """
        )

        XCTAssertEqual(
            declarations[9].tokens.string,
            """
            struct Test{let foo: String}

            """
        )

        XCTAssertEqual(
            declarations[9].body?[0].tokens.string,
            """
            let foo: String
            """
        )
    }

    func testParseClassFuncDeclarationCorrectly() {
        // `class func` is one of the few cases (possibly only!)
        // where a declaration will have more than one declaration token
        let input = """
        class Foo() {}

        class func foo() {}
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssert(declarations[0].keyword == "class")
        XCTAssert(declarations[1].keyword == "func")
    }

    func testParseMarkCommentsCorrectly() {
        let input = """
        class Foo {

            // MARK: Lifecycle

            init(json: JSONObject) throws {
                bar = try json.value(for: "bar")
                baz = try json.value(for: "baz")
            }

            // MARK: Internal

            let bar: String
            var baz: Int?

        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssert(declarations[0].keyword == "class")
        XCTAssert(declarations[0].body?[0].keyword == "init")
        XCTAssert(declarations[0].body?[1].keyword == "let")
        XCTAssert(declarations[0].body?[2].keyword == "var")
    }

    func testParseTrailingCommentsCorrectly() {
        let input = """
        struct Foo {
            var bar = "bar"
            /// Leading comment
            public var baz = "baz" // Trailing comment
            var quux = "quux"
        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(
            declarations[0].body?[0].tokens.string,
            """
                var bar = "bar"

            """
        )

        XCTAssertEqual(
            declarations[0].body?[0].tokens.string,
            """
                var bar = "bar"

            """
        )

        XCTAssertEqual(
            declarations[0].body?[1].tokens.string,
            """
                /// Leading comment
                public var baz = "baz" // Trailing comment

            """
        )

        XCTAssertEqual(
            declarations[0].body?[2].tokens.string,
            """
                var quux = "quux"

            """
        )
    }

    func testParseFreestandingMacroExpansionDeclaration() {
        let input = """
        extension Foo {
            #bar(
                Baz.self,
                value: 1,
            )
        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].keyword, "extension")
        XCTAssertEqual(declarations[0].body?[0].keyword, "#bar")
        XCTAssertEqual(
            declarations[0].body?[0].tokens.string,
            """
                #bar(
                    Baz.self,
                    value: 1,
                )

            """
        )
    }

    func testParseFreestandingMacroExpansionBetweenDeclarations() {
        let input = """
        struct Foo {
            let bar = 1
            #baz()
            func quux() {}
        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].body?[0].keyword, "let")
        XCTAssertEqual(declarations[0].body?[1].keyword, "#baz")
        XCTAssertEqual(declarations[0].body?[2].keyword, "func")
    }

    func testParseFreestandingMacroExpansionAfterSemicolon() {
        let input = """
        struct Foo {
            let bar = 1; #baz()
            func quux() {}
        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].body?[0].keyword, "let")
        XCTAssertEqual(declarations[0].body?[1].keyword, "#baz")
        XCTAssertEqual(declarations[0].body?[2].keyword, "func")
    }

    func testParseFreestandingMacroExpansionWithTrailingClosure() {
        let input = """
        #Preview {
            Foo()
        }

        struct Foo {}
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].keyword, "#Preview")
        XCTAssertEqual(declarations[1].keyword, "struct")
        XCTAssertEqual(
            declarations[0].tokens.string,
            """
            #Preview {
                Foo()
            }


            """
        )
    }

    func testParseMacroDeclarationExternalMacroExpressionAsSingleDeclaration() {
        let input = """
        @freestanding(declaration)
        macro Bar() = #externalMacro(module: "Macros", type: "Bar")
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations.count, 1)
        XCTAssertEqual(declarations[0].keyword, "macro")
        XCTAssertEqual(declarations[0].tokens.string, input)
    }

    func testParseDeclarationsWithSituationalKeywords() {
        let input = """
        let `static` = NavigationBarType.static(nil, .none)
        let foo = bar
        let `static` = NavigationBarType.static
        let bar = foo
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(
            declarations[0].tokens.string,
            """
            let `static` = NavigationBarType.static(nil, .none)

            """
        )

        XCTAssertEqual(
            declarations[1].tokens.string,
            """
            let foo = bar

            """
        )

        XCTAssertEqual(
            declarations[2].tokens.string,
            """
            let `static` = NavigationBarType.static

            """
        )

        XCTAssertEqual(
            declarations[3].tokens.string,
            """
            let bar = foo
            """
        )
    }

    func testParseSimpleCompilationBlockCorrectly() {
        let input = """
        #if DEBUG
        struct DebugFoo {
            let bar = "debug"
        }
        #endif
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertNotNil(declarations[0].keyword, "#if")
        XCTAssertEqual(declarations[0].body?[0].keyword, "struct")
        XCTAssertEqual(declarations[0].body?[0].body?[0].keyword, "let")
    }

    func testParseSimpleNestedCompilationBlockCorrectly() {
        let input = """
        #if canImport(UIKit)
        #if DEBUG
        struct DebugFoo {
            let bar = "debug"
        }
        #endif
        #endif
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertNotNil(declarations[0].keyword, "#if")
        XCTAssertEqual(declarations[0].body?[0].keyword, "#if")
        XCTAssertEqual(declarations[0].body?[0].body?[0].keyword, "struct")
        XCTAssertEqual(declarations[0].body?[0].body?[0].body?[0].keyword, "let")
    }

    func testParseComplexConditionalCompilationBlockCorrectly() {
        let input = """
        let beforeBlock = "baz"

        #if DEBUG
        struct DebugFoo {
            let bar = "debug"
        }
        #elseif BETA
        struct BetaFoo {
            let bar = "beta"
        }
        #else
        struct ProductionFoo {
            let bar = "production"
        }
        #endif

        #if EMPTY_BLOCK
        #endif

        let afterBlock = "quux"
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].keyword, "let")
        XCTAssertEqual(declarations[1].keyword, "#if")
        XCTAssertEqual(declarations[1].body?[0].keyword, "struct")
        XCTAssertEqual(declarations[1].body?[1].keyword, "struct")
        XCTAssertEqual(declarations[1].body?[2].keyword, "struct")
        XCTAssertEqual(declarations[2].keyword, "#if")
        XCTAssertEqual(declarations[3].keyword, "let")
    }

    func testParseSymbolImportCorrectly() {
        let input = """
        import protocol SomeModule.SomeProtocol
        import class SomeModule.SomeClass
        import enum SomeModule.SomeEnum
        import struct SomeModule.SomeStruct
        import typealias SomeModule.SomeTypealias
        import let SomeModule.SomeGlobalConstant
        import var SomeModule.SomeGlobalVariable
        import func SomeModule.SomeFunc

        struct Foo {
            init() {}
            public func instanceMethod() {}
        }
        """

        let originalTokens = tokenize(input)
        let declarations = Formatter(originalTokens).parseDeclarations()

        XCTAssertEqual(declarations[0].keyword, "import")
        XCTAssertEqual(declarations[1].keyword, "import")
        XCTAssertEqual(declarations[2].keyword, "import")
        XCTAssertEqual(declarations[3].keyword, "import")
        XCTAssertEqual(declarations[4].keyword, "import")
        XCTAssertEqual(declarations[5].keyword, "import")
        XCTAssertEqual(declarations[6].keyword, "import")
        XCTAssertEqual(declarations[7].keyword, "import")
        XCTAssertEqual(declarations[8].keyword, "struct")
        XCTAssertEqual(declarations[8].body?[0].keyword, "init")
        XCTAssertEqual(declarations[8].body?[1].keyword, "func")
    }

    func testClassOverrideDoesntCrashParseDeclarations() {
        let input = """
        class Foo {
            var bar: Int?
            class override var baz: String
        }
        """
        let tokens = tokenize(input)
        _ = Formatter(tokens).parseDeclarations()
    }

    func testParseDeclarationRangesInType() throws {
        let input = """
        class Foo {
            let bar = "bar"
            let baaz = "baaz"
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()

        XCTAssertEqual(declarations.count, 1)
        XCTAssertEqual(declarations[0].range, 0 ... 28)

        XCTAssertEqual(declarations[0].body?.count, 2)

        let barDeclarationRange = try XCTUnwrap(declarations[0].body?[0].range)
        XCTAssertEqual(barDeclarationRange, 6 ... 16)
        XCTAssertEqual(
            formatter.tokens[barDeclarationRange].string,
            "    let bar = \"bar\"\n"
        )

        let baazDeclarationRange = try XCTUnwrap(declarations[0].body?[1].range)
        XCTAssertEqual(baazDeclarationRange, 17 ... 27)
        XCTAssertEqual(
            formatter.tokens[baazDeclarationRange].string,
            "    let baaz = \"baaz\"\n"
        )
    }

    func testParseDeclarationRangesInConditionalCompilation() throws {
        let input = """
        #if DEBUG
        let bar = "bar"
        let baaz = "baaz"
        #endif
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()

        XCTAssertEqual(declarations.count, 1)
        XCTAssertEqual(declarations[0].range, 0 ... 24)
        XCTAssertEqual(declarations[0].tokens.map(\.string).joined(), input)

        XCTAssertEqual(declarations[0].body?.count, 2)

        let barDeclarationRange = try XCTUnwrap(declarations[0].body?[0].range)
        XCTAssertEqual(barDeclarationRange, 4 ... 13)
        XCTAssertEqual(
            formatter.tokens[barDeclarationRange].string,
            "let bar = \"bar\"\n"
        )

        let baazDeclarationRange = try XCTUnwrap(declarations[0].body?[1].range)
        XCTAssertEqual(baazDeclarationRange, 14 ... 23)
        XCTAssertEqual(
            formatter.tokens[baazDeclarationRange].string,
            "let baaz = \"baaz\"\n"
        )
    }

    func testParseConditionalCompilationWithNoInnerDeclarations() {
        let input = """
        struct Foo {
            // This type is empty
        }
        extension Foo {
            // This extension is empty
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()
        XCTAssertEqual(declarations.count, 2)

        XCTAssertEqual(
            declarations[0].tokens.map(\.string).joined(),
            """
            struct Foo {
                // This type is empty
            }

            """
        )

        XCTAssertEqual(
            declarations[1].tokens.map(\.string).joined(),
            """
            extension Foo {
                // This extension is empty
            }
            """
        )
    }

    func testParseConditionalCompilationWithArgument() {
        let input = """
        #if os(Linux)
        #error("Linux is currently not supported")
        #endif
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()
        XCTAssertEqual(declarations.count, 1)
        XCTAssertEqual(declarations[0].tokens.map(\.string).joined(), input)
    }

    func testParseConditionalAttributesAsPartOfFollowingDeclaration() {
        let input = """
        struct Foo {
            let bar = 1

            /// The kind of work.
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #elseif DEBUG
                @available(macOS 13, *)
            #endif
            public enum Kind {}
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()[0].body ?? []
        XCTAssertEqual(declarations.map(\.keyword), ["let", "enum"])
        XCTAssertEqual(declarations[1].tokens.string, """
            /// The kind of work.
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #elseif DEBUG
                @available(macOS 13, *)
            #endif
            public enum Kind {}

        """)
    }

    func testParseConditionalAttributesWithoutFollowingDeclaration() {
        let input = """
        struct Foo {
            let bar = 1
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #endif
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()[0].body ?? []
        XCTAssertEqual(declarations.map(\.keyword), ["let", "#if"])
        XCTAssertEqual(declarations[1].tokens.string, """
            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #endif

        """)
    }

    func testParseStackedConditionalAttributesAsPartOfFollowingDeclaration() {
        let input = """
        struct Foo {
            let bar = 1

            #if hasAttribute(nonexhaustive)
                @nonexhaustive
            #endif
            #if DEBUG
                @available(*, deprecated)
            #endif
            public enum Kind {}
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()[0].body ?? []
        XCTAssertEqual(declarations.map(\.keyword), ["let", "enum"])
        XCTAssertEqual(declarations[1].attributes, ["@nonexhaustive", "@available"])
    }

    func testParseIfExpressionDeclaration() {
        let input = """
        private lazy var x: [Any] =
          if let b {
            [b]
          } else if false {
            []
          } else {
            [1, 2]
          }

        private lazy var y = f()
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()
        XCTAssertEqual(declarations.count, 2)

        XCTAssertEqual(declarations[0].tokens.string, """
        private lazy var x: [Any] =
          if let b {
            [b]
          } else if false {
            []
          } else {
            [1, 2]
          }


        """)

        XCTAssertEqual(declarations[1].tokens.string, "private lazy var y = f()")
    }

    func testParsePropertyDeclarationWithPostfixIfdef() {
        let input = """
        struct Foo {
            let bar = Bar()
            #if DEBUG
                .debug()
            #endif

            let baaz = 1
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()[0].body ?? []
        XCTAssertEqual(declarations.map(\.keyword), ["let", "let"])
        XCTAssertEqual(declarations[0].tokens.string, """
            let bar = Bar()
            #if DEBUG
                .debug()
            #endif


        """)
    }

    func testParseDeclarationsWithMalformedTypes() {
        let input = """
        extension Foo {
            /// Invalid type, should still get handled properly
            private var foo: FooBar++ {
                guard
                    let foo = foo.bar,
                    let bar = foo.bar
                else {
                    return nil
                }

                return bar
            }
        }

        extension Foo {
            /// Invalid type, should still get handled properly
            func foo() -> FooBar++ {
                guard
                    let foo = foo.bar,
                    let bar = foo.bar
                else {
                    return nil
                }

                return bar
            }

            func bar() {}
        }
        """

        let formatter = Formatter(tokenize(input))
        let declarations = formatter.parseDeclarations()
        XCTAssertEqual(declarations.count, 2)
        XCTAssertEqual(declarations[0].body?.count, 1)
        XCTAssertEqual(declarations[1].body?.count, 2)

        XCTAssertEqual(declarations[0].body?[0].tokens.string, """
            /// Invalid type, should still get handled properly
            private var foo: FooBar++ {
                guard
                    let foo = foo.bar,
                    let bar = foo.bar
                else {
                    return nil
                }

                return bar
            }

        """)

        XCTAssertEqual(declarations[1].body?[0].tokens.string, """
            /// Invalid type, should still get handled properly
            func foo() -> FooBar++ {
                guard
                    let foo = foo.bar,
                    let bar = foo.bar
                else {
                    return nil
                }

                return bar
            }


        """)
    }

    // MARK: declarationScope

    func testDeclarationScope_classAndGlobals() {
        let input = """
        let foo = Foo()

        class Foo {
            let instanceMember = Bar()
        }

        let bar = Bar()
        """

        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        XCTAssertEqual(formatter.declarationScope(at: 3), .global) // foo
        XCTAssertEqual(formatter.declarationScope(at: 20), .type) // instanceMember
        XCTAssertEqual(formatter.declarationScope(at: 33), .global) // bar
    }

    func testDeclarationScope_classAndLocal() {
        let input = """
        class Foo {
            let instanceMember1 = Bar()

            var instanceMember2: Bar = {
                Bar()
            }

            func instanceMethod() {
                let localMember1 = Bar()
            }

            let instanceMember3 = Bar()

            let instanceMemberClosure = Foo {
                let localMember2 = Bar()
            }
        }
        """

        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        XCTAssertEqual(formatter.declarationScope(at: 9), .type) // instanceMember1
        XCTAssertEqual(formatter.declarationScope(at: 21), .type) // instanceMember2
        XCTAssertEqual(formatter.declarationScope(at: 31), .local) // Bar()
        XCTAssertEqual(formatter.declarationScope(at: 42), .type) // instanceMethod
        XCTAssertEqual(formatter.declarationScope(at: 51), .local) // localMember1
        XCTAssertEqual(formatter.declarationScope(at: 66), .type) // instanceMember3
        XCTAssertEqual(formatter.declarationScope(at: 78), .type) // instanceMemberClosure
        XCTAssertEqual(formatter.declarationScope(at: 89), .local) // localMember2
    }

    func testDeclarationScope_protocol() {
        let input = """
        protocol Bar {
            var foo { get }
        }
        """

        let formatter = Formatter(tokenize(input))
        XCTAssertEqual(formatter.declarationScope(at: 7), .type)
    }

    func testDeclarationScope_doCatch() {
        let input = """
        do {
            let decoder = JSONDecoder()
            return try decoder.decode(T.self, from: data)
        } catch {
            return error
        }
        """

        let formatter = Formatter(tokenize(input))
        XCTAssertEqual(formatter.declarationScope(at: 5), .local)
    }

    func testDeclarationScope_ifLet() {
        let input = """
        if let foo = bar {
            return foo
        }
        """

        let formatter = Formatter(tokenize(input))
        XCTAssertEqual(formatter.declarationScope(at: 2), .local)
    }

    // MARK: spaceEquivalentToWidth

    func testSpaceEquivalentToWidth() {
        let formatter = Formatter([])
        XCTAssertEqual(formatter.spaceEquivalentToWidth(10), "          ")
    }

    func testSpaceEquivalentToWidthWithTabs() {
        let options = FormatOptions(indent: "\t", tabWidth: 4, smartTabs: false)
        let formatter = Formatter([], options: options)
        XCTAssertEqual(formatter.spaceEquivalentToWidth(10), "\t\t  ")
    }

    // MARK: spaceEquivalentToTokens

    func testSpaceEquivalentToCode() {
        let tokens = tokenize("let a = b + c")
        let formatter = Formatter(tokens)
        XCTAssertEqual(formatter.spaceEquivalentToTokens(from: 0, upTo: tokens.count),
                       "             ")
    }

    func testSpaceEquivalentToImageLiteral() {
        let tokens = tokenize("let a = #imageLiteral(resourceName: \"abc.png\")")
        let formatter = Formatter(tokens)
        XCTAssertEqual(formatter.spaceEquivalentToTokens(from: 0, upTo: tokens.count),
                       "          ")
    }

    // MARK: startOfConditionalStatement

    func testIfTreatedAsConditional() {
        let formatter = Formatter(tokenize("if bar == baz {}"))
        for i in formatter.tokens.indices.dropLast(2) {
            XCTAssertEqual(formatter.startOfConditionalStatement(at: i), 0)
        }
    }

    func testIfLetTreatedAsConditional() {
        let formatter = Formatter(tokenize("if let bar = baz {}"))
        for i in formatter.tokens.indices.dropLast(2) {
            XCTAssertEqual(formatter.startOfConditionalStatement(at: i), 0)
        }
    }

    func testGuardLetTreatedAsConditional() {
        let formatter = Formatter(tokenize("guard let foo = bar else {}"))
        for i in formatter.tokens.indices.dropLast(4) {
            XCTAssertEqual(formatter.startOfConditionalStatement(at: i), 0)
        }
    }

    func testLetNotTreatedAsConditional() {
        let formatter = Formatter(tokenize("let foo = bar, bar = baz"))
        for i in formatter.tokens.indices {
            XCTAssertNil(formatter.startOfConditionalStatement(at: i))
        }
    }

    func testEnumCaseNotTreatedAsConditional() {
        let formatter = Formatter(tokenize("enum Foo { case bar }"))
        for i in formatter.tokens.indices {
            XCTAssertNil(formatter.startOfConditionalStatement(at: i))
        }
    }

    func testStartOfConditionalStatementConditionContainingUnParenthesizedClosure() {
        let formatter = Formatter(tokenize("""
        if let btn = btns.first { !$0.isHidden } {}
        """))
        XCTAssertEqual(formatter.startOfConditionalStatement(at: 12), 0)
        XCTAssertEqual(formatter.startOfConditionalStatement(at: 21), 0)
    }

    // MARK: isStartOfStatement

    func testAsyncAfterFuncNotTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        func foo()
            async
        """))
        XCTAssertFalse(formatter.isStartOfStatement(at: 7))
    }

    func testAsyncLetTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        async let foo = bar()
        """))
        XCTAssert(formatter.isStartOfStatement(at: 0))
    }

    func testAsyncIdentifierTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        func async() {}
        async()
        """))
        XCTAssert(formatter.isStartOfStatement(at: 9))
    }

    func testAsyncIdentifierNotTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        func async() {}
        let foo =
            async()
        """))
        XCTAssertFalse(formatter.isStartOfStatement(at: 16))
    }

    func testNumericFunctionArgumentNotTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        let foo = bar(
            200
        )
        """))
        XCTAssertFalse(formatter.isStartOfStatement(at: 10, treatingCollectionKeysAsStart: false))
    }

    func testStringLiteralFunctionArgumentNotTreatedAsStartOfStatement() {
        let formatter = Formatter(tokenize("""
        let foo = bar(
            "baz"
        )
        """))
        XCTAssertFalse(formatter.isStartOfStatement(at: 10, treatingCollectionKeysAsStart: false))
    }

    // MARK: - parseTypes

    func testParseSimpleType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo = .init()
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo")
    }

    func testParseOptionalType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo??? = .init()
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo???")
    }

    func testParseIOUType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo!! = .init()
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo!!")
    }

    func testDoesntParseTernaryOperatorAsType() {
        let formatter = Formatter(tokenize("""
        Foo.bar ? .foo : .bar
        """))
        XCTAssertEqual(formatter.parseType(at: 0)?.string, "Foo.bar")
    }

    func testDoesntParseMacroInvocationAsType() {
        let formatter = Formatter(tokenize("""
        let foo = #colorLiteral(1, 2, 3)
        """))
        XCTAssertNil(formatter.parseType(at: 6))
    }

    func testDoesntParseSelectorAsType() {
        let formatter = Formatter(tokenize("""
        let foo = #selector(Foo.bar)
        """))
        XCTAssertNil(formatter.parseType(at: 6))
    }

    func testDoesntParseArrayAsType() {
        let formatter = Formatter(tokenize("""
        let foo = [foo, bar].member()
        """))
        XCTAssertNil(formatter.parseType(at: 6))
    }

    func testDoesntParseDictionaryAsType() {
        let formatter = Formatter(tokenize("""
        let foo = [foo: bar, baaz: quux].member()
        """))
        XCTAssertNil(formatter.parseType(at: 6))
    }

    func testParsesArrayAsType() {
        let formatter = Formatter(tokenize("""
        let foo = [Foo]()
        """))
        XCTAssertEqual(formatter.parseType(at: 6)?.string, "[Foo]")
    }

    func testParsesDictionaryAsType() {
        let formatter = Formatter(tokenize("""
        let foo = [Foo: Bar]()
        """))
        XCTAssertEqual(formatter.parseType(at: 6)?.string, "[Foo: Bar]")
    }

    func testParseGenericType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo<Bar, Baaz> = .init()
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo<Bar, Baaz>")
    }

    func testUnqualifiedTypeName() {
        let qualified = Formatter(tokenize("""
        Operations.`default`<Int>
        """))
        let optional = Formatter(tokenize("""
        Operations.Op<Int>?
        """))
        XCTAssertEqual(qualified.parseType(at: 0)?.unqualifiedTypeName, "default")
        XCTAssertEqual(optional.parseType(at: 0)?.unqualifiedTypeName, "Op")
    }

    func testParseOptionalGenericType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo<Bar, Baaz>? = .init()
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo<Bar, Baaz>?")
    }

    func testParseDictionaryType() {
        let formatter = Formatter(tokenize("""
        let foo: [Foo: Bar] = [:]
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "[Foo: Bar]")
    }

    func testParseOptionalDictionaryType() {
        let formatter = Formatter(tokenize("""
        let foo: [Foo: Bar]? = [:]
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "[Foo: Bar]?")
    }

    func testParseTupleType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) = (Foo(), Bar())
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar)")
    }

    func testUnwrappingClosureTypePreservesArgumentAndReturnParens() throws {
        let formatter = Formatter(tokenize("((Int) -> (Int, Int))"))
        let type = try XCTUnwrap(formatter.parseType(at: 0))
        XCTAssertEqual(type.withoutParens().string, "(Int) -> (Int, Int)")
    }

    func testParseClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) -> (Foo, Bar) = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) -> (Foo, Bar)")
    }

    func testParseThrowingClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) throws -> Void
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) throws -> Void")
    }

    func testParseCallingConventionAttribute() {
        let formatter = Formatter(tokenize("""
        let foo: @convention(swift) (Int) -> Int
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "@convention(swift) (Int) -> Int")
    }

    func testParseAsyncClosureWithAdjacentAttribute() {
        let formatter = Formatter(tokenize("""
        let foo: @Sendable(Int) async -> Int
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "@Sendable(Int) async -> Int")
    }

    func testParseTypedThrowingClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) throws(MyFeatureError) -> Void
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) throws(MyFeatureError) -> Void")
    }

    func testParseAsyncClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) async -> Void
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) async -> Void")
    }

    func testParseAsyncThrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) async throws -> Void
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) async throws -> Void")
    }

    func testParseTypedAsyncThrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) async throws(MyCustomError) -> Void
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) async throws(MyCustomError) -> Void")
    }

    func testParseClosureTypeWithOwnership() {
        let formatter = Formatter(tokenize("""
        let foo: (consuming Foo, borrowing Bar) -> (Foo, Bar) = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(consuming Foo, borrowing Bar) -> (Foo, Bar)")
    }

    func testParseOptionalReturningClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (Foo, Bar) -> (Foo, Bar)? = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(Foo, Bar) -> (Foo, Bar)?")
    }

    func testParseOptionalClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: ((Foo, Bar) -> (Foo, Bar)?)? = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "((Foo, Bar) -> (Foo, Bar)?)?")
    }

    func testParseOptionalClosureTypeWithOwnership() {
        let formatter = Formatter(tokenize("""
        let foo: ((consuming Foo, borrowing Bar) -> (Foo, Bar)?)? = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "((consuming Foo, borrowing Bar) -> (Foo, Bar)?)?")
    }

    func testParseNestedThrowingClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (() throws -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(() throws -> Void)?")
    }

    func testParseNestedTypedThrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (() throws(MyError) -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(() throws(MyError) -> Void)?")
    }

    func testParseNestedAsyncClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (() async -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(() async -> Void)?")
    }

    func testParseNestedAsyncThrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (() async throws -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(() async throws -> Void)?")
    }

    func testParseNestedAsyncTypedThrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: (() async throws(MyError) -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(() async throws(MyError) -> Void)?")
    }

    func testParseNestedRethrowsClosureType() {
        let formatter = Formatter(tokenize("""
        let foo: ((Foo) rethrows -> Void)?
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "((Foo) rethrows -> Void)?")
    }

    func testParseExistentialAny() {
        let formatter = Formatter(tokenize("""
        let foo: any Foo
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "any Foo")
    }

    func testParseCompoundType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo.Bar.Baaz
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo.Bar.Baaz")
    }

    func testDoesntParseLeadingDotAsType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo = .Bar.baaz
        """))
        XCTAssertEqual(formatter.parseType(at: 9)?.string, nil)
    }

    func testParseCompoundGenericType() {
        let formatter = Formatter(tokenize("""
        let foo: Foo<Bar>.Bar.Baaz<Quux.V2>
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Foo<Bar>.Bar.Baaz<Quux.V2>")
    }

    func testParseExistentialTypeWithSubtype() {
        let formatter = Formatter(tokenize("""
        let foo: (any Foo).Bar.Baaz
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(any Foo).Bar.Baaz")
    }

    func testParseOpaqueReturnType() {
        let formatter = Formatter(tokenize("""
        var body: some View { EmptyView() }
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "some View")
    }

    func testParameterPackTypes() {
        let formatter = Formatter(tokenize("""
        func foo<each T>() -> repeat each T {
          return repeat each T.self
        }

        func eachFirst<each T: Collection>(_ item: repeat each T) -> (repeat (each T).Element?) {
            return (repeat (each item).first)
        }
        """))
        XCTAssertEqual(formatter.parseType(at: 4)?.string, "each T")
        XCTAssertEqual(formatter.parseType(at: 13)?.string, "repeat each T")
        XCTAssertEqual(formatter.parseType(at: 62)?.string, "repeat (each T).Element?")
    }

    func testParseInvalidType() {
        let formatter = Formatter(tokenize("""
        let foo = { foo, bar in (foo, bar) }
        """))
        XCTAssertEqual(formatter.parseType(at: 4)?.string, nil)
        XCTAssertEqual(formatter.parseType(at: 5)?.string, nil)
        XCTAssertEqual(formatter.parseType(at: 6)?.string, nil)
        XCTAssertEqual(formatter.parseType(at: 7)?.string, nil)
    }

    func testMultilineType() {
        let formatter = Formatter(tokenize("""
        extension Foo.Bar
            .Baaz.Quux
            .InnerType1
            .InnerType2
        { }
        """))

        XCTAssertEqual(formatter.parseType(at: 2)?.string, "Foo.Bar.Baaz.Quux.InnerType1.InnerType2")
    }

    func testParseModuleQualifiedType() {
        let formatter = Formatter(tokenize("""
        let foo: Module::Type
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Module::Type")
    }

    func testParseNestedModuleQualifiedType() {
        let formatter = Formatter(tokenize("""
        let foo: Module::Type.Module::Subtype
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "Module::Type.Module::Subtype")
    }

    func testWrappedTypeStringKeepsSpacesAroundAmpersandAndArrow() throws {
        let formatter = Formatter(tokenize("""
        let a: Foo &
            Bar
        let b: (Foo) ->
            Bar
        """))
        let firstColon = try XCTUnwrap(formatter.index(of: .delimiter(":"), after: 0))
        let secondColon = try XCTUnwrap(formatter.index(of: .delimiter(":"), after: firstColon))
        let firstType = try XCTUnwrap(formatter.index(of: .nonSpace, after: firstColon))
        let secondType = try XCTUnwrap(formatter.index(of: .nonSpace, after: secondColon))
        XCTAssertEqual(formatter.parseType(at: firstType)?.string, "Foo & Bar")
        XCTAssertEqual(formatter.parseType(at: secondType)?.string, "(Foo) -> Bar")
    }

    func testParseQualifiedTypeExcludingProtocolCompositions() {
        for qualifiedType in ["Foo.Bar", "Foo.Bar.Baaz", "Foo<Bar>.Baaz", "Foo::Bar", "Foo::Bar.Baaz"] {
            let formatter = Formatter(tokenize("\(qualifiedType) & Quux"))
            XCTAssertEqual(formatter.parseType(at: 0)?.string, "\(qualifiedType) & Quux")
            XCTAssertEqual(formatter.parseType(at: 0, excludeProtocolCompositions: true)?.string, qualifiedType)
        }
    }

    func testParseModuleQualifiedTypeWithNewlineBeforeDoubleColon() {
        let formatter = Formatter(tokenize("""
        let foo: NationalAeronauticsAndSpaceAdministration
            ::RocketEngine
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "NationalAeronauticsAndSpaceAdministration::RocketEngine")
    }

    func testDoesntParseModuleQualifiedTypeWithNewlineAfterDoubleColon() {
        let formatter = Formatter(tokenize("""
        let foo: NationalAeronauticsAndSpaceAdministration::
            RocketEngine
        """))
        XCTAssertEqual(formatter.parseType(at: 5)?.string, "NationalAeronauticsAndSpaceAdministration")
    }

    func testParseTuples() {
        let input = """
        let tuple: (foo: Foo, bar: Bar)
        let closure: (foo: Foo, bar: Bar) -> Void
        let valueWithRedundantParens: (Foo)
        let voidValue: ()
        let tupleWithComments: (
            bar: String, // comment A
            quux: String // comment B
        )  // Trailing comment
        """

        let formatter = Formatter(tokenize(input))

        XCTAssertEqual(formatter.parseType(at: 5)?.string, "(foo: Foo, bar: Bar)")
        XCTAssert(formatter.parseType(at: 5)?.isTuple == true)

        XCTAssertEqual(formatter.parseType(at: 23)?.string, "(foo: Foo, bar: Bar) -> Void")
        XCTAssert(formatter.parseType(at: 23)?.isTuple == false)

        XCTAssertEqual(formatter.parseType(at: 45)?.string, "(Foo)")
        XCTAssert(formatter.parseType(at: 45)?.isTuple == false)

        XCTAssertEqual(formatter.parseType(at: 54)?.string, "()")
        XCTAssert(formatter.parseType(at: 54)?.isTuple == false)

        XCTAssert(formatter.parseType(at: 62)?.isTuple == true)
        XCTAssertEqual(formatter.parseType(at: 62)?.string, "(bar: String,  quux: String  )")
    }

    // MARK: - parseExpressionRange

    func testParseIndividualExpressions() {
        XCTAssert(isSingleExpression(#"Foo()"#))
        XCTAssert(isSingleExpression(#"Foo("bar")"#))
        XCTAssert(isSingleExpression(#"Foo.init()"#))
        XCTAssert(isSingleExpression(#"Foo.init("bar")"#))
        XCTAssert(isSingleExpression(#"foo.bar"#))
        XCTAssert(isSingleExpression(#"foo .bar"#))
        XCTAssert(isSingleExpression(#"foo["bar"]("baaz")"#))
        XCTAssert(isSingleExpression(#"foo().bar().baaz[]().bar"#))
        XCTAssert(isSingleExpression(#"foo?.bar?().baaz!.quux ?? """#))
        XCTAssert(isSingleExpression(#"1"#))
        XCTAssert(isSingleExpression(#"10.0"#))
        XCTAssert(isSingleExpression(#"10000"#))
        XCTAssert(isSingleExpression(#"-24.0"#))
        XCTAssert(isSingleExpression(#"3.14e2"#))
        XCTAssert(isSingleExpression(#"1 + 2"#))
        XCTAssert(isSingleExpression(#"-0.05 * 10"#))
        XCTAssert(isSingleExpression(#"0...10"#))
        XCTAssert(isSingleExpression(#"0..<20"#))
        XCTAssert(isSingleExpression(#"0 ... array.indices.last"#))
        XCTAssert(isSingleExpression(#"true"#))
        XCTAssert(isSingleExpression(#"false"#))
        XCTAssert(isSingleExpression(#"!boolean"#))
        XCTAssert(isSingleExpression(#"boolean || !boolean && boolean"#))
        XCTAssert(isSingleExpression(#"boolean ? value : value"#))
        XCTAssert(isSingleExpression(#"foo"#))
        XCTAssert(isSingleExpression(#""foo""#))
        XCTAssert(isSingleExpression(##"#"raw string"#"##))
        XCTAssert(isSingleExpression(###"##"raw string"##"###))
        XCTAssert(isSingleExpression(#"["foo", "bar"]"#))
        XCTAssert(isSingleExpression(#"["foo": bar]"#))
        XCTAssert(isSingleExpression(#"(tuple: "foo", bar: "baaz")"#))
        XCTAssert(isSingleExpression(#"foo.bar { "baaz"}"#))
        XCTAssert(isSingleExpression(#"foo.bar({ "baaz" })"#))
        XCTAssert(isSingleExpression(#"foo.bar() { "baaz" }"#))
        XCTAssert(isSingleExpression(#"foo.bar { "baaz" } anotherTrailingClosure: { "quux" }"#))
        XCTAssert(isSingleExpression(#"try foo()"#))
        XCTAssert(isSingleExpression(#"try! foo()"#))
        XCTAssert(isSingleExpression(#"try? foo()"#))
        XCTAssert(isSingleExpression(#"try await foo()"#))
        XCTAssert(isSingleExpression(#"foo is Foo"#))
        XCTAssert(isSingleExpression(#"foo as Foo"#))
        XCTAssert(isSingleExpression(#"foo as? Foo"#))
        XCTAssert(isSingleExpression(#"foo as! Foo"#))
        XCTAssert(isSingleExpression(#"foo ? bar : baaz"#))
        XCTAssert(isSingleExpression(#".implicitMember"#))
        XCTAssert(isSingleExpression(#"\Foo.explicitKeypath"#))
        XCTAssert(isSingleExpression(#"\.inferredKeypath"#))
        XCTAssert(isSingleExpression(#"#selector(Foo.bar)"#))
        XCTAssert(isSingleExpression(#"#macro()"#))
        XCTAssert(isSingleExpression(#"#outerMacro(12, #innerMacro(34), "some text")"#))
        XCTAssert(isSingleExpression(#"try { try printThrows(foo) }()"#))
        XCTAssert(isSingleExpression(#"try! { try printThrows(foo) }()"#))
        XCTAssert(isSingleExpression(#"try? { try printThrows(foo) }()"#))
        XCTAssert(isSingleExpression(#"await { await printAsync(foo) }()"#))
        XCTAssert(isSingleExpression(#"try await { try await printAsyncThrows(foo) }()"#))
        XCTAssert(isSingleExpression(#"Foo<Bar>()"#))
        XCTAssert(isSingleExpression(#"each foo"#))
        XCTAssert(isSingleExpression(#"repeat each foo.var.baaz"#))
        XCTAssert(isSingleExpression(#"repeat (each item).first"#))
        XCTAssert(isSingleExpression(#"Foo<Bar, Baaz>(quux: quux)"#))
        XCTAssert(!isSingleExpression(#"if foo { "foo" } else { "bar" }"#))
        XCTAssert(!isSingleExpression(#"foo.bar, baaz.quux"#))

        XCTAssert(isSingleExpression(
            #"if foo { "foo" } else { "bar" }"#,
            allowConditionalExpressions: true
        ))

        XCTAssert(isSingleExpression("""
        if foo {
          "foo"
        } else {
          "bar"
        }
        """, allowConditionalExpressions: true))

        XCTAssert(isSingleExpression("""
        switch foo {
        case true:
            "foo"
        case false:
            "bar"
        }
        """, allowConditionalExpressions: true))

        XCTAssert(isSingleExpression("""
        foo
            .bar
        """))

        XCTAssert(isSingleExpression("""
        foo?
            .bar?()
            .baaz![0]
        """))

        XCTAssert(isSingleExpression(#"""
        """
        multi-line string
        """
        """#))

        XCTAssert(isSingleExpression(##"""
        #"""
        raw multi-line string
        """#
        """##))

        XCTAssertFalse(isSingleExpression(#"foo = bar"#))
        XCTAssertFalse(isSingleExpression(#"foo = "foo"#))
        XCTAssertFalse(isSingleExpression(#"10 20 30"#))
        XCTAssertFalse(isSingleExpression(#"foo bar"#))
        XCTAssertFalse(isSingleExpression(#"foo? bar"#))

        XCTAssertFalse(isSingleExpression("""
        foo
            () // if you have a linebreak before a method call, its parsed as a tuple
        """))

        XCTAssertFalse(isSingleExpression("""
        foo
            [0] // if you have a linebreak before a subscript, its invalid
        """))

        XCTAssertFalse(isSingleExpression("""
        #if DEBUG
        foo
        #else
        bar
        #endif
        """))
    }

    func testParseMultipleSingleLineExpressions() {
        let input = """
        foo
        foo?.bar().baaz()
        24
        !foo
        methodCall()
        foo ?? bar ?? baaz
        """

        // Each line is a single expression
        let expectedExpressions = input.components(separatedBy: "\n")
        XCTAssertEqual(parseExpressions(input), expectedExpressions)
    }

    func testParseMultipleLineExpressions() {
        let input = """
        [
            "foo",
            "bar"
        ].map {
            $0.uppercased()
        }

        foo?.bar().methodCall(
            foo: foo,
            bar: bar)

        foo.multipleTrailingClosure {
            print("foo")
        } anotherTrailingClosure: {
            print("bar")
        }
        """

        let expectedExpressions = [
            """
            [
                "foo",
                "bar"
            ].map {
                $0.uppercased()
            }
            """,
            """
            foo?.bar().methodCall(
                foo: foo,
                bar: bar)
            """,
            """
            foo.multipleTrailingClosure {
                print("foo")
            } anotherTrailingClosure: {
                print("bar")
            }
            """,
        ]

        XCTAssertEqual(parseExpressions(input), expectedExpressions)
    }

    func testParsedExpressionInIfConditionExcludesConditionBody() {
        let input = """
        if let bar = foo.bar {
          print(bar)
        }

        if foo.contains(where: { $0.isEmpty }) {
          print("Empty foo")
        }
        """

        XCTAssertEqual(parseExpression(in: input, at: 8), "foo.bar")
        XCTAssertEqual(parseExpression(in: input, at: 25), "foo.contains(where: { $0.isEmpty })")
    }

    func testParsedExpressionInIfConditionIncludesTrailingClosure() {
        // This code is generally considered an anti-pattern, and outputs the following warning when compiled:
        // warning: trailing closure in this context is confusable with the body of the statement; pass as a parenthesized argument to silence this warning
        let input = """
        if foo.contains { $0.isEmpty } {
          print("Empty foo")
        }
        """

        XCTAssertEqual(parseExpression(in: input, at: 2), "foo.contains { $0.isEmpty }")
    }

    func testParsePostfixIfdefExpressions() {
        XCTAssert(isSingleExpression("""
        Text("foo")
        #if os(iOS)
            .bold()
        #endif
        """))

        XCTAssert(isSingleExpression("""
        Text("foo")
        #if os(iOS)
            .bold()
        #elseif os(macOS)
            .italic()
            #if DEBUG
                .underline()
            #endif
        #else
            .font(.body)
        #endif
            .padding()
        """))

        XCTAssert(isSingleExpression("""
        Text("foo")
        #if os(iOS)
            .bold()
        #else
        #endif
        """))

        XCTAssert(isSingleExpression("""
        Text("foo")
        #if os(iOS)
            #if DEBUG
                .bold()
            #endif
            .italic()
        #endif
        """))

        // An `#if` block of statements isn't part of the expression
        XCTAssertFalse(isSingleExpression("""
        foo()
        #if DEBUG
            bar()
        #endif
        """))

        // The first branch must start with a member access
        XCTAssertFalse(isSingleExpression("""
        foo
        #if DEBUG
        #else
            .bar()
        #endif
        """))

        XCTAssertFalse(isSingleExpression("""
        foo
        #if DEBUG
            .bar()
            baaz()
        #endif
        """))

        let input = """
        foo
        #if DEBUG
            .bar()
        #endif
        baaz
        """

        XCTAssertEqual(parseExpressions(input), [
            """
            foo
            #if DEBUG
                .bar()
            #endif
            """,
            "baaz",
        ])
    }

    func isSingleExpression(_ string: String, allowConditionalExpressions: Bool = false) -> Bool {
        let formatter = Formatter(tokenize(string))
        guard let expressionRange = formatter.parseExpressionRange(startingAt: 0, allowConditionalExpressions: allowConditionalExpressions) else { return false }
        return expressionRange.upperBound == formatter.tokens.indices.last!
    }

    func parseExpressions(_ string: String) -> [String] {
        let formatter = Formatter(tokenize(string))
        var expressions = [String]()

        var parseIndex = 0
        while let expressionRange = formatter.parseExpressionRange(startingAt: parseIndex) {
            let expression = formatter.tokens[expressionRange].map(\.string).joined()
            expressions.append(expression)

            if let nextExpressionIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, after: expressionRange.upperBound) {
                parseIndex = nextExpressionIndex
            } else {
                return expressions
            }
        }

        return expressions
    }

    func parseExpression(in input: String, at index: Int) -> String {
        let formatter = Formatter(tokenize(input))
        guard let expressionRange = formatter.parseExpressionRange(startingAt: index) else { return "" }
        return formatter.tokens[expressionRange].map(\.string).joined()
    }

    // MARK: parseExpressionRange(endingAt:)

    func testParseUnsafeExpressions() {
        let input = """
        unsafe buffer
        unsafe buffer[index]
        unsafe buffer.baseAddress!.pointee + 1
        try await unsafe loadBuffer()
        unsafe try? loadBuffer()
        unsafe #require(buffer)
        unsafe + 1
        unsafe.foo()
        unsafe
        """
        let expected = input.components(separatedBy: "\n")
        XCTAssertEqual(parseExpressions(input), expected)
        for expression in expected {
            XCTAssert(isSingleExpressionParsedFromEnd(expression), expression)
        }
    }

    func testParseUnsafeExpressionContaining() {
        let input = """
        let value = try await unsafe buffer[index]!.pointee
        """
        XCTAssertEqual(parseExpression(in: input, containing: "!"), """
        try await unsafe buffer[index]!.pointee
        """)
    }

    func testParseUnsafeIdentifierBeforeAnotherExpression() {
        let input = """
        unsafe
        foo.unsafe
        bar()
        """
        XCTAssertEqual(parseExpressions(input), input.components(separatedBy: "\n"))
        XCTAssertEqual(parseExpression(in: input, containing: "bar"), """
        bar()
        """)
    }

    func testParseUnsafeLoopSequence() throws {
        let input = """
        for unsafe child in unsafe $0.children { print(child) }
        """
        let formatter = Formatter(tokenize(input))
        let sequenceStart = try XCTUnwrap(formatter.tokens.firstIndex(of: .keyword("in"))) + 2
        let range = formatter.parseExpressionRange(startingAt: sequenceStart)
        XCTAssertEqual(range.map { formatter.tokens[$0].string }, """
        unsafe $0.children
        """)
    }

    func testParseForLoopSequenceNamedUnsafe() throws {
        let input = """
        for child in unsafe { print(child) }
        """
        let formatter = Formatter(tokenize(input))
        let sequenceStart = try XCTUnwrap(formatter.tokens.firstIndex(of: .identifier("unsafe")))
        let range = formatter.parseExpressionRange(startingAt: sequenceStart)
        XCTAssertEqual(range.map { formatter.tokens[$0].string }, """
        unsafe
        """)
    }

    func testParseExpressionEndingAt() {
        // Simple cases
        XCTAssert(isSingleExpressionParsedFromEnd("foo"))
        XCTAssert(isSingleExpressionParsedFromEnd("42"))

        // Postfix operators
        XCTAssert(isSingleExpressionParsedFromEnd("foo!"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo?"))

        // Method calls and subscripts
        XCTAssert(isSingleExpressionParsedFromEnd("foo.bar()"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo[0]"))

        // Prefix operators and keywords
        XCTAssert(isSingleExpressionParsedFromEnd("!foo"))
        XCTAssert(isSingleExpressionParsedFromEnd("try foo()"))
        XCTAssert(isSingleExpressionParsedFromEnd("await foo()"))

        // Infix operators
        XCTAssert(isSingleExpressionParsedFromEnd("foo + bar"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo * bar + baz"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo == bar.baaz"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo == .baaz"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo == !baaz"))
        XCTAssert(isSingleExpressionParsedFromEnd("0 == -baaz"))

        // Type operators
        XCTAssert(isSingleExpressionParsedFromEnd("foo as String"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo as! String"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo as? String"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo is String"))

        // Complex expressions with operators in the middle
        XCTAssert(isSingleExpressionParsedFromEnd("foo!.bar"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo?[bar]?.baaz"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo!.bar + baz"))
        XCTAssert(isSingleExpressionParsedFromEnd("obj.foo!.bar().baz"))
        XCTAssert(isSingleExpressionParsedFromEnd("foo!.bar as String"))
        XCTAssert(isSingleExpressionParsedFromEnd("try foo!.bar()"))
        XCTAssert(isSingleExpressionParsedFromEnd("await foo!.bar()"))
        XCTAssert(isSingleExpressionParsedFromEnd("try! foo.bar"))
        XCTAssert(isSingleExpressionParsedFromEnd("try? foo()"))

        // Closures and literals
        XCTAssert(isSingleExpressionParsedFromEnd("{ foo }"))
        XCTAssert(isSingleExpressionParsedFromEnd("[1, 2, 3]"))
    }

    func testParseExpressionEndingWithMacroExpansion() {
        XCTAssert(isSingleExpressionParsedFromEnd("""
        #require(foo).first!
        """))
        XCTAssert(isSingleExpressionParsedFromEnd("""
        try 1 + #require(foo).first!
        """))
    }

    func testParseArrayLiteralAfterSeparateExpressionFromEnd() {
        let input = """
        prepare()
        [value].count
        """
        let formatter = Formatter(tokenize(input))
        let range = formatter.parseExpressionRange(endingAt: formatter.tokens.count - 1)
        XCTAssertEqual(range.map { formatter.tokens[$0].string }, """
        [value].count
        """)
    }

    func testParseExpressionEndingAtAssignmentOperator() {
        let formatter = Formatter(tokenize("""
        let value =
        """))
        XCTAssertNil(formatter.parseExpressionRange(endingAt: formatter.tokens.count - 1))
    }

    func testParseLiteralExpressionAfterAssignment() {
        let input = """
        let value = "hello".data(using: .utf8)!
        """
        let formatter = Formatter(tokenize(input))
        let range = formatter.parseExpressionRange(endingAt: formatter.tokens.count - 1)
        XCTAssertEqual(range.map { formatter.tokens[$0].string }, """
        "hello".data(using: .utf8)!
        """)
    }

    func testParsePostfixIfdefExpressionEndingAt() {
        XCTAssert(isSingleExpressionParsedFromEnd("""
        Text("foo")
        #if os(iOS)
            .bold()
        #endif
        """))

        XCTAssert(isSingleExpressionParsedFromEnd("""
        Text("foo")
        #if os(iOS)
            .bold()
        #endif
            .padding()
        """))

        XCTAssertFalse(isSingleExpressionParsedFromEnd("""
        foo()
        #if DEBUG
            bar()
        #endif
        """))
    }

    func isSingleExpressionParsedFromEnd(_ input: String) -> Bool {
        let formatter = Formatter(tokenize(input))
        let lastTokenIndex = formatter.tokens.count - 1
        guard let expressionRange = formatter.parseExpressionRange(endingAt: lastTokenIndex) else { return false }
        return formatter.tokens[expressionRange].string == input
    }

    // MARK: parseExpressionRange(containing:)

    func testParseExpressionRangeContaining() {
        // Simple cases
        XCTAssertEqual(parseExpression(in: "foo!", containing: "!"), "foo!")

        // Force unwrap in different contexts
        XCTAssertEqual(parseExpression(in: "foo(bar: foo!.bar)", containing: "!"), "foo!.bar")
        XCTAssertEqual(parseExpression(in: "let foo = foo!.bar + baz", containing: "!"), "foo!.bar + baz")
        XCTAssertEqual(parseExpression(in: "if foo, foo!.bar == quux", containing: "!"), "foo!.bar == quux")
        XCTAssertEqual(parseExpression(in: "[foo!.bar, baz]", containing: "!"), "foo!.bar")
        XCTAssertEqual(parseExpression(in: "(foo!.bar, baz)", containing: "!"), "foo!.bar")
        XCTAssertEqual(parseExpression(in: "return foo!.bar + baz", containing: "!"), "foo!.bar + baz")
        XCTAssertEqual(parseExpression(in: "return foo[bar]!.baaz", containing: "!"), "foo[bar]!.baaz")
        XCTAssertEqual(parseExpression(in: "array[foo!.bar]", containing: "!"), "foo!.bar")
        XCTAssertEqual(parseExpression(in: "{ foo!.bar }", containing: "!"), "foo!.bar")
        XCTAssertEqual(parseExpression(in: "foo as! Foo", containing: "!"), "foo as! Foo")
        XCTAssertEqual(parseExpression(in: "foo! + \"suffix\"", containing: "!"), "foo! + \"suffix\"")
        XCTAssertEqual(parseExpression(in: "foo(\"test\".data(using: .utf8)!)", containing: "!"), "\"test\".data(using: .utf8)!")

        // Multiple force unwraps
        XCTAssertEqual(parseExpression(in: "foo!.bar! + baz", containing: "!"), "foo!.bar! + baz")

        // Force unwrap in method chains
        XCTAssertEqual(parseExpression(in: "obj.foo!.bar().baz", containing: "!"), "obj.foo!.bar().baz")

        // Force unwrap with prefix operators
        XCTAssertEqual(parseExpression(in: "try foo!.bar()", containing: "!"), "try foo!.bar()")
        XCTAssertEqual(parseExpression(in: "await foo!.bar()", containing: "!"), "await foo!.bar()")

        // Force unwrap with type operators
        XCTAssertEqual(parseExpression(in: "foo!.bar as! String", containing: "!"), "foo!.bar as! String")

        XCTAssertEqual(parseExpression(in: #"XCTAssertEqual(route.query as! [String: String], ["a": "b"])"#, containing: "!"), "route.query as! [String: String]")
    }

    func parseExpression(in expression: String, containing: String) -> String? {
        let formatter = Formatter(tokenize(expression))
        guard let tokenIndex = formatter.tokens.firstIndex(where: { $0.string == containing }),
              let range = formatter.parseExpressionRange(containing: tokenIndex)
        else {
            return nil
        }
        return formatter.tokens[range].string
    }

    func testScopeBodyIsSingleExpression() {
        XCTAssert(isSingleExpressionBody("var foo: Int { bar }"))
        XCTAssert(isSingleExpressionBody("var foo: Int {bar}"))
        XCTAssert(isSingleExpressionBody("let foo = { bar in bar.baaz }"))
        XCTAssert(isSingleExpressionBody("let foo = {bar in bar.baaz}"))
        XCTAssert(isSingleExpressionBody("""
        var foo: some View {
            Text("foo")
            #if DEBUG
                .bold()
            #endif
        }
        """))
        XCTAssertFalse(isSingleExpressionBody("var foo: Int { bar; baaz }"))
        XCTAssertFalse(isSingleExpressionBody("var foo: Int {}"))
    }

    func testScopeBodyIsSingleExpressionWithReturnStatement() {
        XCTAssertFalse(isSingleExpressionBody("var foo: Int { return bar }"))
        XCTAssert(isSingleExpressionBody("var foo: Int { return bar }", allowing: .returnStatement))
        XCTAssertFalse(isSingleExpressionBody("func foo() { return }", allowing: .returnStatement))
    }

    func testScopeBodyIsSingleExpressionWithConditionalExpression() {
        let input = "var foo: Int { if bar { 1 } else { 2 } }"
        XCTAssertFalse(isSingleExpressionBody(input))
        XCTAssert(isSingleExpressionBody(input, allowing: .conditionalExpressions))
        XCTAssertFalse(isSingleExpressionBody(input, allowing: .conditionalExpressions, swiftVersion: "5.8"))

        XCTAssertFalse(isSingleExpressionBody(
            "var foo: Int { if bar { print(bar); 1 } else { 2 } }",
            allowing: .conditionalExpressions
        ))

        XCTAssert(isSingleExpressionBody(
            "func foo() throws -> Int { if bar { 1 } else { throw FooError() } }",
            allowing: .conditionalExpressions
        ))
        XCTAssert(isSingleExpressionBody("""
        func foo() throws -> Int {
            switch bar {
            case .foo:
                1
            default:
                log("Unexpected value")
                throw FooError()
            }
        }
        """, allowing: .conditionalExpressions))
        XCTAssert(isSingleExpressionBody("""
        func foo() throws -> Int {
            if bar {
                1
            } else {
                log { return message }
                throw FooError()
            }
        }
        """, allowing: .conditionalExpressions))
        XCTAssertFalse(isSingleExpressionBody("func foo() throws -> Int { throw FooError() }", allowing: .conditionalExpressions))

        XCTAssert(isSingleExpressionBody(
            "func foo() throws -> Int { try if bar { baaz() } else { 1 } }",
            allowing: .conditionalExpressions
        ))
        XCTAssert(isSingleExpressionBody(
            "func foo() async -> Int { await if bar { baaz() } else { 1 } }",
            allowing: .conditionalExpressions
        ))

        // An `if` without an `else` isn't an expression
        let withoutElse = "var foo: Int { if bar { 1 } }"
        XCTAssertFalse(isSingleExpressionBody(withoutElse, allowing: .conditionalExpressions))
        XCTAssertFalse(isSingleExpressionBody(withoutElse, allowing: .conditionalExpressions, swiftVersion: "5.8"))
        XCTAssertFalse(isSingleExpressionBody(
            "var foo: Int { if bar { 1 } else if baaz { 2 } }",
            allowing: .conditionalExpressions
        ))

        XCTAssert(isSingleExpressionBody(
            "var foo: Int { return if bar { 1 } else { 2 } }",
            allowing: [.returnStatement, .conditionalExpressions]
        ))

        let returnInBranches = "var foo: Int { if bar { return 1 } else { return 2 } }"
        XCTAssertFalse(isSingleExpressionBody(returnInBranches, allowing: [.returnStatement, .conditionalExpressions]))
        XCTAssert(isSingleExpressionBody(
            returnInBranches,
            allowing: [.conditionalExpressions, .returnStatementsInConditionalBranches]
        ))

        XCTAssert(isSingleExpressionBody("""
        var foo: Int {
            switch bar {
            case .foo:
                1
            #if DEBUG
                case .bar:
                    2
            #endif
            default:
                3
            }
        }
        """, allowing: .conditionalExpressions))
    }

    func testScopeBodyIsSingleExpressionWithConditionalCompilationBlock() {
        let input = """
        var foo: Int {
            #if DEBUG
                1
            #elseif BAR
                #if BAAZ
                    2
                #else
                    3
                #endif
            #else
                4
            #endif
        }
        """
        XCTAssertFalse(isSingleExpressionBody(input))
        XCTAssert(isSingleExpressionBody(input, allowing: .conditionalCompilationBlocks, swiftVersion: "5.4"))
        XCTAssertFalse(isSingleExpressionBody(input, allowing: .conditionalCompilationBlocks, swiftVersion: "5.3"))

        XCTAssertFalse(isSingleExpressionBody("""
        var foo: Int {
            #if DEBUG
                1
            #endif
        }
        """, allowing: .conditionalCompilationBlocks))

        XCTAssertFalse(isSingleExpressionBody("""
        var foo: Int {
            #if DEBUG
                print("debug")
                1
            #else
                2
            #endif
        }
        """, allowing: .conditionalCompilationBlocks))

        XCTAssert(isSingleExpressionBody("""
        var foo: Int {
            #if DEBUG
                return 1
            #else
                2
            #endif
        }
        """, allowing: [.returnStatement, .conditionalCompilationBlocks]))

        let conditionalInBranch = """
        var foo: Int {
            #if DEBUG
                if bar { 1 } else { 2 }
            #else
                3
            #endif
        }
        """
        XCTAssertFalse(isSingleExpressionBody(conditionalInBranch, allowing: .conditionalCompilationBlocks))
        XCTAssert(isSingleExpressionBody(
            conditionalInBranch,
            allowing: [.conditionalExpressions, .conditionalCompilationBlocks]
        ))

        let ifdefInBranch = """
        var foo: Int {
            if bar {
                #if DEBUG
                    1
                #else
                    2
                #endif
            } else {
                3
            }
        }
        """
        // The branches of an `if` or `switch` expression can always contain an `#if` block
        XCTAssert(isSingleExpressionBody(ifdefInBranch, allowing: .conditionalExpressions))
        XCTAssertFalse(isSingleExpressionBody(ifdefInBranch, allowing: .conditionalExpressions, swiftVersion: "5.8"))
    }

    func testIsIfExpressionWithIfdefInBranch() throws {
        let input = """
        let foo = if bar {
            #if DEBUG
                1
            #else
                2
            #endif
        } else {
            3
        }
        """
        let formatter = Formatter(tokenize(input), options: FormatOptions(swiftVersion: "5.9"))
        let ifIndex = try XCTUnwrap(formatter.index(of: .keyword("if"), after: -1))
        XCTAssert(formatter.isIfExpression(at: ifIndex))
    }

    func testIsIfExpressionWithThrowingBranch() throws {
        let formatter = Formatter(tokenize("""
        let foo = if bar { 1 } else { throw FooError() }
        """), options: FormatOptions(swiftVersion: "5.9"))
        let ifIndex = try XCTUnwrap(formatter.tokens.firstIndex(of: .keyword("if")))
        XCTAssert(formatter.isIfExpression(at: ifIndex))
    }

    func testConditionalCompilationDirectivesAroundSwitchCases() throws {
        let input = """
        switch foo {
        case .bar:
            bar()
        #if DEBUG
        case .baaz:
            baaz()
        #else
        case .quux:
            quux()
        #endif
        }
        """
        let formatter = Formatter(tokenize(input))
        let ifIndex = try XCTUnwrap(formatter.tokens.firstIndex(of: .startOfScope("#if")))
        XCTAssertEqual(
            formatter.conditionalCompilationDirectives(at: ifIndex)?.map { formatter.tokens[$0].string },
            ["#if", "#else", "#endif"]
        )
    }

    func testIsIfExpressionInClosureWithArguments() throws {
        let formatter = Formatter(tokenize("""
        let foo = { bar in if bar { 1 } else { 2 } }
        """), options: FormatOptions(swiftVersion: "5.9"))
        let ifIndex = try XCTUnwrap(formatter.tokens.firstIndex(of: .keyword("if")))
        XCTAssert(formatter.isIfExpression(at: ifIndex))
    }

    func testParsePropertyDeclarationBodyWithoutSpaces() {
        let formatter = Formatter(tokenize("var foo: Foo {Foo.bar}"))
        let property = formatter.parsePropertyDeclaration(atIntroducerIndex: 0)
        XCTAssertEqual(property?.body.map { formatter.tokens[$0.range].string }, "Foo.bar")
    }

    func isSingleExpressionBody(
        _ input: String,
        allowing allowed: SwiftFormat.Formatter.SingleExpressionOptions = [],
        swiftVersion: Version = "5.9"
    ) -> Bool {
        let formatter = Formatter(tokenize(input), options: FormatOptions(swiftVersion: swiftVersion))
        guard let startOfScopeIndex = formatter.index(of: .startOfScope("{"), after: -1) else { return false }
        return formatter.scopeBodyIsSingleExpression(at: startOfScopeIndex, allowing: allowed)
    }

    // MARK: isStoredProperty

    func testIsStoredProperty() {
        XCTAssertTrue(isStoredProperty("var foo: String"))
        XCTAssertTrue(isStoredProperty("let foo = 42"))
        XCTAssertTrue(isStoredProperty("let foo: Int = 42"))
        XCTAssertTrue(isStoredProperty("var foo: Int = 42"))
        XCTAssertTrue(isStoredProperty("@Environment(\\.myEnvironmentProperty) var foo", at: 7))

        XCTAssertTrue(isStoredProperty("""
        var foo: String {
          didSet {
            print(newValue)
          }
        }
        """))

        XCTAssertTrue(isStoredProperty("""
        var foo: String {
          willSet {
            print(newValue)
          }
        }
        """))

        XCTAssertFalse(isStoredProperty("""
        var foo: String {
            "foo"
        }
        """))

        XCTAssertFalse(isStoredProperty("""
        var foo: String {
            get { "foo" }
            set { print(newValue) }
        }
        """))
    }

    func isStoredProperty(_ input: String, at index: Int = 0) -> Bool {
        let formatter = Formatter(tokenize(input))
        return formatter.isStoredProperty(atIntroducerIndex: index)
    }

    // MARK: scopeType

    func testScopeTypeForArrayExtension() {
        let input = "extension [Int] {}"
        let formatter = Formatter(tokenize(input))
        XCTAssertEqual(formatter.scopeType(at: 2), .arrayType)
    }

    // MARK: parseFunctionDeclarationArgumentLabels

    func testParseFunctionArgumentWithTypeOnNextLine() {
        let formatter = Formatter(tokenize("""
        func rank(_ count:
            inout Int) {}
        """))
        let arguments = formatter.parseFunctionDeclarationArguments(startOfScope: 3)
        XCTAssertEqual(arguments.first?.internalLabel, "count")
        XCTAssertEqual(arguments.first?.type.string, "inout Int")
    }

    func testParseFunctionDeclarationArguments() {
        let input = """
        func foo(_ foo: Foo, bar: Bar, quux _: Quux, last baaz: Baaz) {}
        func bar() {}
        """

        let formatter = Formatter(tokenize(input))

        let arguments = formatter.parseFunctionDeclarationArguments(startOfScope: 3) // foo(...)

        XCTAssertEqual(arguments.count, 4)

        // First argument: _ foo: Foo
        XCTAssertNil(arguments[0].externalLabel)
        XCTAssertEqual(arguments[0].internalLabel, "foo")
        XCTAssertEqual(arguments[0].externalLabelIndex, 4)
        XCTAssertEqual(arguments[0].internalLabelIndex, 6)
        XCTAssertEqual(arguments[0].type.string, "Foo")

        // Second argument: bar: Bar
        XCTAssertEqual(arguments[1].externalLabel, "bar")
        XCTAssertEqual(arguments[1].internalLabel, "bar")
        XCTAssertNil(arguments[1].externalLabelIndex)
        XCTAssertEqual(arguments[1].internalLabelIndex, 12)
        XCTAssertEqual(arguments[1].type.string, "Bar")

        // Third argument: quux _: Quux
        XCTAssertEqual(arguments[2].externalLabel, "quux")
        XCTAssertNil(arguments[2].internalLabel)
        XCTAssertEqual(arguments[2].externalLabelIndex, 18)
        XCTAssertEqual(arguments[2].internalLabelIndex, 20)
        XCTAssertEqual(arguments[2].type.string, "Quux")

        // Fourth argument: last baaz: Baaz
        XCTAssertEqual(arguments[3].externalLabel, "last")
        XCTAssertEqual(arguments[3].internalLabel, "baaz")
        XCTAssertEqual(arguments[3].externalLabelIndex, 26)
        XCTAssertEqual(arguments[3].internalLabelIndex, 28)
        XCTAssertEqual(arguments[3].type.string, "Baaz")

        XCTAssertEqual(
            formatter.parseFunctionDeclarationArguments(startOfScope: 40), // bar()
            []
        )
    }

    func testParseFunctionCallArgumentLabels() {
        let input = """
        foo(Foo(foo: foo), bar: Bar(bar), foo, quux: Quux(), last: Baaz(foo: foo))

        print(formatter.isOperator(at: 0))
        """

        let formatter = Formatter(tokenize(input))
        XCTAssertEqual(
            formatter.parseFunctionCallArguments(startOfScope: 1).map(\.label), // foo(...)
            [nil, "bar", nil, "quux", "last"]
        )

        XCTAssertEqual(
            formatter.parseFunctionCallArguments(startOfScope: 3).map(\.label), // Foo(...)
            ["foo"]
        )

        XCTAssertEqual(
            formatter.parseFunctionCallArguments(startOfScope: 15).map(\.label), // Bar(...)
            [nil]
        )

        XCTAssertEqual(
            formatter.parseFunctionCallArguments(startOfScope: 27).map(\.label), // Quux()
            []
        )

        XCTAssertEqual(
            formatter.parseFunctionCallArguments(startOfScope: 49).map(\.label), // isOperator(...)
            ["at"]
        )
    }

    func testParseFunctionCallArgumentsWithTrailingClosure() throws {
        let input = """
        foo { $0.bar }
        baz(arg: 1) { $0.bar }
        quux()
        """

        let formatter = Formatter(tokenize(input))

        // foo { $0.bar } — trailing closure with no parens, startOfScope is `{`
        let fooOpenBrace = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
        let fooArgs = formatter.parseFunctionCallArguments(startOfScope: fooOpenBrace)
        XCTAssertEqual(fooArgs.count, 1)
        XCTAssertNil(fooArgs[0].label)
        XCTAssertTrue(fooArgs[0].value.hasPrefix("{"))

        // baz(arg: 1) { $0.bar } — paren args plus trailing closure
        let bazIndex = try XCTUnwrap(formatter.index(of: .identifier("baz"), after: -1))
        let bazOpenParen = try XCTUnwrap(formatter.index(of: .startOfScope("("), after: bazIndex))
        let bazArgs = formatter.parseFunctionCallArguments(startOfScope: bazOpenParen)
        XCTAssertEqual(bazArgs.count, 2)
        XCTAssertEqual(bazArgs[0].label, "arg")
        XCTAssertNil(bazArgs[1].label)
        XCTAssertTrue(bazArgs[1].value.hasPrefix("{"))

        // quux() — empty parens with no trailing closure
        let quuxIndex = try XCTUnwrap(formatter.index(of: .identifier("quux"), after: bazIndex))
        let quuxOpenParen = try XCTUnwrap(formatter.index(of: .startOfScope("("), after: quuxIndex))
        let quuxArgs = formatter.parseFunctionCallArguments(startOfScope: quuxOpenParen)
        XCTAssertEqual(quuxArgs.count, 0)
    }

    func testParseFunctionCallArgumentsAfterIndex() throws {
        let input = """
        foo(bar: 1)
        baz { $0 }
        quux[0]
        """

        let formatter = Formatter(tokenize(input))

        // foo(bar: 1) — `after:` finds the `(`
        let fooArgs = formatter.parseFunctionCallArguments(after: 0)
        XCTAssertEqual(fooArgs?.count, 1)
        XCTAssertEqual(fooArgs?[0].label, "bar")

        // baz { $0 } — `after:` finds the `{`
        let bazIndex = try XCTUnwrap(formatter.index(of: .identifier("baz"), after: 0))
        let bazArgs = formatter.parseFunctionCallArguments(after: bazIndex)
        XCTAssertEqual(bazArgs?.count, 1)
        XCTAssertNil(bazArgs?[0].label)

        // quux[0] — `after:` finds `[`, which is neither `(` nor `{`
        let quuxIndex = try XCTUnwrap(formatter.index(of: .identifier("quux"), after: bazIndex))
        let quuxArgs = formatter.parseFunctionCallArguments(after: quuxIndex)
        XCTAssertNil(quuxArgs)
    }

    func testParseFunctionCallArgumentsMultipleTrailingClosures() throws {
        let input = """
        foo { $0 } onSuccess: { print("ok") } onFailure: { print("error") }
        bar(arg: 1) { $0 } completion: { done() }
        """

        let formatter = Formatter(tokenize(input))

        // foo { } onSuccess: { } onFailure: { } — no parens, multiple trailing closures
        let fooOpenBrace = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
        let fooArgs = formatter.parseFunctionCallArguments(startOfScope: fooOpenBrace)
        XCTAssertEqual(fooArgs.count, 3)
        XCTAssertNil(fooArgs[0].label)
        XCTAssertTrue(fooArgs[0].value.hasPrefix("{"))
        XCTAssertEqual(fooArgs[1].label, "onSuccess")
        XCTAssertTrue(fooArgs[1].value.hasPrefix("{"))
        XCTAssertEqual(fooArgs[2].label, "onFailure")
        XCTAssertTrue(fooArgs[2].value.hasPrefix("{"))

        // bar(arg: 1) { } completion: { } — parens plus multiple trailing closures
        let barIndex = try XCTUnwrap(formatter.index(of: .identifier("bar"), after: -1))
        let barOpenParen = try XCTUnwrap(formatter.index(of: .startOfScope("("), after: barIndex))
        let barArgs = formatter.parseFunctionCallArguments(startOfScope: barOpenParen)
        XCTAssertEqual(barArgs.count, 3)
        XCTAssertEqual(barArgs[0].label, "arg")
        XCTAssertNil(barArgs[1].label)
        XCTAssertTrue(barArgs[1].value.hasPrefix("{"))
        XCTAssertEqual(barArgs[2].label, "completion")
        XCTAssertTrue(barArgs[2].value.hasPrefix("{"))
    }

    func testParseFunctionWithNoSpaceAfterThrows() throws {
        let input = """
        func score() throws->Int { 42 }
        """
        let formatter = Formatter(tokenize(input))
        let function = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 0))
        XCTAssertEqual(function.returnType?.string, "Int")
        XCTAssertNotNil(function.bodyRange)
    }

    func testParseFunctionDeclarationArgumentsWithLabelsOnSeparateLines() {
        let input = """
        func foo(
            bar
            baz: Bar,
            _ // quux
            quux: Quux
        ) {}
        """

        let formatter = Formatter(tokenize(input))
        let arguments = formatter.parseFunctionDeclarationArguments(startOfScope: 3)

        XCTAssertEqual(arguments.map(\.externalLabel), ["bar", nil])
        XCTAssertEqual(arguments.map(\.internalLabel), ["baz", "quux"])
        XCTAssertEqual(arguments.map { $0.externalLabelIndex.map { formatter.tokens[$0].string } }, ["bar", "_"])
    }

    func testParseFunctionDeclarationArgumentsWithQualifiedAttributes() {
        let input = """
        func foo(
            @Foo.Builder bar: Bar,
            @Foo.Builder
            baz: Baz,
            @Foo.Builder
            with quux: Quux,
            @Foo::Builder
            corge: Corge,
            @Foo::Bar.Builder grault: Grault,
            @Foo::Builder
            of garply: Garply
        ) {}
        """

        let formatter = Formatter(tokenize(input))
        let arguments = formatter.parseFunctionDeclarationArguments(startOfScope: 3)

        XCTAssertEqual(arguments.map(\.externalLabel), ["bar", "baz", "with", "corge", "grault", "of"])
        XCTAssertEqual(arguments.map(\.internalLabel), ["bar", "baz", "quux", "corge", "grault", "garply"])
        XCTAssertEqual(arguments.map(\.externalLabelIndex).map { $0 == nil }, [true, true, false, true, true, false])
    }

    func testParseFunctionDeclarationWithEffects() throws {
        let input = """
        struct FooBar {

            func foo(bar: Bar, baaz: Baaz) async throws(GenericError<Foo>) -> Foo<Bar, Baaz> {
                Foo(bar: bar, baaz: baaz)
            }

        }
        """

        let formatter = Formatter(tokenize(input))
        let function = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 8))

        XCTAssertEqual(function.keywordIndex, 8)
        XCTAssertEqual(function.name, "foo")
        XCTAssertEqual(function.genericParameterRange, nil)
        XCTAssertEqual(formatter.tokens[function.argumentsRange].string, "(bar: Bar, baaz: Baaz)")
        XCTAssertEqual(function.arguments.count, 2)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.effectsRange)].string, "async throws(GenericError<Foo>)")
        XCTAssertEqual(function.effects, ["async", "throws(GenericError<Foo>)"])
        XCTAssertEqual(function.returnOperatorIndex, 34)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.returnType?.range)].string, "Foo<Bar, Baaz>")
        XCTAssertEqual(function.whereClauseRange, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.bodyRange)].string, """
        {
                Foo(bar: bar, baaz: baaz)
            }
        """)
    }

    func testParseFunctionDeclarationWithPackExpansionReturnType() {
        let input = """
        func values<each Value>() -> (repeat each Value) {
            makeValues()
        }
        """
        let formatter = Formatter(tokenize(input))
        let function = formatter.parseFunctionDeclaration(keywordIndex: 0)
        XCTAssertEqual(function?.returnType?.string, "(repeat each Value)")
        XCTAssertNotNil(function?.bodyRange)
    }

    func testParseFunctionDeclarationWithGeneric() throws {
        let input = """
        public func genericFoo<Bar: Baaz>(bar: Bar) rethrows where Baaz.Quux == Foo {
            print(bar)
        }

        func bar() { print("bar") }
        """

        let formatter = Formatter(tokenize(input))

        let function = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 2))
        XCTAssertEqual(function.keywordIndex, 2)
        XCTAssertEqual(function.name, "genericFoo")
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.genericParameterRange)].string, "<Bar: Baaz>")
        XCTAssertEqual(formatter.tokens[function.argumentsRange].string, "(bar: Bar)")
        XCTAssertEqual(function.arguments.count, 1)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.effectsRange)].string, "rethrows")
        XCTAssertEqual(function.effects, ["rethrows"])
        XCTAssertEqual(function.returnOperatorIndex, nil)
        XCTAssertEqual(function.returnType?.range, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.whereClauseRange)].string, "where Baaz.Quux == Foo ")
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.bodyRange)].string, """
        {
            print(bar)
        }
        """)

        let secondFunction = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 41))
        XCTAssertEqual(secondFunction.keywordIndex, 41)
        XCTAssertEqual(secondFunction.name, "bar")
        XCTAssertEqual(secondFunction.genericParameterRange, nil)
        XCTAssertEqual(formatter.tokens[secondFunction.argumentsRange].string, "()")
        XCTAssertEqual(secondFunction.arguments.count, 0)
        XCTAssertEqual(secondFunction.effectsRange, nil)
        XCTAssertEqual(secondFunction.effects, [])
        XCTAssertEqual(secondFunction.returnOperatorIndex, nil)
        XCTAssertEqual(secondFunction.returnType?.range, nil)
        XCTAssertEqual(secondFunction.whereClauseRange, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(secondFunction.bodyRange)].string, #"{ print("bar") }"#)
    }

    func testParseProtocolFunctionRequirements() throws {
        let input = """
        protocol FooBarProtocol {
            func foo(bar: Bar, baaz: Baaz) async throws -> Module.Foo<Bar, Baaz> where Bar == Baaz.Quux

            subscript<Bar: Baaz>(_ bar: Bar) throws
        }
        """

        let formatter = Formatter(tokenize(input))

        let function = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 7))
        XCTAssertEqual(function.keywordIndex, 7)
        XCTAssertEqual(function.name, "foo")
        XCTAssertEqual(function.genericParameterRange, nil)
        XCTAssertEqual(formatter.tokens[function.argumentsRange].string, "(bar: Bar, baaz: Baaz)")
        XCTAssertEqual(function.arguments.count, 2)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.effectsRange)].string, "async throws")
        XCTAssertEqual(function.effects, ["async", "throws"])
        XCTAssertEqual(function.returnOperatorIndex, 27)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.returnType?.range)].string, "Module.Foo<Bar, Baaz>")
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(function.whereClauseRange)].string, "where Bar == Baaz.Quux")
        XCTAssertEqual(function.bodyRange, nil)

        let secondFunction = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 51))
        XCTAssertEqual(secondFunction.keywordIndex, 51)
        XCTAssertEqual(secondFunction.name, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(secondFunction.genericParameterRange)].string, "<Bar: Baaz>")
        XCTAssertEqual(formatter.tokens[secondFunction.argumentsRange].string, "(_ bar: Bar)")
        XCTAssertEqual(secondFunction.arguments.count, 1)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(secondFunction.effectsRange)].string, "throws")
        XCTAssertEqual(secondFunction.effects, ["throws"])
        XCTAssertEqual(secondFunction.returnOperatorIndex, nil)
        XCTAssertEqual(secondFunction.returnType?.range, nil)
        XCTAssertEqual(secondFunction.whereClauseRange, nil)
        XCTAssertEqual(secondFunction.bodyRange, nil)
    }

    func testParseFailableInit() throws {
        let input = """
        init() {}
        init?() { return nil }
        """

        let formatter = Formatter(tokenize(input))

        let firstInit = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 0))
        XCTAssertEqual(firstInit.keywordIndex, 0)
        XCTAssertEqual(firstInit.name, nil)
        XCTAssertEqual(formatter.tokens[firstInit.argumentsRange].string, "()")
        XCTAssertEqual(firstInit.arguments.count, 0)
        XCTAssertEqual(firstInit.effects, [])
        XCTAssertEqual(firstInit.returnOperatorIndex, nil)
        XCTAssertEqual(firstInit.whereClauseRange, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(firstInit.bodyRange)].string, "{}")

        let secondInit = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 7))
        XCTAssertEqual(secondInit.keywordIndex, 7)
        XCTAssertEqual(secondInit.name, nil)
        XCTAssertEqual(formatter.tokens[secondInit.argumentsRange].string, "()")
        XCTAssertEqual(secondInit.arguments.count, 0)
        XCTAssertEqual(secondInit.effects, [])
        XCTAssertEqual(secondInit.returnOperatorIndex, nil)
        XCTAssertEqual(secondInit.whereClauseRange, nil)
        XCTAssertEqual(try formatter.tokens[XCTUnwrap(secondInit.bodyRange)].string, "{ return nil }")
    }

    func testParseMarkdownFile() throws {
        let input = #"""
        # Sample README

        This is a nice project with lots of cool APIs to know about, including:

        ```swift
        func foo(
            bar: Bar
            baaz: Baaz
        ) -> Foo {}
        ```

        and:

          ```swift no-format
          class Foo {
              public init() {}
              public func bar() {}
          }
          ```

        This sample code even has a multi-line string in it:

        ```swift --indentstrings true
        let codeBlock = """
          ```swift
          print("foo")
          ```

          ```diff
          - print("foo")
          + print("bar")
          ```
          """
        ```

        Try it out!
        """#

        let codeBlocks = try parseCodeBlocks(fromMarkdown: input, language: "swift")

        XCTAssertEqual(
            codeBlocks[0].text,
            #"""
            func foo(
                bar: Bar
                baaz: Baaz
            ) -> Foo {}
            """#
        )

        XCTAssertEqual(
            codeBlocks[1].text,
            #"""
              class Foo {
                  public init() {}
                  public func bar() {}
              }
            """#
        )

        XCTAssertTrue(codeBlocks[1].noFormat)
        XCTAssertNil(codeBlocks[1].options)

        XCTAssertEqual(
            codeBlocks[2].text,
            #"""
            let codeBlock = """
              ```swift
              print("foo")
              ```

              ```diff
              - print("foo")
              + print("bar")
              ```
              """
            """#
        )

        XCTAssertEqual(codeBlocks[2].options, "--indentstrings true")
    }

    func testParseMarkdownWithUnbalancedDelimiters() {
        let input = """
        # Sample README

        This is a nice project with lots of cool APIs to know about, including:

        ```swift
        func foo(
            bar: Bar
            baaz: Baaz
        ) -> Foo {}

        ```swift
        foo(bar: bar, baaz: baaz)
        ```
        """

        XCTAssertThrowsError(try parseCodeBlocks(fromMarkdown: input, language: "swift"))
    }

    func testParseMarkdownWithHTMLCommentNoFormat() throws {
        let input = """
        <!-- no-format -->
        ```swift
        func example()
        {
            doSomething()
        }
        ```
        """

        let codeBlocks = try parseCodeBlocks(fromMarkdown: input, language: "swift")
        XCTAssertEqual(codeBlocks.count, 1)
        XCTAssertTrue(codeBlocks[0].noFormat)
        XCTAssertNil(codeBlocks[0].options)
    }

    func testParseMarkdownWithHTMLCommentNoFormatAndInlineOptions() throws {
        let input = """
        <!-- no-format -->
        ```swift --indentstrings true
        func example()
        {
            doSomething()
        }
        ```
        """

        let codeBlocks = try parseCodeBlocks(fromMarkdown: input, language: "swift")
        XCTAssertEqual(codeBlocks.count, 1)
        XCTAssertTrue(codeBlocks[0].noFormat)
        XCTAssertEqual(codeBlocks[0].options, "--indentstrings true")
    }

    func testParseMarkdownWithHTMLCommentNoFormatNotOnPreviousLine() throws {
        let input = """
        <!-- no-format -->

        ```swift
        func example() {}
        ```
        """

        let codeBlocks = try parseCodeBlocks(fromMarkdown: input, language: "swift")
        XCTAssertEqual(codeBlocks.count, 1)
        XCTAssertFalse(codeBlocks[0].noFormat)
        XCTAssertNil(codeBlocks[0].options)
    }

    func testCommaSeparatedElementsInScope() {
        let input = """
        [
            1,
            2,
            3
        ]
        """

        let formatter = Formatter(tokenize(input))
        let elements = formatter.commaSeparatedElementsInScope(startOfScope: 0).map { formatter.tokens[$0].string }
        XCTAssertEqual(elements, [
            "1",
            "2",
            "3",
        ])
    }

    func testCommaSeparatedElementsInScopeWithTrailingComma() {
        let input = """
        foo(
            foo: foo(),
            bar: bar(foo, bar),
            baaz: baaz.quux,
        )
        """

        let formatter = Formatter(tokenize(input))
        let elements = formatter.commaSeparatedElementsInScope(startOfScope: 1).map { formatter.tokens[$0].string }
        XCTAssertEqual(elements, [
            "foo: foo()",
            "bar: bar(foo, bar)",
            "baaz: baaz.quux",
        ])
    }

    func testParseCommentRange() throws {
        let input = """
        import FooLib

        // Class declaration
        class MyClass {}

        // Other comment

        /// Foo bar
        /// baaz quux
        @Foo
        struct MyStruct {}
        """

        let formatter = Formatter(tokenize(input))
        let classCommentRange = try XCTUnwrap(formatter.parseDocCommentRange(forDeclarationAt: 9)) // class
        let structCommentRange = try XCTUnwrap(formatter.parseDocCommentRange(forDeclarationAt: 30)) // struct

        XCTAssertEqual(formatter.tokens[classCommentRange].string, """
        // Class declaration
        """)

        XCTAssertEqual(formatter.tokens[structCommentRange].string, """
        /// Foo bar
        /// baaz quux
        """)
    }

    func testParseFunctionArgumentWithAttribute() throws {
        let input = "init(@ViewBuilder content: () -> Content) {}"
        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        let funcDecl = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 0))
        XCTAssertEqual(funcDecl.arguments.count, 1)

        let arg = funcDecl.arguments[0]
        XCTAssertEqual(arg.internalLabel, "content")
        XCTAssertEqual(arg.type.string, "() -> Content")
        XCTAssertEqual(arg.attributes, ["@ViewBuilder"])
    }

    func testParseFunctionArgumentWithGenericAttribute() throws {
        let input = "init(@DictionaryBuilder<String, Int> content: () -> [String: Int]) {}"
        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        let funcDecl = try XCTUnwrap(formatter.parseFunctionDeclaration(keywordIndex: 0))
        XCTAssertEqual(funcDecl.arguments.count, 1)

        let arg = funcDecl.arguments[0]
        XCTAssertEqual(arg.internalLabel, "content")
        XCTAssertEqual(arg.type.string, "() -> [String: Int]")
        XCTAssertEqual(arg.attributes, ["@DictionaryBuilder<String, Int>"])
    }

    func testParseDeclarationsWithViewBuilderProperty() {
        let input = """
        struct Foo {
            @Environment(\\.bar) private var bar

            @ViewBuilder let content: Content
            let title: String
        }
        """
        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        let declarations = formatter.parseDeclarations()
        guard let typeDecl = declarations.first?.asTypeDeclaration else {
            XCTFail("Failed to parse type declaration")
            return
        }

        // Should have 3 property declarations
        let properties = typeDecl.body.filter { $0.keyword == "var" || $0.keyword == "let" }
        XCTAssertEqual(properties.count, 3)

        // Check that @ViewBuilder property is parsed correctly
        let viewBuilderProp = properties.first { prop in
            formatter.tokens[prop.keywordIndex + 2].string == "content"
        }
        XCTAssertNotNil(viewBuilderProp, "@ViewBuilder property should be found")
        XCTAssertEqual(viewBuilderProp?.keyword, "let")
    }

    func testParseDeclarationsWithViewBuilderPropertyNoBlankLine() {
        // @ViewBuilder property immediately after another property (no blank line)
        let input = """
        struct Foo {
            @Environment(\\.sizeClass) private var sizeClass
            @ViewBuilder let actionBar: ActionBar
            let title: String
        }
        """
        let tokens = tokenize(input)
        let formatter = Formatter(tokens)

        let declarations = formatter.parseDeclarations()
        guard let typeDecl = declarations.first?.asTypeDeclaration else {
            XCTFail("Failed to parse type declaration")
            return
        }

        let properties = typeDecl.body.filter { $0.keyword == "var" || $0.keyword == "let" }
        XCTAssertEqual(properties.count, 3, "Should find 3 properties: sizeClass, actionBar, title")
    }

    // MARK: parseClosureArguments

    func testParseClosureArgumentsSimpleBareIdentifiers() {
        let input = "foo { bar, baz in print(bar + baz) }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 2)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsWithParens() {
        let input = "foo { (bar, baz) in print(bar + baz) }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNotNil(closureArgs.parametersRange)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 2)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsWithExplicitTypes() {
        let input = "foo { (bar: Int, baz: String) -> Bool in return true }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNotNil(closureArgs.parametersRange)
        XCTAssertNotNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 2)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsCaptureListNoParams() {
        let input = "foo { [weak self, unowned bar] in self?.doSomething() }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNotNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 0)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testClosureParameterNamesIgnoreOnlyUnescapedWildcards() throws {
        let input = """
        run { (_, `_`, value) in
            consume(`_`, value)
        }
        """
        let formatter = Formatter(tokenize(input))
        let brace = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
        let arguments = try XCTUnwrap(formatter.parseClosureArguments(at: brace))
        XCTAssertEqual(formatter.closureParameterNames(arguments), ["_", "value"])
    }

    func testParseClosureArgumentsWithUnderscoreLabels() throws {
        let input = """
        run { (_ value: Int, _: String, _ op: Op) in
            op(value)
        }
        """
        let formatter = Formatter(tokenize(input))
        let brace = try XCTUnwrap(formatter.index(of: .startOfScope("{"), after: -1))
        let arguments = try XCTUnwrap(formatter.parseClosureArguments(at: brace))
        XCTAssertEqual(arguments.argumentIndices.map { formatter.tokens[$0].string }, ["value", "_", "op"])
    }

    func testParseClosureArgumentsCaptureListWithBareParams() {
        let input = "foo { [weak self] bar in self?.process(bar) }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNotNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 1)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsGlobalActorNoParams() {
        let input = "foo { @MainActor in print(\"test\") }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNotNil(closureArgs.globalActorIndex)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 0)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsGlobalActorWithParams() {
        let input = "foo { @MainActor (bar: Int) in print(bar) }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNotNil(closureArgs.globalActorIndex)
        XCTAssertNotNil(closureArgs.parametersRange)
        XCTAssertNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 1)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    func testParseClosureArgumentsThrowsReturnType() {
        let input = "foo { (x: Int, y: Int) throws -> Int in x + y }"
        let formatter = Formatter(tokenize(input))

        guard let braceIndex = formatter.index(of: .startOfScope("{"), after: -1),
              let closureArgs = formatter.parseClosureArguments(at: braceIndex)
        else {
            XCTFail("Failed to parse closure arguments")
            return
        }

        XCTAssertNil(closureArgs.captureListRange)
        XCTAssertNil(closureArgs.globalActorIndex)
        XCTAssertNotNil(closureArgs.parametersRange)
        XCTAssertNotNil(closureArgs.returnTypeRange)
        XCTAssertEqual(closureArgs.argumentIndices.count, 2)
        XCTAssertEqual(formatter.tokens[closureArgs.inKeywordIndex], .keyword("in"))
    }

    // MARK: scopeBodySupportsResultBuilder

    /// Whether a result builder could be applied to the first declaration in the given source
    private func supportsResultBuilder(_ source: String) -> Bool {
        let formatter = Formatter(tokenize(source))
        guard let declaration = formatter.parseDeclarations().first,
              let target = formatter.resultBuilderTarget(of: declaration)
        else {
            XCTFail("Failed to parse a result builder target from: \(source)")
            return false
        }
        return formatter.scopeBodySupportsResultBuilder(at: target.scopeRange.lowerBound)
    }

    func testSingleExpressionBodySupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            Text("foo")
        }
        """))
    }

    func testConditionalBodySupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            if bar {
                Text("bar")
            } else if let baaz {
                Text(baaz)
            } else {
                Text("quux")
            }
        }
        """))
    }

    func testExplicitReturnDoesntSupportResultBuilder() {
        XCTAssertFalse(supportsResultBuilder("""
        var foo: some View {
            return Text("foo")
        }
        """))
    }

    func testUnsupportedStatementsDontSupportResultBuilder() {
        for statement in [
            "return Text(\"foo\")",
            "guard bar else { return Text(\"foo\") }",
            "for bar in baaz { Text(bar) }",
            "while bar { Text(\"foo\") }",
            "repeat { Text(\"foo\") } while bar",
            "do { try bar() } catch {}",
            "defer { bar() }",
            "throw MyError.bar",
        ] {
            XCTAssertFalse(supportsResultBuilder("""
            var foo: some View {
                \(statement)
                Text("baaz")
            }
            """), statement)
        }
    }

    func testReturnInBranchDoesntSupportResultBuilder() {
        XCTAssertFalse(supportsResultBuilder("""
        var foo: some View {
            if bar {
                return Text("bar")
            }
        }
        """))
    }

    func testReturnInConditionalBindingBranchDoesntSupportResultBuilder() {
        XCTAssertFalse(supportsResultBuilder("""
        var foo: some View {
            if let bar, case .baaz = bar {
                return Text("bar")
            }
        }
        """))
    }

    func testReturnInSwitchCaseDoesntSupportResultBuilder() {
        XCTAssertFalse(supportsResultBuilder("""
        var foo: some View {
            switch bar {
            case let .baaz(quux):
                return Text(quux)
            default:
                Text("foo")
            }
        }
        """))
    }

    func testReturnInNestedClosureSupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            Button(action: { return bar() }) {
                Text("foo")
            }
        }
        """))
    }

    func testReturnInNestedFunctionSupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            func bar() -> String {
                for baaz in quux {
                    return baaz
                }
            }

            Text(bar())
        }
        """))
    }

    func testReturnInNestedComputedPropertySupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            var bar: String {
                return "bar"
            }

            Text(bar)
        }
        """))
    }

    func testReturnInNestedTypeSupportsResultBuilder() {
        XCTAssertTrue(supportsResultBuilder("""
        var foo: some View {
            struct Bar: View {
                var body: some View {
                    return Text("bar")
                }
            }

            Bar()
        }
        """))
    }

    private func assertIsInResultBuilder(
        _ source: String,
        expected: Bool,
        file: StaticString = #file,
        line: UInt = #line
    ) {
        let formatter = Formatter(tokenize(source))
        var checked = 0
        formatter.forEach(.identifier("marker")) { index, _ in
            checked += 1
            XCTAssertEqual(formatter.isInResultBuilder(at: index), expected, file: file, line: line)
        }
        XCTAssertGreaterThan(checked, 0, file: file, line: line)
    }

    func testIsInResultBuilderAtTopLevel() {
        assertIsInResultBuilder("""
        marker()
        """, expected: false)
    }

    func testIsInResultBuilderInUnidentifiedScope() {
        assertIsInResultBuilder("""
        { marker() }
        """, expected: false)
    }

    func testIsInResultBuilderInCapitalizedTrailingClosure() {
        assertIsInResultBuilder("""
        VStack {
            marker()
        }
        let view = HStack(spacing: 0) {
            marker()
        }
        """, expected: true)
    }

    func testIsInResultBuilderInOrdinaryClosure() {
        assertIsInResultBuilder("""
        perform {
            marker()
        }
        let callback = {
            marker()
        }
        """, expected: false)
    }

    func testIsInResultBuilderInPreviewMacro() {
        assertIsInResultBuilder("""
        #Preview {
            marker()
        }
        #Preview("Example") {
            marker()
        }
        """, expected: true)
    }

    func testIsInResultBuilderInOpaqueComputedProperty() {
        assertIsInResultBuilder("""
        struct Example: View {
            var body: some View {
                marker()
            }
        }
        """, expected: true)
    }

    func testIsInResultBuilderSkipsTypeBodies() {
        assertIsInResultBuilder("""
        struct Example {
            let value = marker()
        }
        class ExampleClass: Parent {
            func perform() { marker() }
        }
        enum ExampleEnum {
            static let value = marker()
        }
        extension Example {
            func perform() { marker() }
        }
        actor ExampleActor {
            func perform() { marker() }
        }
        """, expected: false)
    }

    func testIsInResultBuilderInNestedControlFlow() {
        assertIsInResultBuilder("""
        VStack {
            if condition {
                marker()
            } else {
                marker()
            }
            for value in values {
                marker()
            }
            switch value {
            case .first:
                marker()
            default:
                marker()
            }
            #if DEBUG
                marker()
            #else
                marker()
            #endif
        }
        """, expected: true)
    }

    func testIsInResultBuilderInOrdinaryControlFlow() {
        assertIsInResultBuilder("""
        func perform() {
            if condition {
                marker()
            }
            switch value {
            case .first:
                marker()
            default:
                marker()
            }
            #if DEBUG
                marker()
            #endif
        }
        """, expected: false)
    }

    // MARK: resultBuilderTarget

    /// The tokens of the scope a result builder would apply to in the given source
    private func resultBuilderScopeTokens(_ source: String) -> String? {
        let formatter = Formatter(tokenize(source))
        guard let declaration = formatter.parseDeclarations().first,
              let target = formatter.resultBuilderTarget(of: declaration)
        else { return nil }
        return formatter.tokens[target.scopeRange].string
    }

    func testResultBuilderTargetOfComputedProperty() {
        XCTAssertEqual(resultBuilderScopeTokens("var foo: some View { Text(\"foo\") }"),
                       "{ Text(\"foo\") }")
    }

    func testResultBuilderTargetOfFunctionAndSubscript() {
        XCTAssertEqual(resultBuilderScopeTokens("func foo() -> some View { Text(\"foo\") }"),
                       "{ Text(\"foo\") }")
        XCTAssertEqual(resultBuilderScopeTokens("subscript(bar: Int) -> some View { Text(\"foo\") }"),
                       "{ Text(\"foo\") }")
    }

    func testResultBuilderTargetOfExplicitGetter() {
        XCTAssertEqual(resultBuilderScopeTokens("var foo: some View { get { Text(\"foo\") } }"),
                       "{ Text(\"foo\") }")
    }

    func testResultBuilderTargetOfReturnType() {
        let formatter = Formatter(tokenize("var foo: some View { Text(\"foo\") }"))
        let declaration = formatter.parseDeclarations()[0]
        XCTAssertEqual(formatter.resultBuilderTarget(of: declaration)?.returnType.string, "some View")
    }

    func testNoResultBuilderTargetForStoredOrSettableProperty() {
        XCTAssertNil(resultBuilderScopeTokens("var foo: some View = Text(\"foo\")"))
        XCTAssertNil(resultBuilderScopeTokens("var foo: some View { get { bar } set { bar = newValue } }"))
        XCTAssertNil(resultBuilderScopeTokens("var foo: some View = bar { didSet { baaz() } }"))
        XCTAssertNil(resultBuilderScopeTokens("let foo: some View = Text(\"foo\")"))
    }

    func testNoResultBuilderTargetForProtocolRequirement() {
        let formatter = Formatter(tokenize("""
        protocol Foo {
            var bar: some View { get }
            func baaz() -> some View
        }
        """))
        let members = formatter.parseDeclarations()[0].body ?? []
        XCTAssertEqual(members.count, 2)
        for member in members {
            XCTAssertNil(formatter.resultBuilderTarget(of: member))
        }
    }

    // MARK: hasResultBuilderAttribute

    /// Whether the first declaration in the given source has a result builder attribute
    private func hasResultBuilderAttribute(_ source: String) -> Bool {
        let formatter = Formatter(tokenize(source))
        guard let declaration = formatter.parseDeclarations().first else {
            XCTFail("Failed to parse a declaration from: \(source)")
            return false
        }
        return formatter.hasResultBuilderAttribute(declaration)
    }

    func testDetectsResultBuilderAttributes() {
        XCTAssertTrue(hasResultBuilderAttribute("@ViewBuilder var foo: some View { bar }"))
        XCTAssertTrue(hasResultBuilderAttribute("@ContentBuilder var foo: some View { bar }"))
        XCTAssertTrue(hasResultBuilderAttribute("@SwiftUI.ViewBuilder var foo: some View { bar }"))
        XCTAssertTrue(hasResultBuilderAttribute("@MainActor @ToolbarContentBuilder var foo: some ToolbarContent { bar }"))
        XCTAssertTrue(hasResultBuilderAttribute("@MyCustomBuilder func foo() -> Bar { baaz }"))
    }

    func testDoesntDetectOtherAttributesAsResultBuilders() {
        XCTAssertFalse(hasResultBuilderAttribute("@MainActor var foo: some View { bar }"))
        XCTAssertFalse(hasResultBuilderAttribute("@available(iOS 16, *) var foo: some View { bar }"))
        XCTAssertFalse(hasResultBuilderAttribute("var foo: some View { bar }"))
        XCTAssertFalse(hasResultBuilderAttribute("func foo(@ViewBuilder bar: () -> some View) -> some View { bar() }"))
    }

    // MARK: isStartOfDeclarationBody

    /// Whether each `{` in the given source starts a declaration body
    private func declarationBodyBraces(_ source: String) -> [Bool] {
        let formatter = Formatter(tokenize(source))
        return formatter.tokens.indices
            .filter { formatter.tokens[$0] == .startOfScope("{") }
            .map { formatter.isStartOfDeclarationBody(at: $0) }
    }

    func testDetectsDeclarationBodyBraces() {
        XCTAssertEqual(declarationBodyBraces("func foo() -> Int { 0 }"), [true])
        XCTAssertEqual(declarationBodyBraces("var foo: Int { 0 }"), [true])
        XCTAssertEqual(declarationBodyBraces("struct Foo: Bar { let baaz = 0 }"), [true])
        XCTAssertEqual(declarationBodyBraces("subscript(foo: Int) -> Int { 0 }"), [true])
    }

    func testDoesntTreatConditionalBracesAsDeclarationBody() {
        XCTAssertEqual(declarationBodyBraces("if foo { bar() }"), [false])
        XCTAssertEqual(declarationBodyBraces("if let foo { bar() }"), [false])
        XCTAssertEqual(declarationBodyBraces("if let foo = bar { baaz() }"), [false])
        XCTAssertEqual(declarationBodyBraces("if foo, let bar = baaz { quux() }"), [false])
        XCTAssertEqual(declarationBodyBraces("if case let .foo(bar) = baaz { quux() }"), [false])
        XCTAssertEqual(declarationBodyBraces("while let foo = bar { baaz() }"), [false])
        XCTAssertEqual(declarationBodyBraces("guard let foo = bar else { return }"), [false])
        XCTAssertEqual(declarationBodyBraces("switch foo { case .bar: baaz() }"), [false])
        XCTAssertEqual(declarationBodyBraces("if foo { bar() } else { baaz() }"), [false, false])
    }

    // MARK: parseConformancesOfType

    func testParseConformancesOfTypeWithoutBody() {
        let formatter = Formatter(tokenize("protocol Foo: Bar, Baaz"))
        let conformances = formatter.parseConformancesOfType(atKeywordIndex: 0)
        XCTAssertEqual(conformances.map(\.conformance.string), ["Bar", "Baaz"])
    }

    func testParseConformancesOfTypeWithProtocolComposition() {
        let formatter = Formatter(tokenize("class Foo: Bar.Baaz & Quux<A & B>, @unchecked Sendable & Quuz {}"))
        let conformances = formatter.parseConformancesOfType(atKeywordIndex: 0)
        XCTAssertEqual(
            conformances.map(\.conformance.string),
            ["Bar.Baaz", "Quux<A & B>", "@unchecked Sendable", "Quuz"]
        )
    }

    // MARK: removeConformance

    func testRemoveConformanceFromProtocolComposition() throws {
        for (conformance, output) in [
            ("Foo", "struct Test: Bar & Baaz {}"),
            ("Bar", "struct Test: Foo & Baaz {}"),
            ("Baaz", "struct Test: Foo & Bar {}"),
        ] {
            let formatter = Formatter(tokenize("struct Test: Foo & Bar & Baaz {}"))
            let conformances = formatter.parseConformancesOfType(atKeywordIndex: 0)
            try formatter.removeConformance(at: XCTUnwrap(conformances.first(where: { $0.conformance.string == conformance })?.index))
            XCTAssertEqual(sourceCode(for: formatter.tokens), output)
        }
    }

    func testRemoveConformanceWithoutSpaceAfterSeparator() {
        for input in ["struct Test: Foo&Bar {}", "struct Test: Foo,Bar {}"] {
            let formatter = Formatter(tokenize(input))
            let conformances = formatter.parseConformancesOfType(atKeywordIndex: 0)
            formatter.removeConformance(at: conformances[0].index)
            XCTAssertEqual(sourceCode(for: formatter.tokens), "struct Test: Bar {}")
        }
    }
}
