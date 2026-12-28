//
//  XcodeOptionsStoreTests.swift
//  SwiftFormatTests
//
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

#if SWIFTFORMAT_XCODE_OPTIONS_TESTS
    import XCTest
    @testable import SwiftFormat

    /// The test target compiles OptionsStore without RulesStore. Never use the
    /// application and extension's real shared preferences domain in tests.
    extension UserDefaults {
        static let groupDomain = "org.swiftformat.tests.unused-options-store"
    }

    final class XcodeOptionsStoreTests: XCTestCase {
        private var suites = [(UserDefaults, String)]()

        override func tearDown() {
            for (defaults, name) in suites {
                defaults.removePersistentDomain(forName: name)
            }
            suites.removeAll()
            super.tearDown()
        }

        private func makeDefaults() throws -> UserDefaults {
            let name = "org.swiftformat.tests.options-store.\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
            suites.append((defaults, name))
            return defaults
        }

        func testInlineBlocksOnlyPreferenceUsesLegacyCompatibleValue() throws {
            let defaults = try makeDefaults()
            let store = OptionsStore(defaults)
            var options = store.formatOptions
            options.semicolons = .inlineBlocksOnly
            options.indent = "   "
            store.restore(options)

            let storedOptions = try XCTUnwrap(defaults.dictionary(forKey: "format-options") as? [String: String])
            // Legacy releases support this alias, but not inline-blocks-only.
            XCTAssertEqual(storedOptions["semicolons"], "inline")
            XCTAssertEqual(OptionsStore(defaults).formatOptions.semicolons, .inlineBlocksOnly)
            XCTAssertEqual(OptionsStore(defaults).options.first { $0.descriptor.argumentName == "semicolons" }?.argumentValue,
                           SemicolonsMode.inlineBlocksOnly.rawValue)
            XCTAssertEqual(OptionsStore(defaults).formatOptions.indent, "   ")

            // Simulate changing the option in a downgraded version, then upgrading again.
            var legacyOptions = storedOptions
            legacyOptions["semicolons"] = SemicolonsMode.never.rawValue
            defaults.set(legacyOptions, forKey: "format-options")
            XCTAssertEqual(OptionsStore(defaults).formatOptions.semicolons, .never)
            XCTAssertEqual(OptionsStore(defaults).formatOptions.indent, "   ")
            XCTAssertFalse(defaults.bool(forKey: "format-options-semicolons-inline-blocks-only"))
        }

        func testUnsupportedStoredOptionFallsBackWithoutLosingOtherPreferences() throws {
            let defaults = try makeDefaults()
            let store = OptionsStore(defaults)
            var options = store.formatOptions
            options.indent = "   "
            store.save(options)
            var storedOptions = try XCTUnwrap(defaults.dictionary(forKey: "format-options") as? [String: String])
            storedOptions["semicolons"] = "unsupported-future-value"
            storedOptions["unknown-option"] = "unknown-value"
            defaults.set(storedOptions, forKey: "format-options")

            let reopened = OptionsStore(defaults)
            XCTAssertEqual(reopened.formatOptions.semicolons, FormatOptions.default.semicolons)
            XCTAssertEqual(reopened.formatOptions.indent, "   ")
            XCTAssertEqual(reopened.options.first { $0.descriptor.argumentName == "semicolons" }?.argumentValue,
                           FormatOptions.default.semicolons.rawValue)
            XCTAssertNil(defaults.dictionary(forKey: "format-options")?["unknown-option"])
        }

        func testSelectingLegacyValueOrResettingClearsTheNewMode() throws {
            let defaults = try makeDefaults()
            let store = OptionsStore(defaults)
            store.save(SavedOption(argumentValue: SemicolonsMode.inlineBlocksOnly.rawValue,
                                   descriptor: Descriptors.semicolons))
            XCTAssertEqual(store.formatOptions.semicolons, .inlineBlocksOnly)
            store.save(SavedOption(argumentValue: SemicolonsMode.inlineOnly.rawValue,
                                   descriptor: Descriptors.semicolons))
            XCTAssertEqual(store.formatOptions.semicolons, .inlineOnly)
            XCTAssertFalse(defaults.bool(forKey: "format-options-semicolons-inline-blocks-only"))
            store.save(SavedOption(argumentValue: SemicolonsMode.inlineBlocksOnly.rawValue,
                                   descriptor: Descriptors.semicolons))
            store.resetOptionsToDefaults()
            XCTAssertEqual(store.formatOptions.semicolons, FormatOptions.default.semicolons)
            XCTAssertFalse(defaults.bool(forKey: "format-options-semicolons-inline-blocks-only"))
        }
    }
#endif
