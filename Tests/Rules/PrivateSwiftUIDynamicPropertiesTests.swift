//
//  PrivateSwiftUIDynamicPropertiesTests.swift
//  SwiftFormatTests
//
//  Created by Kim de Vos on 9/1/26.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class PrivateSwiftUIDynamicPropertiesTests: XCTestCase {
    func testPrivateDynamicProperties() {
        let input = """
        struct ContentView: View {
            @AppStorage("isVisible") var isVisible: Bool
            @Binding var isPresented: Bool
            @Environment(\\.openURL) var openURL
            @EnvironmentObject var store: Store
            @ObservedObject var viewModel: ViewModel
            @StateObject var model: Model
        }
        """
        let output = """
        struct ContentView: View {
            @AppStorage("isVisible") private var isVisible: Bool
            @Binding var isPresented: Bool
            @Environment(\\.openURL) private var openURL
            @EnvironmentObject private var store: Store
            @ObservedObject var viewModel: ViewModel
            @StateObject private var model: Model
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testDoesNotMakeBindingPrivateInInternalType() {
        let input = """
        struct ContentView: View {
            @Binding var isPresented: Bool
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testMakesBindingPrivateInPublicOrOpenType() {
        let input = """
        public struct PublicContentView: View {
            @Binding var text: String
        }

        open class OpenContentView: View {
            @Binding var text: String
        }
        """
        let output = """
        public struct PublicContentView: View {
            @Binding private var text: String
        }

        open class OpenContentView: View {
            @Binding private var text: String
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testDoesNotMakeObservedObjectPrivateInInternalType() {
        let input = """
        struct ContentView: View {
            @ObservedObject var viewModel: ViewModel
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testMakesObservedObjectPrivateInPublicOrOpenType() {
        let input = """
        public struct PublicContentView: View {
            @ObservedObject var viewModel: ViewModel
        }
        """
        let output = """
        public struct PublicContentView: View {
            @ObservedObject private var viewModel: ViewModel
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testDoesNotMakeBindablePrivateInInternalType() {
        let input = """
        struct ContentView: View {
            @Bindable var model: Model
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testMakesBindablePrivateInPublicOrOpenType() {
        let input = """
        public struct PublicContentView: View {
            @Bindable var model: Model
        }
        """
        let output = """
        public struct PublicContentView: View {
            @Bindable private var model: Model
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testDoesNotMakeFocusStateBindingPrivateInInternalType() {
        let input = """
        struct ContentView: View {
            @FocusState.Binding var isFocused: Bool
            @AccessibilityFocusState.Binding var isAccessibilityFocused: Bool
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testMakesOwnedFocusStatePrivateNextToFocusStateBinding() {
        let input = """
        struct ContentView: View {
            @FocusState.Binding var isFocused: Bool
            @FocusState var isEditing: Bool
        }
        """
        let output = """
        struct ContentView: View {
            @FocusState.Binding var isFocused: Bool
            @FocusState private var isEditing: Bool
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testMakesFocusStateBindingPrivateInPublicOrOpenType() {
        let input = """
        public struct PublicContentView: View {
            @FocusState.Binding var isFocused: Bool
        }
        """
        let output = """
        public struct PublicContentView: View {
            @FocusState.Binding private var isFocused: Bool
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testPreserveOptionSkipsListedWrapper() {
        let input = """
        struct ContentView: View {
            @EnvironmentObject var store: Store
            @State var isVisible: Bool
        }
        """
        let output = """
        struct ContentView: View {
            @EnvironmentObject var store: Store
            @State private var isVisible: Bool
        }
        """
        let options = FormatOptions(
            preserveSwiftUIPropertyWrapperAccessControl: ["@Binding", "@ObservedObject", "@EnvironmentObject"]
        )
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties, options: options)
    }

    func testPreserveOptionCanBeEmptied() {
        let input = """
        struct ContentView: View {
            @Binding var isPresented: Bool
            @ObservedObject var viewModel: ViewModel
        }
        """
        let output = """
        struct ContentView: View {
            @Binding private var isPresented: Bool
            @ObservedObject private var viewModel: ViewModel
        }
        """
        let options = FormatOptions(preserveSwiftUIPropertyWrapperAccessControl: [])
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties, options: options)
    }

    func testPreserveOptionAcceptsWrapperWithoutAtSign() {
        let input = """
        struct ContentView: View {
            @ObservedObject var viewModel: ViewModel
        }
        """
        let options = FormatOptions(preserveSwiftUIPropertyWrapperAccessControl: ["ObservedObject"])
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties, options: options)
    }

    func testPrivateNamespacedDynamicProperty() {
        let input = """
        struct ContentView: View {
            @SwiftUI::State var counter: Int
        }
        """
        let output = """
        struct ContentView: View {
            @SwiftUI::State private var counter: Int
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testUseExistingAccessControl() {
        let input = """
        struct ContentView: View {
            @State private var counter: Int
            @StateObject public var model: Model
            @State package var count: Int
            @State private(set) var isEnabled: Bool
            @StateObject public private(set) var viewModel: ViewModel
            private @State var value: Int
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties, exclude: [.redundantPublic])
    }

    func testDoesNotModifyNonStoredProperties() {
        let input = """
        struct ContentView: View {
            @State static var counter: Int

            func update() {
                @State var localCounter: Int
            }
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testStateVariableOnPreviousLine() {
        let input = """
        struct ContentView: View {
            @State
            var counter: Int
        }
        """
        let output = """
        struct ContentView: View {
            @State
            private var counter: Int
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
    }

    func testWithPreviewableOnSameLine() {
        // Don't add `private` to @Previewable property wrappers:
        let input = """
        struct ContentView: View {
            @Previewable @StateObject var counter: Int
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testWithPreviewableOnPreviousLine() {
        // Don't add `private` to @Previewable property wrappers:
        let input = """
        struct ContentView: View {
            @Previewable
            @State var counter: Int
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
    }

    func testAppStorageInObservableObjectRemainsUnchanged() {
        let input = """
        final class ViewModel: ObservableObject {
            @AppStorage("soundEffectsEnabled")
            var soundEffectsEnabled = true
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
        testFormatting(for: input, rule: .privateStateVariables)
    }

    func testAppStorageInUnrelatedStructRemainsUnchanged() {
        let input = """
        struct Settings {
            @AppStorage("soundEffectsEnabled")
            var soundEffectsEnabled = true
        }
        """
        testFormatting(for: input, rule: .privateSwiftUIDynamicProperties)
        testFormatting(for: input, rule: .privateStateVariables)
    }

    func testAppStorageInViewAndViewModifierBecomesPrivate() {
        let input = """
        struct AppSettingsScreen: View {
            @AppStorage("soundEffectsEnabled")
            var soundEffectsEnabled = true
        }

        struct SoundEffectsModifier: ViewModifier {
            @AppStorage("soundEffectsEnabled")
            var soundEffectsEnabled = true
        }
        """
        let output = """
        struct AppSettingsScreen: View {
            @AppStorage("soundEffectsEnabled")
            private var soundEffectsEnabled = true
        }

        struct SoundEffectsModifier: ViewModifier {
            @AppStorage("soundEffectsEnabled")
            private var soundEffectsEnabled = true
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
        testFormatting(for: input, output, rule: .privateStateVariables)
    }

    func testNestedTypesDoNotInheritViewEligibility() {
        let input = """
        struct AppSettingsScreen: View {
            @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true

            final class ViewModel: ObservableObject {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct Settings {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct NestedView: View {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }
        }
        """
        let output = """
        struct AppSettingsScreen: View {
            @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled = true

            final class ViewModel: ObservableObject {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct Settings {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct NestedView: View {
                @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled = true
            }
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
        testFormatting(for: input, output, rule: .privateStateVariables)
    }

    func testNestedTypesInExtensionsUseTheirOwnConformances() {
        let input = """
        struct AppSettingsScreen: View {}

        extension AppSettingsScreen {
            final class ViewModel: ObservableObject {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct NestedModifier: ViewModifier {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }
        }

        extension AppSettingsScreen.ViewModel {
            struct Settings {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }
        }
        """
        let output = """
        struct AppSettingsScreen: View {}

        extension AppSettingsScreen {
            final class ViewModel: ObservableObject {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }

            struct NestedModifier: ViewModifier {
                @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled = true
            }
        }

        extension AppSettingsScreen.ViewModel {
            struct Settings {
                @AppStorage("soundEffectsEnabled") var soundEffectsEnabled = true
            }
        }
        """
        testFormatting(for: input, output, rule: .privateSwiftUIDynamicProperties)
        testFormatting(for: input, output, rule: .privateStateVariables)
    }

    func testPrivateStateVariablesIsDeprecated() {
        XCTAssert(FormatRules.byName["privateStateVariables"]?.isDeprecated == true)
    }

    func testPrivateStateVariablesForwardsToPrivateSwiftUIDynamicProperties() {
        let input = """
        struct ContentView: View {
            @State var counter: Int
        }
        """
        let output = """
        struct ContentView: View {
            @State private var counter: Int
        }
        """
        testFormatting(for: input, output, rule: .privateStateVariables)
    }
}
