//
//  OptionsStore.swift
//  SwiftFormat
//
//  Created by Vincent Bernier on 22-02-18.
//  Copyright © 2018 Nick Lockwood.
//
//  Distributed under the permissive MIT license
//  Get the latest version from here:
//
//  https://github.com/nicklockwood/SwiftFormat
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

import Foundation
#if SWIFTFORMAT_TESTS
    @testable import SwiftFormat
#endif

struct SavedOption {
    var argumentValue: String
    let descriptor: OptionDescriptor

    var isDeprecated: Bool {
        descriptor.isDeprecated
    }
}

struct OptionsStore {
    private typealias OptionStoreRepresentation = [String: String]

    private static let defaults = Descriptors.byName.mapValues(\.defaultArgument)
    private let store: UserDefaults

    init(_ store: UserDefaults = .sharedStore) {
        self.store = store
    }

    var formatOptions: FormatOptions {
        var options = FormatOptions.default
        let imported = store.importedSettings[UserDefaults.optionsKey] as? [String: Any] ?? [:]
        // Apply edits last, even if they use a different spelling of a renamed option.
        for values in [imported, savedOptions] {
            // Prefer current names over deprecated ones and ignore invalid arguments individually.
            for descriptor in Descriptors.all.reversed() {
                guard let value = values[descriptor.argumentName] as? String else { continue }
                // The indent descriptor allocates a string of the requested size.
                // A corrupt preference can exceed the allocation limit without throwing.
                if descriptor === Descriptors.indent, let width = Int(value), width > 1024 {
                    continue
                }
                try? descriptor.toOptions(value, &options)
            }
        }
        return options
    }

    var inferOptions: Bool {
        get {
            let key = UserDefaults.inferOptionsKey
            return store.object(forKey: key) as? Bool ?? store.importedSettings[key] as? Bool ?? true
        }
        nonmutating set {
            store.set(newValue, forKey: UserDefaults.inferOptionsKey)
        }
    }

    var options: [SavedOption] {
        let options = formatOptions
        return Descriptors.all.map { SavedOption(argumentValue: $0.fromOptions(options), descriptor: $0) }
    }

    func saveSwiftVersion(_ version: Version) {
        save(SavedOption(argumentValue: version.rawValue, descriptor: Descriptors.swiftVersion))
    }

    func save(_ option: SavedOption) {
        save([option])
    }

    func save(_ options: [SavedOption]) {
        save(options, over: savedOptions)
    }

    func save(_ options: FormatOptions) {
        save(Descriptors.byName.mapValues { $0.fromOptions(options) })
    }

    func restore(_ options: [SavedOption]) {
        save(options, over: Self.defaults)
    }

    func resetOptionsToDefaults() {
        inferOptions = true
        save(Self.defaults)
    }

    private var savedOptions: OptionStoreRepresentation {
        store.dictionary(forKey: UserDefaults.optionsKey)?.compactMapValues { $0 as? String } ?? [:]
    }

    private func save(_ options: [SavedOption], over base: OptionStoreRepresentation) {
        var updated = base
        for option in options {
            updated[option.descriptor.argumentName] = option.argumentValue
        }
        save(updated)
    }

    private func save(_ options: OptionStoreRepresentation) {
        store.set(options, forKey: UserDefaults.optionsKey)
    }
}
