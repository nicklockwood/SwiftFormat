//
//  RulesStore.swift
//  SwiftFormat
//
//  Created by Vincent Bernier on 28-01-18.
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
import NaturalLanguage
#if SWIFTFORMAT_TESTS
    @testable import SwiftFormat
#endif

struct Rule {
    let name: String
    var isEnabled: Bool
}

extension Rule: Comparable {
    /// Looks up and returns a format rule, if found.
    var formatRule: FormatRule? {
        FormatRules.byName[name]
    }

    var isDeprecated: Bool {
        formatRule?.isDeprecated == true
    }

    /// Space-separated, lowercased text terms that this rule might by found by.
    var searchableText: String {
        var items = [name]
        if let formatRule {
            items.append(formatRule.help.keywords.joined(separator: " "))
            items.append(formatRule.options.joined(separator: " "))
            items.append(formatRule.sharedOptions.joined(separator: " "))
        }
        return items.joined(separator: " ").lowercased()
    }

    static func < (lhs: Rule, rhs: Rule) -> Bool {
        if lhs.name == rhs.name {
            return lhs.isEnabled
        }

        return lhs.name < rhs.name
    }
}

private extension Rule {
    init(_ ruleRep: (String, Bool)) {
        self.init(name: ruleRep.0, isEnabled: ruleRep.1)
    }
}

struct RulesStore {
    private typealias RuleName = String
    private typealias RuleIsEnabled = Bool
    private typealias RulesRepresentation = [RuleName: RuleIsEnabled]
    private static let defaults = FormatRules.byName.mapValues { !$0.disabledByDefault }
    private let store: UserDefaults

    init(_ store: UserDefaults = .sharedStore) {
        self.store = store
    }

    var rules: [Rule] {
        load()
            .map { Rule($0) }
            .filter { !$0.isDeprecated }
    }

    func save(_ rule: Rule) {
        save([rule])
    }

    func save(_ rules: [Rule]) {
        save(rules, over: load())
    }

    func restore(_ rules: [Rule]) {
        save(rules, over: Self.defaults)
    }

    func resetRulesToDefaults() {
        save(Self.defaults)
    }

    private func load() -> RulesRepresentation {
        // Writing defaults on launch would prevent a later import if the old suite was unavailable.
        let saved = store.dictionary(forKey: UserDefaults.rulesKey) as? RulesRepresentation ?? [:]
        return Self.defaults.merging(saved) { _, saved in saved }
    }

    private func save(_ rules: [Rule], over base: RulesRepresentation) {
        // Disabling a rule takes precedence if it occurs twice.
        let changes = Dictionary(rules.map { ($0.name, $0.isEnabled) }, uniquingKeysWith: { $0 && $1 })
        save(base.merging(changes) { _, updated in updated })
    }

    private func save(_ rules: RulesRepresentation) {
        store.set(rules, forKey: UserDefaults.rulesKey)
    }
}

private extension String {
    /// Returns search-relevant keywords, ignoring prepositions, conjunctions, etc.
    var keywords: [String] {
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = self
        var results = [String]()
        tagger.enumerateTags(in: startIndex ..< endIndex, unit: .word, scheme: .lexicalClass) { tag, range in
            if [.verb, .noun, .adjective, .adverb, .otherWord].contains(tag) {
                results.append(String(self[range]))
            }
            return true
        }
        return results
    }
}
