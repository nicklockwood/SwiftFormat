//
//  BackgroundOverlayContent.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-04.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Prefer the `background(alignment:content:)` and `overlay(alignment:content:)` modifiers
    /// over the deprecated `background(_:alignment:)` and `overlay(_:alignment:)` modifiers
    static let backgroundOverlayContent = FormatRule(
        help: """
        Prefer the SwiftUI `background(alignment:content:)` and `overlay(alignment:content:)`
        modifiers over the deprecated `background(_:alignment:)` and `overlay(_:alignment:)` modifiers.
        Requires `--swift-version 5.5` or later. These modifiers are available from iOS 15,
        macOS 12, tvOS 15 and watchOS 8, so only enable this rule for those deployment targets.
        """,
        disabledByDefault: true,
        sharedOptions: ["linebreaks", "indent"]
    ) { formatter in
        // The `content` closure modifiers were added in the iOS 15 and macOS 12 SDKs,
        // which shipped with Swift 5.5
        guard formatter.options.swiftVersion >= "5.5" else { return }

        formatter.forEachToken(where: { $0 == .identifier("background") || $0 == .identifier("overlay") }) { nameIndex, _ in
            guard let modifier = formatter.parseDeprecatedBackgroundOrOverlay(at: nameIndex) else { return }
            formatter.convertToContentClosure(modifier)
        }
    } examples: {
        """
        ```diff
          Text("Saved")
            .padding()
        -   .background(RoundedRectangle(cornerRadius: 8).fill(.yellow))
        +   .background { RoundedRectangle(cornerRadius: 8).fill(.yellow) }
        ```

        ```diff
          Slider(value: $value)
        -   .overlay(Circle().fill(.white), alignment: .leading)
        +   .overlay(alignment: .leading) { Circle().fill(.white) }
        ```

        An initializer of a custom type is assumed to create a view, unless its name
        ends in `Color`, `Gradient`, `Paint` or `Style`:

        ```diff
          content
        -   .background(CardBackground(style: .elevated))
        +   .background { CardBackground(style: .elevated) }
        ```

        A `Color`, gradient, material or other `ShapeStyle` is preserved, since
        `background(_:ignoresSafeAreaEdges:)` extends into the safe area and the
        `content` closure doesn't. Values whose type can't be determined are also preserved,
        and so are plain references like `handle` passed with an `alignment`:

        ```swift
        Text("Saved")
          .background(Color.yellow)
          .overlay(selectionIndicator)
          .overlay(handle, alignment: .leading)
        ```

        Calls that fit on one line stay on one line. To wrap their content onto
        its own line, also enable `wrapClosureBodies` with
        `--wrap-closure-bodies background,overlay`:

        ```diff
          Text("Saved")
            .padding()
        -   .background(RoundedRectangle(cornerRadius: 8).fill(.yellow))
        +   .background {
        +     RoundedRectangle(cornerRadius: 8).fill(.yellow)
        +   }
        ```
        """
    }
}

extension Formatter {
    /// A call to the deprecated SwiftUI `background(_:alignment:)` or `overlay(_:alignment:)` modifier
    struct DeprecatedBackgroundOrOverlay {
        /// The index of the `(` token of the modifier's arguments
        let startOfArguments: Int
        /// The index of the `)` token of the modifier's arguments
        let endOfArguments: Int
        /// The range of the view argument
        let contentRange: ClosedRange<Int>
        /// The range of the value of the `alignment` argument, if present
        let alignmentRange: ClosedRange<Int>?
    }

    /// SwiftUI types that are views but not shape styles. A view built from one of these
    /// can only be passed to the `View` overload of `background(_:)` or `overlay(_:)`.
    static let swiftUIViewTypesThatArentShapeStyles: Set<String> = [
        "AnyView", "Button", "Canvas", "Capsule", "Circle", "ContainerRelativeShape", "Divider",
        "Ellipse", "EmptyView", "ForEach", "GeometryReader", "Grid", "Group", "HStack", "Image",
        "Label", "LazyHGrid", "LazyHStack", "LazyVGrid", "LazyVStack", "Path", "ProgressView",
        "Rectangle", "RoundedRectangle", "ScrollView", "Spacer", "Text", "TimelineView",
        "UnevenRoundedRectangle", "VStack", "ViewThatFits", "ZStack",
    ]

    /// SwiftUI types that are shape styles. A value of one of these types uses the
    /// `ShapeStyle` overload of `background(_:)` or `overlay(_:)` when it's also a view.
    static let swiftUIShapeStyleTypes: Set<String> = [
        "AngularGradient", "AnyGradient", "AnyShapeStyle", "BackgroundStyle", "Color",
        "EllipticalGradient", "FillShapeStyle", "ForegroundStyle", "Gradient",
        "HierarchicalShapeStyle", "ImagePaint", "LinearGradient", "Material", "MeshGradient",
        "RadialGradient", "SelectionShapeStyle", "SeparatorShapeStyle", "TintShapeStyle",
    ]

    /// Name suffixes that suggest a custom type is a shape style rather than a view
    static let shapeStyleTypeNameSuffixes = ["Color", "Gradient", "Paint", "Style"]

    /// Whether a type with the given name is assumed to be a view that isn't a shape style.
    /// The SwiftUI types in `swiftUIViewTypesThatArentShapeStyles` are known to be views.
    /// Other types are assumed to be views, unless they're SwiftUI shape styles
    /// or their name suggests they're a shape style, like `CardGradient`.
    func isAssumedViewType(_ name: String) -> Bool {
        if Self.swiftUIViewTypesThatArentShapeStyles.contains(name) {
            return true
        }
        guard name.first?.isUppercase == true, name != "Self",
              !Self.swiftUIShapeStyleTypes.contains(name),
              !Self.shapeStyleTypeNameSuffixes.contains(where: { name.hasSuffix($0) })
        else { return false }
        return true
    }

    /// Parses a call to the deprecated `background(_:alignment:)` or `overlay(_:alignment:)` modifier
    /// at the given `background` or `overlay` identifier, if it can be converted to the
    /// `content` closure form without changing behavior.
    func parseDeprecatedBackgroundOrOverlay(at nameIndex: Int) -> DeprecatedBackgroundOrOverlay? {
        // The modifier must be called on a receiver, e.g. `content.background(...)`,
        // which excludes implicit members like `case .overlay(let style)`
        guard let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: nameIndex),
              tokens[dotIndex].isOperator("."),
              let receiverIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex),
              tokens[receiverIndex].isIdentifier
              || [.endOfScope(")"), .endOfScope("]"), .endOfScope("}")].contains(tokens[receiverIndex]),
              // `Style.overlay(...)` is a static member, not a view modifier
              !(tokens[receiverIndex].isIdentifier && tokens[receiverIndex].string.first?.isUppercase == true),
              let startOfArguments = index(of: .nonSpaceOrCommentOrLinebreak, after: nameIndex),
              startOfArguments == nameIndex + 1,
              tokens[startOfArguments] == .startOfScope("("),
              let endOfArguments = endOfScope(at: startOfArguments)
        else { return nil }

        // A call that already has a trailing closure isn't the deprecated modifier,
        // and a trailing closure would change how a conditional statement is parsed.
        guard next(.nonSpaceOrComment, after: endOfArguments) != .startOfScope("{"),
              !isConditionalStatement(at: nameIndex)
        else { return nil }

        let arguments = parseFunctionCallArguments(startOfScope: startOfArguments, includeTrailingClosures: false)
        guard let content = arguments.first, content.label == nil,
              canMoveIntoContentClosure(content.valueRange),
              !tokens[(content.valueRange.upperBound + 1) ..< endOfArguments].contains(where: \.isComment)
        else { return nil }

        switch arguments.count {
        case 1:
            // `background(_:)` and `overlay(_:)` also have a `ShapeStyle` overload which
            // is preferred over the `View` overload, and which extends into the safe area.
            // Only convert values that are definitely views and not shape styles.
            guard isViewThatIsntShapeStyle(in: content.valueRange) else { return nil }
            return DeprecatedBackgroundOrOverlay(
                startOfArguments: startOfArguments,
                endOfArguments: endOfArguments,
                contentRange: content.valueRange,
                alignmentRange: nil
            )

        case 2:
            // The `ShapeStyle` overloads have no `alignment` parameter,
            // so this is always the `View` overload.
            // A plain reference like `handle` reads as well in the deprecated form, so leave it.
            let alignment = arguments[1]
            guard alignment.label == "alignment",
                  !isPlainReference(in: content.valueRange)
            else { return nil }
            return DeprecatedBackgroundOrOverlay(
                startOfArguments: startOfArguments,
                endOfArguments: endOfArguments,
                contentRange: content.valueRange,
                alignmentRange: alignment.valueRange
            )

        default:
            return nil
        }
    }

    /// Whether the expression in the given range is only identifiers joined by `.`,
    /// like `handle`, `model.handle` or `Color.red`, with no calls, closures or operators.
    func isPlainReference(in range: ClosedRange<Int>) -> Bool {
        var expectsIdentifier = true
        for token in tokens[range] where !token.isSpaceOrCommentOrLinebreak {
            if expectsIdentifier, token.isIdentifier {
                expectsIdentifier = false
            } else if !expectsIdentifier, token.isOperator(".") {
                expectsIdentifier = true
            } else {
                return false
            }
        }
        return !expectsIdentifier
    }

    /// Whether the expression in the given range means the same thing inside a
    /// non-throwing, synchronous closure with no parameters.
    func canMoveIntoContentClosure(_ range: ClosedRange<Int>) -> Bool {
        var index = range.lowerBound
        while index <= range.upperBound {
            let token = tokens[index]
            if token == .startOfScope("{") {
                // Nested closures have their own anonymous arguments and effects
                guard let endOfScope = endOfScope(at: index) else { return false }
                index = endOfScope
            } else if token.isIdentifier, token.string.hasPrefix("$"),
                      token.string.dropFirst().allSatisfy(\.isNumber)
            {
                // `$0` would refer to an argument of the new closure
                return false
            } else if [.keyword("try"), .keyword("await")].contains(token) {
                // The `content` closure can't throw and isn't async
                return false
            }
            index += 1
        }
        return true
    }

    /// Whether the expression in the given range is a view that isn't also a shape style:
    /// an initializer of a type that `isAssumedViewType`, optionally followed by a chain
    /// of modifiers, like `RoundedRectangle(cornerRadius: 8).stroke(.gray)`.
    func isViewThatIsntShapeStyle(in range: ClosedRange<Int>) -> Bool {
        guard let rootIndex = index(of: .nonSpaceOrCommentOrLinebreak, in: range.lowerBound ..< range.upperBound + 1),
              tokens[rootIndex].isIdentifier,
              isAssumedViewType(tokens[rootIndex].string),
              let initializerIndex = index(of: .nonSpaceOrComment, after: rootIndex),
              tokens[initializerIndex] == .startOfScope("(") || tokens[initializerIndex] == .startOfScope("{"),
              initializerIndex == rootIndex + 1 || tokens[initializerIndex] == .startOfScope("{")
        else { return false }

        // Everything after the initializer must be calls, trailing closures and member accesses.
        // Any operator, like `??`, `?:` or `+`, means the expression could be some other type.
        var index = initializerIndex
        while index <= range.upperBound {
            let token = tokens[index]
            if token == .startOfScope("(") || token == .startOfScope("{") || token == .startOfScope("[") {
                guard let endOfScope = endOfScope(at: index) else { return false }
                index = endOfScope
            } else if token.isOperator(".") {
                guard let memberIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
                      tokens[memberIndex].isIdentifier
                else { return false }
                index = memberIndex
            } else if !token.isSpaceOrCommentOrLinebreak {
                return false
            }
            index += 1
        }

        return true
    }

    /// The tokens in the given range, with an extra indent at the start of each line after the first.
    /// Lines in multiline string literals are left unchanged, since their indent is part of the string.
    func indentingContinuationLines(of range: ClosedRange<Int>, by extraIndent: String) -> [Token] {
        guard !tokens[range].contains(.startOfScope("\"\"\"")) else {
            return Array(tokens[range])
        }

        var result: [Token] = []
        for index in range {
            let token = tokens[index]
            if index > range.lowerBound, tokens[index - 1].isLinebreak, !token.isLinebreak {
                if case let .space(existingIndent) = token {
                    result.append(.space(existingIndent + extraIndent))
                    continue
                }
                result.append(.space(extraIndent))
            }
            result.append(token)
        }
        return result
    }

    /// Converts `.background(content, alignment: alignment)` to `.background(alignment: alignment) { content }`
    func convertToContentClosure(_ modifier: DeprecatedBackgroundOrOverlay) {
        let isMultiline = tokens[modifier.startOfArguments ... modifier.endOfArguments].contains(where: \.isLinebreak)
        let linebreak = linebreakToken(for: modifier.startOfArguments)
        let indent = currentIndentForLine(at: modifier.startOfArguments)

        var replacement: [Token] = []
        if let alignmentRange = modifier.alignmentRange {
            replacement += [.startOfScope("("), .identifier("alignment"), .delimiter(":"), .space(" ")]
            replacement += tokens[alignmentRange]
            replacement += [.endOfScope(")")]
        }
        replacement += [.space(" "), .startOfScope("{")]

        if isMultiline {
            // Keep the content on the lines it already uses, and put the
            // closing brace on its own line where the closing paren was.
            if tokens[(modifier.startOfArguments + 1) ..< modifier.contentRange.lowerBound].contains(where: \.isLinebreak) {
                // `(⏎  content⏎)` -> `{⏎  content⏎}`, keeping any comment after the paren
                var contentStart = modifier.startOfArguments + 1
                while tokens[contentStart].isSpace {
                    contentStart += 1
                }
                replacement += tokens[contentStart ... modifier.contentRange.upperBound]
            } else {
                // `(content⏎  ...)` -> `{⏎  content⏎    ...⏎}`, indenting the
                // content's other lines to match its new first line
                replacement += [linebreak, .space(indent + options.indent)]
                replacement += indentingContinuationLines(of: modifier.contentRange, by: options.indent)
            }
            replacement += [linebreak]
            if !indent.isEmpty {
                replacement += [.space(indent)]
            }
            replacement += [.endOfScope("}")]
        } else {
            replacement += [.space(" ")]
            replacement += tokens[modifier.contentRange]
            replacement += [.space(" "), .endOfScope("}")]
        }

        replaceTokens(in: modifier.startOfArguments ... modifier.endOfArguments, with: replacement)
    }
}
