//
//  WrapSingleLineStrings.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 9/30/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Convert single-line string literals that exceed the configured maximum width to multiline strings.
    static let wrapSingleLineStrings = FormatRule(
        help: "Wrap single-line string literals that exceed the specified `--max-width`.",
        disabledByDefault: true,
        orderAfter: [.indent],
        sharedOptions: ["max-width", "indent", "indent-strings", "tab-width", "linebreaks", "asset-literals", "trim-whitespace", "wrap-string-interpolation"]
    ) { formatter in
        guard formatter.options.maxWidth > 0 else {
            return
        }

        formatter.forEach(.startOfScope) { startIndex, token in
            guard token.isStringDelimiter, !token.isMultilineStringDelimiter else {
                return
            }
            formatter.wrapSingleLineString(at: startIndex)
        }
    } examples: {
        #"""
        `--max-width 40 --indent-strings enabled`

        ```diff
        - let message = "This is a long string that exceeds the maximum width"
        + let message = """
        +     This is a long string that exceeds \
        +     the maximum width
        +     """
        ```
        """#
    }
}

extension Formatter {
    /// Converts an over-width single-line string literal to a wrapped multiline string.
    func wrapSingleLineString(at startIndex: Int) {
        let openingDelimiter = tokens[startIndex].string
        guard !openingDelimiter.contains("/"),
              let quoteIndex = openingDelimiter.firstIndex(of: "\""),
              let endIndex = endOfScope(at: startIndex),
              !isInStringInterpolation(at: startIndex),
              lineLength(at: startIndex) > options.maxWidth
        else {
            return
        }

        let literalContents = (startIndex + 1) ..< endIndex
        guard !literalContents.contains(where: { tokens[$0].isLinebreak }) else {
            return
        }

        let hashes = String(openingDelimiter[..<quoteIndex])
        let continuation = "\\" + hashes
        guard let (characters, breakpoints, newlines, interpolations) = stringWrapContents(in: literalContents, escape: Array(continuation.unicodeScalars)),
              !characters.isEmpty
        else { return }

        let multilineDelimiter = hashes + "\"\"\""
        let unwrap = stringOpeningLineUnwrap(at: startIndex, endIndex: endIndex, delimiter: multilineDelimiter)
        let baseIndent = currentIndentForLine(at: unwrap?.range.lowerBound ?? startIndex)
        let stringIndent = baseIndent + (options.indentStrings ? options.indent : "")
        let indentWidth = tokenLength(.space(stringIndent))
        let continuedLineWidth = options.maxWidth - indentWidth - continuation.count
        let finalLineWidth = options.maxWidth - indentWidth
        guard continuedLineWidth > 0, finalLineWidth > 0 else {
            return
        }

        func text(in range: Range<Int>) -> String {
            String(String.UnicodeScalarView(characters[range]))
        }

        func width(in range: Range<Int>) -> Int {
            tokenLength(.stringBody(text(in: range)))
        }

        let contentsWidth = width(in: 0 ..< characters.count)
        guard contentsWidth > finalLineWidth || lineLength(upTo: endIndex + 1) > options.maxWidth else {
            return
        }

        // Preserve the logical lines represented by escaped newlines. Only insert a
        // continuation when a logical line itself needs to be wrapped.
        var lines: [String] = []
        var lineStart = 0
        for newline in newlines + [characters.count ..< characters.count] {
            let lineEnd = newline.lowerBound
            while width(in: lineStart ..< lineEnd) > finalLineWidth {
                func fits(_ point: (offset: Int, preferred: Bool)) -> Bool {
                    point.offset > lineStart && point.offset < lineEnd && width(in: lineStart ..< point.offset) <= continuedLineWidth
                }

                let fittingBreakpoint = breakpoints.last(where: { $0.preferred && fits($0) }) ?? breakpoints.last(where: fits)
                if fittingBreakpoint == nil, options.wrapStringInterpolation,
                   let interpolation = interpolations.first(where: {
                       $0.lowerBound > lineStart && $0.upperBound < lineEnd &&
                           width(in: lineStart ..< $0.lowerBound) <= finalLineWidth
                   })
                {
                    // Keep linebreaks inside the Swift expression, where they don't add
                    // characters to the string value. The wrap rule can format long arguments.
                    lines.append(text(in: lineStart ..< interpolation.lowerBound))
                    lines.append(options.indent + text(in: interpolation).trimmingCharacters(in: .whitespaces))
                    lineStart = interpolation.upperBound
                    continue
                }

                let breakpoint = fittingBreakpoint ?? breakpoints.first(where: { $0.offset > lineStart && $0.offset < lineEnd })
                guard let breakpoint else {
                    if newlines.isEmpty {
                        return
                    }
                    break
                }
                lines.append(text(in: lineStart ..< breakpoint.offset) + continuation)
                lineStart = breakpoint.offset
            }

            let line = text(in: lineStart ..< lineEnd)
            // Whitespace-only lines would lose their content when trailing space is removed.
            if !line.isEmpty, line.allSatisfy({ $0 == " " || $0 == "\t" }) {
                lines.append(line + (newline.isEmpty ? "" : continuation + "n") + continuation)
                if newline.isEmpty {
                    lines.append("")
                }
            } else {
                lines.append(line)
            }
            lineStart = newline.upperBound
        }
        let openingFits = unwrap != nil || lineLength(upTo: startIndex) + multilineDelimiter.count <= options.maxWidth
        guard lines.count > 1 || (contentsWidth <= finalLineWidth && openingFits) else {
            return
        }

        let linebreak = linebreakToken(for: startIndex).string
        var replacement = multilineDelimiter + linebreak
        for line in lines {
            replacement += (line.isEmpty && options.truncateBlankLines ? "" : stringIndent + line) + linebreak
        }
        replacement += stringIndent + "\"\"\"" + hashes
        if let closingScope = unwrap?.closingScope {
            var suffixEnd = closingScope
            while let index = lastIndex(of: .spaceOrLinebreak, in: endIndex + 1 ..< suffixEnd) {
                removeToken(at: index)
                suffixEnd = index
            }
        }
        replaceTokens(in: startIndex ... endIndex, with: tokenize(replacement))
        if let unwrap {
            replaceTokens(in: unwrap.range, with: unwrap.space ? [.space(" ")] : [])
        }
    }

    /// Prepares a string's contents for a multiline literal and finds safe breakpoints.
    /// The returned ranges and offsets are measured in Unicode scalars.
    func stringWrapContents(in literalContents: Range<Int>, escape: [UnicodeScalar]) -> (
        characters: [UnicodeScalar], breakpoints: [(offset: Int, preferred: Bool)], newlines: [Range<Int>], interpolations: [Range<Int>]
    )? {
        var characters: [UnicodeScalar] = []
        var breakpoints: [(offset: Int, preferred: Bool)] = []
        var newlines: [Range<Int>] = []
        var interpolations: [Range<Int>] = []
        let punctuation = CharacterSet.punctuationCharacters
        var cursor = literalContents.lowerBound
        while let segmentIndex = index(in: cursor ..< literalContents.upperBound, where: {
            $0.isStringBody || $0 == .startOfScope("(")
        }) {
            characters.append(contentsOf: tokens[cursor ..< segmentIndex].flatMap(\.string.unicodeScalars))
            switch tokens[segmentIndex] {
            case let .stringBody(body):
                let scalars = Array(body.unicodeScalars)
                var position = 0
                var consecutiveQuotes = 0
                while position < scalars.count {
                    let offset = characters.count
                    if scalars[position] == "\\", scalars[position...].starts(with: escape) {
                        let escapedIndex = position + escape.count
                        var escapeEnd = min(escapedIndex + 1, scalars.count)
                        if escapedIndex < scalars.count, scalars[escapedIndex] == "n" {
                            newlines.append(offset ..< offset + escape.count + 1)
                        } else if escapedIndex < scalars.count, scalars[escapedIndex] == "\"" {
                            let followingQuotes = scalars[escapeEnd...].prefix { $0 == "\"" }.count
                            let wouldCloseString = consecutiveQuotes + 1 + followingQuotes >= 3 &&
                                scalars[(escapeEnd + followingQuotes)...].starts(with: escape.dropFirst())
                            if !wouldCloseString {
                                characters.append("\"")
                                breakpoints.append((characters.count, false))
                                consecutiveQuotes += 1
                                position = escapeEnd
                                continue
                            }
                        } else if escapedIndex + 1 < scalars.count, scalars[escapedIndex] == "u", scalars[escapedIndex + 1] == "{",
                                  let endOfEscape = scalars[(escapedIndex + 2)...].firstIndex(of: "}")
                        {
                            // A Unicode escape is indivisible, including its braces.
                            escapeEnd = endOfEscape + 1
                        }
                        characters.append(contentsOf: scalars[position ..< escapeEnd])
                        consecutiveQuotes = 0
                        position = escapeEnd
                        continue
                    }
                    let scalar = scalars[position]
                    characters.append(scalar)
                    switch scalar {
                    case " ", "\t", ">":
                        breakpoints.append((characters.count, true))
                    case "<":
                        breakpoints.append((offset, true))
                    case _ where punctuation.contains(scalar):
                        breakpoints.append((characters.count, false))
                    default:
                        break
                    }
                    consecutiveQuotes = scalar == "\"" ? consecutiveQuotes + 1 : 0
                    position += 1
                }
                cursor = segmentIndex + 1
            case .startOfScope("("):
                let offset = characters.count
                guard let interpolationEnd = endOfScope(at: segmentIndex), interpolationEnd < literalContents.upperBound,
                      offset >= escape.count
                else { return nil }
                characters.append(contentsOf: tokens[segmentIndex ... interpolationEnd].flatMap(\.string.unicodeScalars))
                breakpoints.append((offset - escape.count, true))
                breakpoints.append((characters.count, true))
                interpolations.append(offset + 1 ..< characters.count - 1)
                cursor = interpolationEnd + 1
            default:
                return nil
            }
        }
        characters.append(contentsOf: tokens[cursor ..< literalContents.upperBound].flatMap(\.string.unicodeScalars))
        return (characters, breakpoints, newlines, interpolations)
    }

    /// Finds a preceding expression line that can also accommodate the opening multiline delimiter.
    func stringOpeningLineUnwrap(at startIndex: Int, endIndex: Int, delimiter: String) -> (range: Range<Int>, space: Bool, closingScope: Int?)? {
        let lineStart = startOfLine(at: startIndex)
        let firstIndex = startOfLine(at: startIndex, excludingIndent: true)
        guard lineStart > 0,
              tokens[firstIndex ..< startIndex].allSatisfy({
                  $0.isSpace || $0 == .keyword("try") || $0 == .keyword("await") || $0.isUnwrapOperator
              }),
              let previousIndex = index(of: .nonSpace, before: lineStart - 1),
              isEnabled(at: previousIndex)
        else { return nil }

        let space: Bool
        var closingScope: Int?
        switch tokens[previousIndex] {
        case .operator(_, .infix):
            space = true
        case .startOfScope("("), .startOfScope("["):
            guard let endOfScope = endOfScope(at: previousIndex),
                  endIndex < endOfScope,
                  index(of: .delimiter(","), in: previousIndex + 1 ..< endOfScope) == nil
            else { return nil }
            let closingIndent = currentIndentForLine(at: previousIndex) + (options.indentStrings ? options.indent : "")
            let closingWidth = tokenLength(.space(closingIndent)) + delimiter.count
            if onSameLine(endIndex, endOfScope) {
                guard closingWidth + lineLength(from: endIndex + 1, upTo: endOfLine(at: endIndex)) <= options.maxWidth
                else { return nil }
            } else {
                // A lone multiline argument can keep its closing paren (and a simple
                // member access such as `.utf8`) on the closing delimiter's line.
                let suffix = tokens[endIndex + 1 ..< endOfScope].filter { !$0.isSpaceOrLinebreak }
                guard isEnabled(at: endOfScope),
                      suffix.isEmpty || (suffix.count == 2 && suffix[0] == .operator(".", .infix) && suffix[1].isIdentifier),
                      closingWidth + suffix.reduce(0, { $0 + tokenLength($1) }) +
                      lineLength(from: endOfScope, upTo: endOfLine(at: endOfScope)) <= options.maxWidth
                else { return nil }
                closingScope = endOfScope
            }
            space = false
        default:
            return nil
        }

        guard lineLength(upTo: previousIndex + 1) + (space ? 1 : 0) +
            lineLength(from: firstIndex, upTo: startIndex) + delimiter.count <= options.maxWidth
        else { return nil }
        return (previousIndex + 1 ..< firstIndex, space, closingScope)
    }
}
