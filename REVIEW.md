# Code Review Guidelines

Review every change against the guardrails below, in addition to the conventions in [CLAUDE.md](CLAUDE.md) and [CONTRIBUTING.md](CONTRIBUTING.md).

## Rules

- Prefer small, targeted rules over large rules that combine several behaviors. If an existing rule already performs the same type of transformation, extend it instead of adding a new one.
- Only add an option when there are multiple reasonable preferences to support. If one behavior is clearly correct, make it the default without an option.
- Rules must never produce code that silently changes runtime behavior. When the syntax is ambiguous, prefer leaving the code as-is. 
- Rules should rarely produce code that fails to compile. However, this can be acceptable in rare cases that are unfeasible to fix in a generalized way. `// swiftformat:disable:next` is an acceptable solution for rare cases.
- Subjective preferences should be configurable instead of hardcoded.
- Every combination of option values should be meaningful. Model independent choices as separate options instead of combining them in one list or enum.
- Prefer enum options over boolean options, so more values can be added later.
- Rule and option names should be easy to understand without seeing an example, and use official Swift terminology. Rule names should leave room for related behaviors to be added later.
- New rule names must follow the Naming Rules in [CONTRIBUTING.md](CONTRIBUTING.md#naming-rules). For example, `redundant` rules must only remove code, and `prefer` rules must not have a plausible inverse.
- Existing rule names, option names, and option values must continue to work after being renamed, with tests that the old and new spellings behave the same. Keep renamed rules as deprecated rules using `renamedTo`, and renamed options as copies marked `.renamed(to:)` in `OptionDescriptor.swift`.
- Enable new rules by default if they are safe and broadly useful. Mark subjective or riskier rules as `disabledByDefault`.
- Rules that remove code should preserve code comments as much as possible.
- Support every case where a rule's transformation is safe. Don't skip valid cases to work around a parsing bug; fix the bug instead.
- Rules that depend on newer language features or SDK APIs must check `formatter.options.swiftVersion`.

## Backwards Compatibility

- Breaking changes are not allowed for released rules and options. Rules and options can be deprecated, but should continue to be supported.
- Breaking changes include removing or renaming a rule, option, or option value so that a SwiftFormat command would be rejected. Changing the behavior of a rule is not a breaking change. SwiftFormat makes no specific backwards compatibility guarantees about the behavior of a rule, only the options available over the CLI.
- A rule or option is unreleased until it is merged to `main`. It is always ok to make breaking changes to unreleased rules and options.

## Project Index

- Use the project index to find declarations that make a change unsafe, and skip the change when one is found.
- Don't attempt to use the project index to prove that something _doesn't_ exist.
- Don't require the project index to prove that something exists before applying a rule like `isEmpty` or `preferFirstWhere`. Cases that the index can't detect can be handled using the rule config or `// swiftformat:disable:next`. Rules like this should be disabled by default.
- Use `projectIndexOrCurrentFile()` instead of separate code paths for the project index and the current file.
- Keep the project index as the single source of truth for declaration information. Extend it instead of collecting the same information separately in a rule or parsing helper, or storing it twice in the index.
- Store general declaration information in the index (e.g. `accessControlLevel` instead of `isPrivate`) and derive specific values as needed.
- Don't add lists of SDK types or functions to make up for declarations missing from the index.
- Flag complex additions to the index that only support a narrow case. Missing a rare case is acceptable.

## Tests

- Every change must include a corresponding unit test. A rule implementation must have tests for all relevant edge cases.
- Changes to the CLI behavior outside of individual rules must have an integration test in `CommandLineTests`. Use the `withTmpFiles` helper to set up files.
- Rule tests must use the `testFormatting` helper, and should be formatted consistently with `let input`, `let output`, `let options` (if needed) and then `testFormatting`. Omit `output` if the input is unchanged.
- Each test case must have a single `testFormatting` call. Split separate scenarios into separate test cases.
- Rule tests must not disable unrelated rules, unless necessary to avoid a conflict. Instead, make the `input` and `output` match the requirements of other rules when possible.
- Tests for a rule that skips certain cases should also cover similar code that the rule does change. For example, if `self.` must be kept inside an `if let` body, also test that it is removed after the `if` statement.
- Changes to shared parsing helpers must have dedicated tests in `ParsingHelpersTests`, not just indirect coverage from rule tests.
- Test inputs should be valid Swift, and as short as possible while still failing without the code change.

## Implementation

- Reuse existing helpers like `parseDeclarations`, `parseType`, `parseExpressionRange`, `parseFunctionCallArguments`, and `parseClosureArguments` instead of writing custom parsing code. Rules with similar logic should share the same underlying helper.
- Fix bugs at their source. If a shared helper returns the wrong result, fix the helper instead of working around it in an individual rule.
- Extend an existing helper instead of adding a new, nearly identical one for a niche case.
- Flag code that is more complicated than the problem requires, and suggest a specific simpler approach. A rare edge case may not be worth handling if it makes a complex rule like `indent` harder to maintain.
- Avoid heuristics that would cause many false positives in common code to fix a rare case.
- Avoid hardcoded lists of SDK symbols, types, or attributes, which don't scale. Prefer a general heuristic or an existing shared list.
- Don't use sentinel values like `-1` or a placeholder file path. Use an optional, or a design that doesn't need the value.
- Keep a single source of truth. Don't track or cache state that can be derived from the formatter's tokens, the parsed declarations, or the project index.
- Non-obvious checks and special cases must have a comment explaining what they look for and why they are needed.
- Remove checks that have no effect, unused parameters, and conditions that are already guaranteed by the surrounding code. If all tests pass without a check, remove it or add a test that needs it.
- Don't manually track nested scopes. `index(of:after:)` and similar helpers already skip over inner scopes.
- Avoid repeated full-file work, like calling `parseDeclarations()` more than once or doing expensive work for every token.
- New source files must include the standard license header, with a human author's name. Don't add third-party frameworks, and link to the source of any copied code.

## Documentation

- Rule help text and `examples` must match the current behavior. Keep examples minimal, usually one short diff for each distinct behavior or option value.
- Options should include an example in the rule `examples` text if it is not straightforward to infer how the option will work just by reading the option description.
- Option help text must list the supported values and the default value.
- User-facing changes must update `README.md` if applicable. Don't update `CHANGELOG.md` or the version number, except when preparing a release.
