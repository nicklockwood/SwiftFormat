//
//  ConsistentSwitchCaseSpacing.swift
//  SwiftFormat
//
//  Created by Cal Stephens on 2/1/24.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Deprecated
    static let consistentSwitchCaseSpacing = FormatRule(
        help: "Ensures consistent spacing among all of the cases in a switch statement.",
        renamedTo: .blankLinesBetweenSwitchCases
    ) { formatter in
        FormatRule.blankLinesBetweenSwitchCases.apply(with: formatter)
    } examples: {
        nil
    }
}
