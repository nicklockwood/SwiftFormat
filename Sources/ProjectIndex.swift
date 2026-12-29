//
//  ProjectIndex.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 10/01/2026.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation
#if canImport(FoundationXML)
    import FoundationXML
#endif

enum ProjectContextFeature: String, Codable, Hashable {
    case declarations
    case functionReferences
    case symbolReferences
}

struct ProjectIndexDependency: Codable, Equatable {
    var features: Set<ProjectContextFeature>
    var fingerprint: String?
}

/// Builds a project index the first time a rule requests it. Concurrent callers
/// wait for the in-flight build instead of starting duplicate work.
final class ProjectIndexProvider {
    typealias Builder = (Set<ProjectContextFeature>) -> ProjectIndex?

    private let condition = NSCondition()
    // Builds must leave the caller's concurrentPerform context, otherwise nested parallel
    // source reads and parsing can be serialized while the other formatting workers wait.
    private let buildQueue = DispatchQueue(label: "com.charcoaldesign.swiftformat.project-index", qos: .userInteractive)
    private let builder: Builder
    private var index: ProjectIndex?
    private var availableFeatures = Set<ProjectContextFeature>()
    private var isBuilding = false

    init(builder: @escaping Builder) {
        self.builder = builder
    }

    func index(requiring features: Set<ProjectContextFeature>) -> ProjectIndex? {
        condition.lock()
        defer { condition.unlock() }
        while isBuilding || !features.isSubset(of: availableFeatures) {
            if !isBuilding {
                isBuilding = true
                let requestedFeatures = availableFeatures.union(features)
                buildQueue.async {
                    let index = self.builder(requestedFeatures)

                    self.condition.lock()
                    self.index = index
                    self.availableFeatures = requestedFeatures
                    self.isBuilding = false
                    self.condition.broadcast()
                    self.condition.unlock()
                }
            }
            condition.wait()
        }
        return index
    }
}

/// Tracks the project information actually requested while formatting one file.
final class ProjectIndexAccess {
    private let provider: ProjectIndexProvider?
    private(set) var dependency: ProjectIndexDependency?
    fileprivate(set) var lastIndex: ProjectIndex?

    init(provider: ProjectIndexProvider?) {
        self.provider = provider
    }

    func index(requiring features: Set<ProjectContextFeature>) -> ProjectIndex? {
        var index = provider?.index(requiring: features)
        if let lastIndex {
            index?.reuseDeclarations(from: lastIndex)
        }
        lastIndex = index
        let requestedFeatures = dependency?.features.union(features) ?? features
        dependency = ProjectIndexDependency(
            features: requestedFeatures,
            fingerprint: index?.fingerprint(for: requestedFeatures)
        )
        return index
    }
}

/// Lazily builds the current file's function-reference index if a rule needs it.
final class SourceFileIndexAccess {
    private let builder: () -> SourceFileIndex?
    private(set) var index: SourceFileIndex?
    private(set) var wasRequested = false

    init(index: SourceFileIndex? = nil, builder: @escaping () -> SourceFileIndex? = { nil }) {
        self.index = index
        self.builder = builder
    }

    func get() -> SourceFileIndex? {
        wasRequested = true
        if index == nil {
            index = builder()
        }
        return index
    }
}

/// Project information available to rules while formatting a file.
struct FormattingContext {
    static let empty = FormattingContext()

    let currentFileURL: URL?
    let projectIndexAccess: ProjectIndexAccess
    let sourceFileIndexAccess: SourceFileIndexAccess

    init(
        currentFileURL: URL? = nil,
        projectIndexProvider: ProjectIndexProvider? = nil,
        sourceFileIndex: SourceFileIndex? = nil
    ) {
        self.currentFileURL = currentFileURL
        projectIndexAccess = ProjectIndexAccess(provider: projectIndexProvider)
        sourceFileIndexAccess = SourceFileIndexAccess(index: sourceFileIndex)
    }

    init(
        currentFileURL: URL?,
        projectIndexAccess: ProjectIndexAccess,
        sourceFileIndexAccess: SourceFileIndexAccess = SourceFileIndexAccess()
    ) {
        self.currentFileURL = currentFileURL
        self.projectIndexAccess = projectIndexAccess
        self.sourceFileIndexAccess = sourceFileIndexAccess
    }

    init(currentFileURL: URL? = nil, projectIndex: ProjectIndex?) {
        self.currentFileURL = currentFileURL
        projectIndexAccess = ProjectIndexAccess(provider: projectIndex.map { projectIndex in
            ProjectIndexProvider { _ in projectIndex }
        })
        sourceFileIndexAccess = SourceFileIndexAccess()
    }
}

/// A compact, persistent summary of the declarations in a source file.
struct SourceFileIndex: Codable, Equatable {
    struct TypeDeclaration: Codable, Equatable {
        var name: String
        /// The visibility the type is declared with, or inherits from the extension it's declared in.
        var visibility: String
        var isProtocol: Bool = false
        var isGeneric: Bool = false
        var isResultBuilder: Bool = false
        var isDynamicMemberLookup: Bool = false
        var isNoncopyable: Bool = false
        var isUsableFromInline: Bool = false
    }

    struct ClassInheritance: Codable, Equatable {
        var className: String
        var inheritedTypes: [String]
    }

    /// The conformances and superclass declared by a type or extension.
    struct TypeConformance: Codable, Equatable {
        var typeName: String
        var conformances: [String]
    }

    struct ProtocolDeclaration: Codable, Equatable {
        var name: String
        var inheritedProtocols: [String]
        var attributedRequirements: [AttributedRequirement] = []
    }

    struct AttributedRequirement: Codable, Equatable {
        var name: String
        var kind: String
        var isStatic: Bool
        var argumentLabels: [String?]
        var attributes: [String]
    }

    struct FunctionDeclaration: Codable, Equatable {
        enum Kind: String, Codable {
            case function
            case initializer
            case subscriptDeclaration
        }

        var name: String
        var kind: Kind
        var declaringType: String?
        var isStatic: Bool
        var visibility: String
        var argumentLabels: [String?]
        var defaultArgumentIndices: [Int]
        var closureArgumentIndices: [Int]
        var autoclosureArgumentIndices: [Int]
        var attributedArgumentIndices: [Int]
        var returnType: String?
        var isFailable: Bool
        var argumentTypes: [String]?

        init(
            name: String,
            kind: Kind = .function,
            declaringType: String? = nil,
            isStatic: Bool = false,
            visibility: String = Visibility.internal.rawValue,
            argumentLabels: [String?],
            defaultArgumentIndices: [Int] = [],
            closureArgumentIndices: [Int] = [],
            autoclosureArgumentIndices: [Int],
            attributedArgumentIndices: [Int] = [],
            returnType: String? = nil,
            isFailable: Bool = false,
            argumentTypes: [String]? = nil
        ) {
            self.name = name
            self.kind = kind
            self.declaringType = declaringType
            self.isStatic = isStatic
            self.visibility = visibility
            self.argumentLabels = argumentLabels
            self.defaultArgumentIndices = defaultArgumentIndices
            self.closureArgumentIndices = closureArgumentIndices
            self.attributedArgumentIndices = attributedArgumentIndices
            self.autoclosureArgumentIndices = autoclosureArgumentIndices
            self.returnType = returnType
            self.isFailable = isFailable
            self.argumentTypes = argumentTypes
        }
    }

    struct FunctionReference: Codable, Hashable {
        var name: String
        /// `nil` when the function signature isn't explicit, as with a bare name or key path.
        var argumentLabels: [String?]?
        /// A receiver or enclosing type that can be established without type checking.
        var receiverType: String?
        /// Whether an unqualified reference is known to be in global scope.
        var isUnqualifiedGlobal: Bool

        init(
            name: String,
            argumentLabels: [String?]?,
            receiverType: String? = nil,
            isUnqualifiedGlobal: Bool = false
        ) {
            self.name = name
            self.argumentLabels = argumentLabels
            self.receiverType = receiverType
            self.isUnqualifiedGlobal = isUnqualifiedGlobal
        }
    }

    struct TypeMembers: Codable, Equatable {
        var typeName: String
        var instanceMembers: [String]
        var staticMembers: [String]
    }

    struct SymbolDeclaration: Codable, Equatable {
        var name: String
        var visibility: String
        var canBeRenamed: Bool
    }

    struct PropertyDeclaration: Codable, Equatable {
        var name: String
        var declaringType: String
        var type: String?
        var isStatic: Bool = false
    }

    /// A function declared with `@warn_unqualified_access`.
    /// Unlike `functionDeclarations`, these include private functions.
    struct UnqualifiedAccessWarning: Codable, Equatable {
        var functionName: String
        var isPrivate: Bool
    }

    struct TypealiasDeclaration: Codable, Equatable {
        var name: String
        var target: String
        var accessControlLevel: String
        var isClosure: Bool
        /// A non-optional reference to another type, e.g. Handler in Operations.Handler<Int>.
        var referencedTypeName: String?

        var isFileScoped: Bool {
            accessControlLevel == Visibility.private.rawValue || accessControlLevel == Visibility.fileprivate.rawValue
        }
    }

    static let cacheVersion = 17

    var contentHash: String
    var moduleIdentifiers: [String]
    var typeDeclarations: [TypeDeclaration]
    var typealiases: [TypealiasDeclaration]
    var classInheritances: [ClassInheritance]
    var typeConformances: [TypeConformance]
    var protocolDeclarations: [ProtocolDeclaration]
    var functionDeclarations: [FunctionDeclaration]
    var unqualifiedAccessWarnings: [UnqualifiedAccessWarning]
    var propertyDeclarations: [PropertyDeclaration]
    var typeMembers: [TypeMembers]
    var symbolDeclarations: [SymbolDeclaration]
    var functionReferences: [FunctionReference]
    var symbolReferences: [String]
    var includesFunctionReferences: Bool
    var includesSymbolReferences: Bool

    init(
        contentHash: String,
        moduleIdentifiers: Set<String>,
        typeDeclarations: [TypeDeclaration],
        typealiases: [TypealiasDeclaration] = [],
        classInheritances: [ClassInheritance] = [],
        typeConformances: [TypeConformance] = [],
        protocolDeclarations: [ProtocolDeclaration] = [],
        functionDeclarations: [FunctionDeclaration],
        unqualifiedAccessWarnings: [UnqualifiedAccessWarning] = [],
        propertyDeclarations: [PropertyDeclaration] = [],
        typeMembers: [TypeMembers],
        symbolDeclarations: [SymbolDeclaration],
        functionReferences: [FunctionReference] = [],
        symbolReferences: [String] = [],
        includesFunctionReferences: Bool = true,
        includesSymbolReferences: Bool = true
    ) {
        self.contentHash = contentHash
        self.moduleIdentifiers = moduleIdentifiers.sorted()
        self.typeDeclarations = typeDeclarations
        self.typealiases = typealiases
        self.classInheritances = classInheritances
        self.typeConformances = typeConformances
        self.protocolDeclarations = protocolDeclarations
        self.functionDeclarations = functionDeclarations
        self.unqualifiedAccessWarnings = unqualifiedAccessWarnings
        self.propertyDeclarations = propertyDeclarations
        self.typeMembers = typeMembers
        self.symbolDeclarations = symbolDeclarations
        self.functionReferences = functionReferences
        self.symbolReferences = symbolReferences
        self.includesFunctionReferences = includesFunctionReferences
        self.includesSymbolReferences = includesSymbolReferences
    }
}

/// A read-only view of all source summaries discovered for a formatting run.
struct ProjectIndex {
    enum FunctionCallReceiver: Equatable {
        /// A call without an explicit receiver. `nil` represents a free function.
        case unqualified(declaringType: String?, isStatic: Bool)
        /// A call through `self` or another known instance.
        case instance(type: String)
        /// A call through `Self` or an explicit type name.
        case type(String)
    }

    struct ResolvedFunctionCall: Equatable {
        struct Match: Equatable {
            var declaration: SourceFileIndex.FunctionDeclaration
            var parameterIndices: [Int]
        }

        var matches: [Match]
    }

    struct MemberNamesByType: Codable, Equatable {
        static let empty = MemberNamesByType()

        var instance = [String: Set<String>]()
        var staticOrClass = [String: Set<String>]()
    }

    struct DeclarationNames: Equatable {
        var declared: Set<String>
        var eligible: Set<String>
        var protected: Set<String>
    }

    enum ConformanceRequirementStatus: Equatable {
        /// A protocol or superclass declares a matching function.
        case required
        /// Every protocol and superclass is known, and none declares a matching function.
        case notRequired
        /// A protocol or superclass isn't a unique project declaration, so its requirements aren't known.
        case unknown
    }

    private struct TypeKey: Codable, Hashable {
        var moduleIdentifier: String
        var name: String
    }

    struct File: Codable, Equatable {
        var contentHash: String
        var moduleIdentifiers: [String]
        var includesFunctionReferences: Bool
        var includesSymbolReferences: Bool

        init(_ index: SourceFileIndex) {
            contentHash = index.contentHash
            moduleIdentifiers = index.moduleIdentifiers
            includesFunctionReferences = index.includesFunctionReferences
            includesSymbolReferences = index.includesSymbolReferences
        }
    }

    struct Fingerprints: Codable, Equatable {
        var declarations: String
        var functionReferences: String
        var symbolReferences: String
        var all: String
    }

    let files: [String: File]
    /// The modules containing the current file. Set by `projectIndexOrCurrentFile()`.
    var currentModuleIdentifiers = [String]()
    fileprivate var currentFilePath: String?
    let fingerprints: Fingerprints
    var fingerprint: String {
        fingerprints.all
    }

    private struct TypesTable: Codable {
        var typeVisibilities: [TypeKey: Set<String>]
        var typesByModule: [TypeKey: [SourceFileIndex.TypeDeclaration]]
        var protocolsByModule: Set<TypeKey>
        var protocolDeclarationsByModule: [TypeKey: [SourceFileIndex.ProtocolDeclaration]]
        var conformancesByModule: [TypeKey: Set<String>]
        var inheritedClassNamesByModule: [String: Set<String>]
        var inheritedClassNames: Set<String>
        var inheritedNamesByTypeName: [String: Set<String>]
        var typeAndProtocolCountsByModule: [TypeKey: Int]
        var dynamicMemberLookupTypesByModule: [String: Set<String>]
        var noncopyableTypesByModule: [String: Set<String>]
        var typealiasesByModule: [String: [SourceFileIndex.TypealiasDeclaration]]
        var privateTypealiasesByFile: [String: [SourceFileIndex.TypealiasDeclaration]]
        var protocolNames: Set<String>
        var conformancesByFile: [String: [SourceFileIndex.TypeConformance]]
    }

    private var types: ProjectIndexTable<TypesTable>
    /// These narrow queries do not need inheritance, protocol or conformance data.
    private let typeVisibilitiesByModule: [String: ProjectIndexTable<[String: Set<String>]>]

    private var typesByModule: [TypeKey: [SourceFileIndex.TypeDeclaration]] {
        types.value.typesByModule
    }

    private var protocolsByModule: Set<TypeKey> {
        types.value.protocolsByModule
    }

    private var protocolDeclarationsByModule: [TypeKey: [SourceFileIndex.ProtocolDeclaration]] {
        types.value.protocolDeclarationsByModule
    }

    private var conformancesByModule: [TypeKey: Set<String>] {
        types.value.conformancesByModule
    }

    private var inheritedClassNamesByModule: [String: Set<String>] {
        types.value.inheritedClassNamesByModule
    }

    private var inheritedClassNames: Set<String> {
        types.value.inheritedClassNames
    }

    private var inheritedNamesByTypeName: [String: Set<String>] {
        types.value.inheritedNamesByTypeName
    }

    private var typeAndProtocolCountsByModule: [TypeKey: Int] {
        types.value.typeAndProtocolCountsByModule
    }

    private var dynamicMemberLookupTypesByModule: [String: Set<String>] {
        types.value.dynamicMemberLookupTypesByModule
    }

    private var noncopyableTypesByModule: [String: Set<String>] {
        types.value.noncopyableTypesByModule
    }

    private struct FunctionsTable: Codable {
        var functionDeclarationsByModule: [String: [String: [SourceFileIndex.FunctionDeclaration]]]
        var staticPropertiesByModule: [TypeKey: [SourceFileIndex.PropertyDeclaration]]
        var propertiesByFile: [String: [SourceFileIndex.PropertyDeclaration]]
        var unqualifiedAccessWarningsByFile: [String: [SourceFileIndex.UnqualifiedAccessWarning]]
    }

    private var renamedAutoclosures = Set<String>()
    private var functions: ProjectIndexTable<FunctionsTable>
    private var functionDeclarationsByModule: [String: [String: [SourceFileIndex.FunctionDeclaration]]] {
        functions.value.functionDeclarationsByModule
    }

    private var staticPropertiesByModule: [TypeKey: [SourceFileIndex.PropertyDeclaration]] {
        functions.value.staticPropertiesByModule
    }

    private struct MembersTable: Codable {
        var memberNamesByModule: [String: MemberNamesByType]
    }

    private let members: ProjectIndexTable<MembersTable>
    private var memberNamesByModule: [String: MemberNamesByType] {
        members.value.memberNamesByModule
    }

    private struct NamesTable: Codable {
        var symbolDeclarationCountsByName: [String: Int]
        var typeDeclarationCountsByShortName: [String: Int]
        var symbolDeclarationNames: Set<String>
    }

    private let names: ProjectIndexTable<NamesTable>
    private var symbolDeclarationCountsByName: [String: Int] {
        names.value.symbolDeclarationCountsByName
    }

    private var typeDeclarationCountsByShortName: [String: Int] {
        names.value.typeDeclarationCountsByShortName
    }

    private var symbolDeclarationNames: Set<String> {
        names.value.symbolDeclarationNames
    }

    private struct SymbolsTable: Codable {
        var symbolDeclarationsByModule: [String: [SourceFileIndex.SymbolDeclaration]]
    }

    private let symbols: ProjectIndexTable<SymbolsTable>

    /// Lookup keys for the original source files. A rename can update these without
    /// requesting or scanning the lazy reference tables before a rule needs them.
    private struct ReferenceKeys {
        var identifiers: Set<String>
        var symbols: Set<String>

        init(_ name: String) {
            identifiers = [name, "`\(name)`"]
            symbols = identifiers.union(["_\(name)", "$\(name)"])
        }

        mutating func formUnion(_ other: Self) {
            identifiers.formUnion(other.identifiers)
            symbols.formUnion(other.symbols)
        }
    }

    private var referenceKeys = [String: ReferenceKeys]()
    private var symbolDeclarationsByModule: [String: [SourceFileIndex.SymbolDeclaration]] {
        symbols.value.symbolDeclarationsByModule
    }

    private struct FunctionReferencesTable: Codable {
        var functionReferencesByModule: [String: [String: [SourceFileIndex.FunctionReference]]]
        var referencesByFile: [String: [SourceFileIndex.FunctionReference]]
    }

    private let functionReferences: ProjectIndexTable<FunctionReferencesTable>
    private var functionReferencesByModule: [String: [String: [SourceFileIndex.FunctionReference]]] {
        functionReferences.value.functionReferencesByModule
    }

    private struct SymbolReferencesTable: Codable {
        var referencesByFile: [String: [String]]
    }

    private let symbolReferences: ProjectIndexTable<SymbolReferencesTable>

    init(files: [String: SourceFileIndex]) {
        self.files = files.mapValues(File.init)
        var typeVisibilities = [TypeKey: Set<String>]()
        var inheritedClassNamesByModule = [String: Set<String>]()
        var typeAndProtocolCountsByModule = [TypeKey: Int]()
        var functionDeclarationsByModule = [String: [String: [SourceFileIndex.FunctionDeclaration]]]()
        var functionReferencesByModule = [String: [String: [SourceFileIndex.FunctionReference]]]()
        var memberNamesByModule = [String: MemberNamesByType]()
        var dynamicMemberLookupTypesByModule = [String: Set<String>]()
        var noncopyableTypesByModule = [String: Set<String>]()
        var typealiasesByModule = [String: [SourceFileIndex.TypealiasDeclaration]]()
        var symbolDeclarationsByModule = [String: [SourceFileIndex.SymbolDeclaration]]()
        // Resolve extension targets across files before trusting their return types.
        // A generic parameter can shadow a nominal type with the same name.
        var typesByModule = [TypeKey: [SourceFileIndex.TypeDeclaration]]()
        var protocolsByModule = Set<TypeKey>()
        var protocolDeclarationsByModule = [TypeKey: [SourceFileIndex.ProtocolDeclaration]]()
        var conformancesByModule = [TypeKey: Set<String>]()
        var staticPropertiesByModule = [TypeKey: [SourceFileIndex.PropertyDeclaration]]()
        for file in files.values {
            for module in file.moduleIdentifiers {
                for typealiasDeclaration in file.typealiases where !typealiasDeclaration.isFileScoped {
                    typealiasesByModule[module, default: []].append(typealiasDeclaration)
                }
                for declaration in file.protocolDeclarations {
                    let key = TypeKey(moduleIdentifier: module, name: declaration.name)
                    protocolsByModule.insert(key)
                    protocolDeclarationsByModule[key, default: []].append(declaration)
                    conformancesByModule[key, default: []].formUnion(declaration.inheritedProtocols)
                }
                for conformance in file.typeConformances {
                    let key = TypeKey(moduleIdentifier: module, name: conformance.typeName)
                    conformancesByModule[key, default: []].formUnion(conformance.conformances)
                }
                for property in file.propertyDeclarations where property.isStatic {
                    let key = TypeKey(moduleIdentifier: module, name: "\(property.declaringType).\(property.name)")
                    staticPropertiesByModule[key, default: []].append(property)
                }
                for type in file.typeDeclarations {
                    typesByModule[TypeKey(moduleIdentifier: module, name: type.name), default: []].append(type)
                    if type.isDynamicMemberLookup {
                        dynamicMemberLookupTypesByModule[module, default: []].insert(type.name)
                    }
                    if type.isNoncopyable {
                        noncopyableTypesByModule[module, default: []].insert(type.name.unqualifiedTypeName)
                    }
                }
            }
        }
        for file in files.values {
            for moduleIdentifier in file.moduleIdentifiers {
                let typeDeclarations = file.typeDeclarations.filter { !$0.isProtocol }
                for declaration in typeDeclarations {
                    let key = TypeKey(moduleIdentifier: moduleIdentifier, name: declaration.name)
                    typeVisibilities[key, default: []].insert(declaration.visibility)
                    if declaration.isUsableFromInline {
                        // Not a visibility, but it stops `isInternalType` from treating the type as internal.
                        typeVisibilities[key, default: []].insert(Self.usableFromInlineMarker)
                    }
                }
                for name in typeDeclarations.map(\.name) + file.protocolDeclarations.map(\.name) {
                    let key = TypeKey(moduleIdentifier: moduleIdentifier, name: name.unqualifiedTypeName)
                    typeAndProtocolCountsByModule[key, default: 0] += 1
                }
                for inheritance in file.classInheritances {
                    for inheritedType in inheritance.inheritedTypes {
                        inheritedClassNamesByModule[moduleIdentifier, default: []].insert(inheritedType)
                        if let unqualifiedName = inheritedType.split(separator: ".").last {
                            inheritedClassNamesByModule[moduleIdentifier, default: []].insert(
                                String(unqualifiedName)
                            )
                        }
                    }
                }
                for var declaration in file.functionDeclarations {
                    if let owner = declaration.declaringType {
                        let types = typesByModule[TypeKey(moduleIdentifier: moduleIdentifier, name: owner)] ?? []
                        if types.count != 1 || types[0].isGeneric || types[0].isProtocol {
                            declaration.returnType = nil
                            declaration.argumentTypes = nil
                        }
                    }
                    functionDeclarationsByModule[moduleIdentifier, default: [:]][declaration.name, default: []]
                        .append(declaration)
                }
                for reference in file.functionReferences {
                    functionReferencesByModule[moduleIdentifier, default: [:]][reference.name, default: []]
                        .append(reference)
                }
                for members in file.typeMembers {
                    if !members.instanceMembers.isEmpty {
                        memberNamesByModule[moduleIdentifier, default: .empty]
                            .instance[members.typeName, default: []]
                            .formUnion(members.instanceMembers)
                    }
                    if !members.staticMembers.isEmpty {
                        memberNamesByModule[moduleIdentifier, default: .empty]
                            .staticOrClass[members.typeName, default: []]
                            .formUnion(members.staticMembers)
                    }
                }
                symbolDeclarationsByModule[moduleIdentifier, default: []].append(
                    contentsOf: file.symbolDeclarations
                )
            }
        }
        var symbolDeclarationCountsByName = [String: Int]()
        var typeDeclarationCountsByShortName = [String: Int]()
        var inheritedNamesByTypeName = [String: Set<String>]()
        for file in files.values {
            for declaration in file.symbolDeclarations {
                symbolDeclarationCountsByName[declaration.name, default: 0] += 1
            }
            for declaration in file.typeDeclarations where !declaration.isProtocol {
                let name = declaration.name.split(separator: ".").last.map(String.init) ?? declaration.name
                typeDeclarationCountsByShortName[name, default: 0] += 1
            }
            // A type can be extended with more conformances in any file, so these aren't scoped to a module.
            for conformance in file.typeConformances {
                inheritedNamesByTypeName[conformance.typeName.unqualifiedTypeName, default: []]
                    .formUnion(conformance.conformances.inheritedNamesToResolve)
            }
            for declaration in file.protocolDeclarations {
                inheritedNamesByTypeName[declaration.name.unqualifiedTypeName, default: []]
                    .formUnion(declaration.inheritedProtocols.inheritedNamesToResolve)
            }
        }
        let modules = Set(files.values.flatMap(\.moduleIdentifiers))
        let visibilities = Dictionary(grouping: typeVisibilities, by: { $0.key.moduleIdentifier })
        typeVisibilitiesByModule = Dictionary(uniqueKeysWithValues: modules.map { module in
            (module, ProjectIndexTable(value: Dictionary(uniqueKeysWithValues:
                (visibilities[module] ?? []).map { ($0.key.name, $0.value) })))
        })
        types = ProjectIndexTable(value: .init(
            typeVisibilities: typeVisibilities,
            typesByModule: typesByModule,
            protocolsByModule: protocolsByModule,
            protocolDeclarationsByModule: protocolDeclarationsByModule,
            conformancesByModule: conformancesByModule,
            inheritedClassNamesByModule: inheritedClassNamesByModule,
            inheritedClassNames: inheritedClassNamesByModule.values.reduce(into: []) { $0.formUnion($1) },
            inheritedNamesByTypeName: inheritedNamesByTypeName,
            typeAndProtocolCountsByModule: typeAndProtocolCountsByModule,
            dynamicMemberLookupTypesByModule: dynamicMemberLookupTypesByModule,
            noncopyableTypesByModule: noncopyableTypesByModule,
            typealiasesByModule: typealiasesByModule,
            privateTypealiasesByFile: files.mapValues { $0.typealiases.filter(\.isFileScoped) }.filter { !$0.value.isEmpty },
            protocolNames: Set(files.values.flatMap { $0.protocolDeclarations.map(\.name.unqualifiedTypeName) }),
            conformancesByFile: files.mapValues(\.typeConformances)
        ))
        functions = ProjectIndexTable(value: .init(
            functionDeclarationsByModule: functionDeclarationsByModule,
            staticPropertiesByModule: staticPropertiesByModule,
            propertiesByFile: files.mapValues(\.propertyDeclarations),
            unqualifiedAccessWarningsByFile: files.mapValues(\.unqualifiedAccessWarnings).filter { !$0.value.isEmpty }
        ))
        members = ProjectIndexTable(value: .init(
            memberNamesByModule: memberNamesByModule
        ))
        names = ProjectIndexTable(value: .init(
            symbolDeclarationCountsByName: symbolDeclarationCountsByName,
            typeDeclarationCountsByShortName: typeDeclarationCountsByShortName,
            symbolDeclarationNames: Set(symbolDeclarationCountsByName.keys)
        ))
        symbols = ProjectIndexTable(value: .init(
            symbolDeclarationsByModule: symbolDeclarationsByModule
        ))
        functionReferences = ProjectIndexTable(value: .init(
            functionReferencesByModule: functionReferencesByModule,
            referencesByFile: files.mapValues(\.functionReferences)
        ))
        symbolReferences = ProjectIndexTable(value: .init(
            referencesByFile: files.mapValues(\.symbolReferences)
        ))
        let descriptions = files.keys.sorted().compactMap { path -> (String, String, String)? in
            guard let file = files[path] else { return nil }
            let types = file.typeDeclarations
                .map {
                    "\($0.name):\($0.visibility):\($0.isProtocol):\($0.isGeneric):\($0.isResultBuilder):\($0.isDynamicMemberLookup):\($0.isNoncopyable):\($0.isUsableFromInline)"
                }
                .sorted()
                .joined(separator: ",")
            let typealiases = file.typealiases
                .map { "\($0.name):\($0.target):\($0.accessControlLevel)" }
                .sorted()
                .joined(separator: ",")
            let classInheritances = file.classInheritances
                .map { "\($0.className):\($0.inheritedTypes.joined(separator: ","))" }
                .sorted()
                .joined(separator: ",")
            let typeConformances = file.typeConformances
                .map { "\($0.typeName):\($0.conformances.joined(separator: ","))" }
                .sorted()
                .joined(separator: ",")
            let protocolDeclarations = file.protocolDeclarations
                .map { declaration in
                    let requirements = declaration.attributedRequirements.map {
                        "\($0.kind):\($0.name):\($0.isStatic):\($0.argumentLabels.map { $0 ?? "_" }.joined(separator: ",")):\($0.attributes.joined(separator: ","))"
                    }.sorted().joined(separator: ";")
                    return "\(declaration.name):\(declaration.inheritedProtocols.joined(separator: ",")):\(requirements)"
                }
                .sorted()
                .joined(separator: ",")
            let functions = file.functionDeclarations
                .map { declaration in
                    let labels = declaration.argumentLabels.map { $0 ?? "_" }.joined(separator: ",")
                    let defaults = declaration.defaultArgumentIndices.map(String.init).joined(separator: ",")
                    let closures = declaration.closureArgumentIndices.map(String.init).joined(separator: ",")
                    let attributes = declaration.attributedArgumentIndices.map(String.init).joined(separator: ",")
                    let indices = declaration.autoclosureArgumentIndices.map(String.init).joined(separator: ",")
                    return "\(declaration.visibility):\(declaration.isStatic):\(declaration.isFailable):\(declaration.kind.rawValue):" +
                        "\(declaration.declaringType ?? "").\(declaration.name)(\(labels)):\(defaults):\(closures):\(attributes):\(indices):\(declaration.returnType ?? ""):\(declaration.argumentTypes?.joined(separator: ",") ?? "")"
                }
                .sorted()
                .joined(separator: ",")
            let unqualifiedAccessWarnings = file.unqualifiedAccessWarnings
                .map { "\($0.functionName):\($0.isPrivate)" }
                .sorted()
                .joined(separator: ",")
            let properties = file.propertyDeclarations
                .map { "\($0.declaringType).\($0.name):\($0.isStatic):\($0.type ?? "")" }
                .sorted().joined(separator: ",")
            let members = file.typeMembers
                .map { members in
                    let instance = members.instanceMembers.sorted().joined(separator: ",")
                    let staticMembers = members.staticMembers.sorted().joined(separator: ",")
                    return "\(members.typeName):\(instance):\(staticMembers)"
                }
                .sorted()
                .joined(separator: ",")
            let symbolDeclarations = file.symbolDeclarations
                .map { "\($0.name):\($0.visibility):\($0.canBeRenamed)" }
                .sorted()
                .joined(separator: ",")
            let functionReferences = file.functionReferences
                .map { reference in
                    let labels = reference.argumentLabels?.map { $0 ?? "_" }.joined(separator: ",") ?? "*"
                    let receiver = reference.receiverType ?? (reference.isUnqualifiedGlobal ? "<global>" : "?")
                    return "\(receiver).\(reference.name)(\(labels))"
                }
                .sorted()
                .joined(separator: ",")
            let declarations = "\(file.moduleIdentifiers.joined(separator: ",")):\(types):\(classInheritances):" +
                "\(typeConformances):\(protocolDeclarations):\(functions):\(unqualifiedAccessWarnings):" +
                "\(members):\(properties):\(symbolDeclarations):\(typealiases)"
            let symbolReferences = file.symbolReferences.sorted().joined(separator: ",")
            return (declarations, functionReferences, symbolReferences)
        }
        let declarationsFingerprint = computeHash(descriptions.map(\.0).joined(separator: ";"))
        let functionReferencesFingerprint = computeHash(
            descriptions.map { "\($0.0):\($0.1)" }.joined(separator: ";")
        )
        let symbolReferencesFingerprint = computeHash(
            descriptions.map { "\($0.0):\($0.2)" }.joined(separator: ";")
        )
        let fingerprint = computeHash(
            descriptions.map { "\($0.0):\($0.1):\($0.2)" }.joined(separator: ";")
        )
        fingerprints = Fingerprints(
            declarations: declarationsFingerprint,
            functionReferences: functionReferencesFingerprint,
            symbolReferences: symbolReferencesFingerprint,
            all: fingerprint
        )
    }

    init(partitions: [String: ProjectIndex]) {
        let ordered = partitions.keys.sorted().map { partitions[$0]! }
        files = ordered.reduce(into: [:]) { $0.merge($1.files) { _, new in new } }
        func fingerprint(_ keyPath: KeyPath<Fingerprints, String>) -> String {
            computeHash(partitions.keys.sorted().map { "\($0):\(partitions[$0]!.fingerprints[keyPath: keyPath])" }.joined(separator: ";"))
        }
        fingerprints = Fingerprints(declarations: fingerprint(\.declarations), functionReferences: fingerprint(\.functionReferences), symbolReferences: fingerprint(\.symbolReferences), all: fingerprint(\.all))
        let modules = Set(ordered.flatMap(\.typeVisibilitiesByModule.keys))
        typeVisibilitiesByModule = Dictionary(uniqueKeysWithValues: modules.map { module in
            let tables = ordered.compactMap { $0.typeVisibilitiesByModule[module] }
            return (module, ProjectIndexTable(load: {
                tables.reduce(into: [:]) { result, table in
                    result.merge(table.value) { $0.union($1) }
                }
            }))
        })
        types = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).types.value
            for partition in ordered {
                let table = partition.types.value
                result.typeVisibilities.merge(table.typeVisibilities) { $0.union($1) }
                result.typesByModule.merge(table.typesByModule, uniquingKeysWith: +)
                result.protocolsByModule.formUnion(table.protocolsByModule)
                result.protocolDeclarationsByModule.merge(table.protocolDeclarationsByModule, uniquingKeysWith: +)
                result.conformancesByModule.merge(table.conformancesByModule) { $0.union($1) }
                result.inheritedClassNamesByModule.merge(table.inheritedClassNamesByModule) { $0.union($1) }
                result.inheritedClassNames.formUnion(table.inheritedClassNames)
                result.inheritedNamesByTypeName.merge(table.inheritedNamesByTypeName) { $0.union($1) }
                result.typeAndProtocolCountsByModule.merge(table.typeAndProtocolCountsByModule, uniquingKeysWith: +)
                result.dynamicMemberLookupTypesByModule.merge(table.dynamicMemberLookupTypesByModule) { $0.union($1) }
                result.noncopyableTypesByModule.merge(table.noncopyableTypesByModule) { $0.union($1) }
                result.typealiasesByModule.merge(table.typealiasesByModule, uniquingKeysWith: +)
                result.privateTypealiasesByFile.merge(table.privateTypealiasesByFile, uniquingKeysWith: +)
                result.protocolNames.formUnion(table.protocolNames)
                result.conformancesByFile.merge(table.conformancesByFile, uniquingKeysWith: +)
            }
            return result
        })
        functions = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).functions.value
            for partition in ordered {
                let table = partition.functions.value
                result.functionDeclarationsByModule.merge(table.functionDeclarationsByModule) { $0.merging($1, uniquingKeysWith: +) }
                result.staticPropertiesByModule.merge(table.staticPropertiesByModule, uniquingKeysWith: +)
                result.propertiesByFile.merge(table.propertiesByFile, uniquingKeysWith: +)
                result.unqualifiedAccessWarningsByFile.merge(table.unqualifiedAccessWarningsByFile, uniquingKeysWith: +)
            }
            return result
        })
        members = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).members.value
            for partition in ordered {
                let table = partition.members.value
                for (module, members) in table.memberNamesByModule {
                    result.memberNamesByModule[module, default: .empty].instance.merge(members.instance) { $0.union($1) }
                    result.memberNamesByModule[module, default: .empty].staticOrClass.merge(members.staticOrClass) { $0.union($1) }
                }
            }
            return result
        })
        names = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).names.value
            for partition in ordered {
                let table = partition.names.value
                result.symbolDeclarationCountsByName.merge(table.symbolDeclarationCountsByName, uniquingKeysWith: +)
                result.typeDeclarationCountsByShortName.merge(table.typeDeclarationCountsByShortName, uniquingKeysWith: +)
                result.symbolDeclarationNames.formUnion(table.symbolDeclarationNames)
            }
            return result
        })
        symbols = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).symbols.value
            for partition in ordered {
                let table = partition.symbols.value
                result.symbolDeclarationsByModule.merge(table.symbolDeclarationsByModule, uniquingKeysWith: +)
            }
            return result
        })
        functionReferences = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).functionReferences.value
            for partition in ordered {
                let table = partition.functionReferences.value
                result.functionReferencesByModule.merge(table.functionReferencesByModule) { $0.merging($1, uniquingKeysWith: +) }
                result.referencesByFile.merge(table.referencesByFile, uniquingKeysWith: +)
            }
            return result
        })
        symbolReferences = ProjectIndexTable(load: {
            var result = ProjectIndex(files: [:]).symbolReferences.value
            for partition in ordered {
                let table = partition.symbolReferences.value
                result.referencesByFile.merge(table.referencesByFile, uniquingKeysWith: +)
            }
            return result
        })
    }

    init(snapshot: ProjectIndexSnapshot, directory: URL, rebuild: @escaping () -> ProjectIndex) {
        files = snapshot.files
        fingerprints = snapshot.fingerprints
        let modules = Set(snapshot.files.values.flatMap(\.moduleIdentifiers))
        typeVisibilitiesByModule = Dictionary(uniqueKeysWithValues: modules.map { module in
            let url = directory.appendingPathComponent(Self.typeVisibilityTableName(for: module) + ".json")
            return (module, ProjectIndexTable(url: url) {
                rebuild().typeVisibilitiesByModule[module]?.value ?? [:]
            })
        })
        types = ProjectIndexTable(url: directory.appendingPathComponent("types.json")) { rebuild().types.value }
        functions = ProjectIndexTable(url: directory.appendingPathComponent("functions.json")) { rebuild().functions.value }
        members = ProjectIndexTable(url: directory.appendingPathComponent("members.json")) { rebuild().members.value }
        names = ProjectIndexTable(url: directory.appendingPathComponent("names.json")) { rebuild().names.value }
        symbols = ProjectIndexTable(url: directory.appendingPathComponent("symbols.json")) { rebuild().symbols.value }
        functionReferences = ProjectIndexTable(url: directory.appendingPathComponent("functionReferences.json")) { rebuild().functionReferences.value }
        symbolReferences = ProjectIndexTable(url: directory.appendingPathComponent("symbolReferences.json")) { rebuild().symbolReferences.value }
    }

    static let tableNames = ["types", "functions", "members", "names", "symbols", "functionReferences", "symbolReferences"]

    static func typeVisibilityTableName(for module: String) -> String {
        "typeVisibilities-" + computeHash(module)
    }

    var persistedTableNames: [String] {
        Self.tableNames + typeVisibilitiesByModule.keys.sorted().map(Self.typeVisibilityTableName)
    }

    func writeTables(to directory: URL) throws {
        for (module, table) in typeVisibilitiesByModule {
            try table.write(to: directory.appendingPathComponent(Self.typeVisibilityTableName(for: module) + ".json"))
        }
        try types.write(to: directory.appendingPathComponent("types.json"))
        try functions.write(to: directory.appendingPathComponent("functions.json"))
        try members.write(to: directory.appendingPathComponent("members.json"))
        try names.write(to: directory.appendingPathComponent("names.json"))
        try symbols.write(to: directory.appendingPathComponent("symbols.json"))
        try functionReferences.write(to: directory.appendingPathComponent("functionReferences.json"))
        try symbolReferences.write(to: directory.appendingPathComponent("symbolReferences.json"))
    }

    func propertyDeclarations(visibleFrom fileURL: URL? = nil) -> [SourceFileIndex.PropertyDeclaration] {
        let modules = fileURL.map { Set(files[$0.standardizedFileURL.path]?.moduleIdentifiers ?? []) }
        return functions.value.propertiesByFile.flatMap { path, declarations -> [SourceFileIndex.PropertyDeclaration] in
            if let modules, modules.isDisjoint(with: files[path]?.moduleIdentifiers ?? []) {
                return []
            }
            return declarations
        }
    }

    func fingerprint(for features: Set<ProjectContextFeature>) -> String {
        switch (features.contains(.functionReferences), features.contains(.symbolReferences)) {
        case (true, true):
            return fingerprint
        case (true, false):
            return fingerprints.functionReferences
        case (false, true):
            return fingerprints.symbolReferences
        case (false, false):
            return fingerprints.declarations
        }
    }

    /// Whether another indexed file contains a possible reference to the declaration.
    /// Name-only matching is intentionally conservative: ambiguous references preserve declarations.
    func containsSymbolReference(
        named name: String,
        visibility: Visibility,
        visibleFrom fileURL: URL
    ) -> Bool? {
        let path = fileURL.standardizedFileURL.path
        guard visibility > .fileprivate,
              let file = files[path],
              file.includesSymbolReferences
        else { return nil }
        let moduleIdentifiers = Set(file.moduleIdentifiers)
        if visibility == .internal, moduleIdentifiers.isEmpty {
            return nil
        }
        let variants = referenceKeys[name]?.symbols ?? ReferenceKeys(name).symbols
        return files.contains { candidatePath, candidate in
            guard candidatePath != path,
                  candidate.includesSymbolReferences,
                  visibility != .internal || !moduleIdentifiers.isDisjoint(with: candidate.moduleIdentifiers)
            else { return false }
            return !variants.isDisjoint(with: symbolReferences.value.referencesByFile[candidatePath] ?? [])
        }
    }

    private func referenceNames(for name: String) -> Set<String> {
        guard !referenceKeys.isEmpty else { return [name] }
        return referenceKeys[Token.identifier(name).unescaped()]?.identifiers ?? [name]
    }

    private func referenceLabels(_ labels: [String?], match declaration: [String?]) -> Bool {
        guard labels.count == declaration.count else { return false }
        return zip(labels, declaration).allSatisfy { label, current in
            guard let label, let current else { return label == current }
            return label == current || referenceNames(for: current).contains(label)
        }
    }

    private func referenceReceiver(_ receiver: String, matches type: String) -> Bool {
        if receiver == type {
            return true
        }
        guard !referenceKeys.isEmpty else { return false }
        let components = receiver.split(separator: ".")
        let current = type.split(separator: ".")
        return components.count == current.count && zip(components, current).allSatisfy { name, component in
            name == component || referenceNames(for: String(component)).contains(String(name))
        }
    }

    /// Whether a function is used as a value in any module containing the current file.
    func containsFunctionReference(
        named name: String,
        argumentLabels: [String?],
        declaringType: String?,
        declaringTypeKind: String?,
        visibility: Visibility,
        visibleFrom fileURL: URL
    ) -> Bool {
        let path = fileURL.standardizedFileURL.path
        let names = referenceNames(for: name)
        let references: [SourceFileIndex.FunctionReference]
        if visibility <= .fileprivate {
            references = (functionReferences.value.referencesByFile[path] ?? []).filter { names.contains($0.name) }
        } else {
            guard let moduleIdentifiers = files[path]?.moduleIdentifiers else { return false }
            references = moduleIdentifiers.flatMap { module in
                names.flatMap { functionReferencesByModule[module]?[$0] ?? [] }
            }
        }
        return references.contains { reference in
            if let labels = reference.argumentLabels, !referenceLabels(labels, match: argumentLabels) {
                return false
            }
            guard let declaringType else { return true }
            if reference.isUnqualifiedGlobal {
                return false
            }
            guard let receiverType = reference.receiverType else {
                return true
            }
            if referenceReceiver(receiverType, matches: declaringType) ||
                referenceReceiver(receiverType, matches: declaringType.unqualifiedTypeName)
            {
                return true
            }
            return !["actor", "enum", "struct"].contains(declaringTypeKind)
        }
    }

    /// Recorded alongside a type's visibility when it's declared `@usableFromInline`.
    static let usableFromInlineMarker = "@usableFromInline"

    /// Whether the given type is unambiguously internal, and not `@usableFromInline`,
    /// in every module containing the current file.
    func isInternalType(named name: String, from fileURL: URL) -> Bool {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers, !moduleIdentifiers.isEmpty else {
            return false
        }
        return moduleIdentifiers.allSatisfy { moduleIdentifier in
            typeVisibilitiesByModule[moduleIdentifier]?.value[name] == [Visibility.internal.rawValue]
        }
    }

    /// The visibility of the given type in the current file's modules, limited by the types it's nested in.
    /// Returns `nil` if none of the types are known.
    func typeVisibility(named name: String) -> Visibility? {
        let components = name.components(separatedBy: ".")
        let enclosingTypeVisibilities = components.indices.dropFirst().compactMap { index in
            // Types nested in a `private` type can be `fileprivate`
            declaredTypeVisibility(named: components[..<index].joined(separator: ".")).map { max($0, .fileprivate) }
        }
        return ([declaredTypeVisibility(named: name)].compactMap { $0 } + enclosingTypeVisibilities).min()
    }

    /// The most restrictive declared visibility of the given type in the current file's modules,
    /// or `nil` if the type isn't declared in every one of them.
    private func declaredTypeVisibility(named name: String) -> Visibility? {
        var result: Visibility?
        for moduleIdentifier in currentModuleIdentifiers {
            let key = TypeKey(moduleIdentifier: moduleIdentifier, name: name)
            guard let visibility = typesByModule[key]?.compactMap({ Visibility(rawValue: $0.visibility) }).min()
            else { return nil }
            result = min(result ?? visibility, visibility)
        }
        return result
    }

    /// Whether the given type is declared in every module containing the current file.
    func containsType(named name: String, visibleFrom fileURL: URL) -> Bool {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              !moduleIdentifiers.isEmpty
        else { return false }
        return moduleIdentifiers.allSatisfy { moduleIdentifier in
            typeVisibilitiesByModule[moduleIdentifier]?.value[name] != nil
        }
    }

    func declarationCountsAreUnambiguous(for shortName: String) -> Bool {
        symbolDeclarationCountsByName[shortName, default: 0] ==
            typeDeclarationCountsByShortName[shortName, default: 0]
    }

    func containsSymbolDeclaration(named name: String) -> Bool {
        symbolDeclarationNames.contains(name)
    }

    /// Whether the class is subclassed anywhere allowed by its visibility.
    /// Short-name matches are deliberately conservative when qualification is ambiguous.
    func isClassSubclassed(
        named name: String,
        visibility: Visibility,
        visibleFrom fileURL: URL
    ) -> Bool {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              !moduleIdentifiers.isEmpty
        else { return false }
        let unqualifiedName = name.split(separator: ".").last.map(String.init) ?? name
        if visibility == .package {
            return inheritedClassNames.contains(name) || inheritedClassNames.contains(unqualifiedName)
        }
        return moduleIdentifiers.contains { moduleIdentifier in
            let inheritedNames = inheritedClassNamesByModule[moduleIdentifier] ?? []
            return inheritedNames.contains(name) || inheritedNames.contains(unqualifiedName)
        }
    }

    /// Whether a protocol or superclass of the type declares a function with the given signature.
    ///
    /// Protocol inheritance and superclasses are followed. Any protocol or superclass that isn't a
    /// uniquely named project declaration is `unknown`, since its requirements can't be seen.
    func conformanceRequirementStatus(
        forType typeName: String,
        functionName: String,
        isStatic: Bool,
        argumentLabels: [String?],
        visibleFrom fileURL: URL
    ) -> ConformanceRequirementStatus {
        guard let moduleIdentifiers = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers,
              !moduleIdentifiers.isEmpty
        else { return .unknown }
        // Methods in an extension of a project protocol may be default implementations of its requirements.
        let typeNames = referenceNames(for: typeName.unqualifiedTypeName)
        guard types.value.protocolNames.isDisjoint(with: typeNames) else { return .unknown }
        let names = referenceNames(for: functionName)
        var visitedNames = Set<String>()
        var pendingNames = typeNames.reduce(into: Set<String>()) { inherited, name in
            inherited.formUnion(inheritedNamesByTypeName[name] ?? [])
        }
        var status = ConformanceRequirementStatus.notRequired
        while let name = pendingNames.popFirst() {
            guard visitedNames.insert(name).inserted else { continue }
            guard moduleIdentifiers.allSatisfy({
                typeAndProtocolCountsByModule[TypeKey(moduleIdentifier: $0, name: name)] == 1
            }) else {
                status = .unknown
                continue
            }
            let isRequired = moduleIdentifiers.contains { moduleIdentifier in
                names.contains { method in
                    functionDeclarationsByModule[moduleIdentifier]?[method]?.contains {
                        $0.kind == .function && $0.isStatic == isStatic && referenceLabels($0.argumentLabels, match: argumentLabels) &&
                            $0.declaringType?.unqualifiedTypeName == name
                    } == true
                }
            }
            if isRequired {
                return .required
            }
            pendingNames.formUnion(inheritedNamesByTypeName[name] ?? [])
        }
        return status
    }

    /// Standard library and Foundation protocols that inherit from `Sendable`
    private static let sendableProtocols: Set<String> = [
        "Sendable", "Error", "LocalizedError", "CustomNSError", "RecoverableError", "CodingKey",
    ]

    /// Whether another file conforms the type to a protocol that inherits from `Sendable`.
    /// The type's `Sendable` conformance then can't be implicit, since the compiler requires it
    /// to "occur in the same source file" as the type.
    func requiresExplicitSendable(forType typeName: String, visibleFrom fileURL: URL) -> Bool {
        let path = fileURL.standardizedFileURL.path
        guard let file = files[path], !file.moduleIdentifiers.isEmpty else { return false }
        let sameFileConformances = (types.value.conformancesByFile[path] ?? []).filter { $0.typeName == typeName }
            .flatMap(\.conformances.inheritedNamesToResolve)
        return file.moduleIdentifiers.contains { module in
            var pending = (conformancesByModule[TypeKey(moduleIdentifier: module, name: typeName)] ?? [])
                .subtracting(sameFileConformances)
                .map { (name: $0, owner: typeName) }
            var visited = Set<String>()
            while let next = pending.popLast() {
                if Self.sendableProtocols.contains(next.name) {
                    return true
                }
                let key = declarationTypeKey(named: next.name, relativeTo: next.owner, in: module)
                guard visited.insert(key.name).inserted else { continue }
                for declaration in protocolDeclarationsByModule[key] ?? [] {
                    pending += declaration.inheritedProtocols.map { (name: $0, owner: key.name) }
                }
            }
            return false
        }
    }

    /// Explicit returns suppress both declared and inherited result builders.
    func hasResultBuilder(for function: Formatter.FunctionDeclaration, in formatter: Formatter, visibleFrom fileURL: URL) -> Bool {
        let start = formatter.startOfModifiers(at: function.keywordIndex, includingAttributes: true)
        let attributes = formatter.startOfConditionalAttributeBlocks(before: start) ..< function.keywordIndex
        for token in formatter.tokens[attributes] {
            if token.string.hasSuffix("Builder") {
                return true
            }
            if token.isAttribute, let modules = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers,
               modules.contains(where: { isResultBuilderAttribute(token.string, relativeTo: "", in: $0) })
            {
                return true
            }
        }
        guard let body = function.bodyRange?.lowerBound else { return false }
        return hasInheritedResultBuilder(at: body, in: formatter, visibleFrom: fileURL)
    }

    /// Whether a matching protocol requirement can supply a result builder to this body.
    /// Parameter types aren't used to disambiguate overloads: preserving a possible builder is safer.
    func hasInheritedResultBuilder(at scope: Int, in formatter: Formatter, visibleFrom fileURL: URL) -> Bool {
        let declarations = formatter.parseDeclarations(_useForEachToken: false)
        guard let type = formatter.parseEnclosingType(containing: scope, declarations: declarations),
              let owner = type.fullyQualifiedName,
              let declaration = type.body.declaration(containing: scope),
              let modules = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers
        else { return false }
        let body: ClosedRange<Int>?
        let labels: [String?]
        switch declaration.keyword {
        case "func", "subscript":
            let function = formatter.parseFunctionDeclaration(keywordIndex: declaration.keywordIndex)
            body = function?.bodyRange
            labels = function?.arguments.map(\.externalLabel) ?? []
        case "var":
            body = declaration.parsePropertyDeclaration()?.body?.scopeRange
            labels = []
        default:
            return false
        }
        guard let body, formatter.getterScope(inBodyScope: body)?.lowerBound == scope else { return false }
        let isStatic = declaration.modifiers.contains("static") || declaration.modifiers.contains("class")
        let memberName = declaration.name ?? declaration.keyword
        return modules.contains { module in
            var pending = Set([owner])
            var visited = Set<String>()
            while let name = pending.popFirst() {
                guard visited.insert(name).inserted else { continue }
                let key = TypeKey(moduleIdentifier: module, name: name)
                let protocols = protocolDeclarationsByModule[key] ?? []
                if protocols.count == 1, let proto = protocols.first,
                   proto.attributedRequirements.contains(where: { requirement in
                       requirement.kind == declaration.keyword && requirement.name == memberName &&
                           requirement.isStatic == isStatic && requirement.argumentLabels == labels &&
                           requirement.attributes.contains { isResultBuilderAttribute($0, relativeTo: name, in: module) }
                   })
                {
                    return true
                }
                pending.formUnion((conformancesByModule[key] ?? []).map {
                    declarationTypeKey(named: $0, relativeTo: name, in: module).name
                })
            }
            return false
        }
    }

    private func isResultBuilderAttribute(_ attribute: String, relativeTo owner: String, in module: String) -> Bool {
        let name = String(attribute.dropFirst())
        let key = declarationTypeKey(named: name, relativeTo: owner, in: module)
        return name.hasSuffix("Builder") || typesByModule[key]?.contains(where: \.isResultBuilder) == true
    }

    /// Resolve a name in its enclosing namespace before considering a top-level declaration.
    private func declarationTypeKey(named name: String, relativeTo owner: String, in module: String) -> TypeKey {
        var namespace = owner.split(separator: ".").dropLast()
        while !namespace.isEmpty {
            let key = TypeKey(moduleIdentifier: module, name: namespace.joined(separator: ".") + "." + name)
            if typesByModule[key] != nil || protocolDeclarationsByModule[key] != nil {
                return key
            }
            namespace = namespace.dropLast()
        }
        return TypeKey(moduleIdentifier: module, name: name)
    }

    /// Resolves a project-defined function call in every module containing the current file.
    ///
    /// Resolution is intentionally conservative. Calls with an unknown receiver or multiple
    /// matching overloads aren't resolved, since the index doesn't contain type information.
    func resolveFunctionCall(
        named name: String,
        receiver: FunctionCallReceiver,
        argumentLabels: [String?],
        visibleFrom fileURL: URL
    ) -> ResolvedFunctionCall? {
        guard let matchesByModule = functionCallMatches(
            named: name,
            receiver: receiver,
            argumentLabels: argumentLabels,
            visibleFrom: fileURL
        ), matchesByModule.allSatisfy({ $0.count == 1 })
        else { return nil }
        return ResolvedFunctionCall(matches: matchesByModule.compactMap(\.first))
    }

    /// Resolves a function value, whose labels must match exactly (defaults aren't omitted).
    func resolveFunctionReference(
        named name: String,
        receiver: FunctionCallReceiver,
        argumentLabels: [String?]?,
        visibleFrom fileURL: URL
    ) -> [SourceFileIndex.FunctionDeclaration]? {
        guard let modules = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers,
              !modules.isEmpty
        else { return nil }
        var resolved = [SourceFileIndex.FunctionDeclaration]()
        for module in modules {
            let matches = (functionDeclarationsByModule[module]?[name] ?? []).filter {
                $0.kind == .function && $0.matches(receiver: receiver) &&
                    (argumentLabels == nil || $0.argumentLabels == argumentLabels)
            }
            guard matches.count == 1, let declaration = matches.first else { return nil }
            resolved.append(declaration)
        }
        return resolved
    }

    private func functionCallMatches(
        named name: String,
        receiver: FunctionCallReceiver,
        argumentLabels: [String?],
        visibleFrom fileURL: URL
    ) -> [[ResolvedFunctionCall.Match]]? {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              !moduleIdentifiers.isEmpty
        else { return nil }

        var matchesByModule = [[ResolvedFunctionCall.Match]]()
        for moduleIdentifier in moduleIdentifiers {
            let declarations = functionDeclarationsByModule[moduleIdentifier]?[name] ?? []
            func matches(for receiver: FunctionCallReceiver) -> [ResolvedFunctionCall.Match] {
                declarations.compactMap { declaration -> ResolvedFunctionCall.Match? in
                    guard declaration.kind == .function,
                          declaration.matches(receiver: receiver),
                          let parameterIndices = declaration.parameterIndices(matching: argumentLabels)
                    else { return nil }
                    return .init(declaration: declaration, parameterIndices: parameterIndices)
                }
            }
            var matching = matches(for: receiver)
            if matching.isEmpty,
               case .unqualified(declaringType: .some, isStatic: _) = receiver
            {
                matching = matches(for: .unqualified(declaringType: nil, isStatic: false))
            }
            guard !matching.isEmpty else { return nil }
            matchesByModule.append(matching)
        }
        return matchesByModule
    }

    /// Whether a same-module declaration makes removing the final closure label unambiguous.
    func supportsTrailingClosure(
        functionNamed name: String,
        receiver: FunctionCallReceiver,
        argumentLabels: [String?],
        visibleFrom fileURL: URL
    ) -> Bool {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              !moduleIdentifiers.isEmpty,
              let finalArgumentIndex = argumentLabels.indices.last, let resolvedCall = resolveFunctionCall(
                  named: name,
                  receiver: receiver,
                  argumentLabels: argumentLabels,
                  visibleFrom: fileURL
              ), resolvedCall.matches.allSatisfy({ match in
                  guard let parameterIndex = match.parameterIndices.last else { return false }
                  return match.declaration.closureArgumentIndices.contains(parameterIndex)
              }) else { return false }

        return moduleIdentifiers.allSatisfy { moduleIdentifier in
            let allDeclarations = functionDeclarationsByModule[moduleIdentifier]?[name] ?? []
            func matching(_ receiver: FunctionCallReceiver) -> [SourceFileIndex.FunctionDeclaration] {
                allDeclarations.filter { declaration in
                    declaration.kind == .function && declaration.matches(receiver: receiver) &&
                        declaration.parameterIndices(
                            matching: argumentLabels,
                            ignoringLabelAt: finalArgumentIndex
                        ) != nil
                }
            }
            var declarations = matching(receiver)
            if declarations.isEmpty,
               case .unqualified(declaringType: .some, isStatic: _) = receiver
            {
                declarations = matching(.unqualified(declaringType: nil, isStatic: false))
            }
            return declarations.count == 1 && declarations[0].argumentLabels[
                declarations[0].parameterIndices(
                    matching: argumentLabels,
                    ignoringLabelAt: finalArgumentIndex
                )![finalArgumentIndex]
            ] == argumentLabels[finalArgumentIndex]
        }
    }

    /// Classifies the receiver of a call when it can be established without type checking.
    func functionCallReceiver(
        at identifierIndex: Int,
        in formatter: Formatter,
        visibleFrom fileURL: URL,
        declarations: [Declaration]? = nil
    ) -> FunctionCallReceiver? {
        /// Lazily parse the enclosing type.
        /// Parsing the enclosing type re-parses its whole body, and calls with an explicit
        /// receiver other than `self` or `Self` don't need it.
        func parsedEnclosingTypeName() -> String? {
            formatter.parseEnclosingType(containing: identifierIndex, declarations: declarations)?.fullyQualifiedName
        }
        if let dotIndex = formatter.index(of: .nonSpaceOrCommentOrLinebreak, before: identifierIndex),
           formatter.tokens[dotIndex] == .operator(".", .infix)
        {
            guard let receiverIndex = formatter.index(
                of: .nonSpaceOrCommentOrLinebreak,
                before: dotIndex
            ) else { return nil }
            switch formatter.tokens[receiverIndex].string {
            case "self":
                return parsedEnclosingTypeName().map(FunctionCallReceiver.instance(type:))
            case "Self":
                return parsedEnclosingTypeName().map(FunctionCallReceiver.type)
            case let typeName where containsType(named: typeName, visibleFrom: fileURL):
                return .type(typeName)
            default:
                return nil
            }
        }

        guard let enclosingType = formatter.parseEnclosingType(containing: identifierIndex, declarations: declarations) else {
            return .unqualified(declaringType: nil, isStatic: false)
        }
        let enclosingTypeName = enclosingType.fullyQualifiedName
        let containingDeclaration = enclosingType.body.declaration(containing: identifierIndex)
        let parentDeclarations = containingDeclaration.map {
            Array($0.parentDeclarations.reversed())
        } ?? []
        let declarations = (containingDeclaration.map { [$0] } ?? []) +
            parentDeclarations
        let isStatic = declarations.contains(where: {
            $0.modifiers.contains("static") || $0.modifiers.contains("class")
        })
        return .unqualified(declaringType: enclosingTypeName, isStatic: isStatic)
    }

    /// Classify a closure only when every containing module has one matching declaration.
    /// Unknown parameter attributes may be custom builders, regardless of their name.
    func isResultBuilderClosure(at closure: Int, in formatter: Formatter, visibleFrom fileURL: URL) -> Bool? {
        guard let call = formatter.callContainingClosure(at: closure),
              let modules = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers,
              !modules.isEmpty,
              let receiver = functionCallReceiver(at: call.identifier, in: formatter, visibleFrom: fileURL)
        else { return nil }
        let name = formatter.tokens[call.identifier].unescaped()
        let isInitializer = containsType(named: name, visibleFrom: fileURL)
        if isInitializer, formatter.last(.nonSpaceOrCommentOrLinebreak, before: call.identifier)?.isOperator(".") == true {
            return nil
        }
        let arguments = formatter.parseFunctionCallArguments(startOfScope: call.scope)
        guard let argumentIndex = arguments.firstIndex(where: { $0.valueRange.lowerBound == closure }) else { return nil }
        let scopeEnd = formatter.endOfScope(at: call.scope) ?? call.scope
        let trailingIndex = arguments.firstIndex {
            formatter.tokens[call.scope] == .startOfScope("{") || $0.valueRange.lowerBound > scopeEnd
        }
        var isBuilder = false
        for module in modules {
            let declarations = functionDeclarationsByModule[module]?[isInitializer ? "init" : name] ?? []
            let matches = declarations.compactMap { declaration -> (SourceFileIndex.FunctionDeclaration, Int)? in
                let matchesReceiver = isInitializer
                    ? declaration.kind == .initializer && declaration.declaringType == name
                    : declaration.kind == .function && declaration.matches(receiver: receiver)
                guard matchesReceiver, let parameters = declaration.parameterIndices(
                    matching: arguments.map(\.label), ignoringLabelAt: trailingIndex
                )
                else { return nil }
                return (declaration, parameters[argumentIndex])
            }
            guard matches.count == 1, let (declaration, parameter) = matches.first else { return nil }
            guard declaration.closureArgumentIndices.contains(parameter),
                  trailingIndex == nil || Set(declaration.defaultArgumentIndices)
                      .isDisjoint(with: declaration.closureArgumentIndices)
            else { return nil }
            isBuilder = isBuilder || declaration.attributedArgumentIndices.contains(parameter)
        }
        let localDeclarations = formatter.tokens.enumerated().compactMap { index, token -> Int? in
            guard ["let", "var", "func"].contains(token.string),
                  formatter.namesInDeclaration(at: index)?.contains(name) == true else { return nil }
            return index
        }
        // Private overloads and local function values aren't represented in the project index.
        if localDeclarations.contains(where: {
            formatter.tokens[$0] == .keyword("func")
                ? formatter.declarationScope(at: $0) == .local
                : formatter.declarationScope(at: $0) != .local
        }) {
            return nil
        }
        let declarations = formatter.parseDeclarations(in: formatter.tokens.indices, _useForEachToken: false)
        var hasPrivateOverload = false
        declarations.forEachRecursiveDeclaration { declaration in
            if declaration.name == name || isInitializer && declaration.keyword == "init" && declaration.parentType?.fullyQualifiedName == name,
               ([declaration] + declaration.parentDeclarations).contains(where: {
                   [Visibility.private, .fileprivate].contains($0.visibility() ?? .internal)
               })
            {
                hasPrivateOverload = true
            }
        }
        if hasPrivateOverload {
            return nil
        }
        if formatter.localDeclarationShadowsReference(
            named: name, at: call.identifier,
            declarations: declarations,
            localDeclarations: localDeclarations
        ) {
            return nil
        }
        return isBuilder
    }

    /// Whether an expression is nested inside a resolved `@autoclosure` argument.
    func isAutoclosureArgument(
        containing expressionIndex: Int,
        in formatter: Formatter,
        visibleFrom fileURL: URL
    ) -> Bool {
        var scopeIndex = expressionIndex
        while let startOfScope = formatter.index(of: .startOfScope, before: scopeIndex) {
            defer { scopeIndex = startOfScope }
            guard formatter.tokens[startOfScope] == .startOfScope("("),
                  let identifierIndex = formatter.parseFunctionIdentifier(
                      beforeStartOfScope: startOfScope
                  )
            else { continue }
            let arguments = formatter.parseFunctionCallArguments(startOfScope: startOfScope)
            guard let argumentIndex = arguments.firstIndex(where: { argument in
                argument.valueRange.contains(expressionIndex)
            }) else { continue }
            if renamedAutoclosures.contains(formatter.tokens[identifierIndex].unescaped()) {
                return true
            }
            guard let receiver = functionCallReceiver(
                      at: identifierIndex,
                      in: formatter,
                      visibleFrom: fileURL
                  ),
                  let matchesByModule = functionCallMatches(
                      named: formatter.tokens[identifierIndex].string,
                      receiver: receiver,
                      argumentLabels: arguments.map(\.label),
                      visibleFrom: fileURL
                  )
            else { continue }
            if matchesByModule.joined().contains(where: { match in
                match.declaration.autoclosureArgumentIndices.contains(
                    match.parameterIndices[argumentIndex]
                )
            }) {
                return true
            }
        }
        return false
    }

    /// A single rename pass may produce different spellings for a plain identifier
    /// and one in backticks. The project index stores both without backticks.
    struct IdentifierRenames {
        let fileOnly: Bool
        var identifiers = Set<String>()
        var replacements = [String: Set<String>]()

        /// A qualified type name keeps its original backticks in the index.
        private var spellings = [String: String]()

        init(fileOnly: Bool) {
            self.fileOnly = fileOnly
        }

        mutating func record(_ token: Token, as replacement: Token) {
            spellings[token.string] = replacement.string
            replacements[token.unescaped(), default: []].insert(replacement.unescaped())
        }

        func renameTypes(_ names: inout Set<String>) {
            for name in names {
                if let replacement = spellings[name] {
                    names.insert(replacement)
                } else if name.contains(".") {
                    let parts = name.components(separatedBy: ".")
                    names.insert(parts.map { spellings[$0] ?? $0 }.joined(separator: "."))
                }
            }
        }

        /// The module index omits private and local functions.
        private var localAutoclosures = [(name: String, receiver: String?, labels: [String?])]()

        mutating func record(_ function: Formatter.FunctionDeclaration, in type: String? = nil) {
            if let name = function.name,
               function.arguments.contains(where: { $0.type.tokens.contains(.keyword("@autoclosure")) })
            {
                localAutoclosures.append((Token.identifier(name).unescaped(), type, function.arguments.map(\.externalLabel)))
            }
        }

        func rename(_ names: inout Set<String>) {
            // Renames are simultaneous, never chained by dictionary iteration order.
            let original = names
            for (name, newNames) in replacements where original.contains(name) {
                names.formUnion(newNames)
            }
        }

        func rename<Declaration>(_ declarations: inout [Declaration], named keyPath: WritableKeyPath<Declaration, String>) {
            for declaration in declarations {
                guard let names = replacements[declaration[keyPath: keyPath]] else { continue }
                for name in names {
                    var copy = declaration
                    copy[keyPath: keyPath] = name
                    declarations.append(copy)
                }
            }
        }

        func affects(_ name: String?) -> Bool {
            guard let name else { return false }
            return name.split(separator: ".").contains { part in
                replacements[Token.identifier(String(part)).unescaped()] != nil
            }
        }

        /// A renamed receiver or argument label can also prevent an exact signature match.
        func updateAutoclosures(
            in names: inout Set<String>, from functions: [String: [SourceFileIndex.FunctionDeclaration]]
        ) {
            func protect(_ identifier: String, receiver: String?, labels: [String?]) {
                if let newNames = replacements[identifier] {
                    names.formUnion(newNames)
                }
                if affects(receiver) || labels.contains(where: affects) {
                    names.insert(identifier)
                }
            }

            rename(&names)
            for function in localAutoclosures {
                protect(function.name, receiver: function.receiver, labels: function.labels)
            }
            for identifier in identifiers {
                let matches = (functions[identifier] ?? []) + (functions["`\(identifier)`"] ?? [])
                for function in matches where !function.autoclosureArgumentIndices.isEmpty {
                    protect(identifier, receiver: function.declaringType, labels: function.argumentLabels)
                }
            }
        }
    }

    /// Keep both spellings because only part of the file may be formatted. The new
    /// tables belong to this copy of the index, leaving the shared originals intact.
    fileprivate mutating func renameIdentifiers(_ renames: IdentifierRenames, inFileAt path: String) {
        guard let modules = files[path]?.moduleIdentifiers, !modules.isEmpty else { return }
        var types = types.value
        var functions = functions.value
        // New names may prevent an unsafe rewrite. They don't prove that a type is
        // concrete or a function has just one overload, so keep resolution tables unchanged.
        let originalKeys = referenceKeys
        for (name, replacements) in renames.replacements {
            let previous = originalKeys[name] ?? ReferenceKeys(name)
            for replacement in replacements {
                referenceKeys[replacement, default: ReferenceKeys(replacement)].formUnion(previous)
            }
        }
        renames.renameTypes(&types.inheritedClassNames)
        for module in modules {
            renames.renameTypes(&types.inheritedClassNamesByModule[module, default: []])
            renames.renameTypes(&types.noncopyableTypesByModule[module, default: []])
            renames.renameTypes(&types.dynamicMemberLookupTypesByModule[module, default: []])
            renames.rename(&types.typealiasesByModule[module, default: []], named: \.name)
            renames.updateAutoclosures(
                in: &renamedAutoclosures, from: functions.functionDeclarationsByModule[module] ?? [:]
            )
        }
        renames.rename(&types.privateTypealiasesByFile[path, default: []], named: \.name)
        for file in functions.unqualifiedAccessWarningsByFile.keys where !renames.fileOnly || file == path {
            renames.rename(&functions.unqualifiedAccessWarningsByFile[file, default: []], named: \.functionName)
        }
        self.types = ProjectIndexTable(value: types)
        self.functions = ProjectIndexTable(value: functions)
    }

    /// Keep this file's updated declarations if the provider adds reference tables.
    fileprivate mutating func reuseDeclarations(from previous: ProjectIndex) {
        guard fingerprints.declarations == previous.fingerprints.declarations else { return }
        types = previous.types
        renamedAutoclosures = previous.renamedAutoclosures
        functions = previous.functions
        referenceKeys = previous.referenceKeys
    }

    /// Closure typealiases visible in any module containing the current file, including its local typealiases.
    var closureTypealiasNames: Set<String> {
        guard let path = currentFilePath else { return [] }
        let table = types.value
        let local = table.privateTypealiasesByFile[path] ?? []
        // A chain can cross index partitions but not unrelated modules.
        return (files[path]?.moduleIdentifiers ?? []).reduce(into: Set<String>()) { names, module in
            names.formUnion(Self.closureTypealiasNames(in: (table.typealiasesByModule[module] ?? []) + local))
        }
    }

    private static func closureTypealiasNames(in aliases: [SourceFileIndex.TypealiasDeclaration]) -> Set<String> {
        var references = [String: [String]]()
        var result = Set<String>()
        for declaration in aliases {
            if declaration.isClosure {
                result.insert(declaration.name)
            } else if let target = declaration.referencedTypeName {
                references[target, default: []].append(declaration.name)
            }
        }
        // Follow references outwards from known closure types, visiting each name once.
        var pending = Array(result)
        while let name = pending.popLast() {
            for alias in references[name] ?? [] where result.insert(alias).inserted {
                pending.append(alias)
            }
        }
        return result
    }

    /// Names of project-defined functions with an `@autoclosure` argument
    /// in any module containing the current file.
    func autoclosureFunctionNames(visibleFrom fileURL: URL) -> Set<String> {
        let moduleIdentifiers = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers ?? []
        return renamedAutoclosures.union(moduleIdentifiers.flatMap { moduleIdentifier in
            (functionDeclarationsByModule[moduleIdentifier] ?? [:]).compactMap { name, declarations in
                declarations.contains {
                    $0.kind == .function && !$0.autoclosureArgumentIndices.isEmpty
                } ? name : nil
            }
        })
    }

    /// Names of functions declared with `@warn_unqualified_access` in the current file,
    /// or visible from it in any module containing the current file.
    func unqualifiedAccessWarningFunctionNames(visibleFrom fileURL: URL) -> Set<String> {
        let currentPath = fileURL.standardizedFileURL.path
        let moduleIdentifiers = Set(files[currentPath]?.moduleIdentifiers ?? [])
        return Set(functions.value.unqualifiedAccessWarningsByFile.flatMap { path, warnings -> [String] in
            if path == currentPath {
                return warnings.map(\.functionName)
            }
            guard !moduleIdentifiers.isDisjoint(with: files[path]?.moduleIdentifiers ?? []) else { return [] }
            return warnings.filter { !$0.isPrivate }.map(\.functionName)
        })
    }

    /// Project-defined members available in every module containing the current file, grouped by type.
    func memberNamesByType(visibleFrom fileURL: URL) -> MemberNamesByType {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              let firstModule = moduleIdentifiers.first
        else {
            return .empty
        }
        return moduleIdentifiers.dropFirst().reduce(memberNamesByModule[firstModule] ?? .empty) {
            members, moduleIdentifier in
            let other = memberNamesByModule[moduleIdentifier] ?? .empty
            return MemberNamesByType(
                instance: members.instance.intersectingValues(with: other.instance),
                staticOrClass: members.staticOrClass.intersectingValues(with: other.staticOrClass)
            )
        }
    }

    /// Whether a project-defined type with the given name is declared with `@dynamicMemberLookup`
    /// in any module containing the current file.
    func isDynamicMemberLookupType(named name: String, visibleFrom fileURL: URL) -> Bool {
        let moduleIdentifiers = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers ?? []
        return moduleIdentifiers.contains { dynamicMemberLookupTypesByModule[$0]?.contains(name) == true }
    }

    /// Whether a project-defined type with the given unqualified name is declared `~Copyable`
    /// in any module containing the current file.
    func isNoncopyableType(named name: String, visibleFrom fileURL: URL) -> Bool {
        let moduleIdentifiers = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers ?? []
        return moduleIdentifiers.contains { noncopyableTypesByModule[$0]?.contains(name) == true }
    }

    /// Project declaration names that can participate in coordinated renaming.
    func declarationNames(upTo visibility: VisibilityThreshold, visibleFrom fileURL: URL) -> DeclarationNames? {
        let path = fileURL.standardizedFileURL.path
        guard let moduleIdentifiers = files[path]?.moduleIdentifiers,
              let firstModule = moduleIdentifiers.first
        else { return nil }

        func names(in moduleIdentifier: String) -> DeclarationNames {
            let declarations = symbolDeclarationsByModule[moduleIdentifier] ?? []
            let declared = Set(declarations.map(\.name))
            let eligible = Set(declarations.compactMap { declaration -> String? in
                guard declaration.canBeRenamed,
                      let declarationVisibility = Visibility(rawValue: declaration.visibility),
                      visibility.includes(declarationVisibility)
                else { return nil }
                return declaration.name
            })
            return DeclarationNames(
                declared: declared,
                eligible: eligible,
                protected: declared.subtracting(eligible)
            )
        }

        let first = names(in: firstModule)
        return moduleIdentifiers.dropFirst().reduce(first) { result, moduleIdentifier in
            let other = names(in: moduleIdentifier)
            return DeclarationNames(
                declared: result.declared.union(other.declared),
                eligible: result.eligible.intersection(other.eligible),
                protected: result.protected.union(other.protected)
            )
        }
    }
}

private extension SourceFileIndex.FunctionDeclaration {
    func matches(receiver: ProjectIndex.FunctionCallReceiver) -> Bool {
        switch receiver {
        case let .unqualified(declaringType, isStatic):
            return self.declaringType == declaringType && self.isStatic == isStatic
        case let .instance(type):
            return declaringType == type && !isStatic
        case let .type(type):
            return declaringType == type && isStatic
        }
    }

    func parameterIndices(
        matching callLabels: [String?],
        ignoringLabelAt ignoredCallIndex: Int? = nil
    ) -> [Int]? {
        func match(
            callIndex: Int,
            parameterIndex: Int,
            parameterIndices: [Int]
        ) -> [Int]? {
            guard callIndex < callLabels.count else {
                return argumentLabels.indices.dropFirst(parameterIndex)
                    .allSatisfy(defaultArgumentIndices.contains) ? parameterIndices : nil
            }
            guard parameterIndex < argumentLabels.count else { return nil }

            if callIndex == ignoredCallIndex || argumentLabels[parameterIndex] == callLabels[callIndex],
               let result = match(
                   callIndex: callIndex + 1,
                   parameterIndex: parameterIndex + 1,
                   parameterIndices: parameterIndices + [parameterIndex]
               )
            {
                return result
            }
            if defaultArgumentIndices.contains(parameterIndex) {
                return match(
                    callIndex: callIndex,
                    parameterIndex: parameterIndex + 1,
                    parameterIndices: parameterIndices
                )
            }
            return nil
        }
        return match(callIndex: 0, parameterIndex: 0, parameterIndices: [])
    }
}

extension Formatter {
    /// The project index, or an index of the current file if there is none.
    func projectIndexOrCurrentFile() -> ProjectIndex {
        let path = (currentFileURL ?? URL(fileURLWithPath: "/SwiftFormat/Input.swift")).standardizedFileURL.path
        var project = projectIndex(requiring: [.declarations]).flatMap {
            $0.files[path]?.moduleIdentifiers.isEmpty == false ? $0 : nil
        } ?? currentFileProjectIndex(path: path)
        project.currentModuleIdentifiers = project.files[path]?.moduleIdentifiers ?? []
        project.currentFilePath = path
        return project
    }

    /// A forwarding overload needs another function or an enum case in this file.
    private var mayDeclareOverloads: Bool {
        let count = tokens.lazy.filter { $0 == .keyword("func") }.prefix(2).count
        guard count == 1 else { return count > 1 }
        return tokens.contains(.keyword("enum")) && tokens.enumerated().contains { index, token in
            token == .keyword("case") && isEnumCase(at: index)
        }
    }

    func updateProjectIndex(afterRenaming renames: ProjectIndex.IdentifierRenames) {
        guard !renames.replacements.isEmpty, let file = currentFileURL else { return }
        // A file-scoped rename on its own should not build the project index.
        if projectIndexAccess.lastIndex == nil,
           enabledRulesForFile.contains(FormatRule.preferLazyMap.name) ||
           enabledRulesForFile.contains(FormatRule.opaqueGenericParameters.name) ||
           enabledRulesForFile.contains(FormatRule.redundantSelf.name) ||
           enabledRulesForFile.contains(FormatRule.redundantStaticSelf.name) ||
           (enabledRulesForFile.contains(FormatRule.redundantOverload.name) && options.overloadVisibility != .file &&
               mayDeclareOverloads)
        {
            _ = projectIndex(requiring: [.declarations])
        }
        let path = file.standardizedFileURL.path
        projectIndexAccess.lastIndex?.renameIdentifiers(renames, inFileAt: path)
    }

    /// Cached because building it re-tokenizes the whole file.
    func currentFileProjectIndex(path: String) -> ProjectIndex {
        if let cached = derivedCaches.currentFileProjectIndex,
           cached.mutationCount == mutationCount, cached.path == path
        {
            return cached.value
        }
        let module = "SwiftFormat.CurrentFile"
        let project = ProjectIndex(files: [
            path: makeSourceFileIndex(
                from: sourceCode(for: tokens), moduleIdentifiers: [module],
                includeFunctionReferences: false, includeSymbolReferences: false
            ),
        ])
        derivedCaches.currentFileProjectIndex = (mutationCount, path, project)
        return project
    }
}

/// Extracts the subset of declarations required by the initial project-aware rules.
func makeSourceFileIndex(
    from source: String,
    moduleIdentifiers: Set<String>,
    includeFunctionReferences: Bool = true,
    includeSymbolReferences: Bool = true,
    contentHash: String? = nil
) -> SourceFileIndex {
    let formatter = Formatter(tokenize(source))
    var typeDeclarations = [SourceFileIndex.TypeDeclaration]()
    var typealiasAccessLevels = [Int: String]()
    var classInheritances = [SourceFileIndex.ClassInheritance]()
    var typeConformances = [SourceFileIndex.TypeConformance]()
    var protocolDeclarations = [SourceFileIndex.ProtocolDeclaration]()
    var functionDeclarations = [SourceFileIndex.FunctionDeclaration]()
    var unqualifiedAccessWarnings = [SourceFileIndex.UnqualifiedAccessWarning]()
    var propertyDeclarations = [SourceFileIndex.PropertyDeclaration]()
    var typeMembers = [SourceFileIndex.TypeMembers]()
    var symbolDeclarations = [SourceFileIndex.SymbolDeclaration]()
    let declarations = formatter.parseDeclarations()
    let functionReferences = includeFunctionReferences ?
        formatter.indexedFunctionReferences(declarations: declarations) : []
    let symbolReferences = includeSymbolReferences ? formatter.indexedSymbolReferences() : []
    declarations.forEachRecursiveDeclaration { declaration in
        let symbolNames = formatter.namesInDeclaration(at: declaration.keywordIndex)
            ?? declaration.name.map { [$0] }
            ?? []
        let canBeRenamed = formatter.declarationCanBeRenamed(
            declaration,
            upTo: nil
        )
        let symbolVisibility = formatter.effectiveVisibility(of: declaration).rawValue
        symbolDeclarations.append(contentsOf: symbolNames.map {
            .init(name: $0, visibility: symbolVisibility, canBeRenamed: canBeRenamed)
        })
        if ["func", "init", "subscript"].contains(declaration.keyword),
           let function = formatter.parseFunctionDeclaration(keywordIndex: declaration.keywordIndex)
        {
            symbolDeclarations.append(contentsOf: function.arguments.flatMap { argument in
                [argument.externalLabel, argument.internalLabel].compactMap { $0 }.map {
                    .init(name: $0, visibility: symbolVisibility, canBeRenamed: canBeRenamed)
                }
            })
        }

        let declarationVisibilities = [declaration.visibility()] + declaration.parentDeclarations.compactMap {
            $0.asTypeDeclaration?.visibility()
        }
        let isPrivate = declarationVisibilities.contains { $0 == .private || $0 == .fileprivate }
        if declaration.keyword == "typealias" {
            // A conditional compilation block doesn't limit the visibility of its contents.
            let parents = declaration.parentDeclarations.filter { $0.asTypeDeclaration != nil && $0.keyword != "extension" }
            let level = parents.reduce(declaration.indexedTypeVisibility) { min($0, $1.indexedTypeVisibility) }
            typealiasAccessLevels[declaration.keywordIndex] = level.rawValue
        }
        if let typeDeclaration = declaration.asTypeDeclaration,
           let name = declaration.fullyQualifiedName
        {
            let inheritedTypes = Array(Set(typeDeclaration.conformances.flatMap(\.conformance.indexedNominalTypeNames))).sorted()
            if typeDeclaration.keyword == "class" {
                classInheritances.append(.init(className: name, inheritedTypes: inheritedTypes))
            }
            if typeDeclaration.keyword == "protocol" {
                // Requirements of a private protocol and `where Self:` inheritance aren't indexed, so they can't be relied on
                if !isPrivate,
                   formatter.index(of: .keyword("where"), in: declaration.keywordIndex ..< typeDeclaration.openBraceIndex) == nil
                {
                    var requirements = [SourceFileIndex.AttributedRequirement]()
                    typeDeclaration.body.forEachRecursiveDeclaration { requirement in
                        guard requirement.parentType?.fullyQualifiedName == name,
                              ["func", "var", "subscript"].contains(requirement.keyword),
                              !requirement.attributes.isEmpty else { return }
                        let function = requirement.keyword == "var" ? nil :
                            formatter.parseFunctionDeclaration(keywordIndex: requirement.keywordIndex)
                        requirements.append(.init(
                            name: requirement.name ?? requirement.keyword,
                            kind: requirement.keyword,
                            isStatic: requirement.modifiers.contains("static") || requirement.modifiers.contains("class"),
                            argumentLabels: function?.arguments.map(\.externalLabel) ?? [],
                            attributes: requirement.attributes
                        ))
                    }
                    protocolDeclarations.append(.init(
                        name: name, inheritedProtocols: inheritedTypes, attributedRequirements: requirements
                    ))
                }
            } else {
                typeConformances.append(.init(typeName: name, conformances: inheritedTypes))
            }
            if typeDeclaration.keyword != "extension" {
                typeDeclarations.append(.init(
                    name: name,
                    visibility: declaration.indexedTypeVisibility.rawValue,
                    isProtocol: typeDeclaration.keyword == "protocol",
                    isGeneric: typeDeclaration.genericParameters != nil ||
                        declaration.parentDeclarations.contains(where: {
                            $0.asTypeDeclaration?.genericParameters != nil || $0.keyword == "extension"
                        }),
                    isResultBuilder: declaration.attributes.contains("@resultBuilder"),
                    isDynamicMemberLookup: declaration.attributes.contains("@dynamicMemberLookup"),
                    isNoncopyable: typeDeclaration.conformances.contains { $0.conformance.string == "~Copyable" },
                    isUsableFromInline: declaration.hasModifier("@usableFromInline")
                ))
            }

            var instanceMembers = Set<String>()
            var staticMembers = Set<String>()
            func collectMembers(in declarations: [Declaration]) {
                for declaration in declarations {
                    if case let .conditionalCompilation(conditionalCompilation) = declaration.kind {
                        collectMembers(in: conditionalCompilation.body)
                    } else if ["let", "var", "func"].contains(declaration.keyword),
                              !([declaration.visibility()] + declaration.parentDeclarations.compactMap { parent in
                                  parent.asTypeDeclaration?.visibility()
                              }).contains(where: { $0 == .private || $0 == .fileprivate }),
                              let names = formatter.namesInDeclaration(at: declaration.keywordIndex)
                    {
                        if declaration.modifiers.contains("static") || declaration.modifiers.contains("class") {
                            staticMembers.formUnion(names)
                        } else {
                            instanceMembers.formUnion(names)
                        }
                    }
                }
            }
            collectMembers(in: typeDeclaration.body)
            if !instanceMembers.isEmpty || !staticMembers.isEmpty {
                typeMembers.append(.init(
                    typeName: name,
                    instanceMembers: instanceMembers.sorted(),
                    staticMembers: staticMembers.sorted()
                ))
            }
        }

        if ["let", "var"].contains(declaration.keyword),
           let owner = declaration.parentType,
           let ownerName = owner.fullyQualifiedName
        {
            propertyDeclarations.append(.init(
                name: declaration.name ?? "",
                declaringType: ownerName,
                type: !declaration.parentDeclarations.contains(where: {
                    $0.asTypeDeclaration?.genericParameters != nil
                })
                    ? declaration.parsePropertyDeclaration()?.type?.string : nil,
                isStatic: declaration.modifiers.contains("static") || declaration.modifiers.contains("class")
            ))
        }

        if declaration.keyword == "func",
           declaration.attributes.contains("@warn_unqualified_access"),
           let name = formatter.next(.nonSpaceOrCommentOrLinebreak, after: declaration.keywordIndex)?.unescaped()
        {
            unqualifiedAccessWarnings.append(.init(
                functionName: name,
                isPrivate: isPrivate
            ))
        }

        guard ["func", "init", "subscript"].contains(declaration.keyword),
              !declaration.parentDeclarations.contains(where: {
                  ["func", "init", "subscript"].contains($0.keyword)
              }),
              !isPrivate,
              let function = formatter.parseFunctionDeclaration(keywordIndex: declaration.keywordIndex)
        else { return }
        let kind: SourceFileIndex.FunctionDeclaration.Kind
        let name: String
        switch declaration.keyword {
        case "init":
            kind = .initializer
            name = "init"
        case "subscript":
            kind = .subscriptDeclaration
            name = "subscript"
        default:
            guard let functionName = function.name else { return }
            kind = .function
            name = functionName
        }
        let defaultArgumentIndices = function.arguments.indices.filter { index in
            let argument = function.arguments[index]
            let endOfArgument = formatter.index(
                of: .delimiter(","),
                in: argument.type.range.upperBound + 1 ..< function.argumentsRange.upperBound
            ) ?? function.argumentsRange.upperBound
            return formatter.index(
                of: .operator("=", .infix),
                in: argument.type.range.upperBound + 1 ..< endOfArgument
            ) != nil
        }
        let autoclosureArgumentIndices = function.arguments.indices.filter { index in
            function.arguments[index].type.tokens.contains { $0.string == "@autoclosure" }
        }
        let closureArgumentIndices = function.arguments.indices.filter { index in
            !autoclosureArgumentIndices.contains(index) &&
                function.arguments[index].type.tokens.contains { $0.string == "->" }
        }
        functionDeclarations.append(.init(
            name: name,
            kind: kind,
            declaringType: declaration.parentType?.fullyQualifiedName,
            isStatic: declaration.modifiers.contains("static") || declaration.modifiers.contains("class"),
            visibility: (declaration.visibility() ?? .internal).rawValue,
            argumentLabels: function.arguments.map(\.externalLabel),
            defaultArgumentIndices: defaultArgumentIndices,
            closureArgumentIndices: closureArgumentIndices,
            autoclosureArgumentIndices: autoclosureArgumentIndices,
            attributedArgumentIndices: function.arguments.indices.filter {
                !function.arguments[$0].attributes.isEmpty
            },
            returnType: function.genericParameterRange == nil &&
                !declaration.parentDeclarations.contains(where: {
                    $0.asTypeDeclaration?.genericParameters != nil
                })
                ? function.returnType?.string : nil,
            isFailable: kind == .initializer &&
                formatter.next(.nonSpaceOrCommentOrLinebreak, after: declaration.keywordIndex)?.isUnwrapOperator == true,
            argumentTypes: function.genericParameterRange == nil &&
                !declaration.parentDeclarations.contains(where: {
                    $0.asTypeDeclaration?.genericParameters != nil
                })
                ? function.arguments.map(\.type.string) : nil
        ))
    }
    formatter.clearDerivedCaches()
    return SourceFileIndex(
        contentHash: contentHash ?? computeHash(source),
        moduleIdentifiers: moduleIdentifiers,
        typeDeclarations: typeDeclarations,
        typealiases: formatter.indexedTypealiases(accessLevels: typealiasAccessLevels),
        classInheritances: classInheritances,
        typeConformances: typeConformances,
        protocolDeclarations: protocolDeclarations,
        functionDeclarations: functionDeclarations,
        unqualifiedAccessWarnings: unqualifiedAccessWarnings,
        propertyDeclarations: propertyDeclarations,
        typeMembers: typeMembers,
        symbolDeclarations: symbolDeclarations,
        functionReferences: functionReferences,
        symbolReferences: symbolReferences,
        includesFunctionReferences: includeFunctionReferences,
        includesSymbolReferences: includeSymbolReferences
    )
}

extension String {
    /// The last component of a qualified type name, ignoring generic arguments.
    var unqualifiedTypeName: String {
        prefix { $0 != "<" }.split(separator: ".").last.map(String.init) ?? self
    }
}

private extension [String] {
    /// Inherited names that are looked up in the index. A qualified name like `SDK.Loading` is kept as is,
    /// so it never matches a project declaration, and the unqualified form recorded alongside it is dropped.
    var inheritedNamesToResolve: [String] {
        filter { name in !contains { $0.hasSuffix(".\(name)") } }
    }
}

private extension Declaration {
    /// Types with no access modifier inherit their extension's visibility.
    /// A private extension gives its members fileprivate access.
    var indexedTypeVisibility: Visibility {
        let extensionVisibility = parentType.flatMap {
            $0.keyword == "extension" ? $0.visibility().map { max($0, .fileprivate) } : nil
        }
        return visibility() ?? extensionVisibility ?? .internal
    }
}

private extension TypeName {
    /// Qualified and unqualified nominal names in an inherited type, excluding generic arguments.
    var indexedNominalTypeNames: [String] {
        tokens.split(separator: .operator("&", .infix)).flatMap { component -> [String] in
            let identifiers = component
                .prefix { $0 != .startOfScope("<") }
                .compactMap { $0.isIdentifier ? $0.string : nil }
            guard let unqualifiedName = identifiers.last else { return [] }
            let qualifiedName = identifiers.joined(separator: ".")
            return qualifiedName == unqualifiedName ? [unqualifiedName] : [qualifiedName, unqualifiedName]
        }
    }
}

extension Formatter {
    /// Finds the call for a parenthesized or trailing closure argument.
    func callContainingClosure(at closure: Int) -> (identifier: Int, scope: Int)? {
        guard let previous = index(of: .nonSpaceOrCommentOrLinebreak, before: closure) else { return nil }
        if tokens[previous] == .delimiter(":"),
           let label = index(of: .nonSpaceOrCommentOrLinebreak, before: previous),
           isTrailingClosureLabel(at: label),
           let end = index(of: .nonSpaceOrCommentOrLinebreak, before: label),
           tokens[end] == .endOfScope("}"), let start = startOfScope(at: end)
        {
            return callContainingClosure(at: start)
        }
        if tokens[previous] == .endOfScope(")"), let scope = startOfScope(at: previous),
           let identifier = parseFunctionIdentifier(beforeStartOfScope: scope)
        {
            return (identifier, scope)
        }
        if tokens[previous].isIdentifier {
            return (previous, closure)
        }
        if let scope = startOfScope(at: closure), tokens[scope] == .startOfScope("("),
           let identifier = parseFunctionIdentifier(beforeStartOfScope: scope)
        {
            return (identifier, scope)
        }
        return nil
    }

    /// The declaration tree omits local typealiases, which still matter inside their own file.
    func indexedTypealiases(accessLevels: [Int: String]) -> [SourceFileIndex.TypealiasDeclaration] {
        guard tokens.contains(.keyword("typealias")) else { return [] }
        var aliases = [SourceFileIndex.TypealiasDeclaration]()
        forEach(.keyword("typealias")) { alias, _ in
            guard last(.nonSpaceOrCommentOrLinebreak, before: alias) != .keyword("import"),
                  let name = index(of: .nonSpaceOrCommentOrLinebreak, after: alias),
                  tokens[name].isIdentifier,
                  let equals = index(of: .operator("=", .infix), after: name),
                  let start = index(of: .nonSpaceOrCommentOrLinebreak, after: equals),
                  let target = parseType(at: start)
            else { return }
            let type = target.withoutParens()
            let isClosure = type.isClosure
            aliases.append(.init(
                name: tokens[name].unescaped(),
                target: target.string,
                accessControlLevel: accessLevels[alias] ?? Visibility.private.rawValue,
                isClosure: isClosure,
                referencedTypeName: isClosure || type.isOptionalType ? nil : type.unqualifiedTypeName
            ))
        }
        return aliases
    }

    /// All identifier spellings that may refer to a declaration in another source file.
    func indexedSymbolReferences() -> [String] {
        var references = Set<String>()
        forEach(.identifier) { _, token in
            references.insert(token.string)
        }
        return references.sorted()
    }

    /// Function-value references whose signatures can be identified without type checking.
    func indexedFunctionReferences(declarations: [Declaration]) -> [SourceFileIndex.FunctionReference] {
        var references = [SourceFileIndex.FunctionReference]()
        var explicitReferenceRanges = [ClosedRange<Int>]()
        var localDeclarations = [String: [Int]]()

        forEachToken(where: { ["let", "var", "func"].contains($0.string) }) { index, _ in
            guard declarationScope(at: index) == .local else { return }
            namesInDeclaration(at: index)?.forEach { name in
                localDeclarations[name, default: []].append(index)
            }
        }

        // An explicitly qualified function value, such as `someMethod(_:)`.
        forEach(.startOfScope("(")) { openParen, _ in
            guard let identifierIndex = parseFunctionIdentifier(beforeStartOfScope: openParen),
                  let closeParen = endOfScope(at: openParen),
                  let labels = parseFunctionReferenceLabels(at: openParen)
            else { return }
            explicitReferenceRanges.append(openParen ... closeParen)
            let receiver = indexedFunctionReferenceReceiver(
                at: identifierIndex,
                declarations: declarations
            )
            references.append(.init(
                name: tokens[identifierIndex].string,
                argumentLabels: labels,
                receiverType: receiver.type,
                isUnqualifiedGlobal: receiver.isGlobal
            ))
        }

        // A bare identifier can be inferred as a function value from context, as in
        // `values.map(transform)`. Without type information, conservatively treat any
        // non-type identifier that isn't plainly a call or member receiver as a reference.
        forEach(.identifier) { identifierIndex, token in
            guard !explicitReferenceRanges.contains(where: { $0.contains(identifierIndex) }),
                  !isTypePosition(at: identifierIndex)
            else { return }
            if let previousIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: identifierIndex),
               [.keyword("let"), .keyword("var")].contains(tokens[previousIndex])
            {
                return
            }
            if let nextIndex = index(of: .nonSpaceOrComment, after: identifierIndex) {
                guard tokens[nextIndex] != .startOfScope("("),
                      !tokens[nextIndex].isOperator("."),
                      tokens[nextIndex] != .delimiter(".")
                else { return }
            }
            let receiver = indexedFunctionReferenceReceiver(
                at: identifierIndex,
                declarations: declarations
            )
            guard receiver.isExplicit || !localDeclarationShadowsReference(
                named: token.string,
                at: identifierIndex,
                declarations: declarations,
                localDeclarations: localDeclarations[token.string] ?? []
            ) else { return }
            references.append(.init(
                name: token.string,
                argumentLabels: nil,
                receiverType: receiver.type,
                isUnqualifiedGlobal: receiver.isGlobal
            ))
        }

        // Key paths don't encode a callable signature, so conservatively protect every
        // overload with the same name as any of their components.
        forEach(.operator("\\", .prefix)) { backslashIndex, _ in
            var componentIndex = backslashIndex
            var isAfterDot = false
            while let nextIndex = index(of: .nonSpaceOrComment, after: componentIndex) {
                let token = tokens[nextIndex]
                guard !token.isLinebreak else { break }
                if token.isOperator(".") {
                    isAfterDot = true
                } else if isAfterDot, token.isIdentifier || token.isKeyword {
                    references.append(.init(
                        name: token.string,
                        argumentLabels: nil
                    ))
                    isAfterDot = false
                } else if nextIndex == index(of: .nonSpaceOrComment, after: backslashIndex),
                          token.isIdentifier || token.isKeyword
                {
                    // A root type in a fully qualified key path, such as `Type` in `\Type.value`.
                } else if token.isOperator("?") || token.isOperator("!") {
                    // Optional chaining between key-path components.
                } else {
                    break
                }
                componentIndex = nextIndex
            }
        }

        var seen = Set<SourceFileIndex.FunctionReference>()
        return references.filter { seen.insert($0).inserted }
    }

    func indexedFunctionReferenceReceiver(
        at identifierIndex: Int,
        declarations: [Declaration]
    ) -> (type: String?, isGlobal: Bool, isExplicit: Bool) {
        let enclosingType = parseEnclosingType(
            containing: identifierIndex,
            declarations: declarations
        )?.fullyQualifiedName
        guard let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: identifierIndex),
              tokens[dotIndex].isOperator(".") || tokens[dotIndex] == .delimiter(".")
        else {
            return (enclosingType, enclosingType == nil, false)
        }
        guard let receiverIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: dotIndex) else {
            return (nil, false, true)
        }
        switch tokens[receiverIndex].string {
        case "self", "Self":
            return (enclosingType, false, true)
        default:
            return (nil, false, true)
        }
    }

    func localDeclarationShadowsReference(
        named name: String,
        at referenceIndex: Int,
        declarations: [Declaration],
        localDeclarations: [Int]
    ) -> Bool {
        guard let containingDeclaration = declarations.declaration(containing: referenceIndex),
              let functionDeclaration = ([containingDeclaration] + containingDeclaration.parentDeclarations)
                  .first(where: { ["func", "init", "subscript"].contains($0.keyword) }),
              let function = parseFunctionDeclaration(keywordIndex: functionDeclaration.keywordIndex)
        else { return false }

        if function.arguments.contains(where: { $0.internalLabel == name }) {
            return true
        }

        var enclosingScopes = Set<Int>()
        var scopeSearchIndex = referenceIndex
        while let scopeIndex = startOfScope(at: scopeSearchIndex) {
            enclosingScopes.insert(scopeIndex)
            scopeSearchIndex = scopeIndex
        }

        for scopeIndex in enclosingScopes where tokens[scopeIndex] == .startOfScope("{") {
            if parseClosureArguments(at: scopeIndex)?.argumentIndices.contains(where: {
                tokens[$0].unescaped() == name
            }) == true {
                return true
            }
        }

        for declarationIndex in localDeclarations
            where declarationIndex > functionDeclaration.keywordIndex && declarationIndex < referenceIndex
        {
            if let declarationScopeIndex = startOfScope(at: declarationIndex),
               enclosingScopes.contains(declarationScopeIndex)
            {
                return true
            }
        }
        return false
    }
}

struct ProjectRoot: Hashable {
    enum Kind {
        case swiftPackage
        case xcodeProject
        case gitRepository
        case directory
    }

    var url: URL
    var kind: Kind
}

/// Shared locations that should not be searched for an enclosing project.
func projectRootSearchBoundaries(
    homeDirectory home: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true),
    environment: [String: String] = ProcessInfo.processInfo.environment
) -> [URL] {
    let manager = FileManager.default
    var directories = [home, home.deletingLastPathComponent(), URL(fileURLWithPath: NSTemporaryDirectory())]
    let userDirectories: [FileManager.SearchPathDirectory] = [
        .desktopDirectory, .documentDirectory, .downloadsDirectory,
        .libraryDirectory, .cachesDirectory, .applicationSupportDirectory,
        .moviesDirectory, .musicDirectory, .picturesDirectory, .sharedPublicDirectory,
    ]
    for directory in userDirectories {
        directories += manager.urls(for: directory, in: .userDomainMask)
    }
    // Environment paths cover redirected profiles and XDG locations that Foundation
    // may not expose. Windows environment variable names are case-insensitive.
    let environmentVariables = [
        "USERPROFILE", "PUBLIC", "PROGRAMDATA", "ALLUSERSPROFILE", "APPDATA", "LOCALAPPDATA",
        "TEMP", "TMP", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME",
        "XDG_RUNTIME_DIR",
    ]
    for name in environmentVariables {
        let path = name.hasPrefix("XDG_") ? environment[name] :
            environment.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
        if let path, (path as NSString).isAbsolutePath {
            directories.append(URL(fileURLWithPath: path, isDirectory: true))
        }
    }
    #if os(Windows)
        directories += ["Desktop", "Documents", "Downloads", "Pictures", "Music", "Videos", "AppData"]
            .map { home.appendingPathComponent($0, isDirectory: true) }
    #elseif os(Linux)
        directories += ["/home", "/tmp", "/var/tmp", "/mnt", "/media", "/run/user"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
        let xdgDefaults = [
            "XDG_CONFIG_HOME": ".config", "XDG_DATA_HOME": ".local/share",
            "XDG_CACHE_HOME": ".cache", "XDG_STATE_HOME": ".local/state",
        ]
        for (name, path) in xdgDefaults {
            if !(environment[name, default: ""] as NSString).isAbsolutePath {
                directories.append(home.appendingPathComponent(path, isDirectory: true))
            }
        }
        for (name, fallback) in ["XDG_CONFIG_DIRS": "/etc/xdg", "XDG_DATA_DIRS": "/usr/local/share:/usr/share"] {
            let value = environment[name].flatMap { $0.isEmpty ? nil : $0 } ?? fallback
            directories += value.split(separator: ":").filter { $0.hasPrefix("/") }
                .map { URL(fileURLWithPath: String($0), isDirectory: true) }
        }
    #else
        directories += ["/Users", "/tmp", "/var/tmp", "/Volumes"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
    #endif
    return directories
}

private let defaultProjectRootSearchBoundaries = projectRootSearchBoundaries()

private func projectSearchDirectory(for inputURL: URL) -> URL {
    var isDirectory: ObjCBool = false
    let url = inputURL.standardizedFileURL
    if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
        return url
    }
    return url.deletingLastPathComponent()
}

/// Files in the same directory share a search through their ancestors.
func findProjectRoots(for inputURLs: [URL]) -> Set<ProjectRoot> {
    let directories = Set(inputURLs.map(projectSearchDirectory))
    return Set(directories.map { projectRoot(startingIn: $0, stoppingAt: defaultProjectRootSearchBoundaries) })
}

/// Finds the project root containing an input using filesystem markers where possible.
func projectRoot(
    for inputURL: URL,
    stoppingAt boundaries: [URL] = defaultProjectRootSearchBoundaries
) -> ProjectRoot {
    projectRoot(startingIn: projectSearchDirectory(for: inputURL), stoppingAt: boundaries)
}

private func projectRoot(startingIn fallback: URL, stoppingAt boundaries: [URL]) -> ProjectRoot {
    let manager = FileManager.default
    var directory = fallback
    func comparisonPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        #if os(Windows)
            return path.lowercased()
        #else
            return path
        #endif
    }
    let boundaryPaths = Set(boundaries.flatMap {
        [comparisonPath($0), comparisonPath($0.resolvingSymlinksInPath())]
    })

    // Older Foundation versions append ".." when deleting the root's last path component.
    // Do not enumerate shared locations or let unrelated markers there capture inputs.
    while directory.pathComponents.count > 1, !boundaryPaths.contains(comparisonPath(directory)) {
        if manager.fileExists(atPath: directory.appendingPathComponent("Package.swift").path) {
            return ProjectRoot(url: directory, kind: .swiftPackage)
        }
        if let contents = try? manager.contentsOfDirectory(atPath: directory.path),
           contents.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") })
        {
            return ProjectRoot(url: directory, kind: .xcodeProject)
        }
        if manager.fileExists(atPath: directory.appendingPathComponent(".git").path) {
            return ProjectRoot(url: directory, kind: .gitRepository)
        }
        directory.deleteLastPathComponent()
    }
    return ProjectRoot(url: fallback, kind: .directory)
}

/// Best-effort discovery of Swift source files beneath a project root.
func discoverSourceFiles(in root: ProjectRoot) -> [URL] {
    var sourceRoots = [root.url]
    if root.kind == .xcodeProject {
        sourceRoots.append(contentsOf: xcodeProjectURLs(in: root.url).map { $0.deletingLastPathComponent() })
    }
    var filesByPath = [String: URL]()
    var visitedDirectories = Set<String>()
    for sourceRoot in Set(sourceRoots.map(\.standardizedFileURL)).sorted(by: { $0.path.count < $1.path.count }) {
        for fileURL in discoverSourceFiles(beneath: sourceRoot, visitedDirectories: &visitedDirectories) {
            filesByPath[fileURL.path] = fileURL
        }
    }
    return filesByPath.keys.sorted().map { filesByPath[$0]! }
}

private func discoverSourceFiles(beneath rootURL: URL, visitedDirectories: inout Set<String>) -> [URL] {
    // Workspaces often reference projects inside a source tree already visited above.
    // Only skip directories actually traversed, retaining explicitly referenced excluded/symlink roots.
    guard visitedDirectories.insert(rootURL.path).inserted else { return [] }
    let manager = FileManager.default
    let skippedDirectories: Set = [
        ".build", ".git", ".swiftpm", "DerivedData",
    ]
    guard let enumerator = manager.enumerator(
        at: rootURL,
        includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey],
        options: [.skipsHiddenFiles]
    ) else { return [] }

    var files = [URL]()
    for case let url as URL in enumerator {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey]) else {
            continue
        }
        if values.isDirectory == true {
            if skippedDirectories.contains(url.lastPathComponent) || values.isSymbolicLink == true {
                enumerator.skipDescendants()
            } else {
                visitedDirectories.insert(url.standardizedFileURL.path)
            }
        } else if values.isRegularFile == true, url.pathExtension == "swift" {
            files.append(url.standardizedFileURL)
        }
    }
    return files
}

/// Provides conservative module identities from conventional project layout or Xcode target membership.
func moduleIdentifiers(for fileURLs: [URL], in root: ProjectRoot, cache: ProjectModuleCache? = nil) -> [String: Set<String>] {
    let rootPath = root.url.standardizedFileURL.path

    switch root.kind {
    case .swiftPackage:
        // Targets with a custom `path:` (such as `path: "Sources"`) don't follow the `Sources/<Target>` layout.
        // Longest paths first, so a nested target path wins over an enclosing one.
        let targetPaths = swiftPackageTargetPaths(in: root.url).sorted { $0.count > $1.count }
        return Dictionary(uniqueKeysWithValues: fileURLs.compactMap { fileURL in
            let filePath = fileURL.standardizedFileURL.path
            guard filePath.hasPrefix(rootPath + "/") else { return nil }
            let relativePath = String(filePath.dropFirst(rootPath.count + 1))
            if let targetPath = targetPaths.first(where: { relativePath.hasPrefix($0 + "/") }) {
                return (filePath, ["\(rootPath):path:\(targetPath)"])
            }
            let components = relativePath.split(separator: "/").map(String.init)
            guard components.count >= 3, ["Sources", "Tests"].contains(components[0]) else {
                return nil
            }
            return (filePath, ["\(rootPath):\(components[0]):\(components[1])"])
        })
    case .xcodeProject:
        let projectURLs = xcodeProjectURLs(in: root.url)
        var targetsByFile = [String: Set<String>]()
        for projectURL in projectURLs {
            let projectFileURL = projectURL.appendingPathComponent("project.pbxproj")
            guard let contents = try? String(contentsOf: projectFileURL) else { continue }
            let project: XcodeProject?
            if let cache {
                project = cache.project(at: projectURL, contents: contents)
            } else {
                project = XcodeProject(contents: contents, sourceRoot: projectURL.deletingLastPathComponent())
            }
            guard let project else { continue }
            let projectIdentifier = projectURL.standardizedFileURL.path
            for (filePath, targetIDs) in project.targetIDs(for: fileURLs) {
                targetsByFile[filePath, default: []].formUnion(targetIDs.map {
                    "\(projectIdentifier):\($0)"
                })
            }
        }
        return targetsByFile
    case .gitRepository, .directory:
        return Dictionary(uniqueKeysWithValues: fileURLs.compactMap { fileURL in
            let path = fileURL.standardizedFileURL.path
            return path.hasPrefix(rootPath + "/") ? (path, [rootPath]) : nil
        })
    }
}

/// The custom `path:` of each target declared in the package manifest at `rootURL`, relative to the root.
/// Only `path:` arguments of target declarations are read, so local package dependencies are ignored.
/// A target whose arguments can't be read this way keeps the conventional `Sources/<Target>` layout.
func swiftPackageTargetPaths(in rootURL: URL) -> [String] {
    let manifestURL = rootURL.appendingPathComponent("Package.swift")
    guard let manifest = try? String(contentsOf: manifestURL) else { return [] }
    let pattern = #"\.(?:target|executableTarget|testTarget|macro|plugin|systemLibrary)\s*\([^)]*?\bpath\s*:\s*"([^"\\]+)""#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    let range = NSRange(manifest.startIndex..., in: manifest)
    var paths = Set<String>()
    for match in regex.matches(in: manifest, range: range) {
        guard let pathRange = Range(match.range(at: 1), in: manifest) else { continue }
        var path = String(manifest[pathRange])
        while path.hasPrefix("./") {
            path.removeFirst(2)
        }
        while path.hasSuffix("/") {
            path.removeLast()
        }
        guard !path.isEmpty, path != ".", !path.hasPrefix("/"),
              !path.split(separator: "/").contains("..") else { continue }
        paths.insert(path)
    }
    return paths.sorted()
}

/// Include workspace files and every referenced project, including projects outside the source root.
func projectIndexConfigurationHashes(for roots: Set<ProjectRoot>) -> [String: String] {
    var urls = Set<URL>()
    // Target paths in the package manifest decide which module a file belongs to.
    for root in roots where root.kind == .swiftPackage {
        urls.insert(root.url.appendingPathComponent("Package.swift"))
    }
    for root in roots where root.kind == .xcodeProject {
        for project in xcodeProjectURLs(in: root.url) {
            urls.insert(project.appendingPathComponent("project.pbxproj"))
        }
        for url in (try? FileManager.default.contentsOfDirectory(at: root.url, includingPropertiesForKeys: nil)) ?? []
            where url.pathExtension == "xcworkspace"
        {
            urls.insert(url.appendingPathComponent("contents.xcworkspacedata"))
        }
    }
    return Dictionary(uniqueKeysWithValues: urls.map { url in
        (url.standardizedFileURL.path, (try? String(contentsOf: url)).map(computeHash) ?? "missing")
    })
}

private func xcodeProjectURLs(in rootURL: URL) -> [URL] {
    let manager = FileManager.default
    let contents = (try? manager.contentsOfDirectory(
        at: rootURL,
        includingPropertiesForKeys: nil
    )) ?? []
    var projectsByPath = [String: URL]()
    for projectURL in contents where projectURL.pathExtension == "xcodeproj" {
        let projectURL = projectURL.standardizedFileURL
        projectsByPath[projectURL.path] = projectURL
    }
    for workspaceURL in contents where workspaceURL.pathExtension == "xcworkspace" {
        let dataURL = workspaceURL.appendingPathComponent("contents.xcworkspacedata")
        guard let parser = XMLParser(contentsOf: dataURL) else { continue }
        let delegate = XcodeWorkspaceParser(rootURL: workspaceURL.deletingLastPathComponent())
        parser.delegate = delegate
        guard parser.parse() else { continue }
        for projectURL in delegate.projectURLs {
            projectsByPath[projectURL.path] = projectURL
        }
    }
    return projectsByPath.values.sorted { $0.path < $1.path }
}

private final class XcodeWorkspaceParser: NSObject, XMLParserDelegate {
    private let rootURL: URL
    private var groupURLs: [URL]
    var projectURLs = [URL]()

    init(rootURL: URL) {
        self.rootURL = rootURL.standardizedFileURL
        groupURLs = [self.rootURL]
    }

    func parser(
        _: XMLParser,
        didStartElement elementName: String,
        namespaceURI _: String?,
        qualifiedName _: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        if elementName == "Group" {
            let url = attributeDict["location"].flatMap(resolve) ?? groupURLs.last!
            groupURLs.append(url)
        } else if elementName == "FileRef",
                  let location = attributeDict["location"],
                  let url = resolve(location),
                  url.pathExtension == "xcodeproj"
        {
            projectURLs.append(url.standardizedFileURL)
        }
    }

    func parser(
        _: XMLParser,
        didEndElement elementName: String,
        namespaceURI _: String?,
        qualifiedName _: String?
    ) {
        if elementName == "Group", groupURLs.count > 1 {
            groupURLs.removeLast()
        }
    }

    private func resolve(_ location: String) -> URL? {
        guard let separator = location.firstIndex(of: ":") else { return nil }
        let type = String(location[..<separator])
        let path = String(location[location.index(after: separator)...])
        switch type {
        case "group":
            return groupURLs.last?.appendingPathComponent(path).standardizedFileURL
        case "container", "self":
            return rootURL.appendingPathComponent(path).standardizedFileURL
        case "absolute":
            return URL(fileURLWithPath: path).standardizedFileURL
        default:
            return nil
        }
    }
}

private extension Dictionary where Value == Set<String> {
    func intersectingValues(with other: Self) -> Self {
        reduce(into: [:]) { result, entry in
            let values = entry.value.intersection(other[entry.key] ?? [])
            if !values.isEmpty {
                result[entry.key] = values
            }
        }
    }
}

/// Parsed target membership, independent of the current set of source files.
struct XcodeProject: Codable {
    struct MembershipException: Codable {
        var path: String
        var targetID: String
    }

    struct SynchronizedGroup: Codable {
        var path: String
        var targetIDs: Set<String>
        var exceptions: [MembershipException]
    }

    var targetIDsByFile: [String: Set<String>]
    var synchronizedGroups = [SynchronizedGroup]()

    init?(contents: String, sourceRoot: URL) {
        var parser = OpenStepPropertyListParser(contents)
        guard case let .dictionary(root) = parser.parse(),
              case let .dictionary(objects)? = root["objects"]
        else { return nil }

        func dictionary(for identifier: String) -> [String: OpenStepPropertyListValue]? {
            guard case let .dictionary(dictionary)? = objects[identifier] else { return nil }
            return dictionary
        }

        func string(_ key: String, in dictionary: [String: OpenStepPropertyListValue]) -> String? {
            guard case let .string(value)? = dictionary[key] else { return nil }
            return value
        }

        func strings(_ key: String, in dictionary: [String: OpenStepPropertyListValue]) -> [String] {
            guard case let .array(values)? = dictionary[key] else { return [] }
            return values.compactMap {
                guard case let .string(value) = $0 else { return nil }
                return value
            }
        }

        var parentGroupByChild = [String: String]()
        for (identifier, value) in objects {
            guard case let .dictionary(object) = value,
                  ["PBXGroup", "PBXVariantGroup"].contains(string("isa", in: object))
            else { continue }
            for child in strings("children", in: object) {
                parentGroupByChild[child] = identifier
            }
        }

        var cachedGroupURLs = [String: URL]()
        var resolvingGroups = Set<String>()
        func groupURL(for identifier: String) -> URL? {
            if let url = cachedGroupURLs[identifier] {
                return url
            }
            guard !resolvingGroups.contains(identifier),
                  let group = dictionary(for: identifier)
            else { return nil }
            resolvingGroups.insert(identifier)
            defer { resolvingGroups.remove(identifier) }

            let sourceTree = string("sourceTree", in: group) ?? "<group>"
            let baseURL: URL
            switch sourceTree {
            case "SOURCE_ROOT":
                baseURL = sourceRoot
            case "<group>":
                if let parent = parentGroupByChild[identifier] {
                    guard let parentURL = groupURL(for: parent) else { return nil }
                    baseURL = parentURL
                } else {
                    baseURL = sourceRoot
                }
            case "<absolute>":
                baseURL = URL(fileURLWithPath: "/")
            default:
                return nil
            }
            let path = string("path", in: group)
            let url = path.map { baseURL.appendingPathComponent($0) } ?? baseURL
            cachedGroupURLs[identifier] = url.standardizedFileURL
            return url.standardizedFileURL
        }

        var filePathsByReference = [String: String]()
        for (identifier, value) in objects {
            guard case let .dictionary(object) = value,
                  string("isa", in: object) == "PBXFileReference",
                  let path = string("path", in: object) ?? string("name", in: object)
            else { continue }
            let sourceTree = string("sourceTree", in: object) ?? "<group>"
            let fileURL: URL?
            switch sourceTree {
            case "SOURCE_ROOT":
                fileURL = sourceRoot.appendingPathComponent(path)
            case "<group>":
                fileURL = parentGroupByChild[identifier]
                    .flatMap(groupURL(for:))?
                    .appendingPathComponent(path)
            case "<absolute>":
                fileURL = URL(fileURLWithPath: path)
            default:
                fileURL = nil
            }
            if let fileURL {
                filePathsByReference[identifier] = fileURL.standardizedFileURL.path
            }
        }

        var fileReferenceByBuildFile = [String: String]()
        for (identifier, value) in objects {
            guard case let .dictionary(object) = value,
                  string("isa", in: object) == "PBXBuildFile",
                  let fileReference = string("fileRef", in: object)
            else { continue }
            fileReferenceByBuildFile[identifier] = fileReference
        }

        var result = [String: Set<String>]()
        var targetBySourcesBuildPhase = [String: String]()
        var targetsBySynchronizedGroup = [String: Set<String>]()
        for (targetID, value) in objects {
            guard case let .dictionary(target) = value,
                  string("isa", in: target) == "PBXNativeTarget"
            else { continue }
            for groupID in strings("fileSystemSynchronizedGroups", in: target) {
                targetsBySynchronizedGroup[groupID, default: []].insert(targetID)
            }
            for phaseID in strings("buildPhases", in: target) {
                guard let phase = dictionary(for: phaseID),
                      string("isa", in: phase) == "PBXSourcesBuildPhase"
                else { continue }
                targetBySourcesBuildPhase[phaseID] = targetID
                for buildFileID in strings("files", in: phase) {
                    guard let fileReference = fileReferenceByBuildFile[buildFileID],
                          let path = filePathsByReference[fileReference],
                          path.hasSuffix(".swift")
                    else { continue }
                    result[path, default: []].insert(targetID)
                }
            }
        }

        for (groupID, value) in objects {
            guard case let .dictionary(group) = value,
                  string("isa", in: group) == "PBXFileSystemSynchronizedRootGroup",
                  let groupURL = groupURL(for: groupID)
            else { continue }
            let groupPath = groupURL.standardizedFileURL.path
            var targetMembershipExceptions = [MembershipException]()
            for exceptionID in strings("exceptions", in: group) {
                guard let exception = dictionary(for: exceptionID) else { continue }
                let targetID: String?
                switch string("isa", in: exception) {
                case "PBXFileSystemSynchronizedBuildFileExceptionSet":
                    targetID = string("target", in: exception)
                case "PBXFileSystemSynchronizedGroupBuildPhaseMembershipExceptionSet":
                    targetID = string("buildPhase", in: exception).flatMap {
                        targetBySourcesBuildPhase[$0]
                    }
                default:
                    targetID = nil
                }
                guard let targetID else { continue }
                targetMembershipExceptions.append(contentsOf:
                    strings("membershipExceptions", in: exception).map { MembershipException(path: $0, targetID: targetID) })
            }

            synchronizedGroups.append(SynchronizedGroup(
                path: groupPath,
                targetIDs: targetsBySynchronizedGroup[groupID] ?? [],
                exceptions: targetMembershipExceptions
            ))
        }
        targetIDsByFile = result
    }

    func targetIDs(for sourceFiles: [URL]) -> [String: Set<String>] {
        var result = targetIDsByFile
        for group in synchronizedGroups {
            for fileURL in sourceFiles {
                let filePath = fileURL.standardizedFileURL.path
                guard filePath.hasPrefix(group.path + "/") else { continue }
                let relativePath = String(filePath.dropFirst(group.path.count + 1))
                var targetIDs = group.targetIDs
                for exception in group.exceptions where
                    relativePath == exception.path || relativePath.hasPrefix(exception.path + "/")
                {
                    if targetIDs.contains(exception.targetID) {
                        targetIDs.remove(exception.targetID)
                    } else {
                        targetIDs.insert(exception.targetID)
                    }
                }
                result[filePath, default: []].formUnion(targetIDs)
            }
        }
        return result
    }
}

private indirect enum OpenStepPropertyListValue {
    case string(String)
    case array([OpenStepPropertyListValue])
    case dictionary([String: OpenStepPropertyListValue])
}

private struct OpenStepPropertyListParser {
    private enum Token: Equatable {
        case string(String)
        case symbol(Character)
    }

    private var tokens: [Token]
    private var index = 0

    init(_ source: String) {
        tokens = Self.tokenize(source)
    }

    mutating func parse() -> OpenStepPropertyListValue? {
        parseValue()
    }

    private mutating func parseValue() -> OpenStepPropertyListValue? {
        guard index < tokens.count else { return nil }
        switch tokens[index] {
        case .symbol("{"):
            index += 1
            var dictionary = [String: OpenStepPropertyListValue]()
            while index < tokens.count, tokens[index] != .symbol("}") {
                guard case let .string(key) = tokens[index] else { return nil }
                index += 1
                guard consume("="), let value = parseValue(), consume(";") else { return nil }
                dictionary[key] = value
            }
            guard consume("}") else { return nil }
            return .dictionary(dictionary)
        case .symbol("("):
            index += 1
            var array = [OpenStepPropertyListValue]()
            while index < tokens.count, tokens[index] != .symbol(")") {
                guard let value = parseValue() else { return nil }
                array.append(value)
                _ = consume(",")
            }
            guard consume(")") else { return nil }
            return .array(array)
        case let .string(value):
            index += 1
            return .string(value)
        case .symbol:
            return nil
        }
    }

    private mutating func consume(_ symbol: Character) -> Bool {
        guard index < tokens.count, tokens[index] == .symbol(symbol) else { return false }
        index += 1
        return true
    }

    private static func tokenize(_ source: String) -> [Token] {
        let characters = Array(source)
        var tokens = [Token]()
        var index = 0
        while index < characters.count {
            if characters[index].isWhitespace {
                index += 1
            } else if characters[index] == "/", index + 1 < characters.count,
                      characters[index + 1] == "/"
            {
                index += 2
                while index < characters.count, characters[index] != "\n" {
                    index += 1
                }
            } else if characters[index] == "/", index + 1 < characters.count,
                      characters[index + 1] == "*"
            {
                index += 2
                while index + 1 < characters.count,
                      !(characters[index] == "*" && characters[index + 1] == "/")
                {
                    index += 1
                }
                index = min(index + 2, characters.count)
            } else if characters[index] == "\"" {
                index += 1
                var value = ""
                while index < characters.count, characters[index] != "\"" {
                    if characters[index] == "\\", index + 1 < characters.count {
                        index += 1
                    }
                    value.append(characters[index])
                    index += 1
                }
                index = min(index + 1, characters.count)
                tokens.append(.string(value))
            } else if "{}()=;,".contains(characters[index]) {
                tokens.append(.symbol(characters[index]))
                index += 1
            } else {
                let start = index
                while index < characters.count,
                      !characters[index].isWhitespace,
                      !"{}()=;,\"".contains(characters[index])
                {
                    index += 1
                }
                tokens.append(.string(String(characters[start ..< index])))
            }
        }
        return tokens
    }
}

extension ProjectIndex {
    enum PropertyTypeResult {
        case unknown
        case unsafe
        case type(String)
    }

    /// Resolve without using the property's annotation to select an overload.
    func propertyValueType(
        owner: String, member: String, argumentLabels: [String?]?, visibleFrom fileURL: URL
    ) -> PropertyTypeResult {
        guard let modules = files[fileURL.standardizedFileURL.path]?.moduleIdentifiers,
              !modules.isEmpty else { return .unknown }
        var resultTypes = Set<String>()
        for module in modules {
            let ownerKey = TypeKey(moduleIdentifier: module, name: owner)
            // A protocol existential is not the concrete Self used by a constrained extension.
            if protocolsByModule.contains(ownerKey) {
                return .unsafe
            }
            let owners = typesByModule[ownerKey] ?? []
            if owners.count > 1 || owners.contains(where: { $0.isGeneric || $0.isProtocol }) {
                return .unsafe
            }
            let type: String?
            if let argumentLabels {
                let candidates = (functionDeclarationsByModule[module]?[member] ?? []).filter {
                    $0.declaringType == owner &&
                        (member == "init" ? $0.kind == .initializer : $0.kind == .function && $0.isStatic) &&
                        $0.parameterIndices(matching: argumentLabels) != nil
                }
                guard !candidates.isEmpty else { return modules.count == 1 ? .unknown : .unsafe }
                guard candidates.count == 1, let candidate = candidates.first,
                      !candidate.isFailable else { return .unsafe }
                type = member == "init" ? owner : candidate.returnType
            } else {
                let key = TypeKey(moduleIdentifier: module, name: "\(owner).\(member)")
                let candidates = staticPropertiesByModule[key] ?? []
                guard !candidates.isEmpty else { return modules.count == 1 ? .unknown : .unsafe }
                guard candidates.count == 1 else { return .unsafe }
                type = candidates.first?.type
            }
            guard let type, !type.hasSuffix("!"), type != "Self",
                  !containsType(named: "\(owner).\(type)", visibleFrom: fileURL),
                  isKnownNonOptionalType(type, visibleFrom: fileURL)
            else { return .unsafe }
            let typeTokens = tokenize(type)
            let referencedTypes = typeTokens.filter(\.isIdentifier).map(\.string)
            // A member's nested types and aliases may not be available unqualified at the use site.
            guard !referencedTypes.contains(where: {
                containsType(named: "\(owner).\($0)", visibleFrom: fileURL) ||
                    (typeTokens.contains(where: \.isStartOfScope) && !isKnownNonOptionalType($0, visibleFrom: fileURL))
            }) else { return .unsafe }
            resultTypes.insert(type)
        }
        guard resultTypes.count == 1, let type = resultTypes.first else { return .unsafe }
        return .type(type)
    }
}

extension ProjectIndex {
    /// A missing `?` alone is not proof: typealiases and generic parameters can be optional.
    func isKnownNonOptionalType(_ name: String, visibleFrom fileURL: URL) -> Bool {
        let formatter = Formatter(tokenize(name))
        guard let type = formatter.parseType(at: 0), !type.isOptionalType else { return false }
        if type.isArray || type.isDictionary {
            return formatter.endOfScope(at: type.range.lowerBound) == type.range.upperBound
        }
        if type.isTuple || type.isClosure {
            return true
        }
        let name = type.withoutParens().string
        let shortName = name.split(separator: ".").last.map(String.init) ?? name
        if containsType(named: name, visibleFrom: fileURL),
           declarationCountsAreUnambiguous(for: shortName)
        {
            return true
        }
        let standardTypes: Set = [
            "Bool", "String", "Character", "Int", "Int8", "Int16", "Int32", "Int64",
            "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "Float", "Double", "Void",
        ]
        if name.hasPrefix("Swift.") {
            return standardTypes.contains(String(name.dropFirst(6)))
        }
        // A local or project declaration can shadow a standard-library type.
        return standardTypes.contains(name) && !containsSymbolDeclaration(named: name)
    }
}
