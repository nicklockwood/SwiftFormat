//
//  BackgroundOverlayContentTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-04.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class BackgroundOverlayContentTests: XCTestCase {
    private let options = FormatOptions(swiftVersion: "5.5")

    // MARK: Converted

    func testConvertsShapeWithModifier() {
        let input = """
        Text("Saved")
            .background(RoundedRectangle(cornerRadius: 8).fill(.yellow))
        """
        let output = """
        Text("Saved")
            .background { RoundedRectangle(cornerRadius: 8).fill(.yellow) }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsOverlay() {
        let input = """
        Image(systemName: "star")
            .overlay(Circle().stroke(.gray, lineWidth: 1))
        """
        let output = """
        Image(systemName: "star")
            .overlay { Circle().stroke(.gray, lineWidth: 1) }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsPlainView() {
        let input = """
        content.overlay(Text("Draft"))
        """
        let output = """
        content.overlay { Text("Draft") }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsMultilineContent() {
        let input = """
        Text("Saved")
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.black, lineWidth: 1)
            )
        """
        let output = """
        Text("Saved")
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.black, lineWidth: 1)
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsMultilineContentWithTrailingComma() {
        let input = """
        Text("Saved")
            .background(
                Capsule().fill(.yellow),
            )
        """
        let output = """
        Text("Saved")
            .background {
                Capsule().fill(.yellow)
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesIndentationOfMultilineContent() {
        let input = """
        content
          .background(
            Capsule()
              .fill(.yellow)
          )
        """
        let output = """
        content
          .background {
            Capsule()
              .fill(.yellow)
          }
        """
        let output2 = """
        content
            .background {
                Capsule()
                    .fill(.yellow)
            }
        """
        testFormatting(for: input, [output, output2], rules: [.backgroundOverlayContent], options: options)
    }

    func testConvertsContentStartingOnSameLineAsParen() {
        let input = """
        Text("Saved")
            .overlay(Circle()
                .stroke(.gray))
        """
        let output = """
        Text("Saved")
            .overlay {
                Circle()
                    .stroke(.gray)
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsGeometryReader() {
        let input = """
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: WidthKey.self, value: proxy.size.width)
                }
            )
        """
        let output = """
        content
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: WidthKey.self, value: proxy.size.width)
                }
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsStackWithModifiers() {
        let input = """
        content
            .background(
                ZStack {
                    Circle().stroke(strokeColor)
                    Circle().fill(fillColor)
                }
                .scaledToFill()
            )
        """
        let output = """
        content
            .background {
                ZStack {
                    Circle().stroke(strokeColor)
                    Circle().fill(fillColor)
                }
                .scaledToFill()
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsContentAfterComment() {
        let input = """
        content
            .background(
                // Measures the width of the content
                GeometryReader { proxy in
                    Color.clear.preference(key: WidthKey.self, value: proxy.size.width)
                }
            )
        """
        let output = """
        content
            .background {
                // Measures the width of the content
                GeometryReader { proxy in
                    Color.clear.preference(key: WidthKey.self, value: proxy.size.width)
                }
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsAlignment() {
        let input = """
        Slider(value: $value)
            .overlay(Circle().fill(.white), alignment: .leading)
        """
        let output = """
        Slider(value: $value)
            .overlay(alignment: .leading) { Circle().fill(.white) }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsColorWithAlignment() {
        // Only the `View` overload has an `alignment` parameter,
        // so this color is already a view that respects the safe area.
        let input = """
        content.background(Color.red.opacity(0.5), alignment: .top)
        """
        let output = """
        content.background(alignment: .top) { Color.red.opacity(0.5) }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsMultilineAlignment() {
        let input = """
        content
            .background(
                VStack(alignment: .leading) {
                    Text("Title")
                    Text("Subtitle")
                }
                .padding(),
                alignment: .trailing,
            )
        """
        let output = """
        content
            .background(alignment: .trailing) {
                VStack(alignment: .leading) {
                    Text("Title")
                    Text("Subtitle")
                }
                .padding()
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsChainedModifiers() {
        let input = """
        content
            .background(Capsule().fill(.yellow))
            .overlay(Capsule().stroke(.black))
        """
        let output = """
        content
            .background { Capsule().fill(.yellow) }
            .overlay { Capsule().stroke(.black) }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    // MARK: Preserved

    func testPreservesShapeStyles() {
        // These use the `ShapeStyle` overload, which extends into the safe area
        let input = """
        content
            .background(Color.red)
            .background(Color.red.opacity(0.5))
            .background(Color(uiColor: .secondarySystemBackground))
            .background(.red)
            .background(.ultraThinMaterial)
            .background(LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom))
            .overlay(Color.black.opacity(0.2))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesValuesOfUnknownType() {
        let input = """
        content
            .background(backgroundColor)
            .background(style.fill)
            .background(Theme.background)
            .background(makeBackground())
            .overlay(isSelected ? selectionIndicator : nil)
            .overlay(Text("A") + Text("B"))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsCustomView() {
        let input = """
        content
            .background(CardBackground(style: .elevated))
            .background(DLSMaterial(style: .thick).clipShape(Capsule()))
            .overlay(
                ScrollViewBackground(dispatch: dispatch)
                    .allowsHitTesting(false)
            )
        """
        let output = """
        content
            .background { CardBackground(style: .elevated) }
            .background { DLSMaterial(style: .thick).clipShape(Capsule()) }
            .overlay {
                ScrollViewBackground(dispatch: dispatch)
                    .allowsHitTesting(false)
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsCustomViewWithTrailingClosure() {
        let input = """
        content.background(WindowReader { window in
            self.window = window
        })
        """
        let output = """
        content.background {
            WindowReader { window in
                self.window = window
            }
        }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesIndentOfMultilineStringInContent() {
        let input = """
        content.overlay(Text(\"\"\"
            Saved
            \"\"\")
            .padding())
        """
        let output = """
        content.overlay {
            Text(\"\"\"
            Saved
            \"\"\")
            .padding()
        }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesCustomTypesNamedLikeShapeStyles() {
        let input = """
        content
            .background(CardGradient(colors: colors))
            .background(BrandColor(.primary))
            .background(ShimmerStyle())
            .background(SwiftUI.LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .background(Self(value))
            .background(AnyShapeStyle(fill))
            .background(MeshGradient(width: 2, height: 2, points: points, colors: colors))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesStaticMemberOfViewType() {
        // `RoundedRectangle.custom` could be declared as any type
        let input = """
        content.background(RoundedRectangle.custom.fill(.yellow))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesShapeStyleOverloads() {
        let input = """
        content
            .background(.yellow, in: RoundedRectangle(cornerRadius: 8))
            .background(Color.red, ignoresSafeAreaEdges: [])
            .overlay(.gray, in: Capsule(), fillStyle: FillStyle())
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesPlainReferenceWithAlignment() {
        let input = """
        content
            .overlay(handle, alignment: .leading)
            .overlay(model.badge, alignment: .topTrailing)
            .background(Color.red, alignment: .top)
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsTernaryWithAlignment() {
        let input = """
        content.overlay(isCover ? coverBadge : nil, alignment: .topLeading)
        """
        let output = """
        content.overlay(alignment: .topLeading) { isCover ? coverBadge : nil }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesContentClosure() {
        let input = """
        content
            .background { Capsule().fill(.yellow) }
            .overlay(alignment: .leading) { handle }
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesAnonymousClosureArguments() {
        let input = """
        content.modifier { $0.background(Circle().fill($0.color)) }
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesTryAndAwait() {
        let input = """
        content
            .background(Image(try loadImage()))
            .overlay(Text(await loadTitle()))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options, exclude: [.hoistTry, .hoistAwait])
    }

    func testPreservesImplicitMembers() {
        let input = """
        switch style {
        case let .overlay(type):
            break
        }
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testConvertsContentWithTrailingComment() {
        let input = """
        content
            .background(
                Capsule().fill(.yellow) // highlight
            )
        """
        let output = """
        content
            .background {
                Capsule().fill(.yellow) // highlight
            }
        """
        testFormatting(for: input, output, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesCommentBeforeAlignment() {
        let input = """
        content
            .background(
                Capsule().fill(.yellow), // highlight
                alignment: .top
            )
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options)
    }

    func testPreservesStaticMembers() {
        let input = """
        let style = Style.overlay(Text("Title"))
        let other = Self.background(Circle())
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: options, exclude: [.propertyTypes])
    }

    // MARK: Swift version

    func testPreservesBeforeSwift5_5() {
        let input = """
        content.background(Capsule().fill(.yellow))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent, options: FormatOptions(swiftVersion: "5.4"))
    }

    func testPreservesWithoutSwiftVersion() {
        let input = """
        content.background(Capsule().fill(.yellow))
        """
        testFormatting(for: input, rule: .backgroundOverlayContent)
    }
}
