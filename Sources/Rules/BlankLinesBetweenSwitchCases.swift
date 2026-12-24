//
//  BlankLinesBetweenSwitchCases.swift
//  SwiftFormat
//
//  Created by Ryan Lim on 12/23/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Insert or remove blank lines between switch cases
    static let blankLinesBetweenSwitchCases = FormatRule(
        help: "Insert or remove blank lines between switch cases.",
        orderAfter: [.redundantBreak, .blankLineAfterSwitchCase],
        options: ["switch-cases-spaced"]
    ) { formatter in
        formatter.forEach(.keyword("switch")) { switchIndex, _ in
            guard let switchCases = formatter.switchStatementBranchesWithSpacingInfo(at: switchIndex) else { return }

            let casesShouldHaveBlankLine = formatter.shouldHaveBlankLines(between: switchCases)

            for switchCase in switchCases.reversed() {
                if !switchCase.isFollowedByBlankLine, casesShouldHaveBlankLine, !switchCase.isLastCase {
                    switchCase.insertTrailingBlankLine(using: formatter)
                }

                if switchCase.isFollowedByBlankLine, !casesShouldHaveBlankLine || switchCase.isLastCase {
                    switchCase.removeTrailingBlankLine(using: formatter)
                }
            }
        }
    } examples: {
        """
        With `--switch-cases-spaced consistent` (default), uses whichever spacing
        most of the cases already have:

        ```diff
          switch action {
          case .engageWarpDrive:
              warpDrive.activate()

          case .enableArtificialGravity:
              artificialGravityEngine.enable()
        +
          case .handleIncomingEnergyBlast:
              energyShields.engage()
          }
        ```

        ```diff
          switch self {
          case .mercury:
              "Mercury"
        -
          case .venus:
              "Venus"
          case .earth:
              "Earth"
          }
        ```

        With `--switch-cases-spaced multiline-only`, adds blank lines if any of the
        cases are multiline. Otherwise the same as `consistent`:

        ```diff
          switch action {
          case .engageWarpDrive:
              navigationComputer.destination = targetedDestination
              warpDrive.activate()
        +
          case .enableArtificialGravity:
              artificialGravityEngine.enable()
        +
          case .handleIncomingEnergyBlast:
              energyShields.engage()
          }
        ```

        With `--switch-cases-spaced always`:

        ```diff
          switch action {
          case .engageWarpDrive:
              warpDrive.activate()
        +
          case .handleIncomingEnergyBlast:
              energyShields.engage()
          }
        ```

        With `--switch-cases-spaced never`:

        ```diff
          switch action {
          case .engageWarpDrive:
              warpDrive.activate()
        -
          case .handleIncomingEnergyBlast:
              energyShields.engage()
          }
        ```
        """
    }
}

extension Formatter {
    /// Whether the given switch cases should be separated by blank lines
    func shouldHaveBlankLines(between switchCases: [SwitchStatementBranchWithSpacingInfo]) -> Bool {
        // Exclude the last case, which should never have a trailing blank line.
        let switchCases = switchCases.filter { !$0.isLastCase }
        let hasMultilineCase = switchCases.contains(where: \.spansMultipleLines)

        switch options.switchCasesSpaced {
        case .always:
            return true
        case .never:
            return false
        case .multilineOnly where hasMultilineCase:
            return true
        case .consistent where hasMultilineCase && blankLineAfterSwitchCaseRequiresBlankLines:
            return true
        case .consistent, .multilineOnly:
            // Use whichever formatting is used for the majority of cases.
            let countWithBlankLine = switchCases.filter(\.isFollowedByBlankLine).count
            let countWithoutBlankLine = switchCases.count - countWithBlankLine
            return countWithBlankLine >= countWithoutBlankLine
        }
    }

    /// Whether the deprecated `blankLineAfterSwitchCase` rule is enabled and adds blank lines after multiline cases.
    /// If we removed those blank lines, it would contradict the other rule.
    var blankLineAfterSwitchCaseRequiresBlankLines: Bool {
        options.enabledRules.contains(FormatRule.blankLineAfterSwitchCase.name)
            && options.blankLineAfterSwitchCase != .never
    }
}
