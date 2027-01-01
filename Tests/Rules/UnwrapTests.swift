//
//  UnwrapTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 12/1/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class UnwrapTests: XCTestCase {
    func testUnwrapTypeNames() {
        let input = """
        let item:
            Module
                .Item<
                    Key
                >
        typealias Items = [
            Item
        ]
        """
        let output = """
        let item: Module.Item<Key>
        typealias Items = [Item]
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapTypeDeclarationBelowAttribute() {
        let input = """
        @MainActor
        final class Widget: BaseWidget,
            Sendable {}
        """
        let output = """
        @MainActor
        final class Widget: BaseWidget, Sendable {}
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 60))
    }

    func testPreserveSeparateAttributes() {
        let input = """
        @Inject([NetworkingService.self])
        @Provider(memoryStrategy: .shared)
        final class Service {}
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveWrappingWithinAttributeArguments() {
        let input = """
        @Provider(
            memoryStrategy: .shared
        )
        final class Service {}
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapFunctionSignatureWithInlineAttribute() {
        let input = """
        func load(
            completion: @escaping () -> Void
        ) {
            enqueue(completion)
        }
        """
        let output = """
        func load(completion: @escaping () -> Void) {
            enqueue(completion)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testJoinEmptyClassBodyToTypeSignature() {
        let input = """
        public final class DefaultMyServiceDependenciesMockScope: ConcreteMockScope,
            NetworkingServiceFakeConstructing
        { }
        """
        let output = """
        public final class DefaultMyServiceDependenciesMockScope: ConcreteMockScope, NetworkingServiceFakeConstructing { }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130, emptyBracesSpacing: .spaced))
    }

    func testPreserveMultipleWrappedConformancesInTypeSignature() {
        let input = """
        public struct AIAOpenCsatSurveyContextSheetAction:
            MessagingActionPluginInput,
            Codable,
            Equatable,
            Hashable,
            Sendable
        {
            let id: Int
        }

        private final class ExploreExperimentDependencies:
            ExperimentFeatureServiceProviding,
            ExperimentsServiceProviding
        {
            func register() {
                setup()
            }
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 160))
    }

    func testUnwrapSingleWrappedConformanceAfterInlineConformances() {
        let input = """
        struct Record: Codable, Equatable,
            Identifiable
        {
            let id: Int
        }
        """
        let output = """
        struct Record: Codable, Equatable, Identifiable {
            let id: Int
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testJoinEmptyFunctionBodyToFunctionSignature() {
        let input = """
        func reset(
        )
        { }
        """
        let output = """
        func reset() { }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(emptyBracesSpacing: .spaced))
    }

    func testPreserveAllmanBraceWhenUnwrappingFunctionSignature() {
        let input = """
        func distance(
            to planet: Planet
        ) -> Planet
        {
            planet
        }
        """
        let output = """
        func distance(to planet: Planet) -> Planet
        {
            planet
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(allmanBraces: true))
    }

    func testUnwrapExtensionDeclarationWithWhereClause() {
        let input = """
        extension Array
            where Element:
            Equatable {
            var hasEqualEndpoints: Bool {
                first == last
            }
        }
        """
        let output = """
        extension Array where Element: Equatable {
            var hasEqualEndpoints: Bool {
                first == last
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 60))
    }

    func testPreserveMultipleWhereRequirementsInProtocol() {
        let input = """
        public protocol FlexiblePlugin: Plugin
            where
            Input == Void,
            Output == String
        {
            func process()
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapSingleWhereRequirementInProtocol() {
        let input = """
        public protocol MutationApplyingStateStoreProtocol: ObservableStateStoreProtocol where
            State: MutationApplyingState
        {
            func apply()
        }
        """
        let output = """
        public protocol MutationApplyingStateStoreProtocol: ObservableStateStoreProtocol where State: MutationApplyingState {
            func apply()
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveMultipleWhereRequirementsInExtension() {
        let input = """
        extension ExperimentFeatureServiceConstructing where
            Self: MemoizingScope,
            Self: BuildInfoProviding,
            Self: KeyValueStoreProviding
        {
            func register() {
                setup()
            }
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 180))
    }

    func testPreserveWrappedRequirementInMultiRequirementFunctionWhereClause() {
        let input = """
        func process<T>(_ input: T) where
            T.Input ==
            Void,
            T.Output == String
        {
            handle(input)
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapActorEnumAndProtocolDeclarations() {
        let input = """
        actor Worker:
            JobOwner {}

        enum Status:
            String {
            case done
        }

        protocol WorkerDelegate:
            AnyObject {}
        """
        let output = """
        actor Worker: JobOwner {}

        enum Status: String {
            case done
        }

        protocol WorkerDelegate: AnyObject {}
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveTypeDeclarationSignatureOverMaximumWidth() {
        let input = """
        struct Record:
            FirstProtocol,
            SecondProtocol
        {
            let identifier: Int
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 40))
    }

    func testUnwrapSingleGenericParameterInTypeSignature() {
        let input = """
        struct SpaceshipView<
            Content: View
        >: View {
            let content: Content

            var body: some View {
                content
            }
        }
        """
        let output = """
        struct SpaceshipView<Content: View>: View {
            let content: Content

            var body: some View {
                content
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveMultipleGenericParametersInTypeSignature() {
        let input = """
        struct SpaceshipView<
            Controls: View,
            Display: View,
        >: View {
            let controls: Controls
            let display: Display

            var body: some View {
                controls.overlay(display)
            }
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(swiftVersion: "6.2"))
    }

    func testPreserveGroupedGenericArgumentsInTypeSignature() {
        let input = """
        final class Record: Storage<
            Identifier, Value
        > {}
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveLineBreakBeforeMultipleGenericArguments() {
        let input = """
        typealias Record = Storage
        <Identifier, Value>
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveMultipleElementTypes() {
        let input = """
        typealias Pair = (
            Int,
            String
        )
        typealias Operation = (
            Int,
            String
        ) -> Bool
        typealias Items = Lookup<
            String,
            Int
        >
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveWrappedProtocolCompositionTypealias() {
        let input = """
        public typealias DependencyProvider
            = APISessionProviding
            & ExperimentsServiceProviding
            & RouterServiceProviding
            & ServerDrivenFeatureBuilderProviding
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 180))
    }

    func testPreserveWrappedTypealiasWithTwoProtocols() {
        let input = """
        public typealias DependencyProvider
            = NiobeServiceProviding
            & RouterServiceProviding
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapZeroAndOneParameterDeclarations() {
        let input = """
        func item(
        ) -> Int {
            0
        }

        func transform(
            _ value: Int
        ) throws
            -> String
        {
            render(value)
        }
        """
        let output = """
        func item() -> Int {
            0
        }

        func transform(_ value: Int) throws -> String {
            render(value)
        }
        """
        testFormatting(for: input, [output, output], rules: [.unwrap, .braces])
    }

    func testUnwrapDefaultValuesInMultiParameterDeclaration() {
        let input = """
        func transform(
            _ item: Item =
                Item(),
            enabled: Bool =
                true
        ) {
            apply(item, enabled: enabled)
        }
        """
        let output = """
        func transform(
            _ item: Item = Item(),
            enabled: Bool = true
        ) {
            apply(item, enabled: enabled)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapParameterAndReturnTypeInFunctionSignature() {
        let input = """
        func distance(
            to planet: Planet
        ) -> Planet {
            planet
        }
        """
        let output = """
        func distance(to planet: Planet) -> Planet {
            planet
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(swiftVersion: "6.2"))
    }

    func testUnwrapQualifiedReturnTypeAndJoinOpeningBrace() {
        let input = """
        func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.
            Distance
        {
            measureDistance(to: planet)
        }
        """
        let output = """
        func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.Distance {
            measureDistance(to: planet)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130, swiftVersion: "6.2"))
    }

    func testUnwrapFunctionSignatureWithDefaultMemberValue() {
        let input = """
        func explore(
            planet: Planet =
                .earth
        ) {
            visit(planet)
        }
        """
        let output = """
        func explore(planet: Planet = .earth) {
            visit(planet)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(swiftVersion: "6.2"))
    }

    func testUnwrapConstructorOnRightHandSideOfAssignment() {
        let input = """
        solarSystem =
            SolarSystem(star: sun)
        """
        let output = """
        solarSystem = SolarSystem(star: sun)
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapSingleArgumentMethodCall() {
        let input = """
        let distance = planet.distance(
            to: sun
        )
        """
        let output = """
        let distance = planet.distance(to: sun)
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveWrappedComparisonToImplicitMemberInExpectation() {
        let input = """
        #expect(
            SolarSystem.planet(named: "Earth", includeDwarfPlanets: false)
                == .earth,
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130, swiftVersion: "6.2"))
    }

    func testUnwrapCallAroundSingleLineOperatorExpression() {
        let input = """
        #expect(
            planet == .earth
        )
        """
        let output = """
        #expect(planet == .earth)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, swiftVersion: "6.2"))
    }

    func testUnwrapWrappedArrayThatFitsOnOneLine() {
        let input = """
        let innerPlanets = [
            mercury,
            venus,
            earth,
            mars,
        ]
        """
        let output = """
        let innerPlanets = [mercury, venus, earth, mars]
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapAssignedArrayLiteral() {
        let input = """
        material.properties["emission"] = [
            1,
            1,
            1,
        ]
        """
        let output = """
        material.properties["emission"] = [1, 1, 1]
        """
        for mode in [WrapMode.beforeFirst, .afterFirst, .preserve, .disabled] {
            let options = FormatOptions(wrapCollections: mode, maxWidth: 120)
            testFormatting(for: input, output, rule: .unwrap, options: options)
        }
    }

    func testUnwrapWrappedDictionary() {
        let input = """
        let values = [
            "x": 1,
            "y": 2,
        ]
        """
        let output = """
        let values = ["x": 1, "y": 2]
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 80))
    }

    func testUnwrapNestedCollections() {
        let input = """
        let values = [
            [1, 2],
            [
                3,
                4,
            ],
        ]
        """
        let output = """
        let values = [[1, 2], [3, 4]]
        """
        let options = FormatOptions(maxWidth: 80)
        testFormatting(for: input, output, rule: .unwrap, options: options)
        let formatter = Formatter(tokenize(input), options: options)
        FormatRule.unwrap.apply(with: formatter)
        XCTAssertEqual(sourceCode(for: formatter.tokens), output)
    }

    func testUnwrapArrayLiteralInClosure() {
        let input = """
        let result = values.map { value in
            [
                value,
                value + 1,
            ]
        }
        """
        let output = """
        let result = values.map { value in
            [value, value + 1]
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 80))
    }

    func testPreserveArrayExceedingMaxWidth() {
        let input = """
        let values = [
            firstValue,
            secondValue,
        ]
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 30))
    }

    func testUnwrapArrayAtExactMaximumWidth() {
        let input = """
        let x = [
            1,
            2,
        ]
        """
        let output = """
        let x = [1, 2]
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 14, listWrapThreshold: 14))
    }

    func testPreserveArrayExceedingListWrapThreshold() {
        let input = """
        let values = [
            1,
            2,
            3,
        ]
        """
        let options = FormatOptions(wrapCollections: .disabled, maxWidth: 100, listWrapThreshold: 20)
        testFormatting(for: input, rule: .unwrap, options: options)
    }

    func testPreserveSingleArgumentCallExceedingListWrapThreshold() {
        let input = """
        send(
            message: result
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 100, listWrapThreshold: 15))
    }

    func testPreserveSingleParameterDeclarationExceedingListWrapThreshold() {
        let input = """
        func send(
            message: String
        ) {
            print(message)
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 100, listWrapThreshold: 20))
    }

    func testUnwrapAssignmentWithoutListAtZeroListWrapThreshold() {
        let input = """
        let value =
            1234
        """
        let output = """
        let value = 1234
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 100, listWrapThreshold: 0))
    }

    func testUnwrapIsStableWithOtherWrappingRulesAndOptions() throws {
        let input = """
        func configure(
            color: Color,
            count: Int
        ) {
            let values = [
                1,
                2,
                3,
            ]
            let mapping = [
                "first": [
                    1,
                    2,
                ],
                "second": [
                    3,
                    4,
                ],
            ]
            let mapped = values.map { value in
                [
                    value,
                    value + 1,
                ]
            }
            let calculated = [
                count +
                    1,
                count - 1,
            ]
            send(
                message: values
            )
            if count !=
                3
            {
                render(color: color, mapping: mapping, mapped: mapped, calculated: calculated)
            }
        }
        """
        let rules = (FormatRules.default + [
            .unwrap, .wrapFunctionBodies, .wrapPropertyBodies,
            .wrapIfStatementBodies, .wrapIfExpressionBodies, .wrapGuardStatementBodies,
            .wrapLoopBodies, .wrapDoBodies, .wrapCaseBodies, .wrapClosureBodies,
            .wrapMultilineConditionalAssignment,
        ]).sorted()
        let modes: [WrapMode] = [.beforeFirst, .afterFirst, .preserve, .disabled]
        let configurations: [(maxWidth: Int, threshold: Int?, trailingCommas: TrailingCommas,
                              allowPartialWrapping: Bool, allman: Bool, closingParen: ClosingParenPosition)] = [
            (120, nil, .always, true, false, .balanced),
            (40, nil, .never, false, true, .sameLine),
            (120, 30, .collectionsOnly, false, false, .balanced),
            (0, 0, .multiElementLists, true, true, .sameLine),
        ]

        for collectionMode in modes {
            for argumentMode in modes {
                for configuration in configurations {
                    var options = FormatOptions(
                        trailingCommas: configuration.trailingCommas,
                        allmanBraces: configuration.allman,
                        wrapArguments: argumentMode,
                        wrapParameters: argumentMode,
                        wrapCollections: collectionMode,
                        closingParenPosition: configuration.closingParen,
                        maxWidth: configuration.maxWidth,
                        listWrapThreshold: configuration.threshold,
                        allowPartialWrapping: configuration.allowPartialWrapping,
                        swiftVersion: "6.2"
                    )
                    options.enabledRules = Set(rules.map(\.name))
                    let output = try format(input, rules: rules, options: options).output
                    let formatter = Formatter(tokenize(output), options: options)
                    // Formatting can appear stable if one rule always undoes another rule's edits.
                    // Check that unwrap makes no edits during a further pass of all the rules.
                    for rule in rules where !rule.runOnceOnly {
                        let before = formatter.tokens
                        rule.apply(with: formatter)
                        if rule == .unwrap {
                            XCTAssertEqual(sourceCode(for: formatter.tokens), sourceCode(for: before),
                                           "Unwrap made edits with collections: \(collectionMode), arguments: \(argumentMode), configuration: \(configuration)")
                        }
                    }
                    XCTAssertEqual(sourceCode(for: formatter.tokens), output)
                }
            }
        }
    }

    func testUnwrapIsStableWhenPairedWithEachRule() throws {
        let input = """
        let small = [
            1,
            2,
            3,
        ]
        let large = [
            1000,
            2000,
            3000,
        ]
        """
        for rule in FormatRules.all where rule != .unwrap && !rule.isDeprecated {
            let rules = [rule, .unwrap].sorted()
            var options = FormatOptions(wrapCollections: .beforeFirst, maxWidth: 40, listWrapThreshold: 26)
            options.enabledRules = Set(rules.map(\.name))
            let output = try format(input, rules: rules, options: options).output
            let formatter = Formatter(tokenize(output), options: options)
            for rule in rules where !rule.runOnceOnly {
                let before = sourceCode(for: formatter.tokens)
                rule.apply(with: formatter)
                XCTAssertEqual(sourceCode(for: formatter.tokens), before, "\(rule.name) edited the converged result")
            }
        }
    }

    func testPreserveCommentInArray() {
        let input = """
        let values = [
            1, // first
            2,
        ]
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 100))
    }

    func testPreserveWrappedArgumentListThatFitsOnOneLine() {
        let input = """
        let solarSystem = SolarSystem(
            star: sun,
            planets: innerPlanets,
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130, propertyTypes: .inferred, swiftVersion: "6.2"))
    }

    func testPreserveWrappedParameterListThatFitsOnOneLine() {
        let input = """
        func distance(
            from star: Star,
            to planet: Planet,
        ) -> Distance {
            measureDistance(from: star, to: planet)
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130, swiftVersion: "6.2"))
    }

    func testUnwrapSingleArgumentCalls() {
        let input = """
        send(
            message: result
        )
        append(
            [item]
        )
        """
        let output = """
        send(message: result)
        append([item])
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapSimpleViewArgumentInOverlay() {
        let input = """
        view.overlay(
            Text("Hello world")
        )
        """
        let output = """
        view.overlay(Text("Hello world"))
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveUnlabeledChainedViewArgumentInBackground() {
        let input = """
        view
            .background(
                Capsule()
                    .fill(SwiftUICore.LinearGradient.tagBackgroundGradient)
            )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveSingleChainedMethodCallInOverlayArgument() {
        let input = """
        view
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .stroke(Color.borderSubtle, lineWidth: 1)
            )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapLabeledArgumentContainingInlineMethodCall() {
        let input = """
        send(
            message: draft.render()
        )
        """
        let output = """
        send(message: draft.render())
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveExpectationWithWrappedMethodChain() {
        let input = """
        #expect(
            WindowFrameClampProbe.ProbeView.windowScopedClampTriggers
                .contains(NSWindow.didChangeScreenNotification)
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapExpectationWithInlineMethodCallInComparison() {
        let input = """
        #expect(
            WorktreeScanner.mergeScanRefreshTriggers(.settingsToggleIncludeParked, nil) == .settingsToggleIncludeParked
        )
        """
        let output = """
        #expect(WorktreeScanner.mergeScanRefreshTriggers(.settingsToggleIncludeParked, nil) == .settingsToggleIncludeParked)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveNestedCallWithSingleChainedArgument() {
        let input = """
        let result =
            wrap(send(
                draft
                    .render()
            ))
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapChainedArgumentInMultiArgumentCall() {
        let input = """
        send(
            message: draft
                .render(),
            urgent: true
        )
        """
        let output = """
        send(
            message: draft.render(),
            urgent: true
        )
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapBeforeInsertingBlankLinesAroundMultilineStatements() {
        let input = """
        foo(
            bar
        )
        baaz(
            quux
        )
        """
        let output = """
        foo(bar)
        baaz(quux)
        """
        testFormatting(for: input, [output], rules: [.blankLinesAroundMultilineStatements, .unwrap])
    }

    func testUnwrapIndividualArgumentsInMultiArgumentCall() {
        let input = """
        report(
            identifier: E2ETestIdentifiers.QuickPayCreditsSection.sectionView
                .accessibilityIdentifierString,
            description:
                message
        )
        """
        let output = """
        report(
            identifier: E2ETestIdentifiers.QuickPayCreditsSection.sectionView.accessibilityIdentifierString,
            description: message
        )
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveNestedCallsWithChainedArgumentInMultilineArgumentList() {
        let input = """
        configure(
            style: .default
                .set.transitionLayout(
                    .always(
                        .default
                            .set.defaultAnimation(.DLSCurrent.standardSpring)
                    )
                )
                .set.interactiveDismissalStyle(.pullDown),
            animated: true
        )
        """
        let allRulesOutput = """
        configure(
            style: .default
                .set
                .transitionLayout(
                    .always(
                        .default
                            .set
                            .defaultAnimation(.DLSCurrent.standardSpring)
                    )
                )
                .set
                .interactiveDismissalStyle(.pullDown),
            animated: true
        )
        """
        testFormatting(for: input, [input, allRulesOutput], rules: [.unwrap], options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapSimpleNestedCallWithinMultilineArgumentList() {
        let input = """
        configure(
            style: Layout(
                .always(
                    .standard
                )
            ),
            animated: true
        )
        """
        let output = """
        configure(
            style: Layout(.always(.standard)),
            animated: true
        )
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapNestedImplicitInitializersInArgument() {
        let input = """
        update(
            listing: listing,
            qualityHostStandardsResult: .value(
                .init(
                    stateDetail: .init(
                        state: .removed
                    )
                )
            )
        )
        """
        let output = """
        update(
            listing: listing,
            qualityHostStandardsResult: .value(.init(stateDetail: .init(state: .removed)))
        )
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapQualifiedParameterTypeWhenSignatureExceedsMaximumWidth() {
        let input = """
        public func getHostRecommendedActionsTransitionData(
            direction: AnimatedTransition
                .Direction
        ) -> HostRecommendedActionsTransitionData {
            makeTransitionData(direction: direction)
        }
        """
        let output = """
        public func getHostRecommendedActionsTransitionData(
            direction: AnimatedTransition.Direction
        ) -> HostRecommendedActionsTransitionData {
            makeTransitionData(direction: direction)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveWrappedTernaryInFunctionArgument() {
        let input = """
        configure(
            icon: button.isSelected
                ? Icons.DLSCurrent.icSystemAudioMicMute32
                : Icons.DLSCurrent.icSystemAudioMic32,
            title:
                title
        )
        """
        let output = """
        configure(
            icon: button.isSelected
                ? Icons.DLSCurrent.icSystemAudioMicMute32
                : Icons.DLSCurrent.icSystemAudioMic32,
            title: title
        )
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapCallWithPropertyChainWhenItFits() {
        let input = """
        @ObservationIgnored private var contentSizeChangeAnimation: any DLSFrameAnimation = SpringAnimation(
            .DLSCurrent
                .slowSpring
        )
        """
        let output = """
        @ObservationIgnored private var contentSizeChangeAnimation: any DLSFrameAnimation = SpringAnimation(.DLSCurrent.slowSpring)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveArgumentWithOneMethodCallWhenEntireCallIsTooLong() {
        let input = """
        let final = try XCTUnwrap(
            layout
                .finalLayoutAttributesForDisappearingItem(at: indicatorIndexPath) as? MessageThreadLayoutAttributes
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapDefaultValueWhenSignatureIsTooLong() {
        let input = """
        func navigateBackToSearchResultsScreen<Screen: ScreenObject>(
            as _: Screen.Type = ExperiencesSearchResultsScreen
                .self
        ) throws -> Screen {
            try navigateBack()
        }
        """
        let output = """
        func navigateBackToSearchResultsScreen<Screen: ScreenObject>(
            as _: Screen.Type = ExperiencesSearchResultsScreen.self
        ) throws -> Screen {
            try navigateBack()
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 80))
    }

    func testUnwrapArrayWhilePreservingOtherMultilineListsAndMemberChains() {
        let input = """
        send(
            first,
            second
        )
        send([
            first,
            second,
        ])
        let values = [
            first +
                second,
            third,
        ]
        send(
            source
                .load()
                .save()
        )
        """
        let output = """
        send(
            first,
            second
        )
        send([first, second])
        let values = [first + second, third]
        send(
            source
                .load()
                .save()
        )
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveAssignmentValueWithTwoWrappedMemberAccesses() {
        let input = """
        let result =
            ListingPropertyRoomPhotoReorderScreen_Definition(dependencyProvider: ())
                .accessibilityTestRunner
                .run(on: .all)
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 160))
    }

    func testPreserveTwoWrappedPropertyAccesses() {
        let input = """
        consume(
            source
                .configuration
                .path
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapQualifiedTypeWithTwoWrappedComponents() {
        let input = """
        let result: Module
            .Namespace
            .Record
        """
        let output = """
        let result: Module.Namespace.Record
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveClosureLineBreaks() {
        let input = """
        consume(
            callback: {
                send(
                    item
                )
                return first +
                    second
            }
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveOperatorsInMultilineAssignmentValue() {
        let input = """
        let result =
            first ==
            second
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveWrappedRightOperandWhenLeftOperandIsMultiline() {
        let input = """
        #assert(
            try normalizedWishlistSummary(
                wishlistDetailScreen
                    .datesGuestsFilterSummaryLabel(guestCount: selectedAdults + selectedChildren)
            ) ==
                normalizedWishlistSummary(persistedWishlistSummary),
            "Reopened wishlist should preserve the saved date range and guest count without pets"
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 100))
    }

    func testUnwrapHonorsMaximumWidth() {
        let input = """
        send(
            message: longIdentifier
        )
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 25))
    }

    func testPreserveMultilineRightOperand() {
        let input = """
        let total = base +
            adjustment
            .value
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveLineBreakInsideOperandInFunctionArgument() {
        let input = """
        consume(
            rect.height - scrollView.contentSize
                .height
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveWrappedOperatorsInCondition() {
        let input = """
        if (
            wishlistItem.wishlistItemID != nil &&
                existingWishlistItem.wishlistItemID == wishlistItem.wishlistItemID
        ) || needsRefresh {
            refresh()
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapSingleIfCondition() {
        let input = #"""
        if transform !=
            identityTextureTransform
        {
            options += "-o \(transform[4]) \(transform[5]) -s \(transform[0]) \(transform[3]) "
        }
        """#
        let output = #"""
        if transform != identityTextureTransform {
            options += "-o \(transform[4]) \(transform[5]) -s \(transform[0]) \(transform[3]) "
        }
        """#
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 120))
    }

    func testUnwrapSingleIfConditionWithAllmanBrace() {
        let input = """
        if transform !=
            identityTextureTransform
        {
            refresh()
        }
        """
        let output = """
        if transform != identityTextureTransform
        {
            refresh()
        }
        """
        let options = FormatOptions(allmanBraces: true, maxWidth: 80)
        testFormatting(for: input, output, rule: .unwrap, options: options)
    }

    func testUnwrapSingleGuardCondition() {
        let input = """
        guard transform !=
            identityTextureTransform
        else {
            return
        }
        """
        let output = """
        guard transform != identityTextureTransform else {
            return
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 80))
    }

    func testUnwrapSingleWhileCondition() {
        let input = """
        while count <
            maximum
        {
            count += 1
        }
        """
        let output = """
        while count < maximum {
            count += 1
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 80))
    }

    func testPreserveSingleConditionExceedingMaximumWidth() {
        let input = """
        if transform !=
            identityTextureTransform
        {
            refresh()
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 30))
    }

    func testPreserveWrappedConditionList() {
        let input = """
        if isValid,
           transform != identityTextureTransform
        {
            refresh()
        }
        """
        let options = FormatOptions(wrapConditions: .afterFirst, maxWidth: 100)
        testFormatting(for: input, rule: .unwrap, options: options)
    }

    func testPreserveWrappedOperatorInConditionArgument() {
        let input = """
        if isValid(
            first +
                second
        ) {
            refresh()
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 100))
    }

    func testUnwrapAssignmentToSingleLineOperatorExpression() {
        let input = """
        let total =
            first + second
        """
        let output = """
        let total = first + second
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapAssignmentTargetAndValue() {
        let input = """
        insightCopy
            .bodyText =
            "You have popular dates blocked on your calendar"
        """
        let output = """
        insightCopy.bodyText = "You have popular dates blocked on your calendar"
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapAssignmentTargetWithInlineValue() {
        let input = """
        insightCopy
            .bodyText = message
        """
        let output = """
        insightCopy.bodyText = message
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveParenthesizedAssignmentTargetAfterCall() {
        let input = """
        override func copy(with zone: NSZone? = nil) -> Any {
            let copy = super.copy(with: zone)
            (copy as? MessageThreadLayoutAttributes)?.isContentHidden = isContentHidden
            return copy
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 160))
    }

    func testPreserveParenthesizedAssignmentTargetAfterCompilationCondition() {
        let input = """
        func configureAnimator() {
            #if DEBUG || ALPHA
            (animator as? DebuggableInteractiveAnimator)?.scrubsLinearly = false
            #endif
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(ifdefIndent: .noIndent, maxWidth: 130))
    }

    func testPreserveTupleAssignmentAfterTypedDeclaration() {
        let input = """
        func drain() {
            let continueRunLoop: Bool
            let pendingOperations: [() -> Void]
            (continueRunLoop, pendingOperations) = state.withLockUnchecked { state in
                (state.isRunning, state.pendingOperations)
            }
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 150))
    }

    func testUnwrapAssignmentTargetWhenEntireAssignmentExceedsMaximumWidth() {
        let input = """
        insightCopy
            .bodyText =
            "You have popular dates blocked on your calendar"
        """
        let output = """
        insightCopy.bodyText =
            "You have popular dates blocked on your calendar"
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 65))
    }

    func testUnwrapAssignmentTargetBeforeMultilineArray() {
        let input = """
        material
            .properties["opacity"] =
            [
                (material.properties["opacity"]?.first ?? 1) *
                    (material.properties["opacityTextureFactor"]?.first ?? 1),
            ]
        """
        let output = """
        material.properties["opacity"] = [
            (material.properties["opacity"]?.first ?? 1) *
                (material.properties["opacityTextureFactor"]?.first ?? 1),
        ]
        """
        let options = FormatOptions(wrapArguments: .beforeFirst, wrapCollections: .beforeFirst, maxWidth: 96)
        testFormatting(for: input, [output], rules: [.unwrap, .indent], options: options)
    }

    func testPreserveMultilineArrayWhenOpeningBracketExceedsMaximumWidth() {
        let input = """
        some.longMember =
            [
                first,
                second,
            ]
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 17))
    }

    func testUnwrapAssignmentBeforeMultilineCall() {
        let input = """
        result =
            calculate(
                first: value,
                second: other
            )
        """
        let output = """
        result = calculate(
            first: value,
            second: other
        )
        """
        testFormatting(for: input, [output], rules: [.unwrap, .indent], options: FormatOptions(maxWidth: 40))
    }

    func testUnwrapSelfQualifiedAssignmentTargetWithLongValue() {
        let input = """
        init(trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints: Bool) {
            self
                .trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints =
                trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints
        }
        """
        let output = """
        init(trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints: Bool) {
            self.trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints =
                trailingAccessoryViewShouldAffectAdditionalSubtitleViewConstraints
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapAssignmentTargetBeforeCallWithWrappedMethodChain() {
        let input = """
        extension IconLinkActionRowStyle: DLSLegacy16Style {
            public static var plusberry: IconLinkActionRowStyle {
                let style = dlsLegacy16
                style
                    .linkStyle = .basic(
                        font: Fonts.DLSCurrent.cereal(ofSize: .body_14_18, weight: .book).with(color: Colors.DLSCurrent.textPrimary)
                            .with(underlineStyle: .single)
                            .with(lineBreakMode: .byTruncatingTail)
                    )
                return style
            }
        }
        """
        let output = """
        extension IconLinkActionRowStyle: DLSLegacy16Style {
            public static var plusberry: IconLinkActionRowStyle {
                let style = dlsLegacy16
                style.linkStyle = .basic(
                    font: Fonts.DLSCurrent.cereal(ofSize: .body_14_18, weight: .book).with(color: Colors.DLSCurrent.textPrimary)
                        .with(underlineStyle: .single)
                        .with(lineBreakMode: .byTruncatingTail)
                )
                return style
            }
        }
        """
        let allRulesOutput = """
        extension IconLinkActionRowStyle: DLSLegacy16Style {
            public static var plusberry: IconLinkActionRowStyle {
                let style = dlsLegacy16
                style.linkStyle = .basic(
                    font: Fonts.DLSCurrent.cereal(ofSize: .body_14_18, weight: .book)
                        .with(color: Colors.DLSCurrent.textPrimary)
                        .with(underlineStyle: .single)
                        .with(lineBreakMode: .byTruncatingTail)
                )
                return style
            }
        }
        """
        testFormatting(for: input, [output, allRulesOutput], rules: [.unwrap, .indent], options: FormatOptions(maxWidth: 130))
    }

    func testJoinAssignmentOperatorToClosurePropertyDeclaration() {
        let input = """
        private lazy var imageViewConstraints: (Constrainable, Constrainable) -> [NSLayoutConstraint]
            = { [style] parent, imageView in
                [
                    imageView.topAnchor.constraint(equalTo: parent.topAnchor),
                    imageView.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
                    imageView.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
                    imageView.trailingAnchor.constraint(equalTo: parent.leadingAnchor, constant: style.imageSize.width),
                ]
            }
        """
        let output = """
        private lazy var imageViewConstraints: (Constrainable, Constrainable) -> [NSLayoutConstraint] = { [style] parent, imageView in
            [
                imageView.topAnchor.constraint(equalTo: parent.topAnchor),
                imageView.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
                imageView.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: parent.leadingAnchor, constant: style.imageSize.width),
            ]
        }
        """
        testFormatting(for: input, [output], rules: [.unwrap, .indent], options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapOptionalBindingInIfExpression() {
        let input = """
        extension SharedElementTransitionAnimation {
            func transitionFrame() -> CGRect {
                let keyframeInTransitionContainer: CGRect =
                    if
                        let transitionContainerAnimation =
                            self as? SharedElementTransitionContainerAnimation
                    {
                        transitionContainerAnimation.keyframeInTransitionContainer
                    } else {
                        .zero
                    }
                return convert(keyframeInTransitionContainer)
            }
        }
        """
        let output = """
        extension SharedElementTransitionAnimation {
            func transitionFrame() -> CGRect {
                let keyframeInTransitionContainer: CGRect =
                    if
                        let transitionContainerAnimation = self as? SharedElementTransitionContainerAnimation
                    {
                        transitionContainerAnimation.keyframeInTransitionContainer
                    } else {
                        .zero
                    }
                return convert(keyframeInTransitionContainer)
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130, swiftVersion: "5.9"))
    }

    func testPreserveMultilineStringConcatenation() {
        let input = #"""
        func emailPattern() -> String {
            return "(?i)\\b" +
                NSRegularExpression.escapedPattern(for: String(localFirstCharacter)) +
                "[^@\\s]*" +
                NSRegularExpression.escapedPattern(for: String(localLastCharacter)) +
                "@" +
                NSRegularExpression.escapedPattern(for: String(domainFirstCharacter)) +
                "[^.@\\s]*" +
                NSRegularExpression.escapedPattern(for: String(domainLastCharacter)) +
                "\\." +
                NSRegularExpression.escapedPattern(for: String(topLevelDomain)) +
                "\\b"
        }
        """#
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveInfixChainWithOnlyOneBreak() {
        let input = """
        let sum = first +
            second + third
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapProtocolRequirementWithTypedThrows() {
        let input = """
        protocol Loader {
            func load(
            ) async throws(
                LoadError
            ) -> Data
        }
        """
        let output = """
        protocol Loader {
            func load() async throws(LoadError) -> Data
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(swiftVersion: "6.0"))
    }

    func testUnwrapFailableInitializer() {
        let input = """
        struct Record {
            init?(
                id: Int
            ) {
                guard id > 0 else { return nil }

                register(id)
            }
        }
        """
        let output = """
        struct Record {
            init?(id: Int) {
                guard id > 0 else { return nil }

                register(id)
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapSubscriptDeclarationAndUse() {
        let input = """
        struct Store {
            subscript(
                key: Key
            ) -> Value {
                storage[
                    key
                ]
            }
        }
        """
        let output = """
        struct Store {
            subscript(key: Key) -> Value {
                storage[key]
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapFunctionTypeWithOneParameter() {
        let input = """
        typealias Transformer = (
            Input
        ) ->
            Output
        """
        let output = """
        typealias Transformer = (Input) -> Output
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapExistentialCompositionType() {
        let input = """
        var model:
            any Observable &
            Sendable
        """
        let output = """
        var model: any Observable & Sendable
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapOptionalCastType() {
        let input = """
        let result = object as?
            Module
                .Model
        """
        let output = """
        let result = object as? Module.Model
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapMacroCallWithOptionalCastArgument() {
        let input = """
        try #require(
            subject.viewControllers.first
                as? UniHostingViewController<CategoryUserConsentIntroScreen>
        )
        """
        let output = """
        try #require(subject.viewControllers.first as? UniHostingViewController<CategoryUserConsentIntroScreen>)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveLowercaseTypeName() {
        let input = """
        let item:
            lowercase
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapTypesAtFileBoundaries() {
        let input = """
        Registry<
            Entry
        >.self
        typealias Entry =
            Item
        """
        let output = """
        Registry<Entry>.self
        typealias Entry = Item
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapImplicitMemberDefaultValue() {
        let input = """
        protocol Loader {
            func load(mode: Mode) -> Data
        }

        func load(
            _ loader: some Loader,
            mode: Mode =
                .automatic
        ) -> Data {
            loader.load(mode: mode)
        }
        """
        let output = """
        protocol Loader {
            func load(mode: Mode) -> Data
        }

        func load(
            _ loader: some Loader,
            mode: Mode = .automatic
        ) -> Data {
            loader.load(mode: mode)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapOptionalFunctionCall() {
        let input = """
        callback?(
            value
        )
        """
        let output = """
        callback?(value)
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapGenericCallWithUnlabeledArgument() {
        let input = """
        Box<Item>(
            item
        )
        """
        let output = """
        Box<Item>(item)
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveSingleOptionalChainCallInArgument() {
        let input = """
        add(
            source?
                .load()
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveOptionalChainWithInlineAndWrappedCalls() {
        let input = """
        consume(
            source?.load()
                .save()
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapCallBeforeTrailingClosure() {
        let input = """
        view.onChange(
            of: isOn
        ) { _, newValue in
            service.update(isEnabled: newValue)
        }
        """
        let output = """
        view.onChange(of: isOn) { _, newValue in
            service.update(isEnabled: newValue)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapCallBeforeMultipleTrailingClosures() {
        let input = """
        observe(
            value:
                current
        ) {
            refresh(
                value: current
            )
        } onError: { error in
            report(
                error: error
            )
        }
        """
        let output = """
        observe(value: current) {
            refresh(
                value: current
            )
        } onError: { error in
            report(
                error: error
            )
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapStandaloneDictionary() {
        let input = """
        let values = [
            key:
                value,
        ]
        """
        let output = """
        let values = [key: value]
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapReturnedArray() {
        let input = #"""
        func makeMembers() -> [DeclSyntax] {
            if types.isEmpty {
                return [
                    "\(raw: visibilityString)init() {}"
                ]
            }

            return members
        }
        """#
        let output = #"""
        func makeMembers() -> [DeclSyntax] {
            if types.isEmpty {
                return ["\(raw: visibilityString)init() {}"]
            }

            return members
        }
        """#
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, maxWidth: 130))
    }

    func testUnwrapArrayStoredInProperty() {
        let input = """
        struct EventKeyFoundationMacroPlugin: CompilerPlugin {
            let providingMacros: [Macro.Type] = [
                EventKeyMacro.self
            ]
        }
        """
        let output = """
        struct EventKeyFoundationMacroPlugin: CompilerPlugin {
            let providingMacros: [Macro.Type] = [EventKeyMacro.self]
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, maxWidth: 130))
    }

    func testUnwrapArrayTypeInInitializer() {
        let input = """
        struct Referral {
            private var resolvers = [
                Potential<CohostReferralAcceptance, CohostReferralAcceptanceError>.Resolver
            ]()

            mutating func reset() {
                resolvers.removeAll()
            }
        }
        """
        let output = """
        struct Referral {
            private var resolvers = [Potential<CohostReferralAcceptance, CohostReferralAcceptanceError>.Resolver]()

            mutating func reset() {
                resolvers.removeAll()
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapDictionaryBeforeTrailingClosure() {
        let input = """
        override func invokeTest() {
            withMacroTesting(macros: [
                "ComponentAnimationDefinition": ComponentAnimationDefinitionMacro.self
            ]) {
                super.invokeTest()
            }
        }
        """
        let output = """
        override func invokeTest() {
            withMacroTesting(macros: ["ComponentAnimationDefinition": ComponentAnimationDefinitionMacro.self]) {
                super.invokeTest()
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, maxWidth: 130))
    }

    func testUnwrapDictionaryInMultiArgumentCall() {
        let input = """
        assertMacroExpansion(
            source,
            macroSpecs: [
                "ScreenAnimationDefinition": MacroSpec(type: ScreenAnimationDefinitionMacro.self, conformances: []),
            ]
        )
        """
        let output = """
        assertMacroExpansion(
            source,
            macroSpecs: ["ScreenAnimationDefinition": MacroSpec(type: ScreenAnimationDefinitionMacro.self, conformances: [])]
        )
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapArrayWhenEntireCallFits() {
        let input = """
        handleEventsWithAdditionalContext(
            events: [
                eventWithLongName
            ]
        )
        """
        let output = """
        handleEventsWithAdditionalContext(events: [eventWithLongName])
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, maxWidth: 130))
    }

    func testUnwrapSubscriptInMultiArgumentCall() {
        let input = """
        handleEvent(
            event: events[
                key
            ],
            source: source
        )
        """
        let output = """
        handleEvent(
            event: events[key],
            source: source
        )
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapDefaultArrayWhenEntireDeclarationFits() {
        let input = """
        func configure(
            items: [String] = [
                "default item"
            ]
        ) {
            store(items)
        }
        """
        let output = """
        func configure(items: [String] = ["default item"]) {
            store(items)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never, maxWidth: 60))
    }

    func testUnwrapDefaultArrayWhenWhereClausePreventsUnwrappingDeclaration() {
        let input = """
        func configure<T: Collection>(
            items: [T.Element] = [
                .defaultValue,
            ]
        )
            where T.Element: DefaultValueProviding
        {
            store(items)
        }
        """
        let output = """
        func configure<T: Collection>(
            items: [T.Element] = [.defaultValue]
        )
            where T.Element: DefaultValueProviding
        {
            store(items)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(wrapWhereClause: .ifMultiline, maxWidth: 85))
    }

    func testPreserveParenthesizedExpressionWithOptionalChaining() {
        let input = """
        private func getStripeApiError(from error: NSError) -> [String: Any?]? {
            (
                (error.userInfo["NSUnderlyingError"] as? NSError)?
                    .userInfo["NSUnderlyingError"] as? NSError
            )?
                .userInfo
        }
        """
        testFormatting(for: input, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testPreserveParenthesizedExpressionInCall() {
        let input = """
        let result = consume(
            value: (
                value as? Value
            )?.property
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapNestedCallWithinParenthesizedExpression() {
        let input = """
        let result = (
            build(
                value: value
            ) as? Value
        )?.property
        """
        let output = """
        let result = (
            build(value: value) as? Value
        )?.property
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveUnlabeledTupleArgument() {
        let input = """
        consume(
            (
                first,
                second
            )
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testPreserveOperatorBreakAfterLineComment() {
        let input = """
        let total = first + // Include the adjustment.
            second
        """
        testFormatting(for: input, rule: .unwrap)
    }

    func testUnwrapAtExactMaximumWidth() {
        let input = """
        send(
            message: result
        )
        """
        let output = """
        send(message: result)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 21))
    }

    func testUnwrapForcedInitializerOnRightHandSideOfAssignment() {
        let input = """
        let image =
            URL(
                string: .cabin
            )!
        """
        let output = """
        let image = URL(string: .cabin)!
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(propertyTypes: .inferred))
    }

    func testUnwrapMacroOnRightHandSideOfAssignment() {
        let input = """
        redirectURL =
            #URL(
                "https://example.com/redirect"
            )
        """
        let output = """
        redirectURL = #URL("https://example.com/redirect")
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapAssignmentValueAfterMultilineTupleArrayType() {
        let input = """
        let invocations: [(
            ApplicationServiceDelegate,
            Range<ContinuousClock.Instant>?,
        )] =
            mockLifecycleService.mocks.application().invocations
        """
        let output = """
        let invocations: [(
            ApplicationServiceDelegate,
            Range<ContinuousClock.Instant>?,
        )] = mockLifecycleService.mocks.application().invocations
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(swiftVersion: "6.2"))
    }

    func testUnwrapAssignmentBeforeInlineTernary() {
        let input = """
        let percentage: CGFloat =
            progress.total == 0 ? 0 : (CGFloat(progress.value) / CGFloat(progress.total) * 100).rounded()
        """
        let output = """
        let percentage: CGFloat = progress.total == 0 ? 0 : (CGFloat(progress.value) / CGFloat(progress.total) * 100).rounded()
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapOptionalBindingInGuard() {
        let input = """
        func isInteractive(_ controller: ViewController) -> Bool {
            guard
                let hosting =
                controller as? TransitionHosting
            else {
                return false
            }

            return hosting.isInteractive
        }
        """
        let output = """
        func isInteractive(_ controller: ViewController) -> Bool {
            guard
                let hosting = controller as? TransitionHosting
            else {
                return false
            }

            return hosting.isInteractive
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapQualifiedGenericArgumentBeforeStaticMember() {
        let input = """
        var data = RequestState<
            LastMinuteCancellationGetCashRefundQuery
                .Data
        >.initial
        """
        let output = """
        var data = RequestState<LastMinuteCancellationGetCashRefundQuery.Data>.initial
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapNestedGenericTypeBeforeConstructorCall() {
        let input = """
        let subject = GenericViewController<
            ModifiedContent<TestScreen, EmptyModifier>
        >()
        """
        let output = """
        let subject = GenericViewController<ModifiedContent<TestScreen, EmptyModifier>>()
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(propertyTypes: .inferred))
    }

    func testUnwrapOptionalGenericArgumentInComputedPropertyType() {
        let input = """
        extension EpoxyModelProperty {
            fileprivate static var adaptiveInset: EpoxyModelProperty<
                AdaptiveEdgeInsets?
            > {
                .init(inset: .zero)
            }
        }
        """
        let output = """
        extension EpoxyModelProperty {
            fileprivate static var adaptiveInset: EpoxyModelProperty<AdaptiveEdgeInsets?> {
                .init(inset: .zero)
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapGenericPropertyTypeBeforeAssignment() {
        let input = """
        private lazy var requestHandler: ParameterizedRequestHandler<
            UpdateHostCalendarPromotionsMutation
        > =
            store.updatePromotionMutationState
                .parameterizedRequestHandler { [self] mutation in
                    send(mutation)
                }
        """
        let output = """
        private lazy var requestHandler: ParameterizedRequestHandler<UpdateHostCalendarPromotionsMutation> =
            store.updatePromotionMutationState
                .parameterizedRequestHandler { [self] mutation in
                    send(mutation)
                }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapFunctionTypeInsideOptionalParentheses() {
        let input = """
        var buildStore: (
            (Model, Configuration, Int?)
                -> Flow<Int?>
        )?
        """
        let output = """
        var buildStore: (
            (Model, Configuration, Int?) -> Flow<Int?>
        )?
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 55))
    }

    func testUnwrapQualifiedConformanceAndOpeningBrace() {
        let input = """
        final class StubDependencies: BannerBuilderScopeBlueprint
            .Scope
        {
            let id: Int
        }
        """
        let output = """
        final class StubDependencies: BannerBuilderScopeBlueprint.Scope {
            let id: Int
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapGenericConformanceAfterAttribute() {
        let input = """
        @Injectable
        public protocol ListingTasksBuilder: DestinationBuilder<
            ListingTasksRoute
        > { }
        """
        let output = """
        @Injectable
        public protocol ListingTasksBuilder: DestinationBuilder<ListingTasksRoute> { }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(emptyBracesSpacing: .spaced))
    }

    func testUnwrapSingleEqualityRequirementInExtension() {
        let input = """
        extension KeyedPluginExecutingRegistry
            where
            Lookup == MainActorPluginLookup<Key, Executor>
        {
            func register() {
                setup()
            }
        }
        """
        let output = """
        extension KeyedPluginExecutingRegistry where Lookup == MainActorPluginLookup<Key, Executor> {
            func register() {
                setup()
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapGenericRequiredInitializerWithWhereClause() {
        let input = """
        class CalendarController {
            required init<Store: ObservableStateStoreProtocol>(store: Store) where
                Store.State == CalendarContent
            {
                renderer = .init(store: store)
            }
        }
        """
        let output = """
        class CalendarController {
            required init<Store: ObservableStateStoreProtocol>(store: Store) where Store.State == CalendarContent {
                renderer = .init(store: store)
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapGenericSubscriptWithWhereClause() {
        let input = """
        extension KeyedHandler {
            public subscript<Key, SubAction>(key: Key) -> Handler<SubAction> where
                Action == KeyedAction<Key, SubAction>
            {
                handler(for: { .init(key: key, action: $0) })
            }
        }
        """
        let output = """
        extension KeyedHandler {
            public subscript<Key, SubAction>(key: Key) -> Handler<SubAction> where Action == KeyedAction<Key, SubAction> {
                handler(for: { .init(key: key, action: $0) })
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapDynamicMemberSubscriptDeclaration() {
        let input = """
        @dynamicMemberLookup
        public struct Bindings<Value> {
            public subscript<Subject>(
                dynamicMember keyPath: WritableKeyPath<Value, Subject>
            ) -> Binding<Subject> {
                get { binding(for: keyPath) }
                set { store(newValue, for: keyPath) }
            }
        }
        """
        let output = """
        @dynamicMemberLookup
        public struct Bindings<Value> {
            public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
                get { binding(for: keyPath) }
                set { store(newValue, for: keyPath) }
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapBacktickedAsyncThrowingTestSignature() {
        let input = """
        @Test(arguments: [true, false])
        func `fetch forwards whether unified search asked for the suggestions`(
            unifiedSearch: Bool
        )
            async throws
        {
            try await fetch(unifiedSearch: unifiedSearch)
        }
        """
        let output = """
        @Test(arguments: [true, false])
        func `fetch forwards whether unified search asked for the suggestions`(unifiedSearch: Bool) async throws {
            try await fetch(unifiedSearch: unifiedSearch)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapProtocolRequirementWithEscapingFunctionParameter() {
        let input = """
        protocol SettingsProviding {
            func getSettings(
                callback: @escaping (Result<Settings?, SettingsError>) -> Void
            )
        }
        """
        let output = """
        protocol SettingsProviding {
            func getSettings(callback: @escaping (Result<Settings?, SettingsError>) -> Void)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapFunctionReturningNamedTuple() {
        let input = """
        private func initialAnimatedIcon(
            for messageType: MessageType?
        ) -> (url: URL, primaryRange: CGRect)? {
            icon(for: messageType)
        }
        """
        let output = """
        private func initialAnimatedIcon(for messageType: MessageType?) -> (url: URL, primaryRange: CGRect)? {
            icon(for: messageType)
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapDefaultValueAfterGenericTypeWithInlineArguments() {
        let input = """
        init(
            trips: [TripPrivacyChipView.Trip] = .mock,
            tripsRequest: CachedPagedRequestState<[TripPrivacyQuery.Trip.Edge.Node], TripPrivacyQuery.PageInfo> =
                .initial,
            alertType: PassportOnboardingAlertType? = nil
        ) {
            update(trips: trips, request: tripsRequest, alert: alertType)
        }
        """
        let output = """
        init(
            trips: [TripPrivacyChipView.Trip] = .mock,
            tripsRequest: CachedPagedRequestState<[TripPrivacyQuery.Trip.Edge.Node], TripPrivacyQuery.PageInfo> = .initial,
            alertType: PassportOnboardingAlertType? = nil
        ) {
            update(trips: trips, request: tripsRequest, alert: alertType)
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapCallBeforeWrappedNilCoalescingOperator() {
        let input = #"""
        func resourceURL(country: String) -> URL {
            makeURL(
                string: "https://example.com/resources?country=\(country)"
            ) ??
                fallbackURL
        }
        """#
        let output = #"""
        func resourceURL(country: String) -> URL {
            makeURL(string: "https://example.com/resources?country=\(country)") ??
                fallbackURL
        }
        """#
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapNestedCallInInlineExpectationComparison() {
        let input = """
        #expect(dependencies.fakeKeyValueStore.bool(
            forKey: preferenceKey
        ) == isOn)
        """
        let output = """
        #expect(dependencies.fakeKeyValueStore.bool(forKey: preferenceKey) == isOn)
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapConstructorArgumentsWhilePreservingFollowingMemberChain() {
        let input = """
        let result = ScreenDefinition(
            dependencyProvider: DependencyProviderMockScope()
        )
        .accessibilityTestRunner
        .run(on: .all)
        """
        let output = """
        let result = ScreenDefinition(dependencyProvider: DependencyProviderMockScope())
            .accessibilityTestRunner
            .run(on: .all)
        """
        testFormatting(for: input, [output], rules: [.unwrap, .indent])
    }

    func testUnwrapRawStringPropertyAccessInCall() {
        let input = ##"""
        let payload = Data(
            #"{"kind":"example","id":"A"}"#
                .utf8
        )
        """##
        let output = ##"""
        let payload = Data(#"{"kind":"example","id":"A"}"#.utf8)
        """##
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(propertyTypes: .inferred))
    }

    func testUnwrapGenericDictionaryInitializerBeforeTrailingClosure() {
        let input = """
        let indexed = declarations.reduce(
            into: [QualifiedName: DeclarationWithMetadata<ScannedTypeDeclaration>]()
        ) { dictionary, declaration in
            dictionary[declaration.name] = declaration
        }
        """
        let output = """
        let indexed = declarations.reduce(into: [QualifiedName: DeclarationWithMetadata<ScannedTypeDeclaration>]()) { dictionary, declaration in
            dictionary[declaration.name] = declaration
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 150))
    }

    func testUnwrapTypeCheckInsideMacroCall() {
        let input = """
        #expect(
            categoryNavigationController.viewControllers.first
                is UniHostingViewController<CategoryUserConsentIntroScreen>
        )
        """
        let output = """
        #expect(categoryNavigationController.viewControllers.first is UniHostingViewController<CategoryUserConsentIntroScreen>)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapFunctionTypeCastInsideMacroCall() {
        let input = """
        try #require(
            dependencies.router.handleOutcome
                as? (ListingUnlinkRoomRoute.Outcome) -> Void
        )
        """
        let output = """
        try #require(dependencies.router.handleOutcome as? (ListingUnlinkRoomRoute.Outcome) -> Void)
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapAssignmentSubscriptWithInterpolatedKey() {
        let input = #"""
        environment[
            "SIMCTL_CHILD_\(PreviewHost.environmentKey)"
        ] = "1"
        """#
        let output = #"""
        environment["SIMCTL_CHILD_\(PreviewHost.environmentKey)"] = "1"
        """#
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapSubscriptWithInlineRangeExpression() {
        let input = """
        let lookahead = labels[
            labels.index(after: startIndex) ..< min(startIndex + 1 + lookaheadCount, labels.count)
        ]
        """
        let output = """
        let lookahead = labels[labels.index(after: startIndex) ..< min(startIndex + 1 + lookaheadCount, labels.count)]
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapSubscriptBeforeNilCoalescingOperator() {
        let input = """
        let values = materializedMetasByWorktree[
            worktreeKey(repoIndex: repoIndex, worktreeIndex: worktreeIndex)
        ] ?? []
        """
        let output = """
        let values = materializedMetasByWorktree[worktreeKey(repoIndex: repoIndex, worktreeIndex: worktreeIndex)] ?? []
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 130))
    }

    func testUnwrapDictionaryReceiverFollowingOptionalTryInArgument() {
        let input = """
        log(
            event: name,
            eventData: try? [
                "category": type?.loggingTarget ?? "blank"
            ].toJSONString()
        )
        """
        let output = """
        log(
            event: name,
            eventData: try? ["category": type?.loggingTarget ?? "blank"].toJSONString()
        )
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(trailingCommas: .never))
    }

    func testUnwrapQualifiedConformanceWhenBraceDoesNotFit() {
        let input = """
        private final class MockCheckoutDependencies: DefaultCheckoutBuilderScopeBlueprint
            .Scope
        {
            func register() {
                setup()
            }
        }
        """
        let output = """
        private final class MockCheckoutDependencies: DefaultCheckoutBuilderScopeBlueprint.Scope
        {
            func register() {
                setup()
            }
        }
        """
        testFormatting(for: input, output, rule: .unwrap, options: FormatOptions(maxWidth: 88))
    }

    func testUnwrapQualifiedOptionalReturnTypeAfterMultilineParameters() {
        let input = """
        func makeSubtitle(
            fragments: [MessageFragment]?,
            weight: FontWeight? = nil,
        ) -> LegacyStaysMapCardContent
            .Subtitle?
        {
            render(fragments: fragments, weight: weight)
        }
        """
        let output = """
        func makeSubtitle(
            fragments: [MessageFragment]?,
            weight: FontWeight? = nil,
        ) -> LegacyStaysMapCardContent.Subtitle? {
            render(fragments: fragments, weight: weight)
        }
        """
        testFormatting(for: input, [output], rules: [.unwrap, .braces], options: FormatOptions(swiftVersion: "6.2"))
    }

    func testUnwrapInitializerWithOptionalClosureDefault() {
        let input = """
        init(
            didTapLink: ((BulletRow, ExpandableLabel.Link) -> Void)? = nil
        ) {
            self.didTapLink = didTapLink
        }
        """
        let output = """
        init(didTapLink: ((BulletRow, ExpandableLabel.Link) -> Void)? = nil) {
            self.didTapLink = didTapLink
        }
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapTypealiasValueAfterEquals() {
        let input = """
        typealias LearnMoreViewController =
            UniHostingViewController<LearnMoreScreen>
        """
        let output = """
        typealias LearnMoreViewController = UniHostingViewController<LearnMoreScreen>
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testUnwrapCallBetweenInlineMembers() {
        let input = """
        let screen = makeScreen().handleActions(
            .showAllAmenities
        ).stub
        """
        let output = """
        let screen = makeScreen().handleActions(.showAllAmenities).stub
        """
        testFormatting(for: input, output, rule: .unwrap)
    }

    func testPreserveCommentsAndDisabledLines() {
        let input = """
        send(
            // Send the first message.
            first
        )

        // swiftformat:disable unwrap
        send(
            second
        )
        """
        testFormatting(for: input, rule: .unwrap)
    }
}
