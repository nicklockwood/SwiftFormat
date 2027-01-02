//
//  Formatter.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 12/08/2016.
//  Copyright 2016 Nick Lockwood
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

/// This is a utility class used for manipulating a tokenized source file.
/// It doesn't actually contain any logic for formatting, but provides
/// utility methods for enumerating and adding/removing/replacing tokens.
/// The primary advantage it provides over operating on the token array
/// directly is that it allows mutation during enumeration, and
/// transparently handles changes that affect the current token index.
public final class Formatter: NSObject {
    private var enumerationIndex = -1
    private var autoUpdatingReferences = [ObjectIdentifier: WeakAutoUpdatingReference]()
    private let logger: Logger?

    /// Formatting range
    public var range: Range<Int>?

    /// Current rule, used for handling comment directives
    var currentRule: FormatRule? {
        didSet {
            disabled = false
            ruleDisabled = false
            if let options = tempOptions {
                self.options = options
                tempOptions = nil
            }
            updateApplicableDirectives()
            releaseStaleCaches()
        }
    }

    /// The options that the formatter was initialized with
    public private(set) var options: FormatOptions

    /// Project-wide information supplied by the command-line formatting session.
    private let context: FormattingContext

    var currentFileURL: URL? {
        context.currentFileURL
    }

    var sourceFileIndex: SourceFileIndex? {
        context.sourceFileIndexAccess.get()
    }

    /// Excludes shared project indexing from the per-file rule timeout.
    var projectIndexRequestStateChanged: ((Bool) -> Void)?

    func projectIndex(requiring features: Set<ProjectContextFeature>) -> ProjectIndex? {
        projectIndexRequestStateChanged?(true)
        defer { projectIndexRequestStateChanged?(false) }
        return context.projectIndexAccess.index(requiring: features)
    }

    /// The token array managed by the formatter (read-only)
    public private(set) var tokens: [Token]

    /// Incremented on every change to `tokens`. Used to invalidate derived caches.
    private(set) var mutationCount = 0

    /// Derived data that is only valid for a specific `mutationCount`.
    var derivedCaches = DerivedCaches()

    struct DerivedCaches {
        var declarations: (mutationCount: Int, value: [Declaration])?
        var declarationsAreStale = false
        var imports: (mutationCount: Int, value: [[ImportRange]])?
        var enclosingStringDelimiters: (mutationCount: Int, value: [Int?])?
        var variableAndFunctionIndices: (mutationCount: Int, value: [String: [Int]])?
        var explicitBindingTypes: (mutationCount: Int, value: [String: [ExplicitBindingType]])?
        var endOfBraceScopes: (mutationCount: Int, value: [Int: Int?]) = (0, [:])
        var closures: (mutationCount: Int, value: [Int: Bool]) = (0, [:])
        var enclosingScopes: (mutationCount: Int, value: [Int: Int?]) = (0, [:])
        var currentFileProjectIndex: (mutationCount: Int, path: String, value: ProjectIndex)?
    }

    /// The distinct keywords, identifiers, operators, delimiters and scopes in the file, or nil until needed.
    /// Updated as tokens are added but not as they're removed, so may include tokens that no longer exist.
    private var distinctTokens: Set<Token>?

    /// Returns false if the file definitely doesn't contain the given token
    private func mayContain(_ token: Token) -> Bool {
        guard token.isTrackedAsDistinct else { return true }
        let distinctTokens = distinctTokens ?? Set(tokens.lazy.filter(\.isTrackedAsDistinct))
        self.distinctTokens = distinctTokens
        return distinctTokens.contains(token)
    }

    /// Whether `parseDeclarations()` would include every declaration in the file, so can be shared between rules.
    /// Directives, a formatting range, or a rule disabled by a parsing error all exclude declarations.
    var canCacheDeclarations: Bool {
        applicableDirectives.isEmpty && range == nil && !ruleDisabled
    }

    /// Marks the cached result of `parseDeclarations()` as stale, e.g. after a declaration's
    /// range is edited directly. The cache is released lazily, since this can be called while
    /// `autoUpdatingReferences` is being mutated and releasing declarations would re-enter it.
    func invalidateDeclarationCache() {
        derivedCaches.declarationsAreStale = true
    }

    /// Releases cached derived data. Cached declarations retain this formatter,
    /// so this must be called once all rules have been applied.
    func clearDerivedCaches() {
        derivedCaches = DerivedCaches()
    }

    /// Releases outdated values that contain auto-updating references, since these would
    /// otherwise have to be updated each time a token is added or removed.
    private func releaseStaleCaches() {
        if let cached = derivedCaches.declarations, cached.mutationCount != mutationCount {
            derivedCaches.declarations = nil
        }
        if let cached = derivedCaches.explicitBindingTypes, cached.mutationCount != mutationCount {
            derivedCaches.explicitBindingTypes = nil
        }
    }

    /// Swiftformat directives found in the file
    private var directives: [Directive] = []

    /// The subset of `directives` that may affect the current rule
    private var applicableDirectives: [Directive] = []

    private func updateApplicableDirectives() {
        // Options apply to every rule, and are restored when reaching the directive that follows them
        let containsOptions = directives.contains { directive in
            if case .options = directive.type {
                return true
            }
            return false
        }
        applicableDirectives = containsOptions ? directives : directives.filter { $0.applies(to: currentRule) }
    }

    /// Whether the file contains any multiline string literals, which affect how directives apply.
    private lazy var containsMultilineStringLiteral = tokens.contains(where: \.isMultilineStringDelimiter)

    /// Create a new formatter instance from a token array
    public convenience init(_ tokens: [Token], options: FormatOptions = FormatOptions(),
                            trackChanges: Bool = false, range: Range<Int>? = nil,
                            logger: Logger? = nil)
    {
        self.init(tokens, options: options, trackChanges: trackChanges, range: range, logger: logger, context: .empty)
    }

    init(_ tokens: [Token], options: FormatOptions = FormatOptions(),
         trackChanges: Bool = false, range: Range<Int>? = nil,
         logger: Logger? = nil,
         context: FormattingContext)
    {
        self.tokens = tokens
        self.options = options
        self.trackChanges = trackChanges
        self.range = range
        self.logger = logger
        self.context = context

        // TODO: why is this an NSObject?
        super.init()

        if !options.enabledRules.isEmpty {
            processDirectives()
            updateApplicableDirectives()
        }
    }

    // MARK: enablement

    private var disabled = false
    private var ruleDisabled = false
    private var tempOptions: FormatOptions?

    /// Is current rule enabled
    var isEnabled: Bool {
        isEnabled(at: enumerationIndex)
    }

    /// Is current rule enabled at the specified token index
    func isEnabled(at index: Int) -> Bool {
        if ruleDisabled || disabled || range?.contains(index) == false {
            return false
        }
        return true
    }

    /// Check a whole edit before applying it, without changing the current enumeration state.
    func isEnabled(in tokenRange: ClosedRange<Int>) -> Bool {
        guard !ruleDisabled, range?.contains(tokenRange.lowerBound) != false,
              range?.contains(tokenRange.upperBound) != false else { return false }
        guard !applicableDirectives.isEmpty else { return true }

        let state = (disabled, options, tempOptions)
        defer { (disabled, options, tempOptions) = state }
        for (index, token) in zip(tokenRange, tokens[tokenRange]) where index == tokenRange.lowerBound || token.isCommentOrLinebreak {
            updateEnablement(at: index)
            if disabled {
                return false
            }
        }
        return true
    }

    /// Runs `body` without allowing lookahead directive checks to mutate current enablement state.
    func preservingEnablement<T>(_ body: () -> T) -> T {
        guard !applicableDirectives.isEmpty else {
            return body()
        }
        let state = (disabled, options, tempOptions)
        defer { (disabled, options, tempOptions) = state }
        return body()
    }

    private struct Directive {
        var type: DirectiveType
        var toggle: Bool
        var line: Int
        var index: Int // Index of token in the line

        func applies(to rule: FormatRule?) -> Bool {
            guard let rule else {
                return false
            }
            switch type {
            case let .enable(rules), let .disable(rules):
                return rules.contains("all") || !rules.isDisjoint(with: FormatRules.directiveNames(for: rule))
            case .options:
                return false
            }
        }
    }

    private enum DirectiveType {
        case enable(rules: Set<String>)
        case disable(rules: Set<String>)
        case options(FormatOptions)
    }

    private func directiveRuleNames(in string: String) -> Set<String> {
        let wordCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        return Set(string.components(separatedBy: wordCharacters.inverted)
            .filter { !$0.isEmpty }
            .map { $0.lowercased() })
    }

    private func processDirectives() {
        // Should only be run once
        assert(directives.isEmpty)

        var cumulativeOptions = options
        var line = 1, lineIndex = 0, tokenIndex = 0
        for (i, token) in tokens.enumerated() {
            switch token {
            case let .linebreak(_, ln):
                line = ln + 1
                lineIndex = i
                tokenIndex = 0
            case .startOfScope("//"):
                tokenIndex = 0
            case .startOfScope("/*"):
                tokenIndex = i - lineIndex
            case let .commentBody(comment):
                guard let range = comment.range(of: "swiftformat:") else {
                    continue
                }
                let comment = String(comment[range.upperBound...])
                var parts = ArraySlice(comment.components(separatedBy: " "))
                parts = parts[0].components(separatedBy: ":") + [parts[1...].joined(separator: " ")]
                guard let directive = parts.popFirst(), !directive.isEmpty else {
                    return fatalError("Expected directive after 'swiftformat:' prefix", at: i)
                }
                let toggle: Bool
                switch parts.first {
                case "next":
                    // Use the number of the linebreak that ends this line, since a linebreak
                    // inserted above the comment by an earlier pass repeats a line number
                    if let linebreakIndex = index(of: .linebreak, after: i),
                       case let .linebreak(_, ln) = tokens[linebreakIndex]
                    {
                        line = ln + 1
                    } else {
                        line += 1
                    }
                    tokenIndex = 0
                    toggle = false
                    parts.removeFirst()
                case "previous":
                    line -= 1
                    tokenIndex = 0
                    toggle = false
                    parts.removeFirst()
                case "this":
                    tokenIndex = 0
                    toggle = false
                    parts.removeFirst()
                default:
                    toggle = true
                }
                let args = parts.joined(separator: ":")
                let type: DirectiveType
                switch directive {
                case "options":
                    do {
                        let args = try preprocessArguments(
                            parseArguments(args),
                            formattingArguments + internalArguments,
                            unknownOptions: cumulativeOptions.unknownOptions,
                            logger: logger
                        )
                        if let arg = args["1"] {
                            throw FormatError.options("Unknown option \(arg)")
                        }
                        var options = Options(formatOptions: cumulativeOptions)
                        try options.addArguments(args, in: "", logger: logger)
                        if toggle {
                            cumulativeOptions = options.formatOptions ?? cumulativeOptions
                            type = .options(cumulativeOptions)
                        } else {
                            type = .options(options.formatOptions ?? cumulativeOptions)
                        }
                    } catch {
                        return fatalError("\(error)", at: i)
                    }
                case "disable":
                    type = .disable(rules: directiveRuleNames(in: args))
                case "enable":
                    type = .enable(rules: directiveRuleNames(in: args))
                case "sort":
                    // TODO: treat sort:next/previous/this as an error
                    // TODO: handle sort the same way as other directives
                    continue
                default:
                    return fatalError("Unknown directive 'swiftformat:\(directive)'", at: i)
                }
                directives.append(.init(type: type, toggle: toggle, line: line, index: tokenIndex))
            default:
                continue
            }
        }
    }

    /// Update `isEnabled` based on directives around the specified index
    func updateEnablement(at index: Int) {
        // Kept separate since this is called for every line, and most files don't contain directives
        if !applicableDirectives.isEmpty {
            applyDirectives(at: index)
        }
    }

    private func applyDirectives(at index: Int) {
        let physicalLine: Int
        if case let .linebreak(_, line) = tokens[index] {
            physicalLine = line + 1
        } else if let linebreakIndex = tokens[..<index].lastIndex(where: { $0.isLinebreak }),
                  case let .linebreak(_, line) = tokens[linebreakIndex]
        {
            physicalLine = line + 1
        } else {
            physicalLine = 1
        }
        let hasApplicableLineDirective = applicableDirectives.contains { directive in
            guard !directive.toggle, directive.line == physicalLine else {
                return false
            }
            if case .options = directive.type {
                return true
            }
            return directive.applies(to: currentRule)
        }

        let enablementIndex: Int
        if tokens[index].isLinebreak,
           !hasApplicableLineDirective,
           containsMultilineStringLiteral,
           // Stop at ordinary code instead of scanning the entire enclosing scope on every line.
           let startIndex = self.index(before: index, where: {
               !$0.isSpaceOrLinebreak && !$0.isStringBody && !$0.isEndOfScope
           }),
           tokens[startIndex].isMultilineStringDelimiter
        {
            enablementIndex = startIndex
        } else {
            enablementIndex = index
        }

        let line, tokenIndex: Int
        switch tokens[enablementIndex] {
        case let .linebreak(_, ln):
            line = ln + 1
            tokenIndex = 0
        default:
            if let i = tokens[..<enablementIndex].lastIndex(where: { $0.isLinebreak }),
               case let .linebreak(_, ln) = tokens[i]
            {
                line = ln + 1
                tokenIndex = enablementIndex - i - 1
            } else {
                line = 1
                tokenIndex = enablementIndex
            }
        }

        var disabledCount = 0
        var disabledNext = 0
        for directive in applicableDirectives {
            if directive.line > line || (directive.line == line && directive.index > tokenIndex) {
                break
            }
            if let tempOptions {
                options = tempOptions
                self.tempOptions = nil
            }
            switch directive.type {
            case .enable where directive.applies(to: currentRule):
                if directive.toggle {
                    disabledCount -= 1
                } else if directive.line == line {
                    disabledNext -= 1
                } else {
                    disabledNext = 0
                }
            case .disable where directive.applies(to: currentRule):
                if directive.toggle {
                    disabledCount += 1
                } else if directive.line == line {
                    disabledNext += 1
                } else {
                    disabledNext = 0
                }
            case let .options(options):
                if !directive.toggle {
                    if directive.line != line {
                        continue
                    }
                    tempOptions = self.options
                }
                self.options = options
            case .disable, .enable:
                continue
            }
        }
        disabled = disabledCount + disabledNext > 0
    }

    // MARK: change tracking

    /// Change record
    public struct Change: Equatable {
        public let line: Int
        public let rule: FormatRule
        public let filePath: String?
        public let isMove: Bool

        public var help: String {
            stripMarkdown(rule.help).replacingOccurrences(of: "\n", with: " ")
        }

        public func description(asError: Bool) -> String {
            "\(filePath ?? ""):\(line):1: \(asError ? "error" : "warning"): (\(rule.name)) \(help)"
        }
    }

    /// Changes made
    public private(set) var changes = [Change]()

    /// Should formatter track changes?
    private let trackChanges: Bool

    private func trackChange(at index: Int, isMove: Bool = false) {
        guard trackChanges, range?.contains(index) != false else { return }
        changes.append(Change(
            line: originalLine(at: index),
            rule: currentRule ?? .none,
            filePath: options.fileInfo.filePath,
            isMove: isMove
        ))
    }

    /// Changes made by a single call to the body of a `forEachToken` loop, while formatting a range.
    private struct Edit {
        /// The state before the first change
        let range: Range<Int>
        let changeCount: Int
        let enumerationIndex: Int
        let references: [(AutoUpdatingReference, ClosedRange<Int>)]

        /// The range of the new tokens and the tokens that they replaced, for each change
        var replacements = [(Range<Int>, [Token])]()
        var isInsideRange = false
        var isOutsideRange = false
    }

    private var recordsEdits = false
    private var currentEdit: Edit?

    /// Must be called before replacing the tokens in the given range. Does nothing unless formatting a range.
    private func recordReplacement(of oldRange: Range<Int>, with newTokens: ArraySlice<Token>) {
        guard recordsEdits, let range, tokens[oldRange] != newTokens else { return }

        var edit = currentEdit ?? Edit(
            range: range,
            changeCount: changes.count,
            enumerationIndex: enumerationIndex,
            references: autoUpdatingReferences.values.compactMap(\.reference).map { ($0, $0.range) }
        )
        currentEdit = nil // Avoids copying `replacements`
        let index = oldRange.lowerBound
        let isWhitespace = tokens[oldRange].allSatisfy(\.isSpaceOrLinebreak) && newTokens.allSatisfy(\.isSpaceOrLinebreak)
        // Copy the replaced tokens, because a slice would keep all of the old tokens in memory
        edit.replacements.append((index ..< index + newTokens.count, Array(tokens[oldRange])))
        if range.contains(index) {
            edit.isInsideRange = true
        } else if index == range.upperBound, oldRange.isEmpty, edit.isInsideRange || !isWhitespace {
            // Code added to the end of the range is part of the range
            edit.isInsideRange = true
        } else if !isWhitespace {
            edit.isOutsideRange = true
        }
        currentEdit = edit
    }

    private func updateRange(at index: Int, delta: Int) {
        autoUpdatingReferences.updateRanges(at: index, delta: delta)

        guard var startIndex = range?.lowerBound, var endIndex = range?.upperBound else {
            return
        }

        if index < startIndex {
            startIndex += delta
            endIndex += delta
        } else if index < endIndex || (index == endIndex && delta > 0 && currentEdit?.isInsideRange == true) {
            endIndex += delta
        } else {
            return
        }

        // Defend against a potential crash if `endIndex` is less than `startIndex`
        range = startIndex ..< max(startIndex, endIndex)
    }

    // MARK: errors and warnings

    private(set) var errors = [FormatError]()

    func fatalError(_ error: String, at tokenIndex: AnyIndex) {
        let line = originalLine(at: tokenIndex.index)
        var message: String
        if let range = error.range(of: ". Valid options") ?? error.range(of: ". Did you mean") {
            message = "\(error[..<range.lowerBound]) on line \(line)\(error[range.lowerBound...])"
        } else {
            message = "\(error) on line \(line)"
        }

        if let currentRuleName = currentRule?.name {
            message = "[\(currentRuleName)] \(message)"
        }

        errors.append(.parsing(message))
        ruleDisabled = true
    }
}

public extension Formatter {
    // MARK: access and mutation

    /// Returns the token at the specified index, or nil if index is invalid
    func token(at index: AnyIndex) -> Token? {
        guard tokens.indices.contains(index.index) else { return nil }
        return tokens[index.index]
    }

    /// Returns the tokens at the specified range, or nil if range is invalid
    func tokens(in range: AnyClosedRange) -> ArraySlice<Token>? {
        guard tokens.indices.contains(range.lowerBound),
              tokens.indices.contains(range.upperBound)
        else { return nil }

        return tokens[range.range]
    }

    /// Replaces the token at the specified index with one or more new tokens
    func replaceToken(at index: AnyIndex, with tokens: ArraySlice<Token>) {
        if tokens.isEmpty {
            removeToken(at: index.index)
        } else if let token = tokens.first {
            replaceToken(at: index.index, with: token)
            insert(tokens.dropFirst(), at: index.index + 1)
        }
    }

    /// Replaces the token at the specified index with one or more new tokens
    func replaceToken(at index: AnyIndex, with tokens: [Token]) {
        replaceToken(at: index.index, with: ArraySlice(tokens))
    }

    /// Replaces the token at the specified index with a new token
    func replaceToken(at index: AnyIndex, with token: Token) {
        replaceToken(at: index.index, with: token, isMove: false)
    }

    /// Replaces the token at the specified index with a new token
    private func replaceToken(at index: AnyIndex, with token: Token, isMove: Bool) {
        recordReplacement(of: index.index ..< index.index + 1, with: [token])
        if trackChanges, token.string != tokens[index.index].string {
            trackChange(at: index.index, isMove: isMove)
        }
        tokens[index.index] = token
        distinctTokens?.insert(token)
        mutationCount += 1
    }

    /// Replaces the tokens in the specified range with new tokens
    @discardableResult
    func replaceTokens(in range: Range<Int>, with tokens: ArraySlice<Token>) -> Int {
        replaceTokens(in: range, with: tokens, isMove: false)
    }

    /// Replaces the tokens in the specified range with new tokens
    @discardableResult
    private func replaceTokens(in range: Range<Int>, with tokens: ArraySlice<Token>, isMove: Bool) -> Int {
        let max = min(range.count, tokens.count)
        for i in 0 ..< max {
            replaceToken(at: range.lowerBound + i, with: tokens[tokens.startIndex + i], isMove: isMove)
        }
        if range.count > max {
            for index in range.dropFirst(max).reversed() {
                removeToken(at: index, isMove: isMove)
            }
        } else if tokens.count > max {
            insert(tokens.dropFirst(max), at: range.lowerBound + max, isMove: isMove)
        }
        return tokens.count - range.count
    }

    /// Replaces the tokens in the specified range with new tokens
    @discardableResult
    func replaceTokens(in range: Range<Int>, with tokens: [Token]) -> Int {
        replaceTokens(in: range, with: ArraySlice(tokens))
    }

    /// Replaces the tokens in the specified range with a new token
    @discardableResult
    func replaceTokens(in range: Range<Int>, with token: Token) -> Int {
        switch range.count {
        case 1:
            replaceToken(at: range.lowerBound, with: token)
        case 0:
            insert(token, at: range.lowerBound)
        default:
            replaceToken(at: range.lowerBound, with: token)
            removeTokens(in: range.dropFirst())
        }
        return 1 - range.count
    }

    /// Replaces the tokens in the specified range with new tokens
    @discardableResult
    func replaceTokens(in range: AnyClosedRange, with tokens: ArraySlice<Token>) -> Int {
        replaceTokens(in: range.lowerBound ..< range.upperBound + 1, with: tokens)
    }

    /// Replaces the tokens in the specified closed range with new tokens
    @discardableResult
    func replaceTokens(in range: AnyClosedRange, with tokens: [Token]) -> Int {
        replaceTokens(in: range.lowerBound ..< range.upperBound + 1, with: tokens)
    }

    /// Replaces the tokens in the specified closed range with a new token
    @discardableResult
    func replaceTokens(in range: AnyClosedRange, with token: Token) -> Int {
        replaceTokens(in: range.lowerBound ..< range.upperBound + 1, with: token)
    }

    /// Replaces all of the tokens in the given range with the given new tokens,
    /// diffing the lines and tracking lines that move without changes.
    func diffAndReplaceTokens(in rangeToUpdate: AnyClosedRange, with updatedTokens: [Token]) {
        guard #available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *) else {
            // Swift's diffing implementation is only available in macOS 10.15+
            replaceTokens(in: rangeToUpdate, with: updatedTokens)
            return
        }

        // The diffing implementation below is zero-indexed related to the formatter,
        // so the range we diff also needs to be zero-indexed.
        let diffRange = 0 ... rangeToUpdate.upperBound
        let originalTokens = Array(tokens[diffRange])
        let updatedTokens = Array(tokens[0 ..< rangeToUpdate.lowerBound]) + updatedTokens

        let originalLines = originalTokens.lines
        let updatedLines = updatedTokens.lines
        let difference = updatedLines.difference(from: originalLines).inferringMoves()

        for step in difference {
            switch step {
            case let .insert(lineIndex, line, movedFromLineIndex):
                let lineRanges = tokens.lineRanges
                if lineIndex >= lineRanges.count {
                    insert(line, at: tokens.endIndex, isMove: movedFromLineIndex != nil)
                } else {
                    insert(line, at: lineRanges[lineIndex].lowerBound, isMove: movedFromLineIndex != nil)
                }

            case let .remove(lineIndex, _, movedToLineIndex):
                for index in tokens.lineRanges[lineIndex].reversed() {
                    removeToken(at: index, isMove: movedToLineIndex != nil)
                }
            }
        }
    }

    /// Removes the token at the specified index
    func removeToken(at index: AnyIndex) {
        removeToken(at: index, isMove: false)
    }

    private func removeToken(at index: AnyIndex, isMove: Bool) {
        let index = index.index
        recordReplacement(of: index ..< index + 1, with: [])
        trackChange(at: index, isMove: isMove)
        updateRange(at: index, delta: -1)
        tokens.remove(at: index)
        mutationCount += 1
        if enumerationIndex >= index {
            enumerationIndex -= 1
        }
    }

    /// Removes the tokens in the specified range
    func removeTokens(in range: Range<Int>) {
        for index in range.reversed() {
            removeToken(at: index)
        }
    }

    /// Removes the tokens in the specified closed range
    func removeTokens(in range: AnyClosedRange) {
        removeTokens(in: range.lowerBound ..< range.upperBound + 1)
    }

    /// Removes the tokens in the specified set of ranges, that must not overlay
    func removeTokens(in rangesToRemove: [AnyClosedRange]) {
        // We remove the ranges in reverse order, so that removing
        // one range doesn't invalidate the indices of the other ranges
        let rangeRemovalOrder = rangesToRemove
            .sorted(by: { $0.lowerBound < $1.lowerBound })
            .reversed()

        for rangeToRemove in rangeRemovalOrder {
            removeTokens(in: rangeToRemove)
        }
    }

    /// Moves the tokens in the given range to the new index.
    /// Handles additional internal bookkeeping so this change produces
    /// `Formatter.Change`s that represent moves and won't be filtered out
    /// as redundant.
    func moveTokens(in range: AnyClosedRange, to newIndex: AnyIndex) {
        let tokensToMove = tokens[range.range]
        var newIndex = newIndex.index

        for index in range.range.reversed() {
            removeToken(at: index, isMove: true)

            if index < newIndex {
                newIndex -= 1
            }
        }

        insert(ArraySlice(tokensToMove), at: newIndex, isMove: true)
    }

    /// Moves the tokens in the given range to the new index.
    /// Handles additional internal bookkeeping so this change produces
    /// `Formatter.Change`s that represent moves and won't be filtered out
    /// as redundant.
    func moveTokens(in range: Range<Int>, to index: AnyIndex) {
        moveTokens(in: ClosedRange(range), to: index)
    }

    /// Moves the tokens in the given range to the new index.
    /// Handles additional internal bookkeeping so this change produces
    /// `Formatter.Change`s that represent moves and won't be filtered out
    /// as redundant.
    func moveToken(at originalIndex: AnyIndex, to newIndex: AnyIndex) {
        moveTokens(in: originalIndex.index ... originalIndex.index, to: newIndex.index)
    }

    /// Removes the last token
    func removeLastToken() {
        recordReplacement(of: tokens.endIndex - 1 ..< tokens.endIndex, with: [])
        trackChange(at: tokens.endIndex - 1)
        updateRange(at: tokens.endIndex - 1, delta: -1)
        tokens.removeLast()
        mutationCount += 1
    }

    /// Inserts an array of tokens at the specified index
    func insert(_ tokens: ArraySlice<Token>, at index: AnyIndex) {
        insert(tokens, at: index.index, isMove: false)
    }

    private func insert(_ tokens: ArraySlice<Token>, at index: AnyIndex, isMove: Bool) {
        let index = index.index
        if tokens.isEmpty {
            return
        }
        recordReplacement(of: index ..< index, with: tokens)
        updateRange(at: index, delta: tokens.count)
        trackChange(at: index, isMove: isMove) // After updating the range, which may now include the new tokens
        self.tokens.insert(contentsOf: tokens, at: index)
        distinctTokens?.formUnion(tokens)
        mutationCount += 1
        if enumerationIndex >= index {
            enumerationIndex += tokens.count
        }
    }

    /// Inserts an array of tokens at the specified index
    func insert(_ tokens: [Token], at index: AnyIndex) {
        insert(ArraySlice(tokens), at: index)
    }

    /// Inserts a single token at the specified index
    func insert(_ token: Token, at index: AnyIndex) {
        recordReplacement(of: index.index ..< index.index, with: [token])
        updateRange(at: index.index, delta: 1)
        trackChange(at: index.index) // After updating the range, which may now include the new token
        tokens.insert(token, at: index.index)
        distinctTokens?.insert(token)
        mutationCount += 1
        if enumerationIndex >= index.index {
            enumerationIndex += 1
        }
    }

    // MARK: enumeration

    internal func forEachToken(onlyWhereEnabled: Bool, _ body: (Int, Token) -> Void) {
        forEachToken(in: nil, onlyWhereEnabled: onlyWhereEnabled, body)
    }

    /// Loops through each token in the given range, updating `isEnabled` as directives are encountered.
    /// A nil range covers the whole token array, including tokens appended by `body`.
    internal func forEachToken(in range: Range<Int>?, onlyWhereEnabled: Bool, _ body: (Int, Token) -> Void) {
        assert(enumerationIndex == -1, "forEachToken does not support re-entrancy")
        enumerationIndex = max(0, range?.lowerBound ?? 0)
        if enumerationIndex < tokens.count {
            updateEnablement(at: enumerationIndex)
        }
        while enumerationIndex < tokens.count, enumerationIndex < range?.upperBound ?? .max {
            let token = tokens[enumerationIndex]
            switch token {
            case .startOfScope("//"), .startOfScope("/*"), .endOfScope("*/"), .linebreak:
                updateEnablement(at: enumerationIndex)
            default:
                break
            }
            if !onlyWhereEnabled {
                body(enumerationIndex, token) // May mutate enumerationIndex
            } else if isEnabled {
                undoingPartialEdits {
                    body(enumerationIndex, token) // May mutate enumerationIndex
                }
            }
            enumerationIndex += 1
        }
        enumerationIndex = -1
    }

    /// Calls `body`, and undoes its changes if they affect code on both sides of the edge of the formatting range.
    ///
    /// Changes outside of the range are discarded once all of the rules have been applied. If a rule makes
    /// a single edit that is only partly inside the range, keeping that part can lose code or break the file.
    /// It is safe to discard changes that only affect whitespace, like the linebreak after the range.
    private func undoingPartialEdits(_ body: () -> Void) {
        recordsEdits = range != nil
        body()
        recordsEdits = false

        guard let edit = currentEdit else { return }
        currentEdit = nil

        // Avoid comparing all of the tokens after every edit
        guard edit.isInsideRange, edit.isOutsideRange, let newRange = range else { return }
        var oldTokens = tokens
        for (range, replacedTokens) in edit.replacements.reversed() {
            oldTokens.replaceSubrange(range, with: replacedTokens)
        }

        // Tokens may have been replaced with the same tokens
        guard !tokens[..<newRange.lowerBound].isEqualIgnoringWhitespace(to: oldTokens[..<edit.range.lowerBound]) ||
            !tokens[newRange.upperBound...].isEqualIgnoringWhitespace(to: oldTokens[edit.range.upperBound...])
        else { return }

        tokens = oldTokens
        range = edit.range
        mutationCount += 1
        changes.removeSubrange(edit.changeCount...)
        enumerationIndex = edit.enumerationIndex
        for (reference, range) in edit.references {
            reference.range = range
        }
    }

    /// Loops through each token in the array. It is safe to mutate the token
    /// array inside the body block, but note that the index and token arguments
    /// may not reflect the current token any more after a mutation
    func forEachToken(_ body: (Int, Token) -> Void) {
        forEachToken(onlyWhereEnabled: true, body)
    }

    /// As above, but only loops through tokens that match the specified filter block
    func forEachToken(where matching: (Token) -> Bool, _ body: (Int, Token) -> Void) {
        guard applicableDirectives.isEmpty else {
            forEachToken { index, token in
                if matching(token) {
                    body(index, token)
                }
            }
            return
        }

        // Without any directives to apply we can skip directly to the next matching token
        assert(enumerationIndex == -1, "forEachToken does not support re-entrancy")
        enumerationIndex = 0
        while enumerationIndex < tokens.count,
              let index = tokens[enumerationIndex...].firstIndex(where: matching)
        {
            enumerationIndex = index
            if isEnabled {
                undoingPartialEdits {
                    body(index, tokens[index]) // May mutate enumerationIndex
                }
            }
            enumerationIndex += 1
        }
        enumerationIndex = -1
    }

    /// As above, but only loops through tokens with the specified type and string
    func forEach(_ token: Token, _ body: (Int, Token) -> Void) {
        // Most files don't contain most tokens, so avoid searching for them
        if applicableDirectives.isEmpty, !mayContain(token) {
            return
        }
        forEachToken(where: { $0 == token }, body)
    }

    /// As above, but only loops through tokens with the specified type and string
    func forEach(_ type: TokenType, _ body: (Int, Token) -> Void) {
        forEachToken(where: { $0.is(type) }, body)
    }

    // MARK: utilities

    /// Returns the index of the next token in the specified range that matches the block
    func index(in range: CountableRange<Int>, where matches: (Token) -> Bool) -> Int? {
        // This is called very frequently, so use a local copy of `tokens` to avoid an exclusivity check
        // for each token, and only compare the contents of tokens that can start or end a scope.
        let tokens = tokens
        let range = range.clamped(to: 0 ..< tokens.count)
        var scopeStack: [Token] = []
        for i in range {
            let token = tokens[i]
            switch token {
            case .startOfScope:
                if scopeStack.isEmpty, matches(token) {
                    return i
                }
                scopeStack.append(token)
            case let .endOfScope(string):
                // TODO: find a better way to deal with this special case
                if string == "#endif" {
                    while let scope = scopeStack.last, scope != .startOfScope("#if") {
                        scopeStack.removeLast()
                    }
                }
                if let scope = scopeStack.last, token.isEndOfScope(scope) {
                    scopeStack.removeLast()
                } else if scopeStack.last == .startOfScope("#if"), token.isSwitchCaseOrDefault {
                    continue
                } else if scopeStack.isEmpty, matches(token) {
                    return i
                } else {
                    return nil
                }
            case .linebreak:
                if let scope = scopeStack.last, token.isEndOfScope(scope) {
                    scopeStack.removeLast()
                }
                if scopeStack.isEmpty, matches(token) {
                    return i
                }
            default:
                if scopeStack.isEmpty, matches(token) {
                    return i
                }
            }
        }
        return nil
    }

    /// Returns the index of the next token at the current scope that matches the block
    func index(after index: AnyIndex, where matches: (Token) -> Bool) -> Int? {
        guard index.index < tokens.count else { return nil }
        return self.index(in: index.index + 1 ..< tokens.count, where: matches)
    }

    /// Returns the index of the next matching token in the specified range
    func index(of token: Token, in range: CountableRange<Int>) -> Int? {
        index(in: range, where: { $0 == token })
    }

    /// Returns the index of the next matching token in the specified range
    func index(of token: Token, in range: AnyClosedRange) -> Int? {
        index(in: Range(range.range), where: { $0 == token })
    }

    /// Returns the index of the next matching token at the current scope
    func index(of token: Token, after index: AnyIndex) -> Int? {
        self.index(after: index.index, where: { $0 == token })
    }

    /// Returns the index of the next token in the specified range of the specified type
    func index(of type: TokenType, in range: CountableRange<Int>, if matches: (Token) -> Bool = { _ in true }) -> Int? {
        index(in: range, where: { $0.is(type) }).flatMap { matches(tokens[$0]) ? $0 : nil }
    }

    /// Returns the index of the next token at the current scope of the specified type
    func index(of type: TokenType, after index: AnyIndex, if matches: (Token) -> Bool = { _ in true }) -> Int? {
        self.index(after: index, where: { $0.is(type) }).flatMap { matches(tokens[$0]) ? $0 : nil }
    }

    /// Returns the next token at the current scope that matches the block
    func nextToken(after index: AnyIndex, where matches: (Token) -> Bool = { _ in true }) -> Token? {
        self.index(after: index, where: matches).map { tokens[$0] }
    }

    /// Returns the next token at the current scope of the specified type
    func next(_ type: TokenType, after index: AnyIndex, if matches: (Token) -> Bool = { _ in true }) -> Token? {
        self.index(of: type, after: index, if: matches).map { tokens[$0] }
    }

    /// Returns the next token in the specified range of the specified type
    func next(_ type: TokenType, in range: CountableRange<Int>, if matches: (Token) -> Bool = { _ in true }) -> Token? {
        index(of: type, in: range, if: matches).map { tokens[$0] }
    }

    /// Returns the index of the last token in the specified range that matches the block
    func lastIndex(in range: CountableRange<Int>, where matches: (Token) -> Bool) -> Int? {
        // As above, avoid an exclusivity check for each token
        let tokens = tokens
        let range = range.clamped(to: 0 ..< tokens.count)
        var linebreakEncountered = false
        var scopeStack: [Token] = []
        // Whether the innermost scope is one where `case`, `default` and `:` tokens aren't balanced
        func isInUnbalancedScope() -> Bool {
            guard case let .endOfScope(string)? = scopeStack.last else { return false }
            return string == "}" || string == "#endif"
        }
        for i in range.reversed() {
            let token = tokens[i]
            switch token {
            case .startOfScope(":") where isInUnbalancedScope():
                break
            case .startOfScope where scopeStack.last?.isEndOfScope(token) == true:
                scopeStack.removeLast()
            case .startOfScope("//") where linebreakEncountered:
                linebreakEncountered = false
            case .startOfScope where matches(token):
                return i
            case .startOfScope("//") where self.token(at: range.upperBound)?.isLinebreak == true:
                break
            case .startOfScope:
                return nil
            case _ where scopeStack.isEmpty && matches(token):
                return i
            case .linebreak:
                linebreakEncountered = true
            case .endOfScope:
                if !token.isSwitchCaseOrDefault || !isInUnbalancedScope() {
                    scopeStack.append(token)
                }
            default:
                break
            }
        }
        return nil
    }

    /// Returns the index of the previous token at the current scope that matches the block
    func index(before index: AnyIndex, where matches: (Token) -> Bool) -> Int? {
        guard index.index > 0 else { return nil }
        return lastIndex(in: 0 ..< index.index, where: matches)
    }

    /// Returns the index of the last matching token in the specified range
    func lastIndex(of token: Token, in range: CountableRange<Int>) -> Int? {
        lastIndex(in: range, where: { $0 == token })
    }

    /// Returns the index of the previous matching token at the current scope
    func index(of token: Token, before index: AnyIndex) -> Int? {
        self.index(before: index, where: { $0 == token })
    }

    /// Returns the index of the last token in the specified range of the specified type
    func lastIndex(of type: TokenType, in range: CountableRange<Int>, if matches: (Token) -> Bool = { _ in true }) -> Int? {
        lastIndex(in: range, where: { $0.is(type) }).flatMap { matches(tokens[$0]) ? $0 : nil }
    }

    /// Returns the index of the previous token at the current scope of the specified type
    func index(of type: TokenType, before index: AnyIndex, if matches: (Token) -> Bool = { _ in true }) -> Int? {
        let previousIndex = type == .startOfScope
            ? indexOfEnclosingScope(before: index.index)
            : self.index(before: index, where: { $0.is(type) })
        return previousIndex.flatMap { matches(tokens[$0]) ? $0 : nil }
    }

    /// Returns the index of the start of the scope that contains the given index.
    /// Searches one line at a time, and caches the result for the closest linebreak in the scope,
    /// so that looking up the scope of each element in a long list doesn't search the whole list each time.
    private func indexOfEnclosingScope(before index: Int) -> Int? {
        if derivedCaches.enclosingScopes.mutationCount != mutationCount {
            derivedCaches.enclosingScopes = (mutationCount, [:])
        }
        var closestLinebreak: Int?
        var enclosingScope: Int?
        var searchIndex = index
        while searchIndex > 0 {
            // Later searches start with the linebreak that the previous search ended at
            var isFirstLinebreak = closestLinebreak != nil
            guard let match = lastIndex(in: 0 ..< searchIndex, where: { token in
                guard token.isLinebreak else { return token.isStartOfScope }
                defer { isFirstLinebreak = false }
                return !isFirstLinebreak
            }) else { break }

            guard tokens[match].isLinebreak else {
                enclosingScope = match
                break
            }
            if let cachedScope = derivedCaches.enclosingScopes.value[match] {
                enclosingScope = cachedScope
                break
            }
            closestLinebreak = closestLinebreak ?? match
            searchIndex = match + 1
        }
        if let closestLinebreak {
            derivedCaches.enclosingScopes.value[closestLinebreak] = .some(enclosingScope)
        }
        return enclosingScope
    }

    /// Returns the previous token at the current scope that matches the block
    func lastToken(before index: AnyIndex, where matches: (Token) -> Bool) -> Token? {
        self.index(before: index, where: matches).map { tokens[$0] }
    }

    /// Returns the previous token at the current scope of the specified type
    func last(_ type: TokenType, before index: AnyIndex, if matches: (Token) -> Bool = { _ in true }) -> Token? {
        self.index(of: type, before: index, if: matches).map { tokens[$0] }
    }

    /// Returns the previous token in the specified range of the specified type
    func last(_ type: TokenType, in range: CountableRange<Int>, if matches: (Token) -> Bool = { _ in true }) -> Token? {
        lastIndex(of: type, in: range, if: matches).map { tokens[$0] }
    }

    /// Inserts a linebreak at the specified index
    func insertLinebreak(at index: AnyIndex) {
        insert(linebreakToken(for: index), at: index)
    }

    /// Either modifies or removes the existing space token at the specified
    /// index, or inserts a new one if there is not already a space token present.
    /// Returns the number of tokens inserted or removed
    @discardableResult
    func insertSpace(_ space: String, at index: AnyIndex) -> Int {
        let index = index.index
        if case let .space(current)? = token(at: index) {
            if space.isEmpty {
                removeToken(at: index)
                return -1 // Removed 1 token
            }
            if !current.utf8.elementsEqual(space.utf8) {
                replaceToken(at: index, with: .space(space))
            }
        } else if !space.isEmpty {
            insert(.space(space), at: index)
            return 1 // Inserted 1 token
        }
        return 0 // Inserted 0 tokens
    }

    /// As above, but only if formatting is enabled
    @discardableResult
    internal func insertSpaceIfEnabled(_ space: String, at index: Int) -> Int {
        isEnabled ? insertSpace(space, at: index) : 0
    }

    /// Returns the original line number at the specified index
    func originalLine(at index: Int) -> OriginalLine {
        for token in tokens[0 ..< index].reversed() {
            if case let .linebreak(_, line) = token {
                return line + 1
            }
        }
        return 1
    }

    /// Indents before the token with the appropriate amount of indentation. Returns difference in tokens.
    @discardableResult
    func wrapLine(before tokenIndex: Int) -> Int {
        wrapLine(before: tokenIndex, indent: currentIndentForLine(at: tokenIndex))
    }

    /// Wraps before the token using the specified indentation. Returns difference in tokens.
    @discardableResult
    internal func wrapLine(before tokenIndex: Int, indent: String) -> Int {
        var result = 0
        result += insertSpace(indent, at: tokenIndex)
        insertLinebreak(at: tokenIndex)
        result += 1

        // Remove any trailing whitespace that is now orphaned on the previous line
        if tokens[tokenIndex - 1].is(.space) {
            removeToken(at: tokenIndex - 1)
            result -= 1
        }
        return result
    }

    /// Removes linebreaks and space before the token, but not if a line comment is encountered. Returns difference in tokens.
    @discardableResult
    func unwrapLine(before tokenIndex: Int, preservingComments: Bool) -> Int {
        // search backward and replace whitespace with a single " "
        // if we find a line comment (// ...) do not make this change
        let tokenType = preservingComments ? TokenType.nonSpaceOrLinebreak : TokenType.nonSpaceOrCommentOrLinebreak
        guard let notWhitespace = index(of: tokenType, before: tokenIndex) else { return 0 }
        if preservingComments, tokens[notWhitespace].isCommentBody {
            return 0
        }

        // Don't unwrap if the resulting line would exceed `maxWidth`, since this could cause conflicts with the `wrap` rule.
        let previousLineWidth = lineLength(at: notWhitespace)
        let unwrappedLineWidth = lineLength(at: tokenIndex)
        if options.maxWidth != 0, previousLineWidth + unwrappedLineWidth > options.maxWidth {
            return 0
        }

        let rangeToReplace = (notWhitespace + 1) ..< tokenIndex
        return replaceTokens(in: rangeToReplace, with: [.space(" ")])
    }

    /// Returns a linebreak token suitable for insertion at the specified index
    func linebreakToken(for index: AnyIndex) -> Token {
        let index = index.index
        let lineNumber: Int
        if case let .linebreak(_, index)? = token(at: index) {
            lineNumber = index
        } else {
            lineNumber = originalLine(at: index)
        }
        return .linebreak(options.linebreak, lineNumber)
    }

    /// Formatting linebreaks
    /// Setting `linebreaksCount` linebreaks in `indexes`
    func leaveOrSetLinebreaksInIndexes(_ indexes: Set<Int>, linebreaksCount: Int) {
        var alreadyHasLinebreaksCount = 0
        for index in indexes {
            guard let token = token(at: index) else {
                return
            }
            if token.isLinebreak {
                if alreadyHasLinebreaksCount == linebreaksCount {
                    removeToken(at: index)
                } else {
                    alreadyHasLinebreaksCount += 1
                }
            }
        }
        if alreadyHasLinebreaksCount != linebreaksCount,
           let firstIndex = indexes.first
        {
            insertLinebreak(at: firstIndex)
        }
    }

    /// Registers the given reference to receive range updates as tokens are modified
    /// in this formatter. The registration is automatically cleared after the reference
    /// is deallocated.
    internal func registerAutoUpdatingReference(_ reference: AutoUpdatingReference) {
        autoUpdatingReferences[ObjectIdentifier(reference)] = WeakAutoUpdatingReference(reference: reference)
    }

    /// Unregisters the given reference so it will no longer be notified of modifications.
    internal func unregisterAutoUpdatingReference(_ reference: AutoUpdatingReference) {
        autoUpdatingReferences[ObjectIdentifier(reference)] = nil
    }
}

private extension ArraySlice<Token> {
    func isEqualIgnoringWhitespace(to other: ArraySlice<Token>) -> Bool {
        lazy.filter { !$0.isSpaceOrLinebreak }.elementsEqual(other.lazy.filter { !$0.isSpaceOrLinebreak })
    }
}

private extension Token {
    /// Whether this token is likely to occur many times in a file, unlike e.g. comments and line numbers
    var isTrackedAsDistinct: Bool {
        switch self {
        case .keyword, .identifier, .operator, .delimiter, .startOfScope, .endOfScope:
            return true
        case .number, .linebreak, .stringBody, .space, .commentBody, .error:
            return false
        }
    }
}

extension String {
    /// https://stackoverflow.com/a/32306142
    func ranges(of string: some StringProtocol, options: String.CompareOptions = []) -> [Range<Index>] {
        var result: [Range<Index>] = []
        var startIndex = startIndex
        while startIndex < endIndex, let range = self[startIndex...].range(of: string, options: options) {
            result.append(range)
            startIndex = range.lowerBound < range.upperBound ? range.upperBound :
                index(range.lowerBound, offsetBy: 1, limitedBy: endIndex) ?? endIndex
        }
        return result
    }
}

extension Collection<Token> {
    /// Ranges of lines within this array of tokens
    var lineRanges: [ClosedRange<Index>] {
        lineRanges(isLinebreak: \.isLinebreak)
    }

    /// All of the lines within this array of tokens
    var lines: [SubSequence] {
        lineRanges.map { lineRange in
            self[lineRange]
        }
    }
}

extension String {
    /// Ranges of lines within this string
    var lineRanges: [ClosedRange<Index>] {
        lineRanges(isLinebreak: { $0 == "\n" })
    }
}

private extension Collection {
    func lineRanges(isLinebreak: (Element) -> Bool) -> [ClosedRange<Index>] {
        var lineRanges: [ClosedRange<Index>] = []
        var currentLine: ClosedRange<Index>?

        for (index, token) in zip(indices, self) {
            if currentLine == nil {
                currentLine = index ... index
            } else {
                currentLine = currentLine!.lowerBound ... index
            }

            if isLinebreak(token) {
                lineRanges.append(currentLine!)
                currentLine = nil
            }
        }

        if let currentLine {
            lineRanges.append(currentLine)
        }

        return lineRanges
    }
}

/// A type that references an auto-updating subrange of indicies in a `Formatter`
protocol AutoUpdatingReference: AnyObject {
    var range: ClosedRange<Int> { get set }
}

private struct WeakAutoUpdatingReference {
    weak var reference: AutoUpdatingReference?
}

/// Either an `Int` or an `AutoUpdatingIndex`
public protocol AnyIndex {
    var index: Int { get }
}

extension Int: AnyIndex {
    public var index: Int {
        self
    }
}

/// An auto-updating index within an associated `Formatter`
final class AutoUpdatingIndex: AutoUpdatingReference, AnyIndex, Equatable, CustomStringConvertible {
    var index: Int
    let formatter: Formatter

    var range: ClosedRange<Int> {
        get { index ... index }
        set { index = newValue.lowerBound }
    }

    var description: String {
        index.description
    }

    init(index: Int, formatter: Formatter) {
        self.index = index
        self.formatter = formatter
        formatter.registerAutoUpdatingReference(self)
    }

    deinit {
        formatter.unregisterAutoUpdatingReference(self)
    }

    static func == (lhs: AutoUpdatingIndex, rhs: AutoUpdatingIndex) -> Bool {
        lhs.index == rhs.index
    }
}

/// Either a `ClosedRange` or an `AutoUpdatingRange`
public protocol AnyClosedRange {
    var range: ClosedRange<Int> { get }
}

public extension AnyClosedRange {
    var lowerBound: Int {
        range.lowerBound
    }

    var upperBound: Int {
        range.upperBound
    }
}

extension ClosedRange<Int>: AnyClosedRange {
    public var range: ClosedRange<Int> {
        self
    }
}

/// An auto-updating subrange of indicies in a `Formatter`
final class AutoUpdatingRange: AutoUpdatingReference, AnyClosedRange, Equatable, CustomStringConvertible {
    var range: ClosedRange<Int>
    private weak var formatter: Formatter?

    var description: String {
        range.description
    }

    init(range: ClosedRange<Int>, formatter: Formatter) {
        self.range = range
        self.formatter = formatter
        formatter.registerAutoUpdatingReference(self)
    }

    deinit {
        formatter?.unregisterAutoUpdatingReference(self)
    }

    static func == (lhs: AutoUpdatingRange, rhs: AutoUpdatingRange) -> Bool {
        lhs.range == rhs.range
    }
}

extension Array {
    subscript(range: AutoUpdatingRange) -> ArraySlice<Element> {
        get { self[range.range] }
        set { self[range.range] = newValue }
    }

    subscript(index: AutoUpdatingIndex) -> Element {
        get { self[index.index] }
        set { self[index.index] = newValue }
    }
}

extension [ObjectIdentifier: WeakAutoUpdatingReference] {
    /// Updates the `range` value of the index references in this dictionary
    /// to account for the given addition or removal of tokens.
    mutating func updateRanges(at modifiedIndex: Int, delta: Int) {
        for (key, weakReference) in self {
            guard let reference = weakReference.reference else {
                // If we encounter a reference that no longer exists
                // (the weak reference is nil), clean up the entry.
                self[key] = nil
                continue
            }

            var startIndex = reference.range.lowerBound
            var endIndex = reference.range.upperBound

            if modifiedIndex < startIndex {
                startIndex += delta
                endIndex += delta
            } else if modifiedIndex <= endIndex {
                endIndex += delta
            } else {
                // The modification comes after this declaration
                // so doesn't invalidate the indices.
            }

            // Defend against a potential crash here if `endIndex` is less than `startIndex`.
            guard startIndex <= endIndex else {
                reference.range = startIndex ... startIndex
                continue
            }

            reference.range = startIndex ... endIndex
        }
    }
}

extension Int {
    /// Creates a dynamic auto-updating index value from this existing index value,
    /// tracking token changes in the given formatter.
    func autoUpdating(in formatter: Formatter) -> AutoUpdatingIndex {
        AutoUpdatingIndex(index: self, formatter: formatter)
    }
}

extension ClosedRange<Int> {
    /// Creates a dynamic auto-updating range value from this existing range value,
    /// tracking token changes in the given formatter.
    func autoUpdating(in formatter: Formatter) -> AutoUpdatingRange {
        AutoUpdatingRange(range: self, formatter: formatter)
    }
}
