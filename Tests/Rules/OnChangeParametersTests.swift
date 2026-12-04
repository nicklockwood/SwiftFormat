//
//  OnChangeParametersTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-11-20.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class OnChangeParametersTests: XCTestCase {
    func testRemovesUnusedArguments() {
        let input = """
        content
            .onChange(of: store.items) { _, _ in
                scrollToBottom()
            }
        """
        let output = """
        content
            .onChange(of: store.items) {
                scrollToBottom()
            }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesUnusedArgumentsOnSingleLine() {
        let input = """
        content.onChange(of: store.items) { _, _ in scrollToBottom() }
        """
        let output = """
        content.onChange(of: store.items) { scrollToBottom() }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesUnusedArgumentsWithInitialParameter() {
        let input = """
        content
            .onChange(of: proxy.frame(in: .global), initial: true) { _, _ in
                updateLayout()
            }
        """
        let output = """
        content
            .onChange(of: proxy.frame(in: .global), initial: true) {
                updateLayout()
            }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesArgumentsOnTheirOwnLine() {
        let input = """
        content
            .onChange(of: store.items) {
                _, _ in
                scrollToBottom()
            }
        """
        let output = """
        content
            .onChange(of: store.items) {
                scrollToBottom()
            }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesUnusedArgumentsOfStateProperty() {
        let input = """
        struct ContentView: View {
            @State private var isOn = false

            var body: some View {
                Toggle("Notifications", isOn: $isOn)
                    .onChange(of: isOn, initial: true) { _, _ in
                        refresh()
                    }
            }
        }
        """
        let output = """
        struct ContentView: View {
            @State private var isOn = false

            var body: some View {
                Toggle("Notifications", isOn: $isOn)
                    .onChange(of: isOn, initial: true) {
                        refresh()
                    }
            }
        }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesNamedParametersThatAreUnused() {
        let input = """
        content
            .onChange(of: isOn) { _, newValue in
                refresh()
            }
            .onChange(of: isOn) { oldValue, newValue in
                refresh()
            }
        """
        let output = """
        content
            .onChange(of: isOn) {
                refresh()
            }
            .onChange(of: isOn) {
                refresh()
            }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testRemovesParametersWhenMemberOrArgumentLabelHasSameName() {
        let input = """
        content
            .onChange(of: isOn) { _, value in
                model.value.update(value: isOn)
            }
        """
        let output = """
        content
            .onChange(of: isOn) {
                model.value.update(value: isOn)
            }
        """
        testFormatting(for: input, output, rule: .onChangeParameters)
    }

    func testPreservesClosureThatUsesNewValue() {
        let input = """
        struct ContentView: View {
            let isOn: Bool

            var body: some View {
                content
                    .onChange(of: isOn) { _, newValue in
                        service.update(isEnabled: newValue)
                    }
            }
        }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesClosureThatUsesNewValueOfStateProperty() {
        let input = """
        struct ContentView: View {
            @State private var isOn = false

            var body: some View {
                Toggle("Notifications", isOn: $isOn)
                    .onAppear { isOn = true }
                    .onChange(of: isOn, initial: true) { _, newValue in
                        service.update(isEnabled: newValue)
                    }
            }
        }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesParameterWithSameNameAsObservedValue() {
        let input = """
        content
            .onChange(of: isOn) { _, isOn in
                service.update(isEnabled: isOn)
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesClosureThatUsesOnlyOldValue() {
        let input = """
        content
            .onChange(of: isOn) { oldValue, _ in
                service.update(from: oldValue)
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesNewValueUsedInNestedClosureOrInterpolation() {
        let input = """
        content
            .onChange(of: query) { _, newValue in
                Task {
                    await search(newValue)
                }
            }
            .onChange(of: query) { _, newValue in
                print("Query: \\(newValue)")
            }
            .onChange(of: query) { _, newValue in
                update(isEmpty ? newValue : nil)
            }
            .onChange(of: query) { _, newValue in
                update([newValue: true])
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesClosureThatUsesOldValue() {
        let input = """
        content
            .onChange(of: isOn) { oldValue, newValue in
                service.update(from: oldValue, to: newValue)
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesDeprecatedSingleArgumentClosure() {
        let input = """
        content
            .onChange(of: isOn) { newValue in
                service.update(isEnabled: newValue)
            }
            .onChange(of: isOn) {
                service.update(isEnabled: $0)
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesClosureWithCaptureListOrTypes() {
        let input = """
        content
            .onChange(of: isOn) { [store] _, newValue in
                store.update(isEnabled: newValue)
            }
            .onChange(of: isOn) { (_: Bool, newValue: Bool) in
                service.update(isEnabled: newValue)
            }
            .onChange(of: isOn) { @MainActor _, _ in
                refresh()
            }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }

    func testPreservesOnChangeWithKeyPathOrOtherParameters() {
        let input = """
        reducer
            .onChange(of: \\.count) { _, _ in
                Reduce { _, _ in .none }
            }

        content
            .onChange(of: isOn, perform: { _, _ in refresh() })
            .onChange(isOn) { _, _ in refresh() }
        """
        testFormatting(for: input, rule: .onChangeParameters)
    }
}
