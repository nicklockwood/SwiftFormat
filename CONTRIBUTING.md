# Contributing to SwiftFormat

Are you interested in contributing to SwiftFormat? Fantastic!

Here's what you need to know:

## Code of Conduct

There will be zero tolerance for rudeness or bullying. If you think somebody else's comment or pull request is stupid, keep it to yourself. If you are frustrated because your issue or pull request isn't getting the attention it deserves, feel free to post a comment like "any update on this?", but remember that we are all busy, and other peoples' priorities don't necessarily match yours.

Abusive contributors will be blocked and/or reported, regardless of how valuable their code contributions may be.

## Branches and Versioning

SwiftFormat follows the principles of [Semantic Versioning](http://semver.org/spec/v2.0.0.html) (semver), however since SwiftFormat is still pre-1.0, the rules are a little less strict. In general, 0.0.x releases are for bug fixes and non-breaking changes, and 0.x.0 releases are for breaking changes.

Since SwiftFormat is an application as well as a framework, "breaking changes" refers to the behavior of the formatter as well as the API. The addition of new (enabled-by-default) rules, or changes to the behavior of an existing rule are considered to be breaking, even if they do not affect the framework API.

The SwiftFormat repository has 2 main branches:

* main - the currently shipping version
* develop - the upcoming version

Many projects use main for development, but users often check main for documentation or to download the executable app, so to avoid confusion the source and documentation on main should reflect the latest tagged version of SwiftFormat at all times.

## Your First Pull Request

Making your first pull request can be scary. If you have trouble with any of the contribution rules, **make a pull request anyway**. A PR is the start of a process not the end of it.

All types of PR are welcome, but please do read these guidelines carefully to avoid wasting your time and ours. If you are planning something big, or which might be controversial, it's a great idea to create an issue first to discuss it before writing a lot of code.

Types of PR:

* Documentation fixes - if you've found a typo, or incorrect comment, either in the README or a code comment, feel free to create a PR directly against the **main** branch.

* Minor code fixes - a typo in a method name or a trivial bug fix should be made against the **develop** branch.

* Major code changes - significant refactors or new functionality should usually be raised as an issue first to avoid wasted effort on a PR that's unlikely to land. This is mainly for your own sake, not ours, so if you prefer to make suggestions in code form then that's fine too. As with fixes, PRs should be made against the **develop** branch.

## Code Review

Pull requests are reviewed against the guidelines in [REVIEW.md](REVIEW.md). Please read through them before opening a pull request.

## Copyright and Licensing

Any new source files that you add should include the standard license header used in all the existing files. You may include your own name as the author for files that you created or replaced.

By contributing code to SwiftFormat, you are implicitly agreeing to license it under the terms described in the LICENSE.md file. Please do not submit code that you did not write or are not authorized to redistribute.

Inclusion of 3rd party frameworks is **not** permitted, regardless of the license. Small sections of code copied from somewhere else *may* be acceptable, provided that the terms of the original license are compatible with SwiftFormat's LICENSE.md, and that you include a comment linking back to the source.

## Code Style

SwiftFormat's source code mostly follows the [Ray Wenderlich Style Guide](https://github.com/raywenderlich/swift-style-guide) very closely with the following exception:

- Use the Xcode default of 4 spaces for indentation.

## Documentation

Code should be commented, but not excessively. In general, comments should follow the principle of *why, not what*, but it's acceptable to use "obvious" comments as headings to break up large blocks of code. Public methods and classes should be commented using the `///` headerdoc style.

When making user-facing changes, please update the README.md file if applicable. There is no need to update CHANGELOG.md or bump the version number.

The repository uses a pinned SwiftFormat release for formatting and linting. Run `./format.sh` to format or `./format.sh --lint` to check formatting. The first run downloads the binary from GitHub Releases into `.build/formatter`; subsequent runs use the cached copy. This requires `curl` and `unzip` and supports macOS and Linux.

Release preparation automatically updates `FORMAT_VERSION` in `format.sh` to the most recent release in `CHANGELOG.md` other than the version being prepared. This keeps formatting pinned to an already published version while preparing the next release.

## Tests

All significant code changes should be accompanied by a test.  

Tests are run automatically on all pull requests, branches and tags. These are the same tests that run in Xcode at development time.

There is a separate Performance Tests scheme that you should run manually if your code changes are likely to affect performance.

Test cases for individual rules can be ran via the command line using the `./Scripts/test_rule.sh` script. For example:

```sh
$ ./Scripts/test_rule.sh blankLinesAtStartOfScope
$ ./Scripts/test_rule.sh indent
$ ./Scripts/test_rule.sh wrap
```

## Tips

* Use existing helpers in `ParsingHelpers.swift` or `FormattingHelpers.swift` where possible. There are existing parsing helpers for many parts of the Swift grammar, like: 
  * Types (`parseType(at:)`) 
  * Declarations (`parseDeclarations()`)
  * Expressions (`parseExpressionRange(startingAt:)`)
  * Properties (`parsePropertyDeclaration(atIntroducerIndex:)`)
  * Functions (`parseFunctionDeclaration(keywordIndex:)`)
  
* Define helpers in extensions on `Formatter` at the bottom of the Rule file. These should be `internal` to improve discoverability. Helpers used by multiple rules should be moved to `ParsingHelpers`.
  * Before writing new parsing helpers, consider checking if any existing rule has parsing helpers that could be reused.

## Project Index

SwiftFormat's [project index](README.md#project-indexing) gives rules information about declarations in the rest of the project, like the members declared on a type or the signature of a function. This is especially useful for detecting cases where a rule should not be applied because it would cause a build error. For example, `preferFinalClasses` uses the index to find classes that are subclassed in another file, since adding `final` to those classes would cause a build error.

However, the project index is fundamentally limited in scope. Handling every case would require reimplementing the Swift compiler, with full knowledge of the Apple SDKs. If the index finds a declaration, then it exists. If the index doesn't find a declaration, it may still exist, for example in an SDK or an external dependency.

This means rules should not use the project index to prove that something _doesn't_ exist, or refuse to make a change until the index proves that something _does_ exist. For example, rules like `isEmpty` and `preferFirstWhere` should not require the index to prove that `isEmpty` or `first(where:)` is available on the type. The index can't prove this in the vast majority of cases, so the rule would rarely apply. Instead, those rules should be disabled by default, and consumers who have enabled them can use `// swiftformat:disable:next` directives for uncommon edge cases.

When using the project index in a rule:

* Use `projectIndexOrCurrentFile()`, which falls back to an index of the current file when the project index isn't available. This lets the rule use a single code path for both cases.
* If the index doesn't have the information you need, extend the index instead of collecting that information separately within the rule.
* Store general information from the declaration, and derive specific values from it as needed. For example, store a declaration's access control level instead of an `isPrivate` flag.
* Consider whether the case is common enough to justify the added complexity. It's ok for the index to miss rare cases. `// swiftformat:disable:next` directives are an acceptable solution for uncommon edge cases, especially for rules that are disabled by default.

## Prerelease builds

If you contribute a new rule or option, it would be published in the following major version release. To start using the new rule or option right away in your own project, you could use a prerelease build of the `develop` branch. More information is available [here](https://github.com/nicklockwood/SwiftFormat#prerelease-builds).

## Naming Rules

Rule names use lower camel case and describe either a fixed transformation or a configurable formatting concern.

* Use `redundant<Construct>` only for rules whose edits exclusively remove a semantically unnecessary construct.
* Use `prefer<PreferredForm>` for rules that consistently replace one valid idiom with a preferred alternative. Add `Over<Alternative>` only when needed for clarity.
  * Only use the `prefer` prefix when the inverse transformation is unlikely to be supported in the future. If both directions are plausible, use a neutral name even if the initial implementation only supports one direction. For example, use `ifExpressions` rather than `preferIfExpressions` to leave room for converting if expressions to ternary expressions later.
* Use `no<Construct>` only for categorical prohibitions.
* Use an imperative verb such as `sort`, `wrap`, `hoist`, `organize`, or `simplify` for a single-direction mechanical transformation.
* If options can select opposing outputs, use a neutral subject or style dimension instead. Do not encode the default option value in the rule name.
* Options may narrow a directional rule’s applicability, but must not reverse the meaning of its name. If a reverse mode is added later, rename the rule and retain the old name as a deprecated alias.

## Renaming a Rule

* Rename the rule file, `FormatRule` property, tests, and all references to use the new name.
* Retain the old rule in a separate, correspondingly named file with `renamedTo` set to the replacement, and have both rules call the same `Formatter` helper. This makes command-line options, configuration, and inline enable/disable directives using the old name apply to the replacement. Preserve the original default-enabled status on the new rule.
* Add tests confirming the old name is deprecated, resolves to the replacement, and both names produce the same output.
* Run the rule tests and full test suite until they pass. Tests regenerate `RuleRegistry.generated.swift` and `Rules.md`; do not edit these files manually.
* Use `deprecationMessage` without `renamedTo` when the old rule does not map directly to a single replacement, such as when its behavior was split across several rules or requires a particular option value.

## Renaming a Rule Option

* Add a copy of the option in `OptionDescriptor.swift` under the `// MARK: - RENAMED` section
* Add `.renamed(to: "newPropertyName")` to the renamed copy of the option
* Rename the `propertyName` of the original option property to the new name

## Review Checklist for New Rule Names

Before accepting a new rule name, reviewers should ask:

1. Does the name remain accurate for every supported option value?
2. Does an option merely narrow applicability, or does it change the direction of the transformation?
3. If the name begins with `redundant`, does every edit remove the named construct?
4. If the name begins with `prefer`, does every edit move toward the named form?
5. If the name begins with `prefer`, is the inverse transformation unlikely to be supported in the future?
6. If the name begins with `no`, is the named construct categorically prohibited within the rule’s scope?
7. If the name uses an imperative verb, does the rule always perform that operation rather than its inverse?
8. Is the name independent of the current default option value?
9. Does the name avoid unnecessary abbreviations and match Swift terminology where possible?

## Credits

Any SwiftFormat contributor who has implemented major functionality (new rules or capabilities) or has a track record of several high quality minor improvements can be included in the Credits section on https://swiftformat.info / in the `README.md`.

Methodology for automatically updating Credits content in `README.md`:
 - Any contributor with at least 5 non-trivial pull requests can be added automatically.
 - Contributors with other major contributions can be added manually.
 - The list will be sorted by count of merged pull requests.

## Release Process

This is relevant only to maintainers:

Run `./Scripts/prepare_release.sh VERSION_NUMBER`. This script:

* Updates version number in SwiftFormat.swift + 3 targets
* Creates a placeholder entry in CHANGELOG.md
* Run tests and ensure they pass
* Pins the formatter to the previous release in CHANGELOG.md and formats the codebase
* Builds the command-line tool from source

Then complete the following steps manually:

* Fill out the CHANGELOG.md entry
* Tag commit and push to main
* Publish a new release
  * All binaries are built and uploaded to the release automatically
