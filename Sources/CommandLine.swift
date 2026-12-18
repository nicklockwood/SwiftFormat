//
//  CommandLine.swift
//  SwiftFormat
//
//  Created by Nick Lockwood on 10/01/2017.
//  Copyright 2017 Nick Lockwood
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

/// Public interface for the SwiftFormat command-line functions
public enum CLI {}

public extension CLI {
    /// Output type for printed content
    enum OutputType {
        case info
        case success
        case error
        case warning
        case content
        case raw
    }

    /// Output handler - override this to intercept output from the CLI
    static var print: (String, OutputType) -> Void = { _, _ in
        fatalError("No print hook set.")
    }

    /// Input handler - override this to inject input into the CLI
    /// Injected lines should include the terminating newline character
    static var readLine: () -> String? = {
        Swift.readLine(strippingNewline: false)
    }

    /// When output handlers should color messages, set with the `--color` argument
    enum ColorMode: String, CaseIterable {
        /// Color messages when the output is a terminal (the default)
        case auto
        /// Color messages even when the output is piped or captured
        case always
        /// Never color messages
        case never
    }

    /// The `--color` mode of the current run
    internal(set) static var colorMode = ColorMode.auto

    /// Run the CLI with the specified input arguments
    static func run(in directory: String, with args: [String] = CommandLine.arguments) -> ExitCode {
        processArguments(args, environment: ProcessInfo.processInfo.environment, in: directory)
    }

    /// Run the CLI with the specified input string (this will be parsed into multiple arguments)
    static func run(in directory: String, with argumentString: String) -> ExitCode {
        run(in: directory, with: parseArguments(argumentString))
    }
}

private var quietMode = false
private func print(_ message: String, as type: CLI.OutputType = .info) {
    if !quietMode || [.raw, .content, .error].contains(type) {
        CLI.print(message, type)
    }
}

/// Print warnings and return true if any was an actual error
private func printWarnings(_ errors: [Error]) -> Bool {
    var containsError = false
    for error in errors {
        var message = "\(error)"
        if !".?!".contains(message.last ?? " ") {
            message += "."
        }
        let isError: Bool
        switch error as? FormatError {
        case let .writing(string)?:
            isError = !string.contains(" cache ")
        case .parsing?, .reading?, .options?:
            isError = true
        case nil:
            isError = true
            message = error.localizedDescription
        }
        if isError {
            containsError = true
            print("error: \(message)", as: .error)
        } else {
            print("warning: \(message)", as: .warning)
        }
    }
    return containsError
}

/// Represents the exit codes to the command line. See `man sysexits` for more information.
public enum ExitCode: Int32 {
    case ok = 0 // EX_OK
    case lintFailure = 1
    case error = 70 // EX_SOFTWARE
}

private func formatOptions(_ options: [OptionDescriptor]) -> String {
    options.compactMap {
        guard !$0.isDeprecated else { return nil }
        var result = "--\($0.argumentName)"

        let maxNameLengthForSingleLineFormatting = 16
        let optionNameColumnWidth = maxNameLengthForSingleLineFormatting + 3

        if $0.argumentName.count <= maxNameLengthForSingleLineFormatting {
            for _ in 0 ..< optionNameColumnWidth - result.count {
                result += " "
            }
            return result + stripMarkdown($0.help)
        } else {
            result += "\n"
            for _ in 0 ..< optionNameColumnWidth {
                result += " "
            }
            return result + stripMarkdown($0.help)
        }
    }.sorted().joined(separator: "\n")
}

func printOptions(_ options: [OptionDescriptor] = Descriptors.formatting, as type: CLI.OutputType) {
    print("")
    print(formatOptions(options), as: type)
    print("")
}

func printRuleInfo(for name: String, as type: CLI.OutputType) throws {
    guard let rule = FormatRules.byName[name] else {
        if name.isEmpty {
            throw FormatError.options("--rule-info command expects a rule name")
        }
        throw FormatError.options("'\(name)' rule does not exist")
    }
    print("")
    print(name, as: type)
    print("", as: type)
    print(stripMarkdown(rule.help), as: type)
    if let message = rule.deprecationMessage {
        print("", as: type)
        print("(deprecated: \(message))", as: type)
        print("")
        return
    }
    if rule.disabledByDefault {
        print("(disabled by default)", as: type)
    } else {
        print("(enabled by default)", as: type)
    }
    if !rule.options.isEmpty {
        print("\nOptions:\n", as: type)
        print(formatOptions(rule.options.compactMap {
            guard let descriptor = Descriptors.byName[$0], !descriptor.isDeprecated else {
                return nil
            }
            return descriptor
        }), as: type)
    }
    if var examples = rule.examples {
        examples = examples
            .replacingOccurrences(of: "```diff\n", with: "")
            .replacingOccurrences(of: "```\n", with: "")
        if examples.hasSuffix("```") {
            examples = String(examples.dropLast(3))
        }
        print("\nExamples:\n", as: type)
        print(examples, as: type)
    }
    print("")
}

func printHelp(as type: CLI.OutputType) {
    print("")
    print("""
    SwiftFormat, version \(version)
    Copyright (c) 2016 Nick Lockwood

    --help             Print this help page
    --version          Print the currently installed swiftformat version

    SwiftFormat can operate on files & directories, or directly on input from stdin.

    Usage: swiftformat [<file> <file> ...] [--infer-options] [--output path] [...]

    <file> <file> ...  Swift files or directories to be processed, or "stdin"

    --filelist         Path to a file with names of files to process, one per line
    --stdin-path       Path to stdin source file (used for generating header)
    --script-input     Read Xcode SCRIPT_INPUT_FILE* environment variables as files
    --config           Path(s) to configuration file(s) containing rules and options
    --base-config      Like --config, but local .swiftformat files aren't ignored
    --infer-options    Instead of formatting input, use it to infer format options
    --output           Output path for formatted file(s) (defaults to input path)
    --exclude          Comma-delimited list of ignored paths (supports glob syntax)
    --unexclude        Paths to not exclude, even if excluded elsewhere in config
    --filter           Filters a config file to a subset of files (glob or header date)
    --symlinks         How symlinks are handled: "follow" or "ignore" (default)
    --line-range       Range of lines to process within the input file (first, last)
    --fragment         \(stripMarkdown(Descriptors.fragment.help))
    --conflict-markers \(stripMarkdown(Descriptors.ignoreConflictMarkers.help))
    --swift-version    \(stripMarkdown(Descriptors.swiftVersion.help))
    --language-mode    \(stripMarkdown(Descriptors.languageMode.help))
    --unknown-options  \(stripMarkdown(Descriptors.unknownOptions.help))
    --timeout          \(stripMarkdown(Descriptors.timeout.help))
    --min-version      The minimum SwiftFormat version to be used for these files
    --cache            Path to cache file, or "clear" or "ignore" the default cache
    --project-index    Project symbol indexing: "auto" (default) or "disabled"
    --snapshot         Path to snapshot file (defaults to .swiftformat-snapshot)
    --dry-run          Run in "dry" mode (without actually changing any files)
    --lint             Return an error for unformatted input, and list violations
    --report           Path to a file where --lint output should be written
    --reporter         Report format: \(Reporters.help)
    --relative-paths   Report file paths relative to the current directory
    --lenient          Suppress errors for unformatted code in --lint mode
    --strict           Emit errors for unformatted code when formatting
    --max-concurrent-files
                       Maximum number of files to format concurrently (default: automatic)
    --verbose          Display detailed formatting output and warnings/errors
    --quiet            Disables non-critical output messages and warnings
    --color            Colored output: "auto" (default), "always" or "never"
    --output-tokens    Outputs an array of tokens instead of text when using stdin
    --markdown-files   \(stripMarkdown(Descriptors.markdownFiles.help))

    SwiftFormat has a number of rules that can be enabled or disabled. By default
    most rules are enabled. Use --rules to display all enabled/disabled rules.

    --rules            The list of rules to apply. Pass nothing to print rules list
    --disable          Comma-delimited list of format rules to be disabled, or "all"
    --enable           Comma-delimited list of rules to be enabled, or "all"
    --lint-only        A list of rules to be enabled only when using --lint mode

    SwiftFormat's rules can be configured using options. A given option may affect
    multiple rules. Options have no effect if the related rules have been disabled.

    --rule-info        Display options for a given rule or rules (comma-delimited)
    --options          Prints a list of all formatting options and their usage
    """, as: type)
    print("")
}

func timeEvent(block: () throws -> Void) rethrows -> TimeInterval {
    #if os(macOS)
        let start = CFAbsoluteTimeGetCurrent()
        try block()
        return CFAbsoluteTimeGetCurrent() - start
    #else
        let start = Date.timeIntervalSinceReferenceDate
        try block()
        return Date.timeIntervalSinceReferenceDate - start
    #endif
}

private func formatTime(_ time: TimeInterval) -> String {
    let time = round(time * 100) / 100 // round to nearest 10ms
    return String(format: "%gs", time)
}

private func serializeOptions(_ options: Options, to outputURL: URL?) throws {
    if let outputURL {
        let file = serialize(options: options) + "\n"
        do {
            try file.write(to: outputURL, atomically: true, encoding: .utf8)
        } catch {
            throw FormatError.writing("Failed to write options to \(outputURL.path)")
        }
    } else {
        print(serialize(options: options, excludingDefaults: true, separator: " "), as: .content)
        print("")
    }
}

private func readConfigArg(
    _ name: String,
    with args: inout [String: String],
    filterOptions: inout [(filters: [ConfigFilter], options: [String: String])],
    in directory: String,
    logger: Logger? = nil
) throws -> URL? {
    guard let configPath = args[name] else {
        return nil
    }
    if configPath.isEmpty {
        throw FormatError.options("--\(name) argument expects a value")
    }

    let (url, configs) = try processConfigFile(at: configPath, for: name, in: directory, logger: logger)

    var config = [String: String]()
    var configFilterOptions = [(filters: [ConfigFilter], options: [String: String])]()

    for configArgs in configs {
        // If the config file has a `--filter` option, store it separately under those filters.
        if let filterValue = configArgs["filter"] {
            let filters = try ConfigFilter.parseList(filterValue, in: "/")
            if !filters.isEmpty {
                configFilterOptions.append((filters, configArgs))
            }
        } else {
            config = try mergeArguments(configArgs, into: config, logger: logger)
        }
    }

    // These have lower precedence than the existing arguments, so are applied first
    args = try mergeArguments(args, into: config, logger: logger)
    filterOptions.insert(contentsOf: configFilterOptions, at: 0)
    return url
}

private func processConfigFile(at path: String, for argumentName: String, in directory: String,
                               logger: Logger? = nil) throws -> (URL, [[String: String]])
{
    let url = try parsePath(path, for: "--\(argumentName)", in: directory)

    if !FileManager.default.fileExists(atPath: url.path) {
        throw FormatError.reading("Specified config file does not exist: \(url.path)")
    }

    let data: Data
    do {
        data = try Data(contentsOf: url)
    } catch {
        throw FormatError.reading("Failed to read config file at \(url.path), \(error)")
    }

    var configs = try parseConfigFile(data, logger: logger)

    // Ensure exclude paths in config file are treated as relative to the file itself
    let configDirectory = url.deletingLastPathComponent().path

    configs = configs.map { config in
        var config = config
        if let exclude = config["exclude"] {
            let excluded = expandGlobs(exclude, in: configDirectory)
            if excluded.isEmpty {
                print("warning: --exclude value '\(exclude)' did not match any files in \(configDirectory).", as: .warning)
                config["exclude"] = nil
            } else {
                config["exclude"] = excluded.map(\.description).sorted().joined(separator: ",")
            }
        }
        if let unexclude = config["unexclude"] {
            let unexcluded = expandGlobs(unexclude, in: configDirectory)
            if unexcluded.isEmpty {
                print("warning: --unexclude value '\(unexclude)' did not match any files in \(configDirectory).", as: .warning)
                config["unexclude"] = nil
            } else {
                config["unexclude"] = unexcluded.map(\.description).sorted().joined(separator: ",")
            }
        }
        return config
    }

    return (url, configs)
}

private func readMultipleConfigArgs(
    _ name: String,
    with args: inout [String: String],
    filterOptions: inout [(filters: [ConfigFilter], options: [String: String])],
    in directory: String,
    logger: Logger? = nil
) throws -> [URL] {
    guard let configPaths = args[name] else {
        return []
    }

    if configPaths.isEmpty {
        throw FormatError.options("--\(name) argument expects a value")
    }

    // Split comma-separated config paths
    let paths = parseCommaDelimitedList(configPaths)
    var configURLs: [URL] = []
    var mergedConfig: [String: String] = [:]

    // Process each config file in order (first as base, subsequent override)
    for (index, path) in paths.enumerated() {
        let (url, configs) = try processConfigFile(at: path, for: name, in: directory, logger: logger)
        for config in configs {
            // For first config file, use it as base; for subsequent files, merge them in.
            // If the config file has a `--filter` option, store it separately under those filters.
            if let filterValue = config["filter"] {
                let filters = try ConfigFilter.parseList(filterValue, in: "/")
                if !filters.isEmpty {
                    filterOptions.append((filters, config))
                }
            } else if index == 0 {
                mergedConfig = config
            } else {
                mergedConfig = try mergeArguments(config, into: mergedConfig, logger: logger)
            }
        }

        configURLs.append(url)
    }

    // Merge final config into args
    args = try mergeArguments(args, into: mergedConfig, logger: logger)
    return configURLs
}

typealias OutputFlags = (
    filesWritten: Int,
    filesChecked: Int,
    filesSkipped: Int,
    filesFailed: Int
)

func processArguments(_ args: [String], environment: [String: String] = [:], in directory: String) -> ExitCode {
    var errors = [Error]()
    var verbose = false
    var lenient = false
    var strict = false

    quietMode = false
    CLI.colorMode = .auto
    defer {
        // Reset quiet and color modes on exit to prevent side-effects between unit tests
        quietMode = false
        CLI.colorMode = .auto
    }
    let logger = Logger(print: print)

    do {
        // Get arguments
        var args = try preprocessArguments(args, commandLineArguments, logger: logger)

        // Quiet mode
        quietMode = (args["quiet"] != nil)

        // Color
        if let value = args["color"] {
            guard let mode = CLI.ColorMode(rawValue: value) else {
                throw FormatError.invalidOption(
                    value,
                    for: "color",
                    with: CLI.ColorMode.allCases.map(\.rawValue)
                )
            }
            CLI.colorMode = mode
        }

        // Verbose
        verbose = (args["verbose"] != nil)

        // Max concurrent files
        var maxConcurrentFiles: Int?
        if let value = args["max-concurrent-files"] {
            guard let count = Int(value), count > 0 else {
                throw FormatError.options("--max-concurrent-files option expects a positive integer")
            }
            maxConcurrentFiles = count
        }

        // Lenient
        lenient = (args["lenient"] != nil)

        // Strict
        strict = (args["strict"] != nil)

        // Lint
        let lint = (args["lint"] != nil)

        // Dry run
        let dryrun = lint || (args["dry-run"] != nil)

        // Whether or not to output tokens instead of source code
        let printTokens = args["output-tokens"] != nil

        // Warnings
        for warning in warningsForArguments(args, ignoreUnusedOptions: true) {
            print("warning: \(warning)", as: .warning)
        }

        // A config file may enable rules, so options that have no effect are only
        // reported once the config for each file has been applied
        let commandLineOptions = args

        // add args to environment
        let environment = environment.merging(args) { lhs, _ in lhs }

        // Report URL
        let reportURL: URL? = try args["report"].map { arg in
            guard !arg.isEmpty else {
                throw FormatError.options("--report argument expects a path")
            }
            return try parsePath(arg, for: "--output", in: directory)
        }

        // Reporter
        let reporter: Reporter = try args["reporter"].flatMap { identifier in
            guard let reporter = Reporters.reporter(
                named: identifier,
                environment: environment
            ) else {
                throw FormatError.invalidOption(
                    identifier,
                    for: "reporter",
                    // swiftformat:disable:next --preferKeyPath
                    with: Reporters.all.map { $0.name }
                )
            }
            return reporter
        } ?? reportURL.flatMap {
            Reporters.reporter(for: $0, environment: environment)
        } ?? DefaultReporter(environment: environment)

        // Throw if default reporter is used with explicit url
        guard reportURL == nil || !(reporter is DefaultReporter) else {
            throw FormatError.options("--report requires --reporter to be specified")
        }

        // Show help
        if args["help"] != nil {
            printHelp(as: .content)
            return .ok
        }

        // Show version
        if args["version"] != nil {
            print(version, as: .content)
            return .ok
        }

        // Show options
        if args["options"] != nil {
            printOptions(as: .content)
            return .ok
        }

        // Show rule info
        if let names = try args["rule-info"].map({ try parseRules($0, ignoreUnknown: false) }) {
            let names = names.isEmpty ? allRules.sorted() : names.sorted()
            for name in names {
                try printRuleInfo(for: name, as: .content)
            }
            return .ok
        }

        // Display rules (must be checked before merging config)
        let showRules: Bool = args["rules"].map {
            if $0 == "" {
                args["rules"] = nil
                return true
            }
            return false
        } ?? false

        // Config files (support multiple)
        var filterOptions = [(filters: [ConfigFilter], options: [String: String])]()
        let configURLs = try readMultipleConfigArgs("config", with: &args, filterOptions: &filterOptions,
                                                    in: directory, logger: logger)

        // FormatOption overrides
        var overrides = [String: String]()
        for key in formattingArguments + rulesArguments {
            overrides[key] = args[key]
        }

        // Base config
        _ = try readConfigArg("base-config", with: &args, filterOptions: &filterOptions,
                              in: directory, logger: logger)

        // Options
        var options = try Options(args, filterOptions: filterOptions, in: directory, logger: logger)
        options.configURLs = configURLs.isEmpty ? nil : configURLs

        // Show rules
        if showRules {
            print("")
            for name in Array(allRules).sorted() {
                let annotation: String
                if FormatRules.byName[name]?.isDeprecated == true {
                    annotation = " (deprecated)"
                } else if FormatRules.byName[name]?.disabledByDefault == true {
                    annotation = " (disabled by default)"
                } else {
                    annotation = " (enabled by default)"
                }
                print(" \(name)\(annotation)", as: .content)
            }
            print("")
            return .ok
        }

        // Input path(s)
        var inputURLs = [URL]()
        if let fileListPath = args["filelist"] {
            let fileListURL = try parsePath(fileListPath, for: "filelist", in: directory)
            if !FileManager.default.fileExists(atPath: fileListURL.path) {
                throw FormatError.reading("File not found at \(fileListURL.path)")
            }
            guard let source = try? String(contentsOf: fileListURL) else {
                throw FormatError.options("Failed to read file list at \(fileListPath)")
            }
            inputURLs += try parseFileList(source, in: fileListURL.deletingLastPathComponent().path)
        }
        var useStdin = false
        while let inputPath = args[String(inputURLs.count + 1)] {
            if inputPath.lowercased() == "stdin" {
                useStdin = true
                inputURLs.append(URL(string: "stdin")!)
            } else {
                inputURLs += try parsePaths(inputPath, in: directory)
            }
        }
        if useStdin {
            if inputURLs.count > 1 {
                if args["filelist"] != nil {
                    throw FormatError.options("--filelist option cannot be combined with stdin input")
                }
                throw FormatError.options("Cannot combine stdin with other file inputs")
            }
            inputURLs = []
        }
        if let stdinPath = args["stdin-path"] {
            if !useStdin {
                print("warning: --stdin-path option only applies when using stdin", as: .warning)
            }
            let stdinURL = try parsePath(stdinPath, for: "stdin-path", in: directory)
            // Try to get resource values, but if file doesn't exist, just use the path
            let resourceValues = try? getResourceValues(
                for: stdinURL.standardizedFileURL,
                keys: [.creationDateKey, .pathKey]
            )
            var formatOptions = options.formatOptions ?? .default

            formatOptions.fileInfo = FileInfo(
                filePath: resourceValues?.path ?? stdinURL.standardizedFileURL.path,
                creationDate: resourceValues?.creationDate
            )
            options.formatOptions = formatOptions
        }
        if args["script-input"] != nil {
            inputURLs += try parseScriptInput(from: environment)
        }

        // Treat values for arguments that do not take a value as input paths
        func addInputPaths(for argName: String) throws {
            guard let arg = args[argName], !arg.isEmpty else {
                return
            }
            guard inputURLs.isEmpty || "/.,".contains(where: { arg.contains($0) }) else {
                throw FormatError.options("--\(argName) argument does not expect a value")
            }
            if arg.lowercased() == "stdin" {
                useStdin = true
            } else {
                inputURLs += try parsePaths(arg, in: directory)
            }
        }
        try addInputPaths(for: "quiet")
        try addInputPaths(for: "verbose")
        try addInputPaths(for: "lenient")
        try addInputPaths(for: "strict")
        try addInputPaths(for: "dry-run")
        try addInputPaths(for: "lint")
        try addInputPaths(for: "relative-paths")
        try addInputPaths(for: "infer-options")

        // Output path
        var useStdout = false
        let outputURL = try args["output"].flatMap { arg -> URL? in
            if arg == "" {
                throw FormatError.options("--output argument expects a value")
            } else if inputURLs.count > 1 {
                throw FormatError.options("--output argument is only valid for a single input file or directory")
            } else if arg.lowercased() == "stdout" {
                useStdout = true
                return URL(string: "stdout")
            }
            if args["lint"] != nil {
                print("warning: --output argument is unused when running in --lint mode", as: .warning)
            }
            return try parsePath(arg, for: "--output", in: directory)
        }

        guard !useStdout || (reporter is DefaultReporter || reportURL != nil) else {
            throw FormatError.options("--report file must be specified when --output is stdout")
        }

        // Source range
        let lineRange = try args["line-range"].flatMap { arg -> ClosedRange<Int>? in
            if arg == "" {
                throw FormatError.options("--line-range argument expects a value")
            } else if inputURLs.count > 1 {
                throw FormatError.options("--line-range argument is only valid for a single input file")
            }
            let parts = arg.components(separatedBy: ",").map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard (1 ... 2).contains(parts.count),
                  let start = parts.first.flatMap(Int.init),
                  let end = parts.last.flatMap(Int.init)
            else {
                throw FormatError.options("Unsupported --line-range value '\(arg)'")
            }
            return start ... end
        }

        // Snapshot
        let snapshotMode = try args["snapshot"].map { arg in
            guard !useStdin, !inputURLs.isEmpty else {
                throw FormatError.options("--snapshot requires one or more file inputs")
            }
            guard outputURL == nil else {
                throw FormatError.options("--snapshot cannot be combined with --output")
            }
            guard lineRange == nil else {
                throw FormatError.options("--snapshot cannot be combined with --line-range")
            }
            guard args["infer-options"] == nil else {
                throw FormatError.options("--snapshot cannot be combined with --infer-options")
            }
            if arg.isEmpty {
                return try SnapshotMode.discover(defaultURL: defaultSnapshotURL(for: inputURLs))
            }
            let snapshotURL = try parsePath(arg, for: "--snapshot", in: directory)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: snapshotURL.path, isDirectory: &isDirectory),
               isDirectory.boolValue
            {
                throw FormatError.options("--snapshot argument expects a file path")
            }
            return SnapshotMode.explicit(snapshotURL)
        } ?? .discover(defaultURL: nil)

        // Infer options
        if args["infer-options"] != nil {
            guard configURLs.isEmpty else {
                throw FormatError.options("--infer-options option can't be used along with a config file")
            }
            guard args["range"] == nil else {
                throw FormatError.options("--infer-options option can't be applied to a line range")
            }
            if !inputURLs.isEmpty {
                print("Inferring swiftformat options from source file(s)...", as: .info)
                var filesParsed = 0, formatOptions = FormatOptions.default, errors = [Error]()
                let fileOptions = options.fileOptions ?? .default
                let time = formatTime(timeEvent {
                    (filesParsed, formatOptions, errors) = inferOptions(from: inputURLs, options: fileOptions)
                })
                if printWarnings(errors) || filesParsed == 0 {
                    throw FormatError.parsing("Failed to to infer options")
                }
                var filesChecked = filesParsed
                for case let error as FormatError in errors {
                    switch error {
                    case .parsing, .reading:
                        filesChecked += 1
                    case .writing:
                        assertionFailure()
                    case .options:
                        break
                    }
                }
                print("Options inferred from \(filesParsed)/\(filesChecked) files in \(time).", as: .info)
                print("")
                var options = options
                options.formatOptions = formatOptions
                try serializeOptions(options, to: outputURL)
                return .ok
            }
        }

        // Cache path
        var cacheLocation = CacheLocation.disabled
        let manager = FileManager.default
        func setDefaultCacheLocation() {
            let cacheDirectory = defaultCacheDirectory()
            do {
                try manager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true, attributes: nil)
                cacheLocation = .projectScoped(cacheDirectory)
            } catch {
                errors.append(FormatError.writing("Failed to create cache directory at \(cacheDirectory.path)"))
            }
        }
        if let cache = args["cache"] {
            switch cache {
            case "":
                throw FormatError.options("--cache option expects a value")
            case "ignore":
                break
            case "clear":
                setDefaultCacheLocation()
                errors += clearCache(in: defaultCacheDirectory())
            default:
                var cacheURL = try parsePath(cache, for: "--cache", in: directory)
                var isDirectory: ObjCBool = false
                if manager.fileExists(atPath: cacheURL.path, isDirectory: &isDirectory), isDirectory.boolValue {
                    cacheURL = cacheURL.appendingPathComponent(defaultCacheFileName)
                }
                cacheLocation = .explicit(cacheURL)
            }
        } else {
            setDefaultCacheLocation()
        }

        let projectIndexMode: ProjectIndexMode
        if let value = args["project-index"] {
            guard !value.isEmpty else {
                throw FormatError.options("--project-index option expects a value")
            }
            guard let mode = ProjectIndexMode(rawValue: value) else {
                throw FormatError.options("Invalid --project-index value '\(value)'")
            }
            projectIndexMode = mode
        } else {
            projectIndexMode = .auto
        }

        func printRunningMessage() {
            print("Running SwiftFormat...", as: .info)
            if lint {
                print("(lint mode - no files will be changed.)", as: .info)
            } else if dryrun {
                print("(dryrun mode - no files will be changed.)", as: .info)
            }
        }

        enum Status {
            case idle, started, finished(ExitCode)
        }

        var input: String?
        var status = Status.idle
        func processFromStdin() {
            status = .started
            while let line = CLI.readLine() {
                input = (input ?? "") + line
            }
            guard let input else {
                status = .finished(.ok)
                return
            }
            do {
                var options = options
                if args["infer-options"] != nil {
                    let tokens = tokenize(input)
                    options.formatOptions = inferFormatOptions(from: tokens)
                    try serializeOptions(options, to: outputURL)
                    status = .finished(.ok)
                } else {
                    printRunningMessage()
                    if let stdinURL = options.formatOptions?.fileInfo.filePath.map(URL.init(fileURLWithPath:)) {
                        try gatherOptions(&options, for: stdinURL, with: logger)
                        if options.shouldSkipFile(stdinURL) {
                            print(input, as: .raw)
                            status = .finished(.ok)
                            return
                        }

                        // Try to get resource values, but allow nil for non-existing files
                        let resourceValues = try? getResourceValues(
                            for: stdinURL.standardizedFileURL,
                            keys: [.creationDateKey, .pathKey]
                        )

                        let fileInfo = collectFileInfo(inputURL: stdinURL,
                                                       options: options,
                                                       resourceValues: resourceValues)

                        options.formatOptions?.fileInfo = fileInfo
                        try options.addFilterArguments(path: stdinURL.path, source: input, logger: logger)
                    }
                    for warning in unusedOptionWarnings(
                        for: commandLineOptions,
                        enabledRules: options.rules ?? defaultRules
                    ) {
                        print("warning: \(warning)", as: .warning)
                    }
                    let outputTokens = try applyRules(
                        input, options: options, lineRange: lineRange,
                        verbose: verbose, lint: lint, reporter: reporter, logger: logger
                    )
                    let output = sourceCode(for: outputTokens)
                    if let outputURL, !useStdout {
                        if !dryrun, (try? String(contentsOf: outputURL)) != output {
                            try write(output, to: outputURL)
                        }
                    } else if !lint {
                        // Write to stdout
                        if printTokens {
                            let tokensToPrint = dryrun ? tokenize(input) : outputTokens
                            try print(OutputTokensData.encodedString(for: tokensToPrint), as: .raw)
                        } else {
                            print(dryrun ? input : output, as: .raw)
                        }
                    } else if let reporterOutput = try reporter.write() {
                        if let reportURL {
                            print("Writing report file to \(reportURL.path)", as: .info)
                            try reporterOutput.write(to: reportURL, options: .atomic)
                        } else {
                            print(String(decoding: reporterOutput, as: UTF8.self), as: .raw)
                        }
                    }
                    let exitCode: ExitCode
                    if lint, output != input {
                        print("Source input did not pass lint check.", as: lenient ? .warning : .error)
                        exitCode = lenient ? .ok : .lintFailure
                    } else if strict, output != input {
                        print("Source input was reformatted.", as: .error)
                        exitCode = .lintFailure
                    } else {
                        print("SwiftFormat completed successfully.", as: .success)
                        exitCode = .ok
                    }
                    status = .finished(exitCode)
                }
            } catch {
                if printWarnings([error]) {
                    status = .finished(.error)
                } else {
                    status = .finished(.ok)
                }
                // Ensure input isn't lost
                print(input, as: .raw)
            }
        }

        if useStdin {
            processFromStdin()
            if case let .finished(exitCode) = status {
                return exitCode
            }
            return .ok
        } else if inputURLs.isEmpty {
            // If no input file, try stdin
            DispatchQueue.global(qos: .userInitiated).async {
                processFromStdin()
            }
            // Wait for input
            while case .idle = status {}
            let start = NSDate()
            while input == nil, start.timeIntervalSinceNow > -0.2 {}
            // If no input received by now, assume none is coming
            if input != nil {
                while start.timeIntervalSinceNow > -30 {
                    if case let .finished(exitCode) = status {
                        return exitCode
                    }
                }
            } else if args["infer-options"] != nil {
                throw FormatError.options("--infer-options requires one or more input files")
            } else {
                printHelp(as: .info)
            }
            return .ok
        }

        printRunningMessage()

        // Format the code
        var outputFlags: OutputFlags = (0, 0, 0, 0)
        let time = formatTime(timeEvent {
            var _errors: [Error]
            (outputFlags, _errors) = processInput(inputURLs,
                                                  andWriteToOutput: outputURL,
                                                  options: options,
                                                  overrides: overrides,
                                                  commandLineOptions: commandLineOptions,
                                                  lineRange: lineRange,
                                                  verbose: verbose,
                                                  maxConcurrentFiles: maxConcurrentFiles,
                                                  dryrun: dryrun,
                                                  lint: lint,
                                                  lenient: lenient,
                                                  cacheLocation: cacheLocation,
                                                  projectIndexMode: projectIndexMode,
                                                  snapshotMode: snapshotMode,
                                                  reporter: reporter,
                                                  logger: logger)
            errors += _errors
        })

        if printWarnings(errors) {
            return .error
        }
        if outputFlags.filesChecked == 0, outputFlags.filesSkipped == 0 {
            let inputPaths = inputURLs.map(\.path).formattedList(lastSeparator: "or")
            print("warning: No eligible files found at \(inputPaths).", as: .warning)
        }
        if let reporterOutput = try reporter.write() {
            if let reportURL {
                print("Writing report file to \(reportURL.path)", as: .info)
                try reporterOutput.write(to: reportURL, options: .atomic)
            } else {
                print(String(decoding: reporterOutput, as: UTF8.self), as: .raw)
            }
        }
        print("SwiftFormat completed in \(time).", as: .success)
        return printResult(dryrun, lint, lenient, strict, outputFlags)
    } catch {
        _ = printWarnings(errors)
        // Fatal error
        var message = "\(error)"
        if ![".", "?", "!"].contains(message.last ?? " ") {
            message += "."
        }
        print("error: \(message)", as: .error)
        return .error
    }
}

func write(_ output: String, to file: URL) throws {
    do {
        let fm = FileManager.default
        let attributes = try? fm.attributesOfItem(atPath: file.path)
        try output.write(to: file, atomically: true, encoding: .utf8)
        if let created = attributes?[.creationDate] {
            try? fm.setAttributes([.creationDate: created], ofItemAtPath: file.path)
        }
    } catch {
        throw FormatError.writing("Failed to write file \(file.path)")
    }
}

func parseFileList(_ source: String, in directory: String) throws -> [URL] {
    try source
        .components(separatedBy: .newlines)
        .map { $0.components(separatedBy: "#")[0].trimmingCharacters(in: .whitespaces) }
        .flatMap { try parsePaths($0, in: directory) }
}

func parseScriptInput(from environment: [String: String]) throws -> [URL] {
    guard let countString = environment["SCRIPT_INPUT_FILE_COUNT"],
          let count = Int(countString)
    else {
        throw FormatError
            .options("--script-input requires a configured SCRIPT_INPUT_FILE_COUNT integer variable")
    }

    return try (0 ..< count).map { index in
        guard let file = environment["SCRIPT_INPUT_FILE_\(index)"] else {
            throw FormatError
                .options("Input file count is \(count), but SCRIPT_INPUT_FILE_\(index) is not present")
        }
        return URL(fileURLWithPath: file)
    }
}

func printResult(_ dryrun: Bool, _ lint: Bool, _ lenient: Bool, _ strict: Bool, _ flags: OutputFlags) -> ExitCode {
    let (written, checked, skipped, failed) = flags
    let ignored = (skipped == 0) ? "" : ", \(skipped) file\(skipped == 1 ? "" : "s") skipped"
    if checked == 0 {
        print("0 files formatted\(ignored).", as: .info)
    } else if lint {
        if failed > 0 {
            print("Source input did not pass lint check.", as: .error)
        }
        print("\(failed)/\(checked) files require formatting\(ignored).", as: .info)
    } else if dryrun {
        print("\(failed)/\(checked) files would have been formatted\(ignored).", as: .info)
    } else {
        print("\(written)/\(checked) files formatted\(ignored).", as: .info)
    }
    return ((!lenient && lint) || strict) && failed > 0 ? .lintFailure : .ok
}

func inferOptions(from inputURLs: [URL], options: FileOptions) -> (Int, FormatOptions, [Error]) {
    var tokens = [Token]()
    var filesParsed = 0
    var options = options
    // Avoid trying to tokenize markdown files
    // TODO: need a more robust solution
    options.supportedFileExtensions.removeAll(where: { $0 == "md" })
    let baseOptions = Options(fileOptions: options)
    let errors = enumerateFiles(
        withInputURLs: inputURLs,
        options: baseOptions,
        logger: Logger(print: print)
    ) { inputURL, _, _ in
        guard let input = try? String(contentsOf: inputURL) else {
            throw FormatError.reading("Failed to read file \(inputURL.path)")
        }
        let _tokens = tokenize(input)
        return {
            filesParsed += 1
            tokens += _tokens
        }
    }
    return (filesParsed, inferFormatOptions(from: tokens), errors)
}

extension Unicode.Scalar {
    static let byteOrderMark: Self = "\u{FEFF}"
}

extension String {
    /// Whether the first Unicode scalar is U+FEFF.
    var hasLeadingByteOrderMark: Bool {
        unicodeScalars.first == .byteOrderMark
    }
}

/// Reads a source file using Foundation's encoding detection.
func readSourceFile(at url: URL) throws -> String {
    #if canImport(Darwin)
        var encoding = String.Encoding.utf8

        // Asking Foundation for the encoding lets it return native UTF-8 directly.
        // Older versions can leave the byte order mark in the decoded string.
        // Fall back to the original reader in that case.
        if let source = try? String(contentsOf: url, usedEncoding: &encoding),
           encoding == .utf8,
           !source.hasLeadingByteOrderMark
        {
            return contiguousUTF8(source)
        }
    #endif
    return try contiguousUTF8(String(contentsOf: url))
}

private func contiguousUTF8(_ source: String) -> String {
    // Convert bridged strings in bulk before hashing or tokenizing them byte by byte.
    // On Darwin, Data round trip is ~7x faster than makeContiguousUTF8() for a bridged Unicode string.
    guard !source.isContiguousUTF8, let data = source.data(using: .utf8) else {
        return source
    }
    return String(decoding: data, as: UTF8.self)
}

func computeHash(_ source: String) -> String {
    var count = 0
    var hash: UInt64 = 5381
    for byte in source.utf8 {
        count += 1
        hash = 127 &* (hash & 0x00FF_FFFF_FFFF_FFFF) &+ UInt64(byte)
    }
    return "\(count)\(hash)"
}

private struct SwiftFormatCache: Codable {
    var cacheVersion = 1
    var swiftFormatVersion = version
    var projectIndexVersion = SourceFileIndex.cacheVersion
    var formatting = [String: [String: String]]()
    var projectIndexDependencies = [String: [String: ProjectIndexDependency]]()
    var isDirty = false

    init(isDirty: Bool = false) {
        self.isDirty = isDirty
    }

    private var configurationsByPath: [String: Set<String>]?

    private enum CodingKeys: String, CodingKey {
        case cacheVersion, swiftFormatVersion, projectIndexVersion, formatting, projectIndexDependencies
    }

    mutating func setFormattingHash(
        _ contentHash: String,
        for path: String,
        configurationHash: String,
        projectIndexDependency: ProjectIndexDependency?
    ) {
        // File header replacements can give each file a different configuration. Index the
        // stored configurations once so updating each file doesn't scan the entire cache.
        if configurationsByPath == nil {
            var configurations = [String: Set<String>]()
            for (hash, files) in formatting {
                for path in files.keys {
                    configurations[path, default: []].insert(hash)
                }
            }
            configurationsByPath = configurations
        }
        for hash in configurationsByPath?[path] ?? [] where hash != configurationHash {
            isDirty = true
            formatting[hash]?[path] = nil
            projectIndexDependencies[hash]?[path] = nil
            if formatting[hash]?.isEmpty == true {
                formatting[hash] = nil
            }
            if projectIndexDependencies[hash]?.isEmpty == true {
                projectIndexDependencies[hash] = nil
            }
        }
        if formatting[configurationHash]?[path] != contentHash ||
            projectIndexDependencies[configurationHash]?[path] != projectIndexDependency
        {
            isDirty = true
        }
        formatting[configurationHash, default: [:]][path] = contentHash
        projectIndexDependencies[configurationHash, default: [:]][path] = projectIndexDependency
        if projectIndexDependencies[configurationHash]?.isEmpty == true {
            projectIndexDependencies[configurationHash] = nil
        }
        configurationsByPath?[path] = [configurationHash]
    }
}

/// File-local summaries are stored separately, so a local rule never decodes the whole project cache.
private final class ProjectIndexCache {
    struct Cache: Codable {
        var projectIndexVersion = SourceFileIndex.cacheVersion
        var formatterVersion: String? = swiftFormatVersion
        var sourceIndexes = [String: SourceFileIndex]()
        var isDirty = false

        private enum CodingKeys: String, CodingKey {
            case projectIndexVersion, formatterVersion, sourceIndexes
        }
    }

    private let lock = NSLock()
    private var values = [URL: Cache]()
    private var legacyValues = [URL: Cache]()

    private func fileURL(for key: String, cacheURL: URL) -> URL {
        projectIndexFilesURL(for: cacheURL).appendingPathComponent(computeHash(key)).appendingPathExtension("json")
    }

    private func loadCache(at url: URL) {
        guard values[url] == nil else { return }
        let cache = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
        values[url] = cache?.projectIndexVersion == SourceFileIndex.cacheVersion && cache?.formatterVersion == swiftFormatVersion ? cache : Cache()
    }

    func legacyIndex(for key: String, cacheURL: URL) -> SourceFileIndex? {
        lock.lock()
        defer { lock.unlock() }
        if legacyValues[cacheURL] == nil {
            let cache = (try? Data(contentsOf: projectIndexCacheURL(for: cacheURL)))
                .flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
            legacyValues[cacheURL] = cache?.projectIndexVersion == SourceFileIndex.cacheVersion ? cache : Cache()
        }
        return legacyValues[cacheURL]?.sourceIndexes[key]
    }

    func index(for key: String, cacheURL: URL) -> SourceFileIndex? {
        lock.lock()
        defer { lock.unlock() }
        let url = fileURL(for: key, cacheURL: cacheURL)
        loadCache(at: url)
        return values[url]?.sourceIndexes[key]
    }

    func setIndex(_ index: SourceFileIndex, for key: String, cacheURL: URL) {
        lock.lock()
        defer { lock.unlock() }
        let url = fileURL(for: key, cacheURL: cacheURL)
        loadCache(at: url)
        if values[url]?.sourceIndexes[key] != index {
            values[url]?.sourceIndexes = [key: index]
            values[url]?.isDirty = true
        }
    }

    func save() throws {
        lock.lock()
        defer { lock.unlock() }
        for (url, cache) in values where cache.isDirty {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(cache).write(to: url, options: .atomic)
            values[url]?.isDirty = false
        }
    }
}

func projectIndexFilesURL(for cacheURL: URL) -> URL {
    cacheURL.appendingPathExtension("index-files")
}

func projectIndexCacheURL(for cacheURL: URL) -> URL {
    cacheURL.appendingPathExtension("index")
}

enum CacheLocation {
    case disabled
    case explicit(URL)
    case projectScoped(URL)

    func url(for root: ProjectRoot) -> URL? {
        switch self {
        case .disabled:
            return nil
        case let .explicit(url):
            return url
        case let .projectScoped(directory):
            return defaultCacheURL(for: root, in: directory)
        }
    }
}

let defaultCacheFileName = "swiftformat.cache"
let projectCacheFilePrefix = "swiftformat-"

func defaultCacheURL(for root: ProjectRoot, in directory: URL) -> URL {
    let name: String
    switch root.kind {
    case .swiftPackage, .xcodeProject, .gitRepository:
        name = "\(projectCacheFilePrefix)\(computeHash(root.url.standardizedFileURL.path)).cache"
    case .directory:
        name = "\(projectCacheFilePrefix)unclassified.cache"
    }
    return directory.appendingPathComponent(name)
}

/// Removes only SwiftFormat's default cache files and their associated directories.
func clearCache(in directory: URL) -> [Error] {
    let manager = FileManager.default
    var errors = [Error]()
    for url in (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
        let cache = ["index", "index-tables", "index-files"].contains(url.pathExtension) ? url.deletingPathExtension() : url
        guard cache.lastPathComponent == defaultCacheFileName ||
            (cache.lastPathComponent.hasPrefix(projectCacheFilePrefix) && cache.pathExtension == "cache") else { continue }
        do { try manager.removeItem(at: url) }
        catch { errors.append(FormatError.writing("Failed to delete cache file at \(url.path)")) }
    }
    return errors
}

func defaultCacheDirectory() -> URL {
    let baseURL: URL = {
        #if os(macOS)
            if let cachePath = NSSearchPathForDirectoriesInDomains(
                .cachesDirectory, .userDomainMask, true
            ).first {
                return URL(fileURLWithPath: cachePath)
            }
        #endif
        if #available(macOS 10.12, *) {
            return FileManager.default.temporaryDirectory
        } else {
            return URL(fileURLWithPath: "/var/tmp/")
        }
    }()
    return baseURL.appendingPathComponent("com.charcoaldesign.swiftformat")
}

func applyRules(_ source: String, tokens: [Token]? = nil, options: Options, lineRange: ClosedRange<Int>?,
                verbose: Bool, lint: Bool, reporter: Reporter?, logger: Logger? = nil,
                context: FormattingContext = .empty) throws -> [Token]
{
    // Parse source
    var tokens = tokens ?? tokenize(source)

    // Get rules
    let rulesByName = FormatRules.byName
    let ruleNames = Array(options.rules ?? defaultRules).sorted()
    let rules = ruleNames.compactMap { rulesByName[$0] }

    if verbose, let path = options.formatOptions?.fileInfo.filePath {
        print("\(lint ? "Linting" : "Formatting") \(path)", as: .info)
    }

    // Apply rules
    let formatOptions = options.formatOptions ?? .default
    var changes = [Formatter.Change]()
    let range = lineRange.map { tokenRange(forLineRange: $0, in: tokens) }
    (tokens, changes) = try applyRules(
        rules, to: tokens, with: formatOptions,
        trackChanges: lint || verbose || reporter != nil,
        range: range,
        logger: logger,
        context: context
    )

    // Display info
    let updatedSource = sourceCode(for: tokens)
    if lint, updatedSource != source {
        reporter?.report(changes)
    }
    if verbose {
        let rulesApplied = changes.reduce(into: Set<String>()) {
            $0.insert($1.rule.name)
        }
        if rulesApplied.isEmpty || updatedSource == source {
            print("-- no changes", as: .success)
        } else {
            let sortedNames = Array(rulesApplied).sorted().formattedList(lastSeparator: "and")
            print("-- rules applied: \(sortedNames)", as: .success)
        }
    }

    // Output
    return tokens
}

/// Calls `body` once for each index in `0 ..< iterations`, concurrently. If `maxConcurrency` is nil,
/// the number of concurrent calls is left to the system (roughly one per core).
func concurrentPerform(iterations: Int, maxConcurrency: Int?, execute body: @escaping (Int) -> Void) {
    guard let maxConcurrency else {
        DispatchQueue.concurrentPerform(iterations: iterations, execute: body)
        return
    }
    // Uses an operation queue rather than gating `concurrentPerform` with a semaphore, as blocking
    // pool threads while waiting for a slot could starve the threads that `applyRules` runs rules on.
    let queue = OperationQueue()
    queue.name = "swiftformat.files"
    queue.qualityOfService = .userInitiated
    queue.maxConcurrentOperationCount = maxConcurrency
    for index in 0 ..< iterations {
        queue.addOperation { body(index) }
    }
    queue.waitUntilAllOperationsAreFinished()
}

func processInput(_ inputURLs: [URL],
                  andWriteToOutput outputURL: URL?,
                  options: Options,
                  overrides: [String: String],
                  commandLineOptions: [String: String] = [:],
                  lineRange: ClosedRange<Int>?,
                  verbose: Bool,
                  maxConcurrentFiles: Int? = nil,
                  dryrun: Bool,
                  lint: Bool,
                  lenient _: Bool,
                  cacheLocation: CacheLocation,
                  projectIndexMode: ProjectIndexMode,
                  snapshotMode: SnapshotMode,
                  reporter: Reporter?,
                  logger: Logger? = nil) -> (OutputFlags, [Error])
{
    // Logging skipped files
    var outputFlags: OutputFlags = (0, 0, 0, 0)
    let skippedHandler: FileEnumerationHandler? = verbose ? { inputURL, _, _ in
        print("Skipping \(inputURL.path)", as: .info)
        print("-- ignored", as: .warning)
        return {}
    } : { _, _, _ in
        { outputFlags.filesSkipped += 1 }
    }
    // Resolve paths, output destinations, directory configuration and file metadata once.
    var inputFiles = [(input: URL, output: URL, options: Options)]()
    let enumerationErrors = enumerateFiles(
        withInputURLs: inputURLs, outputURL: outputURL, options: options,
        concurrent: !verbose, maxConcurrentFiles: maxConcurrentFiles, logger: logger, skipped: skippedHandler
    ) { input, output, options in
        { inputFiles.append((input, output, options)) }
    }
    guard enumerationErrors.isEmpty else { return (outputFlags, enumerationErrors) }

    func processFiles(_ handler: @escaping (Int, URL, URL, Options) throws -> () throws -> Void) -> [Error] {
        let lock = NSLock()
        var completions = [() throws -> Void]()
        func process(_ index: Int) {
            let file = inputFiles[index]
            let completion: () throws -> Void
            do { completion = try handler(index, file.input, file.output, file.options) }
            catch { completion = { throw error } }
            lock.lock()
            completions.append(completion)
            lock.unlock()
        }
        if verbose {
            for index in inputFiles.indices {
                process(index)
            }
        } else {
            concurrentPerform(iterations: inputFiles.count, maxConcurrency: maxConcurrentFiles, execute: process)
        }
        var errors = [Error]()
        for completion in completions {
            do { try completion() }
            catch { errors.append(error) }
        }
        return errors
    }

    // Discover and load snapshots before formatting, so an invalid snapshot can't result in partial changes.
    var snapshotURLByInputURL = [URL: URL]()
    var snapshotStates = [URL: SnapshotState]()
    let snapshotURLs: Set<URL>
    switch snapshotMode {
    case let .explicit(snapshotURL):
        snapshotURLs = [snapshotURL.standardizedFileURL]
    case let .discover(defaultURL):
        var discoveredSnapshotURLs = Set<URL>()
        // Inputs in the same directory encounter the same snapshots, so each directory is only searched once.
        var encounteredURLsByDirectory = [URL: [URL]]()
        for file in inputFiles {
            let inputURL = file.input.standardizedFileURL
            let directory = inputURL.deletingLastPathComponent()
            let encounteredURLs = encounteredURLsByDirectory[directory] ?? encounteredSnapshotURLs(for: inputURL)
            encounteredURLsByDirectory[directory] = encounteredURLs
            discoveredSnapshotURLs.formUnion(encounteredURLs)
            if let snapshotURL = encounteredURLs.first ?? defaultURL?.standardizedFileURL {
                snapshotURLByInputURL[inputURL] = snapshotURL
            }
        }
        snapshotURLs = discoveredSnapshotURLs.union(snapshotURLByInputURL.values)
    }
    if !snapshotURLs.isEmpty, outputURL != nil {
        return ((0, 0, 0, 0), [FormatError.options("--snapshot cannot be combined with --output")])
    }
    if !snapshotURLs.isEmpty, lineRange != nil {
        return ((0, 0, 0, 0), [FormatError.options("--snapshot cannot be combined with --line-range")])
    }
    do {
        for snapshotURL in snapshotURLs.sorted(by: { $0.path < $1.path }) {
            snapshotStates[snapshotURL] = try loadSnapshot(at: snapshotURL, dryrun: dryrun)
            if !snapshotStates[snapshotURL]!.isCreating {
                print("Reading snapshot file at \(snapshotURL.path)", as: .info)
            }
        }
    } catch {
        return ((0, 0, 0, 0), [error])
    }

    // Load the explicit cache, or one default cache for each project represented by the inputs.
    let projectRoots = findProjectRoots(for: inputURLs)
    let cacheURLsByRoot = Dictionary(uniqueKeysWithValues: projectRoots.compactMap { root in
        cacheLocation.url(for: root).map { (root, $0.standardizedFileURL) }
    })
    var caches = [URL: SwiftFormatCache]()
    for cacheURL in Set(cacheURLsByRoot.values) {
        var cache = (try? Data(contentsOf: cacheURL))
            .flatMap { try? JSONDecoder().decode(SwiftFormatCache.self, from: $0) } ?? SwiftFormatCache(isDirty: true)
        if cache.cacheVersion != 1 {
            cache = SwiftFormatCache(isDirty: true)
        }
        if cache.swiftFormatVersion != version {
            cache.isDirty = true
            cache.swiftFormatVersion = version
            cache.formatting.removeAll()
        }
        if cache.projectIndexVersion != SourceFileIndex.cacheVersion {
            cache.isDirty = true
            cache.projectIndexVersion = SourceFileIndex.cacheVersion
            cache.formatting.removeAll()
            cache.projectIndexDependencies.removeAll()
        }
        caches[cacheURL] = cache
    }
    func cacheURL(for root: ProjectRoot) -> URL? {
        cacheURLsByRoot[root]
    }
    func cacheURL(for inputURL: URL) -> URL? {
        let inputPath = inputURL.standardizedFileURL.path
        let root = projectRoots
            .filter { inputPath == $0.url.path || inputPath.hasPrefix($0.url.path + "/") }
            .max { $0.url.path.count < $1.url.path.count }
        return root.flatMap(cacheURL(for:))
    }
    func cacheKey(for inputURL: URL, cacheURL: URL) -> String {
        var path = inputURL.standardizedFileURL.path
        let cacheDirectory = cacheURL.deletingLastPathComponent().absoluteURL
        let commonPrefix = path.commonPrefix(with: cacheDirectory.path)
        path = String(path[commonPrefix.endIndex ..< path.endIndex])
        return path
    }

    // Swift version
    var shownWarnings = Set<String>()
    var showedConfigurationWarnings = false
    func showConfigurationWarnings(_ warnings: [String], options: Options) {
        for warning in warnings where !shownWarnings.contains(warning) {
            shownWarnings.insert(warning)
            print("warning: \(warning)", as: .warning)
        }
        guard !showedConfigurationWarnings else {
            return
        }
        let formatOptions = options.formatOptions ?? .default
        if formatOptions.swiftVersion == .undefined {
            print("warning: No Swift version was specified, so some formatting features were disabled. Specify the version of Swift you are using with the --swift-version option, or by adding a \(swiftVersionFile) file to your project.", as: .warning)
        }
        if formatOptions.useTabs, formatOptions.tabWidth <= 0, !formatOptions.smartTabs {
            print("warning: The --smarttabs option is disabled, but no --tabwidth was specified.", as: .warning)
        }
        showedConfigurationWarnings = true
    }
    // Options with overrides applied, keyed by directory. Files in the same directory share
    // the same options apart from `fileInfo`, so the overrides only need to be merged once per directory.
    var overriddenOptionsCache = [String: Options]()
    let overriddenOptionsQueue = DispatchQueue(label: "swiftformat.overrides")
    func applyOverrides(to options: Options, for inputURL: URL) throws -> Options {
        guard !overrides.isEmpty else {
            return options
        }
        let directory = inputURL.deletingLastPathComponent().path
        var result = try overriddenOptionsQueue.sync { () throws -> Options in
            try overriddenOptionsCache[directory] ?? {
                var overridden = options
                try overridden.addArguments(overrides, in: "", logger: logger) // No need for directory as overrides are formatOptions only
                overriddenOptionsCache[directory] = overridden
                return overridden
            }()
        }
        result.formatOptions?.fileInfo = options.formatOptions?.fileInfo ?? .init()
        return result
    }

    // Preserve the original contents of files being formatted. A project index may be requested
    // after another formatting worker has finished, so it must not read a partially updated project.
    var inputSourceSnapshots = [String: String]()
    var inputSourceHashes = [String: String]()
    var localFunctionReferencePaths = Set<String>()
    if projectIndexMode == .auto {
        let snapshotErrors = processFiles { index, inputURL, _, options in
            guard let input = try? readSourceFile(at: inputURL) else {
                throw FormatError.reading("Failed to read file \(inputURL.path)")
            }
            var options = try applyOverrides(to: options, for: inputURL)
            try options.addFilterArguments(path: inputURL.path, source: input, logger: logger)
            let rules = options.rules ?? defaultRules
            let requiresLocalFunctionReferences = inputURL.pathExtension == "swift" &&
                rules.contains(FormatRule.redundantOverload.name) &&
                (options.formatOptions ?? .default).overloadVisibility == .file
            let path = inputURL.standardizedFileURL.path
            let hash = computeHash(input)
            return {
                inputSourceHashes[path] = hash
                inputFiles[index].options = options
                inputSourceSnapshots[path] = input
                if requiresLocalFunctionReferences {
                    localFunctionReferencePaths.insert(path)
                }
            }
        }
        guard snapshotErrors.isEmpty else {
            return ((0, 0, 0, 0), snapshotErrors)
        }
    }

    let projectIndexCache = ProjectIndexCache()
    let projectIndexSnapshotCache = ProjectIndexSnapshotCache(
        cacheURL: cacheURLsByRoot.values.sorted { $0.path < $1.path }.first,
        roots: projectRoots
    )
    let projectModuleCache = ProjectModuleCache(
        cacheURL: cacheURLsByRoot.values.sorted { $0.path < $1.path }.first,
        roots: projectRoots
    )
    var projectSources: [String: String]?
    var projectSourceHashes: [String: String]?
    var discoveredProjectFiles: [(URL, ProjectRoot)]?
    var moduleIdentifiersByRoot: [ProjectRoot: [String: Set<String>]]?
    let projectIndexProvider: ProjectIndexProvider? = projectIndexMode == .auto ? ProjectIndexProvider { [projectIndexSnapshotCache] features in
        let discoveredFiles: [(URL, ProjectRoot)]
        if let cached = discoveredProjectFiles {
            discoveredFiles = cached
        } else {
            var discoveredFilesByPath = [String: (URL, ProjectRoot)]()
            for root in projectRoots {
                for fileURL in discoverSourceFiles(in: root) {
                    let path = fileURL.path
                    if let existing = discoveredFilesByPath[path],
                       existing.1.url.path.count >= root.url.path.count
                    {
                        continue
                    }
                    discoveredFilesByPath[path] = (fileURL, root)
                }
            }
            discoveredFiles = discoveredFilesByPath.keys.sorted().map { discoveredFilesByPath[$0]! }
            discoveredProjectFiles = discoveredFiles
        }
        // Hash sources once for both snapshot validation and rebuilding. Keep their contents so a
        // lazy table recovery cannot observe a partially formatted project.
        if projectSources == nil {
            let lock = NSLock()
            var sources = [String: String]()
            var hashes = [String: String]()
            DispatchQueue.concurrentPerform(iterations: discoveredFiles.count) { i in
                let url = discoveredFiles[i].0
                guard let source = inputSourceSnapshots[url.path] ?? (try? readSourceFile(at: url)) else { return }
                let hash = inputSourceHashes[url.path] ?? computeHash(source)
                lock.lock()
                sources[url.path] = source
                hashes[url.path] = hash
                lock.unlock()
            }
            projectSources = sources
            projectSourceHashes = hashes
        }
        let sources = projectSources!
        let sourceHashes = projectSourceHashes!
        let configurationHashes = projectIndexConfigurationHashes(for: projectRoots)
        let rootsByPath = Dictionary(uniqueKeysWithValues: discoveredFiles.map { ($0.0.path, $0.1) })
        return projectIndexSnapshotCache.index(sources: sources, hashes: sourceHashes, configuration: configurationHashes, features: features, localReferences: localFunctionReferencePaths, modules: {
            if moduleIdentifiersByRoot == nil {
                let filesByRoot = Dictionary(grouping: discoveredFiles, by: \.1)
                moduleIdentifiersByRoot = filesByRoot.mapValues { moduleIdentifiers(for: $0.map(\.0), in: $0[0].1, cache: projectModuleCache) }
            }
            return moduleIdentifiersByRoot!.values.reduce(into: [:]) { $0.merge($1) { $0.union($1) } }
        }, legacy: { path in
            guard let root = rootsByPath[path],
                  let url = cacheURL(for: root) else { return nil }
            return projectIndexCache.legacyIndex(for: cacheKey(for: URL(fileURLWithPath: path), cacheURL: url), cacheURL: url)
        })
    } : nil

    // Format files
    func fileHandler(
        _ inputURL: URL,
        _ outputURL: URL,
        _ options: Options
    ) throws -> () throws -> Void {
        let inputURL = inputURL.standardizedFileURL
        let snapshotURL: URL?
        switch snapshotMode {
        case let .explicit(url):
            snapshotURL = url.standardizedFileURL
        case .discover:
            snapshotURL = snapshotURLByInputURL[inputURL]
        }
        if inputURL == snapshotURL {
            return { outputFlags.filesSkipped += 1 }
        }
        guard let input = inputSourceSnapshots[inputURL.path] ?? (try? readSourceFile(at: inputURL)) else {
            throw FormatError.reading("Failed to read file \(inputURL.path)")
        }
        let inputSnapshotKey: String?
        if let snapshotURL {
            inputSnapshotKey = snapshotKey(
                for: inputURL,
                relativeTo: snapshotURL.deletingLastPathComponent()
            )
        } else {
            inputSnapshotKey = nil
        }
        var originalHash = inputSourceHashes[inputURL.path]
        func originalSourceHash() -> String {
            if let originalHash {
                return originalHash
            }
            let hash = computeHash(input)
            originalHash = hash
            return hash
        }
        let inputHash = snapshotURL == nil ? nil : originalSourceHash()
        if let snapshotURL,
           let inputSnapshotKey,
           snapshotStates[snapshotURL]?.isCreating == true
        {
            return {
                snapshotStates[snapshotURL]?.snapshot.files[inputSnapshotKey] = inputHash
                outputFlags.filesSkipped += 1
            }
        }
        if let snapshotURL,
           let inputSnapshotKey,
           snapshotStates[snapshotURL]?.snapshot.files[inputSnapshotKey] == inputHash
        {
            if verbose {
                print("Skipping \(inputURL.path)", as: .info)
                print("-- unchanged (snapshot)", as: .success)
            }
            return { outputFlags.filesSkipped += 1 }
        }
        // Override options
        var options = options
        if projectIndexMode != .auto {
            options = try applyOverrides(to: options, for: inputURL)
            try options.addFilterArguments(path: inputURL.path, source: input, logger: logger)
        }
        // Compute warnings before the serial completion handlers.
        let configurationWarnings = warningsForArguments(
            argumentsFor(options, excludingDefaults: true), ignoreUnusedOptions: true
        ) + unusedOptionWarnings(for: commandLineOptions, enabledRules: options.rules ?? defaultRules)
        let formatOptions = options.formatOptions ?? .default
        let range = lineRange.map { "\($0.lowerBound),\($0.upperBound);" } ?? ""
        // Check cache
        let rules = options.rules ?? defaultRules
        let projectIndexAccess = ProjectIndexAccess(provider: projectIndexProvider)
        let requiresLocalFunctionReferences = inputURL.pathExtension == "swift" &&
            rules.contains(FormatRule.redundantOverload.name) &&
            (formatOptions.overloadVisibility == .file || projectIndexProvider == nil)
        let fileCacheURL = cacheURL(for: inputURL)
        let configurationHash: String? = fileCacheURL.map { _ in
            computeHash("\(formatOptions)\(range)\(rules.sorted().joined(separator: ","))")
        }
        let cacheKey = fileCacheURL.map { cacheKey(for: inputURL, cacheURL: $0) }
        do {
            var cacheHash: String?
            var sourceHash: String?
            var cachedProjectIndexDependency: ProjectIndexDependency?
            if let fileCacheURL,
               let cacheKey,
               let configurationHash,
               let cachedHash = caches[fileCacheURL]?.formatting[configurationHash]?[cacheKey]
            {
                sourceHash = originalSourceHash()
                if cachedHash == sourceHash {
                    let dependency = caches[fileCacheURL]?
                        .projectIndexDependencies[configurationHash]?[cacheKey]
                    let currentFingerprint = dependency.flatMap {
                        projectIndexProvider?.index(requiring: $0.features)?.fingerprint(for: $0.features)
                    }
                    if dependency == nil || currentFingerprint == dependency?.fingerprint {
                        cacheHash = cachedHash
                        cachedProjectIndexDependency = dependency
                    }
                }
            }
            let sourceFileIndexAccess = SourceFileIndexAccess {
                guard requiresLocalFunctionReferences else { return nil }
                if let fileCacheURL,
                   let cacheKey,
                   let cached = projectIndexCache.index(for: cacheKey, cacheURL: fileCacheURL),
                   cached.contentHash == originalSourceHash(),
                   cached.includesFunctionReferences
                {
                    return cached
                }
                return makeSourceFileIndex(
                    from: input,
                    moduleIdentifiers: [],
                    includeFunctionReferences: true,
                    includeSymbolReferences: false,
                    contentHash: originalSourceHash()
                )
            }
            let output: String
            if let cacheHash, cacheHash == sourceHash {
                output = input
                if verbose {
                    print("\(lint ? "Linting" : "Formatting") \(inputURL.path)", as: .info)
                    print("-- no changes (cached)", as: .success)
                }
            } else if inputURL.pathExtension == "md" {
                var markdown = input
                let swiftCodeBlocks: [MarkdownCodeBlock]
                do {
                    swiftCodeBlocks = try parseCodeBlocks(fromMarkdown: input, language: "swift")
                } catch {
                    switch (options.formatOptions ?? .default).markdownFiles {
                    case .strict:
                        throw error
                    case .lenient, .ignore:
                        swiftCodeBlocks = []
                    }
                }

                // Iterate backwards through the code blocks to not invalidate existing indices
                for swiftCodeBlock in swiftCodeBlocks.reversed() {
                    // Determine the options to use when formatting this block
                    var options = options
                    if swiftCodeBlock.noFormat {
                        continue
                    } else if let args = swiftCodeBlock.options?.components(separatedBy: " "), !args.isEmpty {
                        let arguments = try preprocessArguments(
                            args,
                            commandLineArguments,
                            unknownOptions: options.formatOptions?.unknownOptions ?? .error,
                            logger: logger
                        )
                        try applyArguments(arguments, lint: lint, to: &options, logger: logger)
                    }

                    // Set fragment mode
                    var formatOptions = options.formatOptions ?? .default
                    if formatOptions.markdownFiles == .ignore {
                        continue
                    }
                    formatOptions.fragment = true
                    options.formatOptions = formatOptions

                    // Update linebreak line numbers to reflect the actual line in the markdown file
                    // rather than only the line within the code block. This makes it easier to
                    // understand printed diagnostics that include line numbers.
                    let inputTokens = tokenize(swiftCodeBlock.text).map { token in
                        if case let .linebreak(string, lineInCodeBlock) = token {
                            return Token.linebreak(string, lineInCodeBlock + swiftCodeBlock.lineStartIndex)
                        } else {
                            return token
                        }
                    }

                    var outputTokens: [Token]?
                    let parsingError = parsingError(for: inputTokens, options: formatOptions,
                                                    allowErrorsInFragments: false)

                    switch formatOptions.markdownFiles {
                    case .lenient, .ignore:
                        // Ignore code blocks that fail to parse
                        if parsingError == nil {
                            outputTokens = try? applyRules(swiftCodeBlock.text, tokens: inputTokens,
                                                           options: options, lineRange: lineRange,
                                                           verbose: verbose, lint: lint, reporter: reporter,
                                                           logger: logger)
                        }
                    case .strict:
                        if let parsingError {
                            throw parsingError
                        }

                        outputTokens = try applyRules(swiftCodeBlock.text, tokens: inputTokens,
                                                      options: options, lineRange: lineRange,
                                                      verbose: verbose, lint: lint, reporter: reporter,
                                                      logger: logger)
                    }

                    if let outputTokens {
                        assert(markdown[swiftCodeBlock.range] == swiftCodeBlock.text)
                        markdown.replaceSubrange(swiftCodeBlock.range, with: sourceCode(for: outputTokens))
                    }
                }

                output = markdown
                if markdown != input {
                    sourceHash = nil
                }
            } else {
                // Regular swift file
                let outputTokens = try applyRules(input, options: options, lineRange: lineRange,
                                                  verbose: verbose, lint: lint, reporter: reporter,
                                                  logger: logger,
                                                  context: FormattingContext(
                                                      currentFileURL: inputURL,
                                                      projectIndexAccess: projectIndexAccess,
                                                      sourceFileIndexAccess: sourceFileIndexAccess
                                                  ))
                output = sourceCode(for: outputTokens)
                if output != input {
                    sourceHash = nil
                }
            }
            var updatedLocalSourceIndex: SourceFileIndex?
            if sourceFileIndexAccess.wasRequested {
                updatedLocalSourceIndex = output == input ? sourceFileIndexAccess.index : makeSourceFileIndex(
                    from: output,
                    moduleIdentifiers: [],
                    includeFunctionReferences: true,
                    includeSymbolReferences: projectIndexAccess.dependency?
                        .features.contains(.symbolReferences) == true
                )
            } else {
                updatedLocalSourceIndex = nil
            }
            if let moduleIdentifiers = projectIndexAccess.lastIndex?.files[inputURL.path]?.moduleIdentifiers,
               !moduleIdentifiers.isEmpty
            {
                updatedLocalSourceIndex?.moduleIdentifiers = moduleIdentifiers
            }
            let cacheValue = configurationHash.map {
                // Only bother computing this if cache is enabled
                ($0, updatedLocalSourceIndex?.contentHash ?? sourceHash ?? (output == input ? originalSourceHash() : computeHash(output)))
            }
            let projectIndexDependency = cachedProjectIndexDependency ?? projectIndexAccess.dependency
            if outputURL.path.components(separatedBy: "/").contains("stdout") {
                if !dryrun {
                    // Write to stdout
                    print(output, as: .raw)
                    return {
                        outputFlags.filesChecked += 1
                        outputFlags.filesFailed += 1
                        outputFlags.filesWritten += 1
                        showConfigurationWarnings(configurationWarnings, options: options)
                    }
                }
            } else if outputURL != inputURL, (try? String(contentsOf: outputURL)) != output {
                if !dryrun {
                    do {
                        try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(),
                                                                withIntermediateDirectories: true,
                                                                attributes: nil)
                    } catch {
                        throw FormatError.writing("Failed to create directory at \(outputURL.path), \(error)")
                    }
                }
            } else if output == input {
                // No changes needed
                return {
                    outputFlags.filesChecked += 1
                    if let fileCacheURL, let cacheKey, let cacheValue {
                        caches[fileCacheURL, default: SwiftFormatCache()].setFormattingHash(
                            cacheValue.1,
                            for: cacheKey,
                            configurationHash: cacheValue.0,
                            projectIndexDependency: projectIndexDependency
                        )
                        if let updatedLocalSourceIndex {
                            projectIndexCache.setIndex(
                                updatedLocalSourceIndex,
                                for: cacheKey,
                                cacheURL: fileCacheURL
                            )
                        }
                    }
                    showConfigurationWarnings(configurationWarnings, options: options)
                }
            }
            if dryrun {
                return {
                    outputFlags.filesChecked += 1
                    outputFlags.filesFailed += 1
                    showConfigurationWarnings(configurationWarnings, options: options)
                }
            } else {
                if verbose {
                    print("Writing \(outputURL.path)", as: .info)
                }
                try write(output, to: outputURL)
                return {
                    outputFlags.filesChecked += 1
                    outputFlags.filesFailed += 1
                    outputFlags.filesWritten += 1
                    if let fileCacheURL, let cacheKey, let cacheValue {
                        caches[fileCacheURL, default: SwiftFormatCache()].setFormattingHash(
                            cacheValue.1,
                            for: cacheKey,
                            configurationHash: cacheValue.0,
                            projectIndexDependency: projectIndexDependency
                        )
                        if outputURL == inputURL, let sourceIndex = updatedLocalSourceIndex {
                            projectIndexCache.setIndex(
                                sourceIndex,
                                for: cacheKey,
                                cacheURL: fileCacheURL
                            )
                        }
                    }
                    showConfigurationWarnings(configurationWarnings, options: options)
                }
            }
        } catch {
            if verbose {
                var message = "\(error)"
                if !".?!".contains(message.last ?? " ") {
                    message += "."
                }
                print("-- error: \(message)", as: .error)
            }
            return {
                outputFlags.filesChecked += 1
                showConfigurationWarnings(configurationWarnings, options: options)
                switch error {
                case let FormatError.parsing(message):
                    if let range = message.range(of: ". Valid options") ?? message.range(of: ". Did you mean") {
                        throw FormatError.parsing("""
                        \(message[..<range.lowerBound]) in \(inputURL.path)\(message[range.lowerBound...])
                        """)
                    }
                    throw FormatError.parsing("\(message) in \(inputURL.path)")
                case let FormatError.writing(message):
                    throw FormatError.writing("\(message) in \(inputURL.path)")
                default:
                    throw error
                }
            }
        }
    }
    var errors = processFiles { _, input, output, options in
        try fileHandler(input, output, options)
    }
    if verbose {
        var errorCount = errors.count
        errors = errors.filter { error in
            guard let error = error as? FormatError else {
                return true
            }
            switch error {
            case .options, .reading:
                return true
            case .parsing, .writing:
                return false
            }
        }
        errorCount -= errors.count
        if errorCount > 0 {
            // Replace individual warnings with a generic message, to avoid repetition
            errors.append(FormatError.writing("\(errorCount) file\(errorCount == 1 ? "" : "s") could not be formatted"))
        }
    }
    // Save formatting hashes and source summaries independently, and only when changed.
    if outputFlags.filesChecked > 0 {
        func saveCache(_ cache: some Encodable, to cacheURL: URL) {
            let cacheDirectory = cacheURL.deletingLastPathComponent()
            do {
                let data = try JSONEncoder().encode(cache)
                try data.write(to: cacheURL, options: .atomic)
            } catch {
                if FileManager.default.fileExists(atPath: cacheDirectory.path) {
                    errors.append(FormatError.writing("Failed to write cache file at \(cacheURL.path)"))
                } else {
                    errors.append(FormatError.reading("Specified cache file directory does not exist: \(cacheDirectory.path)"))
                }
            }
        }
        for (cacheURL, cache) in caches where cache.isDirty {
            saveCache(cache, to: cacheURL)
        }
        do {
            try projectIndexCache.save()
            try projectModuleCache.save()
            if try projectIndexSnapshotCache.save() {
                // The partitioned snapshot now owns the source summaries. Retire the legacy monolith.
                for cacheURL in Set(cacheURLsByRoot.values) {
                    try? FileManager.default.removeItem(at: projectIndexCacheURL(for: cacheURL))
                }
            }
        } catch {
            errors.append(FormatError.writing("Failed to write project index cache tables: \(error)"))
        }
    }
    // Save newly created snapshots
    for snapshotURL in snapshotStates.keys.sorted(by: { $0.path < $1.path }) {
        guard let state = snapshotStates[snapshotURL],
              state.isCreating, errors.isEmpty
        else {
            continue
        }
        let snapshotDirectory = snapshotURL.deletingLastPathComponent()
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if #available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *) {
                encoder.outputFormatting.insert(.withoutEscapingSlashes)
            }
            var data = try encoder.encode(state.snapshot)
            if #unavailable(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0),
               let string = String(data: data, encoding: .utf8)
            {
                data = Data(string.replacingOccurrences(of: "\\/", with: "/").utf8)
            }
            try data.write(to: snapshotURL, options: .atomic)
        } catch {
            if FileManager.default.fileExists(atPath: snapshotDirectory.path) {
                errors.append(FormatError.writing("Failed to write snapshot file at \(snapshotURL.path)"))
            } else {
                errors.append(FormatError.reading(
                    "Specified snapshot file directory does not exist: \(snapshotDirectory.path)"
                ))
            }
        }
    }
    return (outputFlags, errors)
}

private struct Snapshot: Codable {
    static let currentVersion = 1

    var version = currentVersion
    var files = [String: String]()
}

enum ProjectIndexMode: String {
    case auto
    case disabled
}

enum SnapshotMode {
    case explicit(URL)
    case discover(defaultURL: URL?)
}

private struct SnapshotState {
    var snapshot: Snapshot
    let isCreating: Bool
}

private func loadSnapshot(at url: URL, dryrun: Bool) throws -> SnapshotState {
    let url = url.standardizedFileURL
    var isDirectory: ObjCBool = false
    let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
    guard !exists || !isDirectory.boolValue else {
        throw FormatError.reading("Snapshot file at \(url.path) is a directory")
    }
    guard exists else {
        if dryrun {
            throw FormatError.options("--snapshot file cannot be created in --dry-run mode")
        }
        return SnapshotState(snapshot: Snapshot(), isCreating: true)
    }
    do {
        let snapshot = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: url))
        guard snapshot.version == Snapshot.currentVersion else {
            throw FormatError.reading("Unsupported snapshot version in file at \(url.path)")
        }
        return SnapshotState(snapshot: snapshot, isCreating: false)
    } catch let error as FormatError {
        throw error
    } catch {
        throw FormatError.reading("Failed to read or parse snapshot file at \(url.path)")
    }
}

private func encounteredSnapshotURLs(for inputURL: URL) -> [URL] {
    var result = [URL]()
    var directory = inputURL.deletingLastPathComponent().standardizedFileURL
    while true {
        let candidate = directory.appendingPathComponent(".swiftformat-snapshot")
        if FileManager.default.fileExists(atPath: candidate.path) {
            result.append(candidate)
        }
        guard directory.pathComponents.count > 1 else {
            return result
        }
        directory.deleteLastPathComponent()
    }
}

private func defaultSnapshotURL(for inputURLs: [URL]) throws -> URL {
    let inputRoots = inputURLs.map { inputURL -> URL in
        let inputURL = inputURL.standardizedFileURL
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: inputURL.path, isDirectory: &isDirectory),
           isDirectory.boolValue
        {
            return inputURL
        }
        return inputURL.deletingLastPathComponent()
    }
    guard var commonRoot = inputRoots.first else {
        throw FormatError.options("--snapshot requires one or more file inputs")
    }
    for inputRoot in inputRoots.dropFirst() {
        while !inputRoot.pathComponents.starts(with: commonRoot.pathComponents) {
            let parent = commonRoot.deletingLastPathComponent()
            guard parent != commonRoot else {
                throw FormatError.options(
                    "--snapshot requires an explicit path when inputs do not share a project directory"
                )
            }
            commonRoot = parent
        }
    }
    guard commonRoot.pathComponents.count > 1 else {
        throw FormatError.options(
            "--snapshot requires an explicit path when inputs do not share a project directory"
        )
    }
    return commonRoot.appendingPathComponent(".swiftformat-snapshot")
}

private func snapshotKey(for inputURL: URL, relativeTo directoryURL: URL) -> String {
    let inputComponents = inputURL.standardizedFileURL.pathComponents
    let directoryComponents = directoryURL.standardizedFileURL.pathComponents
    guard inputComponents.starts(with: directoryComponents) else {
        return inputURL.standardizedFileURL.path
    }
    return inputComponents.dropFirst(directoryComponents.count).joined(separator: "/")
}

/// The data format used with `--output-tokens`
private struct OutputTokensData: Encodable {
    init(tokens: [Token]) {
        self.tokens = tokens
        version = swiftFormatVersion
    }

    /// The SwiftFormat version that this data originated from
    let version: String
    /// A representation of the output in `Tokens`
    let tokens: [Token]

    /// Creates the `OutputTokensData` and encodes it to a JSON string
    static func encodedString(for tokens: [Token]) throws -> String {
        let outputData = OutputTokensData(tokens: tokens)

        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        let encodedData = try encoder.encode(outputData)
        return String(data: encodedData, encoding: .utf8)!
    }
}

/// A code block from a markdown file
///
/// For example:
///
/// ```{language} {{options like `no-format`, `--disable ruleName` can be put here}}
/// // This content is returned as text,
/// // and its range in the markdown string is returned as range.
/// ```
struct MarkdownCodeBlock {
    let language: String
    let range: Range<String.Index>
    let text: String
    let options: String?
    let noFormat: Bool
    let lineStartIndex: Int
}

/// Parses code blocks of a specific language in the given markdown file.
///
/// Any text following the open delimiter on that initial line is returned in `options`.
///
/// For example:
///
/// ```{language} {{options like `no-format`, `--disable ruleName` can be put here}}
/// // This content is returned as text,
/// // and its range in the markdown string is returned as range.
/// ```
func parseCodeBlocks(fromMarkdown markdown: String, language: String) throws -> [MarkdownCodeBlock] {
    struct PartialCodeBlock {
        let lineStartIndex: Int
        let topLevel: Bool
        let tickCount: Int
        let textAfterTicks: String
    }

    let lines = markdown.lineRanges
    var codeBlocks: [MarkdownCodeBlock] = []
    var codeBlockStack = [PartialCodeBlock]()

    for (lineIndex, lineRange) in lines.enumerated() {
        let lineText = markdown[lineRange].trimmingCharacters(in: .whitespacesAndNewlines)
        let ticks = String(lineText.prefix(while: { $0 == "`" }))
        let tickCount = ticks.count
        guard tickCount >= 3 else { continue }

        let textAfterTicks = String(lineText.dropFirst(tickCount))

        // If this fence has a different number of ticks from the previous fence,
        // or has text like ```language, then it's an open fence.
        let isOpenFence = !textAfterTicks.isEmpty
            || codeBlockStack.last?.tickCount != tickCount

        if isOpenFence {
            codeBlockStack.append(PartialCodeBlock(
                lineStartIndex: lineIndex + 1,
                topLevel: codeBlockStack.isEmpty,
                tickCount: tickCount,
                textAfterTicks: textAfterTicks
            ))
        }

        else if let partialBlock = codeBlockStack.popLast() {
            // Only store and return blocks that are top-level and match the given language
            guard partialBlock.topLevel,
                  partialBlock.textAfterTicks.hasPrefix(language),
                  lineIndex != partialBlock.lineStartIndex
            else { continue }

            var options = String(partialBlock.textAfterTicks.dropFirst(language.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)

            // Check for no-format in the inline options
            var noFormat = options.contains("no-format")
            if noFormat {
                options = options.replacingOccurrences(of: "no-format", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }

            // Check for <!-- no-format --> comment on the line before the opening fence
            let openFenceLineIndex = partialBlock.lineStartIndex - 1
            if !noFormat, openFenceLineIndex > 0 {
                let previousLineRange = lines[openFenceLineIndex - 1]
                let previousLine = markdown[previousLineRange]
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if previousLine == "<!-- no-format -->" {
                    noFormat = true
                }
            }

            let codeEnd = lines[lineIndex - 1].upperBound
            let range = lines[partialBlock.lineStartIndex].lowerBound ..< codeEnd
            let codeText = String(markdown[range])
            assert(markdown[range] == codeText)

            codeBlocks.append(MarkdownCodeBlock(
                language: language,
                range: range,
                text: codeText,
                options: options.isEmpty ? nil : options,
                noFormat: noFormat,
                lineStartIndex: partialBlock.lineStartIndex
            ))
        }
    }

    // Check for unbalanced code blocks
    if !codeBlockStack.isEmpty {
        throw FormatError.parsing("Unbalanced code block delimiters in markdown")
    }

    return codeBlocks
}
