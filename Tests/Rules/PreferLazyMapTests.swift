//
//  PreferLazyMapTests.swift
//  SwiftFormatTests
//
//  Created by Jon Parise on 8/19/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation
import XCTest
@testable import SwiftFormat

final class PreferLazyMapTests: XCTestCase {
    func testInsertsLazyBeforeMin() {
        let input = """
        let minY = vertices.map { $0.y }.min()
        """

        let output = """
        let minY = vertices.lazy.map { $0.y }.min()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeMax() {
        let input = """
        let maxX = boxes.map { $0.maxX }.max()
        """

        let output = """
        let maxX = boxes.lazy.map { $0.maxX }.max()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeMinWithComparator() {
        let input = """
        let earliest = events.map { $0.date }.min(by: { $0 < $1 })
        """

        let output = """
        let earliest = events.lazy.map { $0.date }.min(by: { $0 < $1 })
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeReduce() {
        let input = """
        let total = items.map { $0.price }.reduce(0, +)
        """

        let output = """
        let total = items.lazy.map { $0.price }.reduce(0, +)
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeJoined() {
        let input = """
        let names = users.map { $0.name }.joined(separator: ", ")
        """

        let output = """
        let names = users.lazy.map { $0.name }.joined(separator: ", ")
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeContains() {
        let input = """
        let hasZero = items.map { $0.count }.contains(0)
        """

        let output = """
        let hasZero = items.lazy.map { $0.count }.contains(0)
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeContainsWhere() {
        let input = """
        let hasEmpty = rows.map { $0.title }.contains(where: { $0.isEmpty })
        """

        let output = """
        let hasEmpty = rows.lazy.map { $0.title }.contains(where: { $0.isEmpty })
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeAllSatisfy() {
        let input = """
        let allPositive = items.map { $0.value }.allSatisfy { $0 > 0 }
        """

        let output = """
        let allPositive = items.lazy.map { $0.value }.allSatisfy { $0 > 0 }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeFirstWhere() {
        let input = """
        let firstEmpty = rows.map { $0.title }.first(where: { $0.isEmpty })
        """

        let output = """
        let firstEmpty = rows.lazy.map { $0.title }.first(where: { $0.isEmpty })
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyBeforeFirstWithTrailingClosure() {
        let input = """
        let firstEmpty = rows.map { $0.title }.first { $0.isEmpty }
        """

        let output = """
        let firstEmpty = rows.lazy.map { $0.title }.first { $0.isEmpty }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWithNilCoalescing() {
        let input = """
        let floorOffset = amenities.map { $0.box.minY }.min() ?? 0
        """

        let output = """
        let floorOffset = amenities.lazy.map { $0.box.minY }.min() ?? 0
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForComputedExpressionBody() {
        let input = """
        let area = boxes.map { $0.width * $0.height }.max()
        """

        let output = """
        let area = boxes.lazy.map { $0.width * $0.height }.max()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForNamedClosureParameter() {
        let input = """
        let minY = vertices.map { item in item.y }.min()
        """

        let output = """
        let minY = vertices.lazy.map { item in item.y }.min()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForChainedReceiver() {
        let input = """
        let minY = model.scene.vertices.map { $0.y }.min()
        """

        let output = """
        let minY = model.scene.vertices.lazy.map { $0.y }.min()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesIdentityMap() {
        let input = """
        let smallest = values.map { $0 }.min()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesJoinedWithoutSeparator() {
        let input = """
        let combined = parts.map { $0.title }.joined()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfMethodCall() {
        let input = """
        final class Generator {
            func render(_ value: Int) -> String {
                "\\(value)"
            }

            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForArgumentOnlyBodyInClass() {
        let input = """
        final class Generator {
            func smallest() -> Double? {
                vertices.map { $0.y }.min()
            }
        }
        """

        let output = """
        final class Generator {
            func smallest() -> Double? {
                vertices.lazy.map { $0.y }.min()
            }
        }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForImplicitSelfInStruct() {
        let input = """
        struct Generator {
            func render(_ value: Int) -> String {
                "\\(value)"
            }

            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        let output = """
        struct Generator {
            func render(_ value: Int) -> String {
                "\\(value)"
            }

            func synthesize() -> String {
                values.lazy.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForImplicitSelfInEnum() {
        let input = """
        enum Generator {
            static func synthesize() -> String {
                values.map { "\\(indentation)\\($0)" }.joined(separator: ",")
            }
        }
        """

        let output = """
        enum Generator {
            static func synthesize() -> String {
                values.lazy.map { "\\(indentation)\\($0)" }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForBareNameOutsideAnyType() {
        let input = """
        func synthesize() -> String {
            values.map { render($0) }.joined(separator: ",")
        }
        """

        let output = """
        func synthesize() -> String {
            values.lazy.map { render($0) }.joined(separator: ",")
        }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInStructNestedInClass() {
        let input = """
        final class Outer {
            struct Inner {
                func render(_ value: Int) -> String {
                    "\\(value)"
                }
            }

            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForImplicitSelfInStructNestedInClass() {
        let input = """
        final class Outer {
            let id = 0

            struct Inner {
                func synthesize() -> String {
                    values.map { render($0) }.joined(separator: ",")
                }
            }
        }
        """

        let output = """
        final class Outer {
            let id = 0

            struct Inner {
                func synthesize() -> String {
                    values.lazy.map { render($0) }.joined(separator: ",")
                }
            }
        }
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInClassNestedInStruct() {
        let input = """
        struct Outer {
            let id = 0

            final class Inner {
                func synthesize() -> String {
                    values.map { render($0) }.joined(separator: ",")
                }
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInClassWithWhereClause() {
        let input = """
        final class Generator<T: Collection> where T.Element: Equatable {
            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInProtocolExtension() {
        let input = """
        extension Generating where Self: AnyObject {
            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInExtension() {
        let input = """
        extension Generator {
            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfInActor() {
        let input = """
        actor Generator {
            func synthesize() -> String {
                values.map { render($0) }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfPropertyReference() {
        let input = """
        final class Generator {
            func synthesize() -> String {
                values.map { "\\(indentation)\\($0)" }.joined(separator: ",")
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testWildcardDoesNotShadowEscapedProperty() {
        let input = """
        final class Ranking {
            var `_` = 7

            func rank(_ values: [Int]) -> Int? {
                values.map { _ in `_` + 1 }.max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForSubscriptLabelInClass() {
        let input = """
        final class Ranking {
            func rank(_ values: [Row]) -> Int? {
                values.map { $0[index: 2].self }.max()
            }
        }
        """
        let output = """
        final class Ranking {
            func rank(_ values: [Row]) -> Int? {
                values.lazy.map { $0[index: 2].self }.max()
            }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenPostfixSelfIsNotACapture() {
        let input = """
        func total(_ rows: [Row], weight: Int) -> Int {
            rows.map { $0.self.weight }.reduce(weight, +)
        }
        """
        let output = """
        func total(_ rows: [Row], weight: Int) -> Int {
            rows.lazy.map { $0.self.weight }.reduce(weight, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesImplicitSelfProjectedValue() {
        let input = """
        final class Ranking {
            @Score var weight = 3

            func rank(_ values: [Int]) -> Int? {
                values.map { $0 * $weight }.max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesProjectedValueAsDictionaryKey() {
        let input = """
        final class Ranking {
            @Score var weight = 3

            func rank(_ values: [Int]) -> Int? {
                values.map { [$weight: $0].self.count }.max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenConsumerMutatesProjectedPropertyThroughSelf() {
        let input = """
        struct Ranking {
            @Weight var weight = 1

            func total(_ values: [Int]) -> Int {
                values.map { $0 * $weight }.reduce(0) { partial, value in
                    self.weight += 1
                    return partial + value
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenProjectionUsesParenthesizedSelf() {
        let input = """
        struct Ranking {
            @Weight var weight = 1

            func total(_ values: [Int]) -> Int {
                values.map { $0 * ((self)).$weight }.reduce(0) { partial, value in
                    weight += 1
                    return partial + value
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testInsertsLazyWhenSelfIsAnArgumentOfTheReceiver() {
        let input = """
        struct Ranking {
            func total(_ values: [Int], weight: Int) -> Int {
                values.map { $0 * copy(self).weight }.reduce(weight, +)
            }
        }
        """
        let output = """
        struct Ranking {
            func total(_ values: [Int], weight: Int) -> Int {
                values.lazy.map { $0 * copy(self).weight }.reduce(weight, +)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenMapParameterDoesNotShadowExplicitMember() {
        let input = """
        struct Ranking {
            @Weight var weight = 1

            func total(_ values: [Int]) -> Int {
                values.map { weight in weight * self.weight }.reduce(0) { partial, value in
                    $weight += 1
                    return partial + value
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForGlobalFunctionCallOutsideAnyType() {
        let input = """
        let closest = points.map { hypot($0.x, $0.y) }.min()
        """

        let output = """
        let closest = points.lazy.map { hypot($0.x, $0.y) }.min()
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForTypeConversionOutsideAnyType() {
        let input = """
        let joined = ids.map { String($0) }.joined(separator: ",")
        """

        let output = """
        let joined = ids.lazy.map { String($0) }.joined(separator: ",")
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesGlobalFunctionCallInClass() {
        let input = """
        final class Distances {
            func closest() -> Double? {
                points.map { hypot($0.x, $0.y) }.min()
            }
        }
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForArgumentLabelInMemberCall() {
        let input = """
        let names = users.map { $0.name(includingMiddle: true) }.joined(separator: ", ")
        """

        let output = """
        let names = users.lazy.map { $0.name(includingMiddle: true) }.joined(separator: ", ")
        """

        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesFirstProperty() {
        let input = """
        let firstY = vertices.map { $0.y }.first
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesAlreadyLazyReceiver() {
        let input = """
        let minY = vertices.lazy.map { $0.y }.min()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesLazyReceiverReachedByOptionalChaining() {
        let input = """
        let first = listing.edges?.lazy.map { $0.node }.first(where: { $0.id == target })
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesReceiverMadeLazyEarlierInTheChain() {
        let input = """
        let minY = vertices.lazy.filter { $0.isVisible }.map { $0.y }.min()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesSorted() {
        let input = """
        let sortedYs = vertices.map { $0.y }.sorted()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesCount() {
        let input = """
        let count = vertices.map { $0.y }.count
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesUncalledMinReference() {
        let input = """
        let findMin = vertices.map { $0.y }.min
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesNonTrailingClosureMapCall() {
        let input = """
        let minY = vertices.map(projection).min()
        """

        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureCapturesInoutParameter() {
        let input = """
        struct Foo {
            func merge(_ specs: [Spec], into paths: inout Set<Path>) -> Int {
                specs.map { $0.merge(into: &paths) }.reduce(0, +)
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureReadsInoutParameterOutsideType() {
        let input = """
        func largest(_ values: [Int], offset: inout Int) -> Int? {
            values.map { $0 + offset }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureReadsInoutParameterOfEnclosingClosure() {
        let input = """
        let addSum = { (total: inout Int, row: [Int]) in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureReadsLaterInoutParameterOfEnclosingClosure() {
        let input = """
        update { (row: [Int], total: inout Int) in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenClosureReadsByValueParameterOfEnclosingClosure() {
        let input = """
        let addSum = { (total: inout Int, offset: Int, row: [Int]) in
            total += row.map { $0 + offset }.reduce(0, +)
        }
        """
        let output = """
        let addSum = { (total: inout Int, offset: Int, row: [Int]) in
            total += row.lazy.map { $0 + offset }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenMapCapturesCopyOfInoutParameterOfEnclosingClosure() {
        let input = """
        let addSum = { (total: inout Int, row: [Int]) in
            total += row.map { [total] in $0 + total }.reduce(0, +)
        }
        """
        let output = """
        let addSum = { (total: inout Int, row: [Int]) in
            total += row.lazy.map { [total] in $0 + total }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureReadsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 0) { total, row in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceIntoHasImplicitReceiver() {
        let input = """
        struct Rows: Sequence {
            let data = [[1, 2]]

            func makeIterator() -> IndexingIterator<[[Int]]> {
                data.makeIterator()
            }

            func sum() -> Int {
                reduce(into: 3) { total, row in
                    let value = row.map { $0 + total }.reduce(0, +)
                    total += value
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceIntoCompoundReferenceIsInvoked() {
        let input = """
        [[1, 2]].reduce(into:_:)(3) { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenGroupedReduceIntoCompoundReferenceIsInvoked() {
        let input = """
        ([[1, 2]].reduce(into:_:))(3) { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenUnqualifiedReduceOverloadUsesByValueParameter() {
        let input = """
        func reduce(into initial: Int, _ combine: (Int, [Int]) -> Int) -> Int {
            combine(initial, [1, 2])
        }

        reduce(into: 3) { (offset: Int, row: [Int]) in
            row.map { $0 + offset }.reduce(0, +)
        }
        """
        let output = """
        func reduce(into initial: Int, _ combine: (Int, [Int]) -> Int) -> Int {
            combine(initial, [1, 2])
        }

        reduce(into: 3) { (offset: Int, row: [Int]) in
            row.lazy.map { $0 + offset }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceMethodNameIsEscaped() {
        let input = """
        [[1, 2]].`reduce`(into: 3) { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantBackticks])
    }

    func testNoLazyWhenIntoArgumentLabelIsEscaped() {
        let input = """
        [[1, 2]].reduce(`into`: 3) { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantBackticks])
    }

    func testNoLazyWhenClosureReadsAnnotatedAccumulatorInParenthesizedReduceIntoCall() {
        let input = """
        [[1, 2]].reduce(into: 0, { (total: inout Int, row: [Int]) in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        })
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.trailingClosures])
    }

    func testNoLazyWhenReduceIntoClosureIsGroupedInParentheses() {
        let input = """
        [[1, 2]].reduce(into: 0, ({ total, row in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        }))
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceIntoClosureHasFunctionTypeCast() {
        let input = """
        [[1, 2]].reduce(into: 0, { total, row in
            let subtotal = row.map { $0 + total }.reduce(0, +)
            total += subtotal
        } as (inout Int, [Int]) -> Void)
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceIntoClosureHasTypealiasCast() {
        let input = """
        typealias CombineRows = (inout Int, [Int]) -> Void
        [[1, 2]].reduce(into: 3, { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        } as CombineRows)
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenTernarySelectsReduceIntoClosure() {
        let input = """
        [[1, 2]].reduce(into: 3, first ? { (total: inout Int, row: [Int]) in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        } : { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        })
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenNilCoalescingProvidesReduceIntoClosure() {
        let input = """
        typealias Reducer = (inout Int, [Int]) -> Void
        let preferred: Reducer? = nil
        print([[1, 2]].reduce(into: 3, preferred ?? { total, row in
            let value = row.map { $0 + total }.reduce(0, +)
            total += value
        }))
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenReduceIntoArgumentCallsAnotherFunctionWithClosure() {
        let input = """
        [[1, 2]].reduce(into: 3, makeReducer({ offset, row in
            row.map { $0 + offset }.reduce(0, +)
        }))
        """
        let output = """
        [[1, 2]].reduce(into: 3, makeReducer({ offset, row in
            row.lazy.map { $0 + offset }.reduce(0, +)
        }))
        """
        testFormatting(for: input, output, rule: .preferLazyMap, exclude: [.trailingClosures])
    }

    func testInsertsLazyWhenReduceIntoArgumentCallsAnotherFunctionWithTrailingClosure() {
        let input = """
        [[1, 2]].reduce(into: 3, makeReducer { offset, row in
            row.map { $0 + offset }.reduce(0, +)
        })
        """
        let output = """
        [[1, 2]].reduce(into: 3, makeReducer { offset, row in
            row.lazy.map { $0 + offset }.reduce(0, +)
        })
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenReduceIntoResultHasFunctionTypeCast() {
        let input = """
        [[1, 2]].reduce(into: { $0 }) { accumulator, row in
            let subtotal = row.map { accumulator($0) }.max() ?? 0
            accumulator = { $0 + subtotal }
        } as (Int) -> Int
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureUsesReduceIntoAccumulatorAsDictionaryKey() {
        let input = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.map { [total: $0] }.reduce(0) { $0 + $1.count }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenMapParameterShadowsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.map { total in total * 2 }.reduce(0, +)
        }
        """
        let output = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.lazy.map { total in total * 2 }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenNestedClosureParameterShadowsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.map { element in
                transform(element) { total in total * 2 }
            }.reduce(0, +)
            total += value
        }
        """
        let output = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.lazy.map { element in
                transform(element) { total in total * 2 }
            }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap, exclude: [.wrapMultilineFunctionChains])
    }

    func testNoLazyWhenNestedClosureReadsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.map { element in
                transform(element) { transformed in transformed + total }
            }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.wrapMultilineFunctionChains])
    }

    func testNoLazyWhenNestedClosureCaptureInitializerReadsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.map { element in
                transform(element) { [offset = total] total in total + offset }
            }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.wrapMultilineFunctionChains])
    }

    func testInsertsLazyWhenNestedCaptureBindingShadowsReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.map { element in
                transform(element) { [total = 2] local in local * total }
            }.reduce(0, +)
            total += value
        }
        """
        let output = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.lazy.map { element in
                transform(element) { [total = 2] local in local * total }
            }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap, exclude: [.wrapMultilineFunctionChains])
    }

    func testNoLazyWhenNestedClosureUsesShorthandCaptureOfReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 3) { total, row in
            let value = row.map { element in
                transform(element) { [total] local in local * total }
            }.reduce(0, +)
            total += value
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.wrapMultilineFunctionChains])
    }

    func testInsertsLazyWhenMapCapturesCopyOfReduceIntoAccumulator() {
        let input = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.map { [total] in $0 + total }.reduce(0, +)
        }
        """
        let output = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.lazy.map { [total] in $0 + total }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenReduceIntoAndMapBothUseShorthandArguments() {
        let input = """
        [[1, 2]].reduce(into: 0) {
            $0 += $1.map { [offset = $0] in $0 + offset }.reduce(0, +)
        }
        """
        let output = """
        [[1, 2]].reduce(into: 0) {
            $0 += $1.lazy.map { [offset = $0] in $0 + offset }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenClosureCapturesOnlyReduceIntoElement() {
        let input = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.map { $0 + row.count }.reduce(0, +)
        }
        """
        let output = """
        [[1, 2]].reduce(into: 0) { total, row in
            total += row.lazy.map { $0 + row.count }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenClosureCapturesOrdinaryReduceAccumulator() {
        let input = """
        [[1, 2]].reduce(0) { total, row in
            total + row.map { $0 + total }.reduce(0, +)
        }
        """
        let output = """
        [[1, 2]].reduce(0) { total, row in
            total + row.lazy.map { $0 + total }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyInsideParenthesizedClosureOutsideReduceCall() {
        let input = """
        let sum: (Int, [Int]) -> Int = ({ offset, row in
            row.map { $0 + offset }.reduce(0, +)
        })
        """
        let output = """
        let sum: (Int, [Int]) -> Int = ({ offset, row in
            row.lazy.map { $0 + offset }.reduce(0, +)
        })
        """
        testFormatting(for: input, output, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testNoLazyWhenClosureCallsNonEscapingClosureParameter() {
        let input = """
        func largest(_ values: [Int], transform: (Int) -> Int) -> Int? {
            values.map { transform($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesNonEscapingClosureAliasInChainedMap() {
        let input = """
        enum Operations {
            typealias Op<T> = Transform<T>
            typealias Transform<T> = (T) -> T
        }

        func rank(_ values: [Int], key: Int, default: Operations.Op<Int>) -> Int? {
            values.map { [key: $0].count }
                .reduce([key]) { $0 + [$1] }
                .map { `default`($0) }
                .max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenPassingNonEscapingClosureTypealiasToAnotherFunction() {
        let input = """
        typealias Op = (Int) -> Int

        func apply(_ value: Int, _ op: Op) -> Int {
            op(value)
        }

        func rank(_ values: [Int], op: Op) -> Int? {
            values.map { apply($0, op) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenCallingParameterWithUnindexedClosureTypealias() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: Dependency.Op) -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenCallingParenthesizedUnindexedClosureTypealias() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: Dependency.Op) -> Int? {
            values.map { (op)($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testInsertsLazyWhenParameterIsPassedToFunctionReturningClosure() {
        let input = """
        func rank(_ values: [Int], scale: Int) -> Int? {
            values.map { multiplier(scale)($0) }.max()
        }
        """
        let output = """
        func rank(_ values: [Int], scale: Int) -> Int? {
            values.lazy.map { multiplier(scale)($0) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenPassingTypealiasWithCallingConvention() {
        let input = """
        typealias Op = @convention(swift) (Int) -> Int
        func apply(_ value: Int, _ op: Op) -> Int {
            op(value)
        }

        func rank(_ values: [Int], op: Op) -> Int? {
            values.map { apply($0, op) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenCapturingClosureAliasInThrowingFunction() {
        let input = """
        typealias Op = (Int) -> Int
        func rank(_ values: [Int], op: Op) throws -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenForceTryingParenthesizedUnindexedClosure() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: Dependency.Op) -> Int? {
            values.map { try! (op)($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenOptionallyTryingParenthesizedUnindexedClosure() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: Dependency.Op) -> Int? {
            values.map { (try? (op)($0)) ?? 0 }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapCapturesClosureAliasOfEnclosingClosure() {
        let input = """
        typealias Op = (Int) -> Int
        struct Scale {
            func callAsFunction(_ x: Int) -> Int {
                x * 2
            }
        }

        func rank(_ values: [Int], scale: Scale) -> (Op) -> Int? {
            { (op: Op) in
                values.map { scale($0) }.reduce([0]) { $0 + [$1] }
                    .map { op($0) }
                    .max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapForwardsInferredClosureParameter() {
        let input = """
        typealias Op = (Int) -> Int
        struct Scale {
            func callAsFunction(_ x: Int) -> Int {
                x * 2
            }
        }

        func apply(_ value: Int, _ op: Op) -> Int {
            op(value)
        }

        func rank(_ values: [Int], scale: Scale) -> (Op) -> Int? {
            { op in
                values.map { scale($0) }.reduce([0]) { $0 + [$1] }
                    .map { apply($0, op) }
                    .max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenMapParameterShadowsClosureAlias() {
        let input = """
        typealias Op = (Int) -> Int
        let rank = { (values: [Int], op: Op) in
            values.map { op in abs(op) }.max() ?? op(0)
        }
        """
        let output = """
        typealias Op = (Int) -> Int
        let rank = { (values: [Int], op: Op) in
            values.lazy.map { op in abs(op) }.max() ?? op(0)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapForwardsInferredParameterThroughOperator() {
        let input = """
        typealias Op = (Int) -> Int
        infix operator |>
        func |> (_ value: Int, _ op: Op) -> Int {
            op(value)
        }

        struct Scale {
            func callAsFunction(_ x: Int) -> Int {
                x * 2
            }
        }

        func rank(_ values: [Int], scale: Scale) -> (Op) -> Int? {
            { op in
                values.map { scale($0) }.reduce([0]) { $0 + [$1] }
                    .map { $0 |> op }
                    .max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapForwardsUnindexedTypealias() {
        let input = """
        import Dependency

        func rank(_ values: [Int], key: Int, op: Dependency.Op) -> Int? {
            values.map { [key: $0].count }
                .reduce([key]) { $0 + [$1] }
                .map { apply($0, op) }
                .max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapForwardsUnindexedTypealiasThroughOptionalChain() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: Op) -> Int? {
            values?.map { $0 + 1 }.map { apply($0, transform) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapForwardsUnindexedTypealiasAfterForceUnwrap() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: Op) -> Int? {
            values!
                .map { $0 + 1 }
                .map { apply($0, transform) }
                .max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenNegatedChainForwardsUnindexedTypealias() {
        let input = """
        import Dependency

        func lacksMatch(_ values: [Int]?, transform: Op) -> Bool {
            !values!.map { $0 + 1 }.map { apply($0, transform) }.contains(0)
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenLaterMapFollowsImplicitMemberThroughOptionalChain() {
        let input = """
        import Dependency

        extension Int {
            static var values: [Int]? {
                [1, 2]
            }
        }

        func rank(transform: Op) -> Int? {
            .values?.map { $0 + 1 }.map { apply($0, transform) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenOptionalChainIsInTernaryBranch() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: Op, enabled: Bool) -> Int? {
            enabled ? values?.map { $0 + 1 }.map { apply($0, transform) }.max() : nil
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenNegatingResultOfGroupedChain() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: Op) -> Int {
            -(values?.map { $0 + 1 })!.map { apply($0, transform) }.max()!
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenTryingAGroupedReceiver() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: Op) -> Int? {
            try? (values?.map { try throwing($0) })!.map { apply($0, transform) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenPreviousStatementEndsInForceUnwrap() {
        let input = """
        func run(_ values: [Int], offset: Int) {
            _ = values.map { $0 + 1 }.last!
            values.map { $0 + offset }.max().map { print($0) }
        }
        """
        let output = """
        func run(_ values: [Int], offset: Int) {
            _ = values.map { $0 + 1 }.last!
            values.lazy.map { $0 + offset }.max().map { print($0) }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenLaterMapForwardsEscapingParameterThroughOptionalChain() {
        let input = """
        import Dependency

        func rank(_ values: [Int]?, transform: @escaping Op) -> Int? {
            values?.map { $0 + 1 }.map { apply($0, transform) }.max()
        }
        """
        let output = """
        import Dependency

        func rank(_ values: [Int]?, transform: @escaping Op) -> Int? {
            values?.map { $0 + 1 }.lazy.map { apply($0, transform) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenNestedClosureShadowsInferredParameter() {
        let input = """
        typealias Op = (Int) -> Int
        let rank: ([Int], Op) -> Int = { values, op in
            values.map { x in [x].first { op in abs(op) > 0 } ?? 0 }.max() ?? op(0)
        }
        """
        let output = """
        typealias Op = (Int) -> Int
        let rank: ([Int], Op) -> Int = { values, op in
            values.lazy.map { x in [x].first { op in abs(op) > 0 } ?? 0 }.max() ?? op(0)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureArgumentHasExplicitUnderscoreLabel() {
        let input = """
        typealias Op = (Int) -> Int
        let rank = { (_ values: [Int], _ op: Op) in
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenReceiverIsNamedMap() {
        let input = """
        func rank(_ map: [Int], offset: Int) -> Int? {
            map.map { $0 + offset }.max()
        }
        """
        let output = """
        func rank(_ map: [Int], offset: Int) -> Int? {
            map.lazy.map { $0 + offset }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenNestedWildcardDoesNotShadowEscapedParameter() {
        let input = """
        typealias Op = (Int) -> Int
        func rank(_ values: [Int], transform `_`: Op) -> Int? {
            values.map { x in [x].first { _ in `_`(x) > 0 } ?? 0 }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenNestedEscapedParameterShadowsOuterParameter() {
        let input = """
        typealias Op = (Int) -> Int
        func rank(_ values: [Int], transform `_`: Op) -> Int? {
            values.map { x in [x].first { `_` in `_` > 0 } ?? 0 }.max() ?? `_`(0)
        }
        """
        let output = """
        typealias Op = (Int) -> Int
        func rank(_ values: [Int], transform `_`: Op) -> Int? {
            values.lazy.map { x in [x].first { `_` in `_` > 0 } ?? 0 }.max() ?? `_`(0)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenCallingInferredNonEscapingClosureParameter() {
        let input = """
        let rank: ([Int], (Int) -> Int) -> Int? = { values, op in
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenEnclosingClosureParameterEscapes() {
        let input = """
        typealias Op = (Int) -> Int
        let rank = { (values: [Int], op: @escaping Op) in
            values.map { op($0) }.max()
        }
        """
        let output = """
        typealias Op = (Int) -> Int
        let rank = { (values: [Int], op: @escaping Op) in
            values.lazy.map { op($0) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenCapturingClosureAliasInRethrowingFunction() {
        let input = """
        typealias Op = (Int) throws -> Int
        func rank(_ values: [Int], op: Op) rethrows -> Int? {
            values.map { try! op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenCallingUnindexedClosureTypealiasWithTrailingClosure() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: Dependency.Op) -> Int? {
            values.map { value in op { value } }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenCallingEscapingParameterWithUnindexedClosureTypealias() {
        let input = """
        import Dependency

        func rank(_ values: [Int], op: @escaping Dependency.Op) -> Int? {
            values.map { op($0) }.max()
        }
        """
        let output = """
        import Dependency

        func rank(_ values: [Int], op: @escaping Dependency.Op) -> Int? {
            values.lazy.map { op($0) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testPreservesClosureAliasWithNestedEscapingParameter() {
        let input = """
        typealias Base<T> = (T) -> Int
        typealias Op<T> = Base<T>

        func rank(_ values: [Int], op: Op<(@escaping () -> Void) -> Void>) -> Int? {
            values.map { $0 + op { _ in } }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureAliasDeclarationIsEscaped() {
        let input = """
        typealias `Op` = (Int) -> Int

        func rank(_ values: [Int], op: Op) -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantBackticks])
    }

    func testNoLazyWhenClosureAliasReferenceIsEscaped() {
        let input = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: `Op`) -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantBackticks])
    }

    func testNoLazyWhenClosureParameterTypeIsParenthesized() {
        let input = """
        func rank(_ values: [Int], op: ((Int) -> Int)) -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testNoLazyWhenClosureTypeInAliasIsParenthesized() {
        let input = """
        typealias Op = ((Int) -> (Int, Int))

        func rank(_ values: [Int], op: Op) -> Int? {
            values.map { op($0).0 }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testNoLazyWhenClosureAliasIsParenthesized() {
        let input = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: (Op)) -> Int? {
            values.map { op($0) }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantParens])
    }

    func testNoLazyWhenCapturedParameterTypeStartsOnNextLine() {
        let input = """
        func rank(_ values: [Int], count:
            inout Int) -> Int?
        {
            values.map { [count: $0].count }.max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testPreservesInoutDictionaryKeyInChainedMap() {
        let input = """
        func rank(_ values: [Int], key: Int, default: inout Int) -> Int? {
            values.map { [key: $0].count }
                .reduce([key]) { $0 + [$1] }
                .map { [`default`: $0].count }
                .max()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyForEscapingClosureAlias() {
        let input = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: @escaping Op) -> Int? {
            values.map { op($0) }.max()
        }
        """
        let output = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: @escaping Op) -> Int? {
            values.lazy.map { op($0) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyForOptionalClosureAlias() {
        let input = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: Op?) -> Int? {
            values.map { op?($0) ?? $0 }.max()
        }
        """
        let output = """
        typealias Op = (Int) -> Int

        func rank(_ values: [Int], op: Op?) -> Int? {
            values.lazy.map { op?($0) ?? $0 }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureRefersToMemberInMutatingFunction() {
        let input = """
        struct Foo {
            var offset = 1

            mutating func largest(_ values: [Int]) -> Int? {
                values.map { $0 + offset }.max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenClosureRefersToMemberInStructInit() {
        let input = """
        struct Foo {
            var offset = 1
            var largest: Int?

            init(values: [Int]) {
                largest = values.map { $0 + offset }.max()
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyInMutatingFunctionWhenClosureOnlyUsesItsArguments() {
        let input = """
        struct Foo {
            mutating func largest(_ values: [Int]) -> Int? {
                values.map { $0 * 2 }.max()
            }
        }
        """
        let output = """
        struct Foo {
            mutating func largest(_ values: [Int]) -> Int? {
                values.lazy.map { $0 * 2 }.max()
            }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenClosureCallsEscapingClosureParameter() {
        let input = """
        func largest(_ values: [Int], transform: @escaping (Int) -> Int) -> Int? {
            values.map { transform($0) }.max()
        }
        """
        let output = """
        func largest(_ values: [Int], transform: @escaping (Int) -> Int) -> Int? {
            values.lazy.map { transform($0) }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenClosureCallsOptionalClosureParameter() {
        let input = """
        func largest(_ values: [Int], transform: ((Int) -> Int)?) -> Int? {
            values.map { transform?($0) ?? $0 }.max()
        }
        """
        let output = """
        func largest(_ values: [Int], transform: ((Int) -> Int)?) -> Int? {
            values.lazy.map { transform?($0) ?? $0 }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenInoutParameterNameIsOnlyAMember() {
        let input = """
        func largest(_ values: [Foo], offset: inout Int) -> Int? {
            values.map { $0.offset }.max()
        }
        """
        let output = """
        func largest(_ values: [Foo], offset: inout Int) -> Int? {
            values.lazy.map { $0.offset }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap, exclude: [.unusedArguments])
    }

    func testNoLazyWhenChainIsAwaited() {
        let input = """
        func firstLarge(_ stream: AsyncStream<Int>) async -> Int? {
            await stream.map { $0 * 2 }.first { $0 > 2 }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenChainIsTryAwaited() {
        let input = """
        func firstLarge(_ stream: AsyncThrowingStream<Int, Error>) async throws -> Int? {
            try await stream.map { $0 * 2 }.first { $0 > 2 }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenAwaitedChainIsWrapped() {
        let input = """
        func firstLarge(_ stream: AsyncStream<Int>) async -> Int? {
            await stream
                .map { $0 * 2 }
                .first { $0 > 2 }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenAwaitIsHoistedOutOfCall() {
        let input = """
        func report(_ stream: AsyncStream<Int>) async {
            await log(stream.map { $0 * 2 }.first { $0 > 2 })
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenAwaitIsHoistedOutOfStringInterpolation() {
        let input = """
        func report(_ stream: AsyncStream<Int>) async {
            await log("first: \\(stream.map { $0 * 2 }.first { $0 > 2 } ?? 0)")
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenAwaitedChainFollowsInfixOperator() {
        let input = """
        func total(_ stream: AsyncStream<Int>, offset: Int) async -> Int {
            await offset + stream.map { $0 * 2 }.reduce(0, +)
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenChainInitializesAsyncLet() {
        let input = """
        func firstLarge(_ stream: AsyncStream<Int>) async -> Int? {
            async let large = stream.map { $0 * 2 }.first { $0 > 2 }
            return await large
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyAfterAwaitedStatement() {
        let input = """
        func total(_ values: [Int]) async -> Int {
            await prepare()
            return values.map { $0 * 2 }.reduce(0, +)
        }
        """
        let output = """
        func total(_ values: [Int]) async -> Int {
            await prepare()
            return values.lazy.map { $0 * 2 }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyAfterAsyncLet() {
        let input = """
        func total(_ values: [Int]) async -> Int {
            async let offset = loadOffset()
            print(values.map { $0 * 2 }.reduce(0, +))
            return await offset
        }
        """
        let output = """
        func total(_ values: [Int]) async -> Int {
            async let offset = loadOffset()
            print(values.lazy.map { $0 * 2 }.reduce(0, +))
            return await offset
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testInsertsLazyInClosurePassedToAwaitedCall() {
        let input = """
        func update(_ values: [Int]) async {
            await MainActor.run {
                total = values.map { $0 * 2 }.reduce(0, +)
            }
        }
        """
        let output = """
        func update(_ values: [Int]) async {
            await MainActor.run {
                total = values.lazy.map { $0 * 2 }.reduce(0, +)
            }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenConsumerClosureChangesValueReadByMap() {
        let input = """
        func total() -> Int {
            var offset = 0
            return [1, 2, 3].map { $0 + offset }.reduce(0) { sum, value in
                offset += 1
                return sum + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenMapReadsProjectionAndConsumerMutatesWrappedValue() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.map { $0 * $weight }.reduce(0) { partial, value in
                weight += 1
                return partial + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenMapParameterDoesNotShadowProjection() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.map { weight in weight * $weight }.reduce(0) { partial, value in
                weight += 1
                return partial + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenWildcardCannotShadowWrappedValue() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var `_` = 1
            return values.map { _ in `_` }.reduce(0) { partial, value in
                $_ += 1
                return partial + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenMapReadsEscapedProjectedValue() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.map { $0 * `$weight` }.reduce(0) { partial, value in
                weight += 1
                return partial + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap, exclude: [.redundantBackticks])
    }

    func testNoLazyWhenConsumerMutatesProjectionOfWrappedValue() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.map { $0 * weight }.reduce(0) { partial, value in
                $weight += 1
                return partial + value
            }
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenOnlyMapReadsProjectedValue() {
        let input = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.map { $0 * $weight }.reduce(0, +)
        }
        """
        let output = """
        func total(_ values: [Int]) -> Int {
            @Weight var weight = 1
            return values.lazy.map { $0 * $weight }.reduce(0, +)
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyWhenConsumerArgumentUsesValueReadByMap() {
        let input = """
        func hasMatch(_ values: [Int], seen: Seen) -> Bool {
            values.map { seen.adjusted($0) }.contains(where: { seen.record($0) })
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenConsumerDoesNotUseValueReadByMap() {
        let input = """
        func total(_ values: [Int], offset: Int) -> Int {
            values.map { $0 + offset }.reduce(0) { $0 + $1 }
        }
        """
        let output = """
        func total(_ values: [Int], offset: Int) -> Int {
            values.lazy.map { $0 + offset }.reduce(0) { $0 + $1 }
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }

    func testNoLazyOnSequencePublisher() {
        let input = """
        import Combine

        let a = [1, 2, 3].publisher.map { $0 * 2 }.reduce(0, +)
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenReceiverIsDeclaredAsPublisher() {
        let input = """
        import Combine

        let somePublisher: AnyPublisher<Int, Never> = Just(1).eraseToAnyPublisher()
        let b = somePublisher.map { $0 * 2 }.min()
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testNoLazyWhenParameterIsDeclaredAsPublisher() {
        let input = """
        func doubledMin(_ values: AnyPublisher<Int, Never>) -> some Publisher {
            values.map { $0 * 2 }.min()
        }
        """
        testFormatting(for: input, rule: .preferLazyMap)
    }

    func testInsertsLazyWhenReceiverIsDeclaredAsCollection() {
        let input = """
        func largest(_ values: [Int], _ ids: Set<Int>, _ counts: [String: Int]) -> Int? {
            values.map { $0 * 2 }.max() ?? ids.map { $0 * 2 }.max() ?? counts.map { $0.value }.max()
        }
        """
        let output = """
        func largest(_ values: [Int], _ ids: Set<Int>, _ counts: [String: Int]) -> Int? {
            values.lazy.map { $0 * 2 }.max() ?? ids.lazy.map { $0 * 2 }.max() ?? counts.lazy.map { $0.value }.max()
        }
        """
        testFormatting(for: input, output, rule: .preferLazyMap)
    }
}
