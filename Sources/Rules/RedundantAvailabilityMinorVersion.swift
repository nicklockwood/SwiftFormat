//
//  RedundantAvailabilityMinorVersion.swift
//  SwiftFormat
//
//  Created by Heidi Proske on 12/01/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Omit redundant zero minor versions in platform availability checks.
    static let redundantAvailabilityMinorVersion = FormatRule(
        help: "Omit redundant zero minor versions in platform availability checks and attributes.",
        disabledByDefault: true
    ) { formatter in
        formatter.removeRedundantAvailabilityMinorVersions()
    } examples: {
        """
        ```diff
        - if #available(iOS 26.0, macOS 26.1, *) {
        + if #available(iOS 26, macOS 26.1, *) {
        ```

        ```diff
        - @available(iOS, introduced: 18.0, deprecated: 26.0.1)
        + @available(iOS, introduced: 18, deprecated: 26.0.1)
        ```
        """
    }
}

extension Formatter {
    /// Removes a zero minor component from major-only platform versions.
    func removeRedundantAvailabilityMinorVersions() {
        let platforms: Set = [
            "iOS", "iPadOS", "macOS", "OSX", "macCatalyst", "tvOS", "watchOS", "visionOS", "DriverKit",
        ]
        let applicationExtensionSuffix = "ApplicationExtension"
        let versionLabels: Set = ["introduced", "deprecated", "obsoleted"]

        func isPlatform(_ token: Token?) -> Bool {
            guard case let .identifier(name)? = token else { return false }
            if name.hasSuffix(applicationExtensionSuffix) {
                return platforms.contains(String(name.dropLast(applicationExtensionSuffix.count)))
            }
            return platforms.contains(name)
        }

        for range in availabilityArgumentRanges(for: [.keyword("@available"), .keyword("#available"), .keyword("#unavailable")]) {
            let first = next(.nonSpaceOrCommentOrLinebreak, after: range.lowerBound)
            forEachToken(in: range.lowerBound + 1 ..< range.upperBound, onlyWhereEnabled: true) { i, token in
                guard case let .number(version, .decimal) = token, version.hasSuffix(".0"),
                      let next = next(.nonSpaceOrCommentOrLinebreak, after: i),
                      next == .delimiter(",") || next == .endOfScope(")"),
                      let previousIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i)
                else { return }

                let previous = self.token(at: previousIndex)
                let isLabeledPlatformVersion = previous == .delimiter(":") && isPlatform(first) &&
                    last(.nonSpaceOrCommentOrLinebreak, before: previousIndex).map { versionLabels.contains($0.string) } == true
                guard isPlatform(previous) || isLabeledPlatformVersion else { return }

                replaceToken(at: i, with: .number(String(version.dropLast(2)), .integer))
            }
        }
    }
}
