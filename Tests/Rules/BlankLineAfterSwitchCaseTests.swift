//
//  BlankLineAfterSwitchCaseTests.swift
//  SwiftFormatTests
//
//  Created by Cal Stephens on 2/1/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class BlankLineAfterSwitchCaseTests: XCTestCase {
    func testAddsBlankLineAfterMultilineSwitchCases() {
        let input = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            // The warp drive can be engaged by pressing a button on the control panel
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()
            // Triggered automatically whenever we detect an energy blast was fired in our direction
            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()
            }
        }
        """

        let output = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            // The warp drive can be engaged by pressing a button on the control panel
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()

            // Triggered automatically whenever we detect an energy blast was fired in our direction
            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()
            }
        }
        """
        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase)
    }

    func testAddsBlankLineAfterSingleSwitchCasesWhenBlankLineAroundSingleLineCases() {
        let input = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            // The warp drive can be engaged by pressing a button on the control panel
            case .engageWarpDrive:
                warpDrive.activate()
            // Triggered automatically whenever we detect an energy blast was fired in our direction
            case .handleIncomingEnergyBlast:
                energyShields.engage()
            }
        }
        """

        let output = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            // The warp drive can be engaged by pressing a button on the control panel
            case .engageWarpDrive:
                warpDrive.activate()

            // Triggered automatically whenever we detect an energy blast was fired in our direction
            case .handleIncomingEnergyBlast:
                energyShields.engage()
            }
        }
        """
        testFormatting(for: input,
                       output,
                       rule: .blankLineAfterSwitchCase,
                       options: FormatOptions(blankLineAfterSwitchCase: .always))
    }

    func testRemovesBlankLineAfterLastSwitchCase() {
        let input = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()

            case let .scanPlanet(planet):
                scanner.target = planet
                scanner.scanAtmosphere()
                scanner.scanBiosphere()
                scanner.scanForArticialLife()

            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()

            }
        }
        """

        let output = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()

            case let .scanPlanet(planet):
                scanner.target = planet
                scanner.scanAtmosphere()
                scanner.scanBiosphere()
                scanner.scanForArticialLife()

            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()
            }
        }
        """
        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase)
    }

    func testDoesntAddBlankLineAfterSingleLineSwitchCase() {
        let input = """
        var planetType: PlanetType {
            switch self {
            case .mercury, .venus, .earth, .mars:
                // The terrestrial planets are smaller and have a solid, rocky surface
                .terrestrial
            case .jupiter, .saturn, .uranus, .neptune:
                // The gas giants are huge and lack a solid surface
                .gasGiant
            }
        }

        var planetType: PlanetType {
            switch self {
            // The terrestrial planets are smaller and have a solid, rocky surface
            case .mercury, .venus, .earth, .mars:
                .terrestrial
            // The gas giants are huge and lack a solid surface
            case .jupiter, .saturn, .uranus, .neptune:
                .gasGiant
            }
        }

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
            case .saturn:
                // Other planets have rings, but satun's are the best.
                // It's rings are the only once that are usually visible in photos.
                "Saturn"
            case .uranus:
                /*
                 * The pronunciation of this planet's name is subject of scholarly debate
                 */
                "Uranus"
            case .neptune:
                "Neptune"
            }
        }
        """

        testFormatting(for: input, rule: .blankLineAfterSwitchCase, exclude: [.sortSwitchCases, .wrapSwitchCases, .blockComments])
    }

    func testMixedSingleLineAndMultiLineCases() {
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
        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase, exclude: [.blankLinesBetweenSwitchCases])
    }

    func testAllowsBlankLinesAfterSingleLineCases() {
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.engage()

        case .enableArtificialGravity:
            artificialGravityEngine.enable(strength: .oneG)

        case let .scanPlanet(planet):
            scanner.scan(planet)

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        testFormatting(for: input, rule: .blankLineAfterSwitchCase)
    }

    func testAddsBlankLineAfterMultilineSwitchCaseWithIfdefBlock() {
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
        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase)
    }

    func testAddsBlankLineAfterMultilineSwitchCaseInsideIfdefBlock() {
        // A multi-line case inside a #if block gets a blank line inserted after the #endif.
        let input = """
        switch action {
        case .engageWarpDrive:
            warpDrive.activate()
        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.spinUp()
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
                cloakingDevice.spinUp()
                cloakingDevice.activate()
        #endif

        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """
        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase, exclude: [.blankLinesBetweenSwitchCases])
    }

    func testDoesntAddBlankLineForCasesInIfElseBlock() {
        let input = """
        switch action {
        #if CLOAKING
            case .engageCloakingDevice:
                cloakingDevice.activate()
        #else
            case .handleIncomingEnergyBlast:
                energyShields.engage()
        #endif
        }
        """

        testFormatting(for: input, rule: .blankLineAfterSwitchCase)
    }

    func testNoBlankLineInsertedBeforeIfdefInsideSwitchCase() {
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

        testFormatting(for: input, rule: .blankLineAfterSwitchCase)
    }

    func testNoBlankLineInsertedBeforeIfdefWithNestedSwitchInsideCase() {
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

        testFormatting(for: input, rule: .blankLineAfterSwitchCase)
    }

    func testBlankLineAfterMultilineSwitchCaseWithIfdefInsideCase() {
        let input = """
        switch foo {
        case .bar:
            #if DEBUG
                print("foo")
            #endif
            print("bar")
        case .baaz:
            print("baaz")
        case .quux:
            print("quux")
        }
        """

        let output = """
        switch foo {
        case .bar:
            #if DEBUG
                print("foo")
            #endif
            print("bar")

        case .baaz:
            print("baaz")
        case .quux:
            print("quux")
        }
        """

        testFormatting(for: input, output, rule: .blankLineAfterSwitchCase, exclude: [.blankLinesBetweenSwitchCases])
    }

    func testNeverOptionRemovesBlankLinesAfterSwitchCases() {
        let input = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()

            case let .scanPlanet(planet):
                scanner.scan(planet)

            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()

            }
        }
        """

        let output = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()
            case let .scanPlanet(planet):
                scanner.scan(planet)
            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()
            }
        }
        """
        testFormatting(for: input,
                       output,
                       rule: .blankLineAfterSwitchCase,
                       options: FormatOptions(blankLineAfterSwitchCase: .never))
    }

    func testNeverOptionDoesntAddBlankLineAfterMultilineSwitchCase() {
        let input = """
        func handle(_ action: SpaceshipAction) {
            switch action {
            case .engageWarpDrive:
                navigationComputer.destination = targetedDestination
                await warpDrive.spinUp()
                warpDrive.activate()
            case .handleIncomingEnergyBlast:
                await energyShields.prepare()
                energyShields.engage()
            }
        }
        """
        testFormatting(for: input,
                       rule: .blankLineAfterSwitchCase,
                       options: FormatOptions(blankLineAfterSwitchCase: .never))
    }

    func testNeverOptionRemovesBlankLineBeforeCommentPrecedingNextCase() {
        let input = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            warpDrive.activate()

        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """

        let output = """
        switch action {
        case .engageWarpDrive:
            navigationComputer.destination = targetedDestination
            warpDrive.activate()
        // Triggered automatically whenever we detect an energy blast was fired in our direction
        case .handleIncomingEnergyBlast:
            energyShields.engage()
        }
        """
        testFormatting(for: input,
                       output,
                       rule: .blankLineAfterSwitchCase,
                       options: FormatOptions(blankLineAfterSwitchCase: .never))
    }

    func testNeverOptionRemovesBlankLineAfterIfdefInsideSwitchCase() {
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

        let output = """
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
        testFormatting(for: input,
                       output,
                       rule: .blankLineAfterSwitchCase,
                       options: FormatOptions(blankLineAfterSwitchCase: .never))
    }

    func testBlankLineAfterSwitchCaseIsDeprecated() {
        XCTAssert(FormatRules.byName["blankLineAfterSwitchCase"]?.isDeprecated == true)
    }
}
