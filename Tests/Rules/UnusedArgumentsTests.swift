//
//  UnusedArgumentsTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 1/3/17.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class UnusedArgumentsTests: XCTestCase {
    // closures

    func testUnusedTypedClosureArguments() {
        let input = """
        let foo = { (bar: Int, baz: String) in
            print(\"Hello \\(baz)\")
        }
        """
        let output = """
        let foo = { (_: Int, baz: String) in
            print(\"Hello \\(baz)\")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedUntypedClosureArguments() {
        let input = """
        let foo = { bar, baz in
            print(\"Hello \\(baz)\")
        }
        """
        let output = """
        let foo = { _, baz in
            print(\"Hello \\(baz)\")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testNoRemoveClosureReturnType() {
        let input = """
        let foo = { () -> Foo.Bar in baz() }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveClosureThrows() {
        let input = """
        let foo = { () throws in }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveClosureTypedThrows() {
        let input = """
        let foo = { () throws(Foo) in }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveClosureGenericReturnTypes() {
        let input = """
        let foo = { () -> Promise<String> in bar }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveClosureTupleReturnTypes() {
        let input = """
        let foo = { () -> (Int, Int) in (5, 6) }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveClosureGenericArgumentTypes() {
        let input = """
        let foo = { (_: Foo<Bar, Baz>) in }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNoRemoveFunctionNameBeforeForLoop() {
        let input = """
        {
            func foo() -> Int {}
            for a in b {}
        }
        """
        let output = """
        {
            func foo() -> Int {}
            for _ in b {}
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testClosureTypeInClosureArgumentsIsNotMangled() {
        let input = """
        { (foo: (Int) -> Void) in }
        """
        let output = """
        { (_: (Int) -> Void) in }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedUnnamedClosureArguments() {
        let input = """
        { (_ foo: Int, _ bar: Int) in }
        """
        let output = """
        { (_: Int, _: Int) in }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedInoutClosureArgumentsNotMangled() {
        let input = """
        { (foo: inout Foo, bar: inout Bar) in }
        """
        let output = """
        { (_: inout Foo, _: inout Bar) in }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testMalformedFunctionNotMisidentifiedAsClosure() {
        let input = """
        func foo() { bar(5) {} in }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.wrapFunctionBodies])
    }

    func testShadowedUsedArguments() {
        let input = """
        forEach { foo, bar in
            guard let foo = foo, let bar = bar else {
                return
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedPartUsedArguments() {
        let input = """
        forEach { foo, bar in
            guard let foo = baz, bar == baz else {
                return
            }
        }
        """
        let output = """
        forEach { _, bar in
            guard let foo = baz, bar == baz else {
                return
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testShadowedParameterUsedInSameGuard() {
        let input = """
        forEach { foo in
            guard let foo = bar, baz = foo else {
                return
            }
        }
        """
        let output = """
        forEach { _ in
            guard let foo = bar, baz = foo else {
                return
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testShadowedParameterUsedInGuardElse() {
        let input = """
        mutating func insert(_ element: Element, at index: Int) -> Int {
            guard let index = elements.firstIndex(of: element) else {
                elements.insert(element, at: index)
                return index
            }

            return index
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedParameterUsedInGuardElseWithMultipleBindings() {
        let input = """
        func foo(bar: Int) {
            guard let bar = baz, let quux = bar.quux else {
                print(bar)
                return
            }

            print(quux)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedParameterUsedInGuardElseAfterClosure() {
        let input = """
        mutating func insert(_ element: Element, at index: Int) -> Int {
            guard let index = elements.firstIndex(where: { $0.id == element.id }) else {
                elements.insert(element, at: index)
                return index
            }

            return index
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedParameterOnlyUsedAfterGuard() {
        let input = """
        func foo(bar: Int) -> Int {
            guard let bar = baz.first(where: { $0 > 1 }) else {
                return 0
            }

            return bar
        }
        """
        let output = """
        func foo(bar _: Int) -> Int {
            guard let bar = baz.first(where: { $0 > 1 }) else {
                return 0
            }

            return bar
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testParameterUsedInForIn() {
        let input = """
        forEach { foos in
            for foo in foos {
                print(foo)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testParameterUsedInWhereClause() {
        let input = """
        forEach { foo in
            if bar where foo {
                print(bar)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testParameterUsedInSwitchCase() {
        let input = """
        forEach { foo in
            switch bar {
            case let baz:
                foo = baz
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testParameterUsedInStringInterpolation() {
        let input = """
        forEach { foo in
            print("\\(foo)")
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedClosureArgument() {
        let input = """
        _ = Parser<String, String> { input in
            let parser = Parser<String, String>.with(input)
            return parser
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testShadowedClosureArgument2() {
        let input = """
        _ = foo { input in
            let input = ["foo": "Foo", "bar": "Bar"][input]
            return input
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testUnusedPropertyWrapperArgument() {
        let input = """
        ForEach($list.notes) { $note in
            Text(note.foobar)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testPropertyWrapperArgumentNotRemovedWhenSelfHasSameNameProperty() {
        let input = """
        class Foo {
            var store: Int

            func test() {
                bar { $store in
                    print(store.baz)
                }
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testPropertyWrapperArgumentNotRemovedWithRedundantSelf() {
        let input = """
        class Foo {
            var store: Int

            func test() {
                bar { $store in
                    print(store.baz)
                }
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments, options: FormatOptions(explicitSelf: .insert))
    }

    func testUnusedThrowingClosureArgument() {
        let input = """
        foo = { bar throws in \"\" }
        """
        let output = """
        foo = { _ throws in \"\" }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedTypedThrowingClosureArgument() {
        let input = """
        foo = { bar throws(Foo) in \"\" }
        """
        let output = """
        foo = { _ throws(Foo) in \"\" }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedThrowingClosureArgument() {
        let input = """
        let foo = { bar throws in bar + \"\" }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUsedTypedThrowingClosureArgument() {
        let input = """
        let foo = { bar throws(Foo) in bar + \"\" }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedTrailingAsyncClosureArgument() {
        let input = """
        app.get { foo async in
            print("No foo")
        }
        """
        let output = """
        app.get { _ async in
            print("No foo")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedTrailingAsyncClosureArgument2() {
        let input = """
        app.get { foo async -> String in
            "No foo"
        }
        """
        let output = """
        app.get { _ async -> String in
            "No foo"
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedTrailingAsyncClosureArgument3() {
        let input = """
        app.get { (foo: String) async -> String in
            "No foo"
        }
        """
        let output = """
        app.get { (_: String) async -> String in
            "No foo"
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedTrailingAsyncClosureArgument() {
        let input = """
        app.get { foo async -> String in
            "\\(foo)"
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testTrailingAsyncClosureArgumentAlreadyMarkedUnused() {
        let input = """
        app.get { _ async in 5 }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedTrailingClosureArgumentCalledAsync() {
        let input = """
        app.get { async -> String in
            "No async"
        }
        """
        let output = """
        app.get { _ -> String in
            "No async"
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testClosureArgumentUsedInGuardNotRemoved() {
        let input = """
        bar(for: quux) { _, _, foo in
            guard
                let baz = quux.baz,
                foo.contains(where: { $0.baz == baz })
            else {
                return
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testClosureArgumentUsedInIfNotRemoved() {
        let input = """
        foo = { reservations, _ in
            if let reservations, eligibleToShow(
                reservations,
                accountService: accountService
            ) {
                coordinator.startFlow()
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    // init

    func testParameterUsedInInit() {
        let input = """
        init(m: Rotation) {
            let x = sqrt(max(0, m)) / 2
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedParametersShadowedInTupleAssignment() {
        let input = """
        init(x: Int, y: Int, v: Vector) {
            let (x, y) = v
        }
        """
        let output = """
        init(x _: Int, y _: Int, v: Vector) {
            let (x, y) = v
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedParametersShadowedInAssignmentFromFunctionCall() {
        let input = """
        init(r: Double) {
            let r = max(abs(r), epsilon)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUsedArgumentInSwitch() {
        let input = """
        init(_ action: Action, hub: Hub) {
            switch action {
            case let .get(hub, key):
                self = .get(key, hub)
            }
        }
        """
        let output = """
        init(_ action: Action, hub _: Hub) {
            switch action {
            case let .get(hub, key):
                self = .get(key, hub)
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testParameterUsedInSwitchCaseAfterShadowing() {
        let input = """
        func issue(name: String) -> String {
            switch self {
            case .b(let name): return name
            case .a: return name
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments,
                       exclude: [.hoistPatternLet])
    }

    // functions

    func testMarkUnusedFunctionArgument() {
        let input = """
        func foo(bar: Int, baz: String) {
            print(\"Hello \\(baz)\")
        }
        """
        let output = """
        func foo(bar _: Int, baz: String) {
            print(\"Hello \\(baz)\")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testMarkUnusedArgumentsInNonVoidFunction() {
        let input = """
        func foo(bar: Int, baz: String) -> (A<B, C>, D & E, [F: G]) { return baz.quux }
        """
        let output = """
        func foo(bar _: Int, baz: String) -> (A<B, C>, D & E, [F: G]) { return baz.quux }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapFunctionBodies])
    }

    func testMarkUnusedArgumentsInThrowsFunction() {
        let input = """
        func foo(bar: Int, baz: String) throws {
            print(\"Hello \\(baz)\")
        }
        """
        let output = """
        func foo(bar _: Int, baz: String) throws {
            print(\"Hello \\(baz)\")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testMarkUnusedArgumentsInOptionalReturningFunction() {
        let input = """
        func foo(bar: Int, baz: String) -> String? {
            return \"Hello \\(baz)\"
        }
        """
        let output = """
        func foo(bar _: Int, baz: String) -> String? {
            return \"Hello \\(baz)\"
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testNoMarkUnusedArgumentsInProtocolFunction() {
        let input = """
        protocol Foo {
            func foo(bar: Int) -> Int
            var bar: Int { get }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedUnnamedFunctionArgument() {
        let input = """
        func foo(_ foo: Int) {}
        """
        let output = """
        func foo(_: Int) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testRemoveDuplicateUnderscoreFunctionArgument() {
        let input = """
        func parser(_ _: XMLParser, foundCharacters string: String) {
            print(string)
        }
        """
        let output = """
        func parser(_: XMLParser, foundCharacters string: String) {
            print(string)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
        testFormatting(for: input, output, rule: .unusedArguments,
                       options: FormatOptions(stripUnusedArguments: .unnamedOnly))
    }

    func testRemoveDuplicateUnderscoresAlongsideUnusedArguments() {
        let input = """
        func foo(_ _: Int, bar _: Int, _ unused: Int, baz: Int, _ _: String, used: Int) {
            print(used)
        }
        """
        let output = """
        func foo(_: Int, bar _: Int, _: Int, baz _: Int, _: String, used: Int) {
            print(used)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testPreserveCommentBetweenUnderscoreArgumentLabels() {
        let input = """
        func foo(_ /* unused */ _: Int) {}
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testPreserveDuplicateUnderscoreFunctionArgumentWithClosureOnly() {
        let input = """
        func foo(_ _: Int) {}
        """
        testFormatting(for: input, rule: .unusedArguments,
                       options: FormatOptions(stripUnusedArguments: .closureOnly))
    }

    func testUnusedInoutFunctionArgumentIsNotMangled() {
        let input = """
        func foo(_ foo: inout Foo) {}
        """
        let output = """
        func foo(_: inout Foo) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedInternallyRenamedFunctionArgument() {
        let input = """
        func foo(foo bar: Int) {}
        """
        let output = """
        func foo(foo _: Int) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedFunctionArgumentWithLabelsOnSeparateLines() {
        let input = """
        func application(
            _ application: UIApplication,
            didFinishLaunchingWithOptions
            launchOptions: [String: Any]?
        ) {
            print(application)
        }
        """
        let output = """
        func application(
            _ application: UIApplication,
            didFinishLaunchingWithOptions
            _: [String: Any]?
        ) {
            print(application)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapArguments])
    }

    func testUnusedFunctionArgumentWithQualifiedAttribute() {
        let input = """
        func foo(@Foo.Builder bar: () -> Void) {}
        """
        let output = """
        func foo(@Foo.Builder bar _: () -> Void) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedFunctionArgumentWithModuleSelectorAttribute() {
        let input = """
        func foo(
            @Foo::Builder
            bar: () -> Void
        ) {}
        """
        let output = """
        func foo(
            @Foo::Builder
            bar _: () -> Void
        ) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapArguments])
    }

    func testNoMarkProtocolFunctionArgument() {
        let input = """
        func foo(foo bar: Int)
        var bar: Bool { get }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.wrapPropertyBodies])
    }

    func testMembersAreNotArguments() {
        let input = """
        func foo(bar: Int, baz: String) {
            print(\"Hello \\(bar.baz)\")
        }
        """
        let output = """
        func foo(bar: Int, baz _: String) {
            print(\"Hello \\(bar.baz)\")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testLabelsAreNotArguments() {
        let input = """
        func foo(bar: Int, baz: String) {
            bar: while true { print(baz) }
        }
        """
        let output = """
        func foo(bar _: Int, baz: String) {
            bar: while true { print(baz) }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapLoopBodies])
    }

    func testDictionaryLiteralsRuinEverything() {
        let input = """
        func foo(bar: Int, baz: Int) {
            let quux = [bar: 1, baz: 2]
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testOperatorArgumentsAreUnnamed() {
        let input = """
        func == (lhs: Int, rhs: Int) { false }
        """
        let output = """
        func == (_: Int, _: Int) { false }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapFunctionBodies])
    }

    func testUnusedtFailableInitArgumentsAreNotMangled() {
        let input = """
        init?(foo: Bar) {}
        """
        let output = """
        init?(foo _: Bar) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testTreatEscapedArgumentsAsUsed() {
        let input = """
        func foo(default: Int) -> Int {
            return `default`
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testPartiallyMarkedUnusedArguments() {
        let input = """
        func foo(bar: Bar, baz _: Baz) {}
        """
        let output = """
        func foo(bar _: Bar, baz _: Baz) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testPartiallyMarkedUnusedArguments2() {
        let input = """
        func foo(bar _: Bar, baz: Baz) {}
        """
        let output = """
        func foo(bar _: Bar, baz _: Baz) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnownedUnsafeNotStripped() {
        let input = """
        func foo() {
            var num = 0
            Just(1)
                .sink { [unowned(unsafe) self] in
                    num += $0
                }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUnusedArguments() {
        let input = """
        func foo(bar: String, baz: Int) {
            let bar = "bar", baz = 5
            print(bar, baz)
        }
        """
        let output = """
        func foo(bar _: String, baz _: Int) {
            let bar = "bar", baz = 5
            print(bar, baz)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.singlePropertyPerLine])
    }

    func testShadowedUsedArguments2() {
        let input = """
        func foo(things: [String], form: Form) {
            let form = FormRequest(
                things: things,
                form: form
            )
            print(form)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUsedArguments3() {
        let input = """
        func zoomTo(locations: [Foo], count: Int) {
            let num = count
            guard num > 0, locations.count >= count else {
                return
            }

            print(locations)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUsedArguments4() {
        let input = """
        func foo(bar: Int) {
            if let bar = baz {
                return
            }
            print(bar)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUsedArguments5() {
        let input = """
        func doSomething(with number: Int) {
            if let number = Int?(123),
               number == 456
            {
                print("Not likely")
            }

            if number == 180 {
                print("Bullseye!")
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedUsedArgumentInSwitchCase() {
        let input = """
        func foo(bar baz: Foo) -> Foo? {
            switch (a, b) {
            case (0, _),
                 (_, nil):
                return .none
            case let (1, baz?):
                return .bar(baz)
            default:
                return baz
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments,
                       exclude: [.sortSwitchCases])
    }

    func testTryArgumentNotMarkedUnused() {
        let input = """
        func foo(bar: String) throws -> String? {
            let bar =
                try parse(bar)
            return bar
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testTryAwaitArgumentNotMarkedUnused() {
        let input = """
        func foo(bar: String) async throws -> String? {
            let bar = try
                await parse(bar)
            return bar
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testTypedTryAwaitArgumentNotMarkedUnused() {
        let input = """
        func foo(bar: String) async throws(Foo) -> String? {
            let bar = try
                await parse(bar)
            return bar
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testConditionalIfLetMarkedAsUnused() {
        let input = """
        func foo(bar: UIViewController) {
            if let bar = baz {
                bar.loadViewIfNeeded()
            }
        }
        """
        let output = """
        func foo(bar _: UIViewController) {
            if let bar = baz {
                bar.loadViewIfNeeded()
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testConditionAfterIfCaseHoistedLetNotMarkedUnused() {
        let input = """
        func isLoadingFirst(for tabID: String) -> Bool {
            if case let .loading(.first(loadingTabID, _)) = requestState.status, loadingTabID == tabID {
                return true
            } else {
                return false
            }

            print(tabID)
        }
        """
        let options = FormatOptions(hoistPatternLet: true)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testConditionAfterIfCaseInlineLetNotMarkedUnused2() {
        let input = """
        func isLoadingFirst(for tabID: String) -> Bool {
            if case .loading(.first(let loadingTabID, _)) = requestState.status, loadingTabID == tabID {
                return true
            } else {
                return false
            }

            print(tabID)
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testConditionAfterIfCaseInlineLetNotMarkedUnused3() {
        let input = """
        private func isFocusedView(formDataID: FormDataID) -> Bool {
            guard
                case .selected(let selectedFormDataID) = currentState.selectedFormItemAction,
                selectedFormDataID == formDataID
            else {
                return false
            }

            return true
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testConditionAfterIfCaseInlineLetNotMarkedUnused4() {
        let input = """
        private func totalRowContent(priceItemsCount: Int, priceBreakdownStyle: PriceBreakdownStyle) {
            if
                case .all(let shouldCollapseByDefault, _) = priceBreakdownStyle,
                priceItemsCount > 0
            {
                // ..
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testConditionAfterIfCaseInlineLetNotMarkedUnused5() {
        let input = """
        private mutating func clearPendingRemovals(itemIDs: Set<String>) {
            for change in changes {
                if case .removal(itemID: let itemID) = change, !itemIDs.contains(itemID) {
                    // ..
                }
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentMatchedAfterInlineLetNotMarkedUnused() {
        let input = """
        func title(of row: Row, section: Int) -> String? {
            if case .item(let title, section) = row {
                return title
            }
            return nil
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentMatchedAfterInlineLetInSwitchCaseNotMarkedUnused() {
        let input = """
        func title(of row: Row, section: Int) -> String? {
            switch row {
            case .item(.some(let title), section):
                return title
            default:
                return nil
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentShadowedByInlineLetInSwitchCaseMarkedUnused() {
        let input = """
        func title(of row: Row, section: Int) -> String {
            switch row {
            case .item(let title, let section):
                return title + section
            }
        }
        """
        let output = """
        func title(of row: Row, section _: Int) -> String {
            switch row {
            case .item(let title, let section):
                return title + section
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentMatchedAfterNestedInlineLetNotMarkedUnused() {
        let input = """
        func test(value: Test, bar: Int, baaz: Int) {
            switch value {
            case .foo(let .bar(foo, bar), baaz):
                print(foo, bar)
            default:
                break
            }
        }
        """
        let output = """
        func test(value: Test, bar _: Int, baaz: Int) {
            switch value {
            case .foo(let .bar(foo, bar), baaz):
                print(foo, bar)
            default:
                break
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentMatchedAfterMultipleNestedInlineLetsNotMarkedUnused() {
        let input = """
        func test(value: Test, section: Int) {
            switch value {
            case .foo(let .bar(foo, bar), let .bar(baaz, quux), section):
                print(foo, bar, baaz, quux)
            default:
                break
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options, exclude: [.hoistPatternLet])
    }

    func testArgumentShadowedAfterNestedInlineLetMarkedUnused() {
        let input = """
        func test(value: Test, baaz: Int) {
            switch value {
            case .foo(let .bar(foo, bar), let baaz):
                print(foo, bar, baaz)
            default:
                break
            }
        }
        """
        let output = """
        func test(value: Test, baaz _: Int) {
            switch value {
            case .foo(let .bar(foo, bar), let baaz):
                print(foo, bar, baaz)
            default:
                break
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentsShadowedByNestedInlineLetsMarkedUnused() {
        let input = """
        func test(value: Test, foo: Int, bar: Int) {
            switch value {
            case .foo(let .bar(foo, bar), let baaz):
                print(foo, bar, baaz)
            default:
                break
            }
        }
        """
        let output = """
        func test(value: Test, foo _: Int, bar _: Int) {
            switch value {
            case .foo(let .bar(foo, bar), let baaz):
                print(foo, bar, baaz)
            default:
                break
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentShadowedByFirstInlineLetInIfCaseMarkedUnused() {
        let input = """
        func test(value: Test, foo: Int) {
            if case .foo(let foo, let bar) = value {
                print(foo, bar)
            }
        }
        """
        let output = """
        func test(value: Test, foo _: Int) {
            if case .foo(let foo, let bar) = value {
                print(foo, bar)
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentShadowedByFirstHoistedLetInIfCaseMarkedUnused() {
        let input = """
        func test(value: Test, foo: Int) {
            if case let .foo(foo, bar) = value {
                print(foo, bar)
            }
        }
        """
        let output = """
        func test(value: Test, foo _: Int) {
            if case let .foo(foo, bar) = value {
                print(foo, bar)
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options, exclude: [.hoistPatternLet])
    }

    func testArgumentShadowedByPatternMatchingItselfNotMarkedUnused() {
        let input = """
        func test(foo: Test) {
            if case .foo(let foo, let bar) = foo {
                print(foo, bar)
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentUsedAfterShadowingPatternWithMultipleConditionsNotMarkedUnused() {
        let input = """
        func test(value: Test, foo: Int) {
            if case .foo(let foo, let bar) = value, let baaz = bar.baaz {
                print(foo, baaz)
            }
            print(foo)
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentShadowedByPatternWithWhereClauseMarkedUnused() {
        let input = """
        func test(value: Test, foo: Int) {
            switch value {
            case .foo(let foo, let bar) where foo > bar:
                print(foo)
            default:
                break
            }
        }
        """
        let output = """
        func test(value: Test, foo _: Int) {
            switch value {
            case .foo(let foo, let bar) where foo > bar:
                print(foo)
            default:
                break
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testArgumentUsedAfterCatchPatternWithWhereClauseNotMarkedUnused() {
        let input = """
        func test(foo: Int) {
            do {
                try bar()
            } catch Failure.foo(let foo, let bar) where foo > bar {
                print(foo)
            } catch {
                print(foo)
            }
        }
        """
        let options = FormatOptions(hoistPatternLet: false)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testArgumentShadowedByGuardWithClosureMarkedUnused() {
        let input = """
        func test(foo: Int?, values: [Int]) {
            guard let foo = values.first(where: { $0 > 1 }) else { return }

            print(foo)
        }
        """
        let output = """
        func test(foo _: Int?, values: [Int]) {
            guard let foo = values.first(where: { $0 > 1 }) else { return }

            print(foo)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapConditionalBodies])
    }

    func testSecondConditionAfterTupleMarkedUnused() {
        let input = """
        func foobar(bar: Int) {
            let (foo, baz) = (1, 2), bar = 3
            print(foo, bar, baz)
        }
        """
        let output = """
        func foobar(bar _: Int) {
            let (foo, baz) = (1, 2), bar = 3
            print(foo, bar, baz)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.singlePropertyPerLine])
    }

    func testUnusedParamsInTupleAssignment() {
        let input = """
        func foobar(_ foo: Int, _ bar: Int, _ baz: Int, _ quux: Int) {
            let ((foo, bar), baz) = ((foo, quux), bar)
            print(foo, bar, baz, quux)
        }
        """
        let output = """
        func foobar(_ foo: Int, _ bar: Int, _: Int, _ quux: Int) {
            let ((foo, bar), baz) = ((foo, quux), bar)
            print(foo, bar, baz, quux)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.singlePropertyPerLine])
    }

    func testShadowedIfLetNotMarkedAsUnused() {
        let input = """
        func method(_ foo: Int?, _ bar: String?) {
            if let foo = foo, let bar = bar {}
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShorthandIfLetNotMarkedAsUnused() {
        let input = """
        func method(_ foo: Int?, _ bar: String?) {
            if let foo, let bar {}
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShorthandLetMarkedAsUnused() {
        let input = """
        func method(_ foo: Int?, _ bar: Int?) {
            var foo, bar: Int?
        }
        """
        let output = """
        func method(_: Int?, _: Int?) {
            var foo, bar: Int?
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.singlePropertyPerLine])
    }

    func testShadowedClosureNotMarkedUnused() {
        let input = """
        func foo(bar: () -> Void) {
            let bar = {
                print("log")
                bar()
            }
            bar()
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testShadowedClosureMarkedUnused() {
        let input = """
        func foo(bar: () -> Void) {
            let bar = {
                print("log")
            }
            bar()
        }
        """
        let output = """
        func foo(bar _: () -> Void) {
            let bar = {
                print("log")
            }
            bar()
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testViewBuilderAnnotationDoesntBreakUnusedArgDetection() {
        let input = """
        public struct Foo {
            let content: View

            public init(
                responsibleFileID: StaticString = #fileID,
                @ViewBuilder content: () -> View)
            {
                self.content = content()
            }
        }
        """
        let output = """
        public struct Foo {
            let content: View

            public init(
                responsibleFileID _: StaticString = #fileID,
                @ViewBuilder content: () -> View)
            {
                self.content = content()
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapArguments])
    }

    func testContentBuilderAnnotationDoesntBreakUnusedArgDetection() {
        let input = """
        public struct Foo {
            let content: View

            public init(
                responsibleFileID: StaticString = #fileID,
                @ContentBuilder content: () -> View)
            {
                self.content = content()
            }
        }
        """
        let output = """
        public struct Foo {
            let content: View

            public init(
                responsibleFileID _: StaticString = #fileID,
                @ContentBuilder content: () -> View)
            {
                self.content = content()
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.wrapArguments])
    }

    func testArgumentUsedInDictionaryLiteral() {
        let input = """
        class MyClass {
            func testMe(value: String) {
                let value = [
                    "key": value
                ]
                print(value)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments,
                       exclude: [.trailingCommas])
    }

    func testArgumentUsedAfterIfDefInsideSwitchBlock() {
        let input = """
        func test(string: String) {
            let number = 5
            switch number {
            #if DEBUG
                case 1:
                    print("ONE")
            #endif
            default:
                print("NOT ONE")
            }
            print(string)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentShadowedInsideIfDefUsedAfterEndif() {
        let input = """
        func foo(bar: Bool) -> Bool {
            #if os(watchOS)
                let bar = false
            #endif
            return bar
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentShadowedInsideIfDefUsedInElseBranch() {
        let input = """
        func foo(bar: Bool) {
            #if os(watchOS)
                let bar = false
                print(bar)
            #elseif os(tvOS)
                print(bar)
            #else
                let bar = true
                print(bar)
            #endif
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentShadowedInsideIfDefAndNotUsedElsewhereIsUnused() {
        let input = """
        func foo(bar: Bool) {
            #if os(watchOS)
                let bar = false
                print(bar)
            #endif
        }
        """
        let output = """
        func foo(bar _: Bool) {
            #if os(watchOS)
                let bar = false
                print(bar)
            #endif
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testClosureArgumentShadowedInsideIfDefUsedAfterEndif() {
        let input = """
        foo { bar in
            #if DEBUG
                let bar = 5
            #endif
            print(bar)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUsedConsumingArgument() {
        let input = """
        func close(file: consuming FileHandle) {
            file.close()
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testUsedConsumingBorrowingArguments() {
        let input = """
        func foo(a: consuming Foo, b: borrowing Bar) {
            consume(a)
            borrow(b)
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testUnusedConsumingArgument() {
        let input = """
        func close(file: consuming FileHandle) {
            print("no-op")
        }
        """
        let output = """
        func close(file _: consuming FileHandle) {
            print("no-op")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testUnusedConsumingBorrowingArguments() {
        let input = """
        func foo(a: consuming Foo, b: borrowing Bar) {
            print("no-op")
        }
        """
        let output = """
        func foo(a _: consuming Foo, b _: borrowing Bar) {
            print("no-op")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testFunctionArgumentUsedInGuardNotRemoved() {
        let input = """
        func scrollViewDidEndDecelerating(_ visibleDayRange: DayRange) {
            guard
                store.state.request.isIdle,
                let nextDayToLoad = store.state.request.nextCursor?.lowerBound,
                visibleDayRange.upperBound.distance(to: nextDayToLoad) < 30
            else {
                return
            }

            store.handle(.loadNext)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testFunctionArgumentUsedInGuardNotRemoved2() {
        let input = """
        func convert(
            filter: Filter,
            accounts: [Account],
            outgoingTotal: MulticurrencyTotal?,
        ) -> History? {
            guard
                let firstParameter = incomingTotal?.currency,
                let secondParameter = outgoingTotal?.currency,
                isFilter(filter, accounts: accounts)
            else {
                return nil
            }

            return History(firstParameter, secondParameter)
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.trailingCommas])
    }

    func testFunctionArgumentUsedInGuardNotRemoved3() {
        let input = """
        public func flagMessage(_ message: Message) {
          model.withState { state in
            guard
              let flagMessageFeature,
              shouldAllowFlaggingMessage(
                message,
                thread: state.thread)
            else { return }
          }
        }
        """
        testFormatting(for: input, rule: .unusedArguments,
                       exclude: [.wrapArguments, .wrapConditionalBodies, .indent])
    }

    // functions (closure-only)

    func testNoMarkFunctionArgument() {
        let input = """
        func foo(_ bar: Int, baz: String) {
            print(\"Hello \\(baz)\")
        }
        """
        let options = FormatOptions(stripUnusedArguments: .closureOnly)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    // functions (unnamed-only)

    func testNoMarkNamedFunctionArgument() {
        let input = """
        func foo(bar: Int, baz: String) {
            print(\"Hello \\(baz)\")
        }
        """
        let options = FormatOptions(stripUnusedArguments: .unnamedOnly)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testRemoveUnnamedFunctionArgument() {
        let input = """
        func foo(_ foo: Int) {}
        """
        let output = """
        func foo(_: Int) {}
        """
        let options = FormatOptions(stripUnusedArguments: .unnamedOnly)
        testFormatting(for: input, output, rule: .unusedArguments, options: options)
    }

    func testNoRemoveInternalFunctionArgumentName() {
        let input = """
        func foo(foo bar: Int) {}
        """
        let options = FormatOptions(stripUnusedArguments: .unnamedOnly)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    // init

    func testMarkUnusedInitArgument() {
        let input = """
        init(
            bar: Int,
            baz: String,
        ) {
            self.baz = baz
        }
        """
        let output = """
        init(
            bar _: Int,
            baz: String,
        ) {
            self.baz = baz
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.trailingCommas])
    }

    // subscript

    func testMarkUnusedSubscriptArgument() {
        let input = """
        subscript(foo: Int, baz: String) -> String {
            return get(baz)
        }
        """
        let output = """
        subscript(_: Int, baz: String) -> String {
            return get(baz)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testMarkUnusedUnnamedSubscriptArgument() {
        let input = """
        subscript(_ foo: Int, baz: String) -> String {
            return get(baz)
        }
        """
        let output = """
        subscript(_: Int, baz: String) -> String {
            return get(baz)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testMarkUnusedNamedSubscriptArgument() {
        let input = """
        subscript(foo foo: Int, baz: String) -> String {
            return get(baz)
        }
        """
        let output = """
        subscript(foo _: Int, baz: String) -> String {
            return get(baz)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedArgumentWithClosureShadowingParamName() {
        let input = """
        func test(foo: Foo) {
            let foo = {
                if foo.bar {
                    baaz
                } else {
                    bar
                }
            }()
            print(foo)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedArgumentWithConditionalAssignmentShadowingParamName() {
        let input = """
        func test(foo: Foo) {
            let foo =
                if foo.bar {
                    baaz
                } else {
                    bar
                }
            print(foo)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedArgumentWithSwitchAssignmentShadowingParamName() {
        let input = """
        func test(foo: Foo) {
            let foo =
                switch foo.bar {
                case true:
                    baaz
                case false:
                    bar
                }
            print(foo)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedArgumentWithConditionalAssignmentNotShadowingParamName() {
        let input = """
        func test(bar: Bar) {
            let quux =
                if foo {
                    bar
                } else {
                    baaz
                }
            print(quux)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testIssue1688_1() {
        let input = #"""
        func urlTestContains(path: String, strict _: Bool = true) -> Bool {
            let path = if path.hasSuffix("/") { path } else { "\(path)/" }

            return false
        }
        """#
        testFormatting(for: input, rule: .unusedArguments, exclude: [.wrapConditionalBodies])
    }

    func testIssue1688_2() {
        let input = """
        enum Sample {
            func invite(lang: String, randomValue: Int) -> String {
                let flag: String? = if randomValue > 0 { "hello" } else { nil }

                let lang = if let flag { flag } else { lang }

                return lang
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.wrapConditionalBodies, .redundantVariable])
    }

    func testIssue1694() {
        let input = """
        listenForUpdates() { [weak self] update, error in
            guard let update, error == nil else {
                return
            }

            self?.configure(update)
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantParens])
    }

    func testIssue1696() {
        let input = """
        func someFunction(with parameter: Int) -> Int {
            let parameter = max(
                200,
                parameter
            )
            return parameter
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.redundantVariable])
    }

    func testArgumentUsedInsideMultilineStringLiteral() {
        // https://github.com/nicklockwood/SwiftFormat/issues/1847
        let input = #"""
        public func foo(message: String = "hi") {
            let message =
                """
                Message: \(message)
                """
            print(message)
        }
        """#
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentUsedInsideMultilineStringLiteral2() {
        let input = #"""
        func foo(message: String) {
            let message =
                """
                \(1 + 1)
                Message: \(message)
                """
            print(message)
        }
        """#
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentUsedInsideMultilineArrayLiteral() {
        let input = #"""
        func foo(message: String) {
            let message = [
                message,
            ]
            print(message)
        }
        """#
        testFormatting(for: input, rule: .unusedArguments)
    }

    func test1850() {
        let input = """
        init(a3: A42.ID) {
            a15.a22
                .sink {
                    Task {
                        switch a23.a27 {
                        #if !A34
                            case .a35:
                                A31.a32(.a33(.a34Failed))
                        #endif
                        case .a36:
                            break
                        }
                    }
                }
                .store(in: &a14)

            if a4.a57 == nil {
                a51 = a3.a.b?.a54
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testFunctionLabelNotConfusedWithArgument() {
        let input = """
        func g(foo: Int) {
            f(foo: 42)
        }
        """
        let output = """
        func g(foo _: Int) {
            f(foo: 42)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testSubscriptLabelNotConfusedWithArgument() {
        let input = """
        func g(foo: Int) {
            f[foo: 42]
        }
        """
        let output = """
        func g(foo _: Int) {
            f[foo: 42]
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testCaseLetNotConfusedWithArgument() {
        let input = """
        func f(e: TheEnum, bar: String) {
            switch e {
            case let .foo(bar):
                print(bar)
            }
        }
        """
        let output = """
        func f(e: TheEnum, bar _: String) {
            switch e {
            case let .foo(bar):
                print(bar)
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testShadowedArgumentNameInGuard() {
        let input = """
        func getTableInfo(forTable table: String) {
            guard let table = try? db.schema.objectDefinitions(name: table, type: .table).first else { return nil }
            print(table)
        }
        """

        testFormatting(for: input, rule: .unusedArguments, exclude: [.wrapConditionalBodies, .blankLinesAfterGuardStatements])
    }

    func testShadowedArgumentNameInDoBlock() {
        let input = """
        func mapToResponse(_ jsonData: Data) -> Response {
            let jsonData = try! JSONSerialization.jsonObject(with: jsonData, options: []) as! [String: AnyObject]
            return .init(jsonData)
        }
        """

        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedArgumentsWithAttributes() {
        let input = """
        func foo(
            @Attribute<Foo> foo: Bar,
            @Attribute bar baaz: Baaz,
            quux: Quux,
        ) {
            print(quux)
        }
        """

        let output = """
        func foo(
            @Attribute<Foo> foo _: Bar,
            @Attribute bar _: Baaz,
            quux: Quux,
        ) {
            print(quux)
        }
        """

        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.trailingCommas])
    }

    func testArgumentUsedInMacroTreatedAsUsed() {
        let input = """
        @Test
        func something(value: String?) throws {
            let value = try #require(value)
            print(value)
        }
        """

        testFormatting(for: input, rule: .unusedArguments)
    }

    func testIfdefCrash() {
        let input = """
        func test(unused: Int) {
            foo {
                if true {
                    #if FOO
                        switch 1 {
                        default: ()
                        }
                    #endif
                } else if true {
                    ()
                }
            }
        }
        """
        let output = """
        func test(unused _: Int) {
            foo {
                if true {
                    #if FOO
                        switch 1 {
                        default: ()
                        }
                    #endif
                } else if true {
                    ()
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    // for loops

    func testUnusedForLoopVariable() {
        let input = """
        for value in array {
            print("hello")
        }
        """
        let output = """
        for _ in array {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedForLoopVariable() {
        let input = """
        for value in array {
            print(value)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentShadowedByUnsafeExpressionIsUsed() {
        let input = """
        func foo(bar: Int, baz: Int, quux: Int) {
            let bar = unsafe convert(bar)
            var baz = unsafe baz
            let quux = try unsafe convert(quux)
            print(bar, baz, quux)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentShadowedByUnsafeExpressionOfOtherValueIsUnused() {
        let input = """
        func foo(bar: Int, baz: Int) {
            let bar = unsafe convert(baz)
            print(bar)
        }
        """
        let output = """
        func foo(bar _: Int, baz: Int) {
            let bar = unsafe convert(baz)
            print(bar)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedForUnsafeLoopVariable() {
        let input = """
        for unsafe value in unsafe buffer {
            print(value)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnsafeForLoopTupleWithUnsafeIdentifier() {
        let input = """
        for unsafe (unused, unsafe) in unsafe entries {
            print(unsafe)
        }
        """
        let output = """
        for unsafe (_, unsafe) in unsafe entries {
            print(unsafe)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedMultilineUnsafeForLoopVariable() {
        let input = """
        for unsafe
            value in unsafe buffer
        {
            print("hello")
        }
        """
        let output = """
        for unsafe
            _ in unsafe buffer
        {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedAsyncUnsafeForLoopVariable() {
        let input = """
        for try await unsafe value in unsafe sequence {
            print("hello")
        }
        """
        let output = """
        for try await unsafe _ in unsafe sequence {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedForUnsafeLoopVariableNamedUnsafe() {
        let input = """
        for unsafe unsafe in unsafe buffer {
            print("hello")
        }
        """
        let output = """
        for unsafe _ in unsafe buffer {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedForUnsafeLoopVariable() {
        let input = """
        for unsafe value in unsafe buffer {
            print("hello")
        }
        """
        let output = """
        for unsafe _ in unsafe buffer {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedForLoopVariableNamedUnsafe() {
        let input = """
        for unsafe in array {
            print("hello")
        }
        """
        let output = """
        for _ in array {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedForLoopTupleVariable() {
        let input = """
        for (key, value) in dictionary {
            print(key)
        }
        """
        let output = """
        for (key, _) in dictionary {
            print(key)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUnusedForLoopTupleVariables() {
        let input = """
        for (key, value) in dictionary {
            print("hello")
        }
        """
        let output = """
        for (_, _) in dictionary {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedForLoopTupleVariables() {
        let input = """
        for (key, value) in dictionary {
            print(key, value)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUsedForLoopLabeledTupleVariables() {
        let input = """
        for (key: name, value: (first, last)) in dictionary {
            print(name, first, last)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedForLoopLabeledTupleVariables() {
        let input = """
        for (key: name, value: (first, last)) in dictionary {
            print(key, value, last)
        }
        """
        let output = """
        for (key: _, value: (_, last)) in dictionary {
            print(key, value, last)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedForLoopLabeledTupleVariablesWithTrailingClosure() {
        let input = """
        for (key: name, value: score) in scores.filter { key, value in
            key.count > value
        } {
            print(name, score)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedForLoopLabeledTupleVariableWithTrailingClosure() {
        let input = """
        for (key: name, value: score) in scores.filter { key, value in
            key.count > value
        } {
            print(name)
        }
        """
        let output = """
        for (key: name, value: _) in scores.filter { key, value in
            key.count > value
        } {
            print(name)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testForLoopTupleVariablesWithTypeAnnotation() {
        let input = """
        for (key, value): (String, Int) in dictionary {
            print(key)
        }
        """
        let output = """
        for (key, _): (String, Int) in dictionary {
            print(key)
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testForLoopVariableAlreadyUnderscore() {
        let input = """
        for _ in array {
            print("hello")
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopTupleVariableAlreadyUnderscore() {
        let input = """
        for (key, _) in dictionary {
            print(key)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUsedInWhereClause() {
        let input = """
        for value in array where value > 0 {
            print("positive")
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUnusedWithClosureOnlyOption() {
        let input = """
        for value in array {
            print("hello")
        }
        """
        let options = FormatOptions(stripUnusedArguments: .closureOnly)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testForLoopVariableUnusedWithUnnamedOnlyOption() {
        let input = """
        for value in array {
            print("hello")
        }
        """
        let options = FormatOptions(stripUnusedArguments: .unnamedOnly)
        testFormatting(for: input, rule: .unusedArguments, options: options)
    }

    func testPatternMatchingForLoopNotModified() {
        let input = """
        for case let .foo(bar) in array {
            print(bar)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedPatternMatchingForLoopVariableNotModified() {
        let input = """
        for case let .foo(bar) in array {
            print("hello")
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableShadowingFunctionArgument() {
        let input = """
        func foo(foo: [String]) {
            for foo in foo {
                print(foo)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableShadowingUnusedFunctionArgument() {
        let input = """
        func foo(bar: [String]) {
            for bar in bar {
                print(bar)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNestedForLoopOuterVariableUnused() {
        let input = """
        for outer in array {
            for inner in outer {
                print(inner)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testNestedForLoopOuterVariableTrulyUnused() {
        let input = """
        for outer in array {
            for inner in otherArray {
                print(inner)
            }
        }
        """
        let output = """
        for _ in array {
            for inner in otherArray {
                print(inner)
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testNestedForLoopInnerVariableUnused() {
        let input = """
        for outer in array {
            for inner in outer {
                print(outer)
            }
        }
        """
        let output = """
        for outer in array {
            for _ in outer {
                print(outer)
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testForLoopInsideFunctionBody() {
        let input = """
        func processItems(_ items: [String]) {
            for item in items {
                print("hello")
            }
        }
        """
        let output = """
        func processItems(_ items: [String]) {
            for _ in items {
                print("hello")
            }
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testForLoopInsideFunctionBodyWithUsedVariable() {
        let input = """
        func processItems(_ items: [String]) {
            for item in items {
                print(item)
            }
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testUnusedForLoopVariableWithTypeAnnotation() {
        let input = """
        for resizeScale: CGFloat? in [nil, 1, 2] {
            print("hello")
        }
        """
        let output = """
        for _: CGFloat? in [nil, 1, 2] {
            print("hello")
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testUsedForLoopVariableWithTypeAnnotation() {
        let input = """
        for resizeScale: CGFloat? in [nil, 1, 2] {
            print(resizeScale)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testEscapedKeywordForLoopVariableNotReplaced() {
        let input = """
        for `extension` in extensions {
            print(`extension`)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUsedInGuardLetWithTryAwait() {
        let input = """
        for item in items {
            guard let item = try? await storage.record(
                matching: item.id
            ) else {
                return
            }

            storage.save(item)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUsedInGuardLetWithTryForceAwait() {
        let input = """
        for item in items {
            guard let item = try! await storage.record(
                matching: item.id
            ) else {
                return
            }

            storage.save(item)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUsedInGuardLetWithTryOptional() {
        let input = """
        for item in items {
            guard let item = try? storage.record(
                matching: item.id
            ) else {
                return
            }

            storage.save(item)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testForLoopVariableUsedInGuardLetWithTryForce() {
        let input = """
        for item in items {
            guard let item = try! storage.record(
                matching: item.id
            ) else {
                return
            }

            storage.save(item)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    // MARK: lifetime attributes

    func testArgumentUsedInLifetimeAttributeNotRemoved() {
        let input = """
        @_lifetime(borrow source)
        func overrideLifetime<T: ~Escapable>(_ dependent: consuming T, borrowing source: borrowing some ~Copyable) -> T {
            dependent
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testArgumentUsedInLifetimeAttributeWithTargetNotRemoved() {
        let input = """
        @_lifetime(self: copy source)
        mutating func update(from source: Source) {
            print("updated")
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentUsedAsLifetimeAttributeTargetNotRemoved() {
        let input = """
        @_lifetime(dependent: borrow source)
        func overrideLifetime<T: ~Escapable>(_ dependent: inout T, borrowing source: borrowing some ~Copyable) {}
        """
        testFormatting(for: input, rule: .unusedArguments)
    }

    func testArgumentUsedInLifetimeAttributeAfterOtherAttributesNotRemoved() {
        let input = """
        @inlinable
        @_lifetime(copy source)
        public func foo<T: ~Escapable>(_ source: T, _ dependent: consuming T) -> T {
            dependent
        }
        """
        testFormatting(for: input, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testUnusedArgumentNotInLifetimeAttributeStillRemoved() {
        let input = """
        @_lifetime(borrow source)
        func foo<T: ~Escapable>(source: borrowing T, other: Int) -> T {
            fatalError()
        }
        """
        let output = """
        @_lifetime(borrow source)
        func foo<T: ~Escapable>(source: borrowing T, other _: Int) -> T {
            fatalError()
        }
        """
        testFormatting(for: input, output, rule: .unusedArguments, exclude: [.noExplicitOwnership])
    }

    func testLifetimeAttributeWithoutArguments() {
        let input = """
        @_lifetime
        func foo(bar: Int) {}
        """
        let output = """
        @_lifetime
        func foo(bar _: Int) {}
        """
        testFormatting(for: input, output, rule: .unusedArguments)
    }

    func testLoopVariableUsedAfterTrailingClosureInSequence() {
        let input = """
        for foo in foos.map { $0 + 1 } + bars {
            print(foo)
        }
        """
        testFormatting(for: input, rule: .unusedArguments)
    }
}
