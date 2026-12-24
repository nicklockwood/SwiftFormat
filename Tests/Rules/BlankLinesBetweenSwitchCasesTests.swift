//
//  BlankLinesBetweenSwitchCasesTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 2/1/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class BlankLinesBetweenSwitchCasesTests: XCTestCase {
    func testInsertsBlankLinesToMakeSwitchStatementSpacingConsistent1() {
        let input = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case let .scanPlanet(planet):
            scanner.target = planet
            scanner.scanAtmosphere()
            scanner.scanBiosphere()
            scanner.scanForArtificialLife()

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)

        case let .scanPlanet(planet):
            scanner.target = planet
            scanner.scanAtmosphere()
            scanner.scanBiosphere()
            scanner.scanForArtificialLife()

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """
        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
    }

    func testInsertsBlankLinesToMakeSwitchStatementSpacingConsistent2() {
        let input = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """
        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
    }

    func testInsertsBlankLinesToMakeSwitchStatementSpacingConsistent3() {
        let input = """
        var name: PlanetType {
            switch self {
            // The planet closest to the sun
            case .mercury:
                "Mercury"
            // Similar to Earth but way more deadly
            case .venus:
                "Venus"

            // The best planet, where everything cool happens
            case .earth:
                "Earth"

            // This planet is entirely inhabited by robots.
            // There are cool landers, rovers, and even a helicopter.
            case .mars:
                "Mars"

            // The biggest planet with the most moons
            case .jupiter:
                "Jupiter"

            // Other planets have rings, but satun's are the best.
            case .saturn:
                "Saturn"
            case .uranus:
                "Uranus"
            case .neptune:
                "Neptune"
            }
        }
        """

        let output = """
        var name: PlanetType {
            switch self {
            // The planet closest to the sun
            case .mercury:
                "Mercury"

            // Similar to Earth but way more deadly
            case .venus:
                "Venus"

            // The best planet, where everything cool happens
            case .earth:
                "Earth"

            // This planet is entirely inhabited by robots.
            // There are cool landers, rovers, and even a helicopter.
            case .mars:
                "Mars"

            // The biggest planet with the most moons
            case .jupiter:
                "Jupiter"

            // Other planets have rings, but satun's are the best.
            case .saturn:
                "Saturn"

            case .uranus:
                "Uranus"

            case .neptune:
                "Neptune"
            }
        }
        """
        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
    }

    func testRemovesBlankLinesToMakeSwitchStatementConsistent() {
        let input = """
        var name: PlanetType {
            switch self {
            // The planet closest to the sun
            case .mercury:
                "Mercury"

            case .venus:
                "Venus"
            // The best planet, where everything cool happens
            case .earth:
                "Earth"
            // This planet is entirely inhabited by robots.
            // There are cool landers, rovers, and even a helicopter.
            case .mars:
                "Mars"
            case .jupiter:
                "Jupiter"
            // Other planets have rings, but satun's are the best.
            case .saturn:
                "Saturn"
            case .uranus:
                "Uranus"
            case .neptune:
                "Neptune"
            }
        }
        """

        let output = """
        var name: PlanetType {
            switch self {
            // The planet closest to the sun
            case .mercury:
                "Mercury"
            case .venus:
                "Venus"
            // The best planet, where everything cool happens
            case .earth:
                "Earth"
            // This planet is entirely inhabited by robots.
            // There are cool landers, rovers, and even a helicopter.
            case .mars:
                "Mars"
            case .jupiter:
                "Jupiter"
            // Other planets have rings, but satun's are the best.
            case .saturn:
                "Saturn"
            case .uranus:
                "Uranus"
            case .neptune:
                "Neptune"
            }
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
    }

    func testSingleLineAndMultiLineSwitchCase1() {
        let input = """
        switch planetType {
        case .terrestrial:
            if options.treatPlutoAsPlanet {
                [.mercury, .venus, .earth, .mars, .pluto]
            } else {
                [.mercury, .venus, .earth, .mars]
            }
        case .gasGiant:
            [.jupiter, .saturn, .uranus, .neptune]
        }
        """

        let output = """
        switch planetType {
        case .terrestrial:
            if options.treatPlutoAsPlanet {
                [.mercury, .venus, .earth, .mars, .pluto]
            } else {
                [.mercury, .venus, .earth, .mars]
            }

        case .gasGiant:
            [.jupiter, .saturn, .uranus, .neptune]
        }
        """

        testFormatting(for: input, [output], rules: [.blankLineAfterSwitchCase, .blankLinesBetweenSwitchCases])
    }

    func testSingleLineAndMultiLineSwitchCase2() {
        let input = """
        switch planetType {
        case .gasGiant:
            [.jupiter, .saturn, .uranus, .neptune]
        case .terrestrial:
            if options.treatPlutoAsPlanet {
                [.mercury, .venus, .earth, .mars, .pluto]
            } else {
                [.mercury, .venus, .earth, .mars]
            }
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testSwitchStatementWithSingleMultilineCase_blankLineAfterSwitchCaseEnabled() {
        let input = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        case let .scanPlanet(planet):
            scanner.scan(planet)
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)

        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case let .scanPlanet(planet):
            scanner.scan(planet)

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, [output], rules: [.blankLinesBetweenSwitchCases, .blankLineAfterSwitchCase])
    }

    func testSwitchStatementWithSingleMultilineCase_blankLineAfterSwitchCaseDisabled() {
        let input = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        case let .scanPlanet(planet):
            scanner.scan(planet)
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testSwitchStatementWithMultilineCase_blankLineAfterSwitchCaseNever() {
        let input = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input,
                       rules: [.blankLineAfterSwitchCase, .blankLinesBetweenSwitchCases],
                       options: FormatOptions(blankLineAfterSwitchCase: .never))
    }

    func testConsistentSpacingWithIfdefWrappedCase() {
        // When the case inside #if already has a blank line after #endif (matching the
        // other cases), blankLinesBetweenSwitchCases should make no changes.
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()

        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.activate()
        #endif

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testConsistentSpacingWithMultilineIfdefWrappedCase() {
        // When the case inside #if doesn't have a blank line after #endif but all
        // other cases do, blankLinesBetweenSwitchCases should insert the blank line after #endif.
        let input = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        #if CLOAKING
            case .engageCloakingDevice:
                await cloakingDevice.spinUp()
                cloakingDevice.activate()
        #endif
        case .handleIncomingEnergyBlast:
            await energyShields.prepare()
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        #if CLOAKING
            case .engageCloakingDevice:
                await cloakingDevice.spinUp()
                cloakingDevice.activate()
        #endif

        case .handleIncomingEnergyBlast:
            await energyShields.prepare()
            energyShields.engage()
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
    }

    func testConsistentSpacingWithCasesInIfElseBlock() {
        // Cases in #if/#else branches are mutually exclusive, so no blank lines are
        // added between them regardless of the other cases' spacing.
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()

        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.activate()
        #else
            case .handleIncomingEnergyBlast:
                energyShields.engage()
        #endif
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testConsistentSpacingWithIfdefInsideSwitchCase() {
        let input = """
        switch foo {
        case .bar:
            #if DEBUG
                print("foo")
            #endif
            print("bar")

        case .baaz:
            print("baaz")
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testConsistentSpacingWithIfdefContainingNestedSwitchInsideCase() {
        let input = """
        switch foo {
        case .bar:
            #if DEBUG
                switch nested {
                case .a:
                    print("a")
                case .b:
                    print("b")
                }
            #endif
            print("bar")

        case .baaz:
            print("baaz")
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases)
    }

    func testAlwaysOptionAddsBlankLinesBetweenSwitchCases() {
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()
        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        case let .scanPlanet(planet):
            scanner.scan(planet)

        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()

        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()

        case let .scanPlanet(planet):
            scanner.scan(planet)
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .always))
    }

    func testNeverOptionRemovesBlankLinesBetweenSwitchCases() {
        let input = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()

        case let .scanPlanet(planet):
            scanner.scan(planet)
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        case let .scanPlanet(planet):
            scanner.scan(planet)
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .never))
    }

    func testMultilineOnlyOptionAddsBlankLinesIfAnyCaseIsMultiline() {
        let input = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)

        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .multilineOnly))
    }

    func testMultilineOnlyOptionIgnoresMultilineLastCase() {
        let input = """
        switch action {
        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            await warpDrive.spinUp()
            warpDrive.activate()
        }
        """

        testFormatting(for: input, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .multilineOnly))
    }

    func testMultilineOnlyOptionMakesSingleLineCasesConsistent() {
        let input = """
        switch self {
        case .mercury:
            "Mercury"

        case .venus:
            "Venus"
        case .earth:
            "Earth"
        case .mars:
            "Mars"
        }
        """

        let output = """
        switch self {
        case .mercury:
            "Mercury"
        case .venus:
            "Venus"
        case .earth:
            "Earth"
        case .mars:
            "Mars"
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .multilineOnly))
    }

    func testAlwaysOptionAddsBlankLineAfterIfdefWrappedCase() {
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()
        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.activate()
        #endif
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()

        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.activate()
        #endif

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases,
                       options: FormatOptions(switchCasesSpaced: .always))
    }

    func testConsistentSwitchCaseSpacingIsRenamed() {
        XCTAssert(FormatRules.byName["consistentSwitchCaseSpacing"]?.isDeprecated == true)
        XCTAssertEqual(FormatRule.consistentSwitchCaseSpacing.renamedTo, .blankLinesBetweenSwitchCases)
    }

    func testConsistentSwitchCaseSpacingForwardsToBlankLinesBetweenSwitchCases() {
        let input = """
        switch self {
        case .mercury:
            "Mercury"

        case .venus:
            "Venus"
        case .earth:
            "Earth"
        case .mars:
            "Mars"
        }
        """

        let output = """
        switch self {
        case .mercury:
            "Mercury"
        case .venus:
            "Venus"
        case .earth:
            "Earth"
        case .mars:
            "Mars"
        }
        """

        testFormatting(for: input, output, rule: .blankLinesBetweenSwitchCases)
        testFormatting(for: input, output, rule: .consistentSwitchCaseSpacing)
    }
}
