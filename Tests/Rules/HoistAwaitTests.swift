//
//  HoistAwaitTests.swift
//  SwiftFormatTests
//
//  Created by Facundo Menzella on 2/9/23.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class HoistAwaitTests: XCTestCase {
    private func testProjectFormatting(
        for input: String,
        _ output: String,
        declarations: String,
        file: StaticString = #file,
        line: UInt = #line
    ) throws {
        _ = FormatRules.all
        let declarationsURL = URL(fileURLWithPath: "/Project/Sources/App/Declarations.swift")
        let callURL = URL(fileURLWithPath: "/Project/Sources/App/Call.swift")
        let projectIndex = ProjectIndex(files: [
            declarationsURL.path: makeSourceFileIndex(from: declarations, moduleIdentifiers: ["App"]),
            callURL.path: makeSourceFileIndex(from: input, moduleIdentifiers: ["App"]),
        ])
        let result = try applyRules(
            [.hoistAwait],
            to: tokenize(input),
            with: FormatOptions(swiftVersion: "5.5"),
            trackChanges: false,
            range: nil,
            context: FormattingContext(currentFileURL: callURL, projectIndex: projectIndex)
        )
        XCTAssertEqual(sourceCode(for: result.tokens), output, file: file, line: line)
    }

    func testHoistAwait() {
        let input = """
        greet(await name, await surname)
        """
        let output = """
        await greet(name, surname)
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitOutOfDeeplyNestedCalls() {
        // More nested scopes than the formatter's maximum number of iterations
        let input = """
        let foo = a(a(a(a(a(a(a(a(a(a(a(await bar())))))))))))
        """
        let output = """
        let foo = await a(a(a(a(a(a(a(a(a(a(a(bar())))))))))))
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitInsideIf() {
        let input = """
        if !(await isSomething()) {}
        """
        let output = """
        if await !(isSomething()) {}
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"),
                       exclude: [.redundantParens])
    }

    func testHoistAwaitWithinIfExpressionBranch() {
        let input = """
        let result =
            if flag {
                normalize(await load())
            } else {
                0
            }
        """
        let output = """
        let result =
            if flag {
                await normalize(load())
            } else {
                0
            }
        """
        testFormatting(for: input, output, rule: .hoistAwait, options: FormatOptions(swiftVersion: "5.9"))
    }

    func testHoistAwaitInsideArgument() {
        let input = """
        array.append(contentsOf: try await asyncFunction(param1: param1))
        """
        let output = """
        await array.append(contentsOf: try asyncFunction(param1: param1))
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.hoistTry])
    }

    func testHoistAwaitInsideStringInterpolation() {
        let input = """
        \"\\(replace(regex: await something()))\"
        """
        let output = """
        await \"\\(replace(regex: something()))\"
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitInsideStringInterpolation2() {
        let input = """
        "Hello \\(try await someValue())"
        """
        let output = """
        await "Hello \\(try someValue())"
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.hoistTry])
    }

    func testNoHoistAwaitInsideDo() {
        let input = """
        do {
            rg.box.seal(.fulfilled(await body(error)))
        }
        """
        let output = """
        do {
            await rg.box.seal(.fulfilled(body(error)))
        }
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitInsideDoThrows() {
        let input = """
        do throws(Foo) {
            rg.box.seal(.fulfilled(await body(error)))
        }
        """
        let output = """
        do throws(Foo) {
            await rg.box.seal(.fulfilled(body(error)))
        }
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitInExpressionWithNoSpaces() {
        let input = """
        let foo=bar(contentsOf:await baz())
        """
        let output = """
        let foo=await bar(contentsOf:baz())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.spaceAroundOperators])
    }

    func testHoistAwaitInExpressionWithExcessSpaces() {
        let input = """
        let foo = bar ( contentsOf: await baz() )
        """
        let output = """
        let foo = await bar ( contentsOf: baz() )
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"),
                       exclude: [.spaceAroundParens, .spaceInsideParens])
    }

    func testHoistAwaitWithReturn() {
        let input = """
        return .enumCase(try await service.greet())
        """
        let output = """
        return await .enumCase(try service.greet())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.hoistTry])
    }

    func testHoistDeeplyNestedAwaits() {
        let input = """
        let foo = (bar: (5, (await quux(), 6)), baz: (7, quux: await quux()))
        """
        let output = """
        let foo = await (bar: (5, (quux(), 6)), baz: (7, quux: quux()))
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testAwaitNotHoistedOutOfClosure() {
        let input = """
        let foo = { (await bar(), 5) }
        """
        let output = """
        let foo = { await (bar(), 5) }
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testAwaitNotHoistedOutOfClosureWithArguments() {
        let input = """
        let foo = { bar in (await baz(bar), 5) }
        """
        let output = """
        let foo = { bar in await (baz(bar), 5) }
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testAwaitNotHoistedOutOfForCondition() {
        let input = """
        for foo in bar(await baz()) {}
        """
        let output = """
        for _ in await bar(baz()) {}
        """
        testFormatting(for: input, [output], rules: [.hoistAwait, .unusedArguments],
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testAwaitNotHoistedOutOfForIndex() {
        let input = """
        for await _ in asyncSequence() {}
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitWithInitAssignment() {
        let input = """
        let variable = String(try await asyncFunction())
        """
        let output = """
        let variable = await String(try asyncFunction())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.hoistTry])
    }

    func testHoistAwaitWithAssignment() {
        let input = """
        let variable = (try await asyncFunction())
        """
        let output = """
        let variable = await (try asyncFunction())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.hoistTry])
    }

    func testHoistAwaitInRedundantScopePriorToNumber() {
        let input = """
        let identifiersTypes = 1
        (try? await asyncFunction(param1: param1))
        """
        let output = """
        let identifiersTypes = 1
        await (try? asyncFunction(param1: param1))
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitOnlyOne() {
        let input = """
        greet(name, await surname)
        """
        let output = """
        await greet(name, surname)
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitRedundantAwait() {
        let input = """
        await greet(await name, await surname)
        """
        let output = """
        await greet(name, surname)
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitDoesNothing() {
        let input = """
        await greet(name, surname)
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitBeforeTry() {
        let input = """
        try foo(await bar())
        """
        let output = """
        try await foo(bar())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitInCapturingFunction() {
        let input = """
        foo(await bar)
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(asyncCapturing: ["foo"], swiftVersion: "5.5"))
    }

    func testNoHoistSecondArgumentAwaitInCapturingFunction() {
        let input = """
        foo(bar, await baz)
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(asyncCapturing: ["foo"], swiftVersion: "5.5"))
    }

    func testNoHoistAwaitOutOfAsyncAutoclosureArgument() {
        let input = """
        func assertThrowsAsync(
            _ expression: @autoclosure () async throws -> some Any,
            _ errorHandler: (_ error: Error) -> Void
        ) async {
            do { _ = try await expression() } catch { errorHandler(error) }
        }

        func asyncThrowing() async throws -> String {
            throw MyError()
        }

        func run() async {
            await assertThrowsAsync(try await asyncThrowing()) { _ in }
        }
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitOutOfAsyncAutoclosureArgumentDeclaredInAnotherFile() throws {
        let declarations = """
        func assertThrowsAsync(
            _ expression: @autoclosure () async throws -> some Any,
            _ errorHandler: (_ error: Error) -> Void
        ) async {
            do { _ = try await expression() } catch { errorHandler(error) }
        }
        """
        let input = """
        func asyncThrowing() async throws -> String {
            throw MyError()
        }

        func run() async {
            await assertThrowsAsync(try await asyncThrowing()) { _ in }
        }
        """
        try testProjectFormatting(for: input, input, declarations: declarations)
    }

    func testHoistAwaitAfterOrdinaryOperator() {
        let input = """
        let foo = bar + (await baz)
        """
        let output = """
        let foo = await bar + (baz)
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.redundantParens])
    }

    func testHoistAwaitAfterUnknownOperator() {
        let input = """
        let foo = bar ??? (await baz)
        """
        let output = """
        let foo = await bar ??? (baz)
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.redundantParens])
    }

    func testNoHoistAwaitAfterCapturingOperator() {
        let input = """
        let foo = await bar ??? (await baz)
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(asyncCapturing: ["???"], swiftVersion: "5.5"))
    }

    func testNoHoistAwaitInMacroArgument() {
        let input = """
        #expect (await monitor.isAvailable == false)
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"), exclude: [.spaceAroundParens])
    }

    func testHoistAwaitAfterKeywordWithoutSpace() {
        let input = """
        repeat {
            print(1)
        } while(await waiting())
        """
        let output = """
        repeat {
            print(1)
        } while await (waiting())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitAfterTryWithoutSpace() {
        let input = """
        let value = try(await foo())
        """
        let output = """
        let value = try await (foo())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitBeforeOptionalCast() {
        let input = """
        let foo = bar as? Baz == quux(await corge())
        """
        let output = """
        let foo = await bar as? Baz == quux(corge())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitBeforeTypeCheckAfterTry() {
        let input = """
        let foo = try bar is Baz == quux(await corge())
        """
        let output = """
        let foo = try await bar is Baz == quux(corge())
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitOutOfClosureCaptureList() {
        let input = """
        let foo = { [bar = await baz()] in
            print(bar)
        }
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testHoistAwaitWithinClosureCaptureList() {
        let input = """
        let foo = { [bar = quux(await baz())] in
            print(bar)
        }
        """
        let output = """
        let foo = { [bar = await quux(baz())] in
            print(bar)
        }
        """
        testFormatting(for: input, output, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }

    func testNoHoistAwaitOutOfCaptureListOfTrailingClosureAfterMacro() {
        let input = """
        await #expect(processExitsWith: .success) { [foo = await bar()] in
            #expect(foo == 1)
        }
        """
        testFormatting(for: input, rule: .hoistAwait,
                       options: FormatOptions(swiftVersion: "5.5"))
    }
}
