//
//  WrapSingleLineStringsTests.swift
//  SwiftFormatTests
//
//  Created by Nick Lockwood on 9/30/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class WrapSingleLineStringsTests: XCTestCase {
    func testWrapsSingleLineString() {
        let input = """
        let message = "one two three four five"
        """
        let output = #"""
        let message = """
            one two three \
            four five
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20, indentStrings: true))
    }

    func testWrapsStringWithoutIndentWhenIndentStringsDisabled() {
        let input = """
        let value = "one two three four"
        """
        let output = #"""
        let value = """
        one two three \
        four
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 15))
    }

    func testDoesNotWrapStringThatFits() {
        let input = """
        let message = "one two three"
        """

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 30))
    }

    func testConvertsStringToMultilineWithoutWrappingContent() {
        let input = #"""
        func write() {
            let binding = materials.isEmpty ? "" : "<bind_material><technique_common>\(materials)</technique_common></bind_material>"
            save(binding)
        }
        """#
        let output = #"""
        func write() {
            let binding = materials.isEmpty ? "" : """
            <bind_material><technique_common>\(materials)</technique_common></bind_material>
            """
            save(binding)
        }
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 120))
    }

    func testWrapsAtTagAndInterpolationBoundaries() {
        let input = #"""
        let value = "<bind_material><technique_common>\(materials)</technique_common></bind_material>"
        """#
        let output = #"""
        let value = """
        <bind_material><technique_common>\
        \(materials)</technique_common>\
        </bind_material>
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 34))
    }

    func testWrapsAtPunctuationWithoutWhitespace() {
        let input = """
        let value = "one-two-three-four-five"
        """
        let output = #"""
        let value = """
        one-two-three-\
        four-five
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 16))
    }

    func testDoesNotWrapInsideUnicodeEscape() {
        let input = #"""
        let value = "one-two-\u{1F600}three-four"
        """#
        let output = #"""
        let value = """
        one-two-\
        \u{1F600}three-four
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testWrapsAtInterpolationBoundaryWithoutPunctuation() {
        let input = #"""
        let value = "abcdefghij\(value)klmnopqrst"
        """#
        let output = #"""
        let value = """
        abcdefghij\(value)\
        klmnopqrst
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testWrapsRawStringAtTagAndInterpolationBoundaries() {
        let input = ##"""
        let value = #"<first><second>\#(value)</second></first>"#
        """##
        let output = ##"""
        let value = #"""
        <first><second>\#
        \#(value)</second>\#
        </first>
        """#
        """##

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 24))
    }

    func testWrapsInsideInterpolationWhenEnabled() {
        let input = #"""
        let value = "\(abcdefghijklmnopqr)"
        """#
        let output = #"""
        let value = """
        \(
          abcdefghijklmnopqr
        )
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(indent: "  ", wrapStringInterpolation: true, maxWidth: 20))
    }

    func testDoesNotWrapInsideInterpolationWhenDisabled() {
        let input = #"""
        let value = "\(abcdefghijklmnopqr)"
        """#

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testDoesNotWrapNestedStringInsideRawInterpolation() {
        let input = ##"""
        let value = #"\#(foo("one-two-three-four-five"))"#
        """##

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 24))
    }

    func testUnescapingQuotesAllowsContentToFitOnOneLine() {
        let input = #"""
        let value = "\"one\" \"two\" \"three\""
        """#
        let output = #"""
        let value = """
        "one" "two" "three"
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testPreservesNecessaryEscapeInTripleQuoteSequence() {
        let input = #"""
        let value = "quoted \"\"\" and \"value\"\n"
        """#
        let output = #"""
        let value = """
        quoted ""\" and "value"

        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 30))
    }

    func testUnescapesRawStringQuotesExceptClosingDelimiter() {
        let input = ##"""
        let value = #"safe: \#"\#"\#" unsafe: ""\#"# literal: \"\#n"#
        """##
        let output = ##"""
        let value = #"""
        safe: """ unsafe: ""\#"# literal: \"

        """#
        """##

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 40))
    }

    func testPreservesEscapedQuotesInsideNestedInterpolation() {
        let input = #"""
        let value = "outer \"quote\" \(foo("inner \"quote\""))\n"
        """#
        let output = #"""
        let value = """
        outer "quote" \(foo("inner \"quote\""))

        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 50))
    }

    func testDoesNotWrapShortStringWithEscapedNewlineOnLongLine() {
        let input = #"""
        let value = "a\nb" // averylongcommentwithnobreakpoint
        """#
        let output = #"""
        let value =
            "a\nb" // averylongcommentwithnobreakpoint
        """#

        testFormatting(for: input, [input, output], rules: [.wrapSingleLineStrings],
                       options: FormatOptions(maxWidth: 24))
    }

    func testDoesNotRewrapMultilineString() {
        let input = #"""
        let message = """
            one two three four five six
            """
        """#

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20, indentStrings: true))
    }

    func testWrapsStringInterpolationAsAnAtomicSegment() {
        let input = #"""
        let message = "one two \(value) three four"
        """#
        let output = #"""
        let message = """
            one two \
            \(value) \
            three four
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 17, indentStrings: true))
    }

    func testWrapsRawString() {
        let input = ##"""
        let message = #"one two three four five"#
        """##
        let output = ##"""
        let message = #"""
            one two three \#
            four five
            """#
        """##

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20, indentStrings: true))
    }

    func testWrapsPLYHeaderAtEscapedNewlines() {
        let input = #"""
        let source = "ply\nformat ascii 1.0\nelement vertex 2\nproperty list uchar float x\nproperty float y\nproperty float z\nend_header\n1 1 2 3\n0 4 5\n"
        """#
        let output = #"""
        let source = """
        ply
        format ascii 1.0
        element vertex 2
        property list uchar float x
        property float y
        property float z
        end_header
        1 1 2 3
        0 4 5

        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 120))
    }

    func testWrapsLongLogicalLineBetweenEscapedNewlines() {
        let input = #"""
        let value = "first line\none two three four five\nlast\n"
        """#
        let output = #"""
        let value = """
            first line
            one two three \
            four five
            last

            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20, indentStrings: true))
    }

    func testDoesNotWrapAtEscapedBackslash() {
        let input = #"""
        let value = "escaped \\n stays\nnext line\n"
        """#
        let output = #"""
        let value = """
            escaped \\n stays
            next line

            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 24, indentStrings: true))
    }

    func testWrapsRawStringAtEscapedNewlines() {
        let input = ##"""
        let value = #"literal \n stays\#nnext line\#n"#
        """##
        let output = ##"""
        let value = #"""
            literal \n stays
            next line

            """#
        """##

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 24, indentStrings: true))
    }

    func testDoesNotWrapAtEscapedNewlineInsideInterpolation() {
        let input = #"""
        let value = "first\n\(foo("x\ny"))\nlast"
        """#
        let output = #"""
        let value = """
            first
            \(foo("x\ny"))
            last
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 24, indentStrings: true))
    }

    func testUnwrapsOpeningDelimiterAfterAssignment() {
        let input = """
        let value =
            "one two three four five six"
        """
        let output = #"""
        let value = """
        one two three four \
        five six
        """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testUnwrapsOpeningDelimiterWithTry() {
        let input = #"""
        let text =
            try "#usda 1.0\n(\n defaultPrim = \"Scene\"\n upAxis = \"\(axis.rawValue.prefix(1))\"\n metersPerUnit = \(unit)\n)\n" +
            visit(document.root)
        """#
        let output = #"""
        let text = try """
        #usda 1.0
        (
         defaultPrim = "Scene"
         upAxis = "\(axis.rawValue.prefix(1))"
         metersPerUnit = \(unit)
        )

        """ +
            visit(document.root)
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 100))
    }

    func testUnwrapsOpeningDelimiterInSingleArgument() {
        let input = #"""
        func write() {
            let mtl = Array(
                "newmtl surface\nmap_Kd -o 0.25 -0.5 -s 2 3 -clamp on color map.png\nmap_Pr -imfchan g rough.png\nbump -bm 0.4 normal.png\n"
                    .utf8
            )
            save(mtl)
        }
        """#
        let output = #"""
        func write() {
            let mtl = Array("""
            newmtl surface
            map_Kd -o 0.25 -0.5 -s 2 3 -clamp on color map.png
            map_Pr -imfchan g rough.png
            bump -bm 0.4 normal.png

            """.utf8)
            save(mtl)
        }
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(wrapArguments: .beforeFirst, maxWidth: 120, allowPartialWrapping: false))
    }

    func testUnwrapsCompoundAssignmentToIncreaseAvailableWidth() {
        let input = #"""
        func write() {
            text +=
                "normal3f[] normals = \(tuples(mesh.vertices.map { $0.normal ?? [0, 0, 0] })) (interpolation = \"vertex\")\n"
        }
        """#
        let output = #"""
        func write() {
            text += """
            normal3f[] normals = \(tuples(mesh.vertices.map { $0.normal ?? [0, 0, 0] })) (interpolation = "vertex")

            """
        }
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 108))
    }

    func testPreservesSignificantWhitespaceOnBlankLines() {
        let input = #"""
        let value = "a long heading\n \nlast line\n  "
        """#
        let output = #"""
        let value = """
            a long heading
             \n\
            last line
              \

            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 26, indentStrings: true))
    }

    func testIndentsBlankLinesWhenTrimmingDisabled() {
        let input = #"""
        let value = "one\n\ntwo\n"
        """#
        let output = #"""
        let value = """
            one
        \#("    ")
            two
        \#("    ")
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(truncateBlankLines: false, maxWidth: 16, indentStrings: true))
    }

    func testDoesNotUnwrapOpeningDelimiterPastComment() {
        let input = """
        let value = // comment
            "one two three four five"
        """
        let output = #"""
        let value = // comment
            """
            one two three \
            four five
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 22))
    }

    func testDoesNotUnwrapOpeningDelimiterWhenItDoesNotFit() {
        let input = """
        let longVariableName =
            "one two three four five"
        """
        let output = #"""
        let longVariableName =
            """
            one two three \
            four five
            """
        """#

        testFormatting(for: input, output, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 22))
    }

    func testDoesNotWrapRegexLiteral() {
        let input = #"""
        let regex = /one two three four five/
        """#

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testDoesNotWrapLongWord() {
        let input = """
        let value = "averylongwordwithnobreakpoint"
        """

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }

    func testDoesNotWrapStringWithUnbreakableFinalWord() {
        let input = """
        let value = "a verylongwordwithnobreakpoint"
        """

        testFormatting(for: input, rule: .wrapSingleLineStrings,
                       options: FormatOptions(maxWidth: 20))
    }
}
