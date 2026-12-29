//
//  SharedPreferences.swift
//  SwiftFormat
//
//  Created by Ben Zhou on 29-12-26.
//  Copyright 2018 Nick Lockwood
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

extension UserDefaults {
    static let groupDomain: String = {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "SwiftFormatAppGroup") as? String, !group.isEmpty else {
            fatalError("Missing SwiftFormatAppGroup in Info.plist")
        }
        return group
    }()

    static let rulesKey = "rules"
    static let optionsKey = "format-options"
    static let inferOptionsKey = "infer-options"

    static let sharedStore: UserDefaults = {
        guard let store = UserDefaults(suiteName: groupDomain) else {
            fatalError("The UserDefaults Store is invalid")
        }
        if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupDomain) {
            store.importSettingsIfNeeded(
                from: "com.charcoaldesign.SwiftFormat",
                to: groupDomain,
                lockURL: container.appendingPathComponent("PreferencesMigration.lock")
            )
        }
        return store
    }()

    func importSettingsIfNeeded(from oldDomain: String, to newDomain: String, lockURL: URL) {
        // The app and extension can start together. Check for missing keys only
        // after the other importer has finished, so a stale read can't undo an edit.
        let lock = open(lockURL.path, O_CREAT | O_RDWR | O_EXLOCK | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard lock >= 0 else { return }
        defer { close(lock) }

        let current = persistentDomain(forName: newDomain) ?? [:]
        let keys = [Self.rulesKey, Self.optionsKey, Self.inferOptionsKey]
        let missing = keys.filter { current[$0] == nil }
        guard !missing.isEmpty, let previous = persistentDomain(forName: oldDomain) else {
            return
        }
        for key in missing where previous[key] != nil {
            set(previous[key], forKey: key)
        }
    }
}
