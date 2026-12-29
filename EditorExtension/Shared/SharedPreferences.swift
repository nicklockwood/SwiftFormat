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
    private static let importedSettingsKey = "imported-settings"

    var importedSettings: [String: Any] {
        dictionary(forKey: Self.importedSettingsKey) ?? [:]
    }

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
        // The app and extension can try to take the first snapshot at the same time.
        let lock = open(lockURL.path, O_CREAT | O_RDWR | O_EXLOCK | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard lock >= 0 else { return }
        defer { close(lock) }

        guard persistentDomain(forName: newDomain)?[Self.importedSettingsKey] == nil,
              let previous = persistentDomain(forName: oldDomain) else { return }

        // Never write the keys used by ordinary saves. A process that couldn't
        // open the lock can still save an edit while this import is in progress.
        let keys = [Self.rulesKey, Self.optionsKey, Self.inferOptionsKey]
        let settings = previous.filter { keys.contains($0.key) }
        // Leave the snapshot absent so a later launch can retry an empty read.
        if !settings.isEmpty {
            set(settings, forKey: Self.importedSettingsKey)
        }
    }
}
