> [!NOTE]
> Rule documentation is also available at [swiftformat.info/rules](http://swiftformat.info/rules).

# Default Rules (enabled by default)

* [andOperator](#andOperator)
* [anyObjectProtocol](#anyObjectProtocol)
* [applicationMain](#applicationMain)
* [assertionFailures](#assertionFailures)
* [availabilityConditions](#availabilityConditions)
* [blankLineAfterImports](#blankLineAfterImports)
* [blankLinesAroundMark](#blankLinesAroundMark)
* [blankLinesAtEndOfScope](#blankLinesAtEndOfScope)
* [blankLinesAtStartOfScope](#blankLinesAtStartOfScope)
* [blankLinesBetweenChainedFunctions](#blankLinesBetweenChainedFunctions)
* [blankLinesBetweenImports](#blankLinesBetweenImports)
* [blankLinesBetweenScopes](#blankLinesBetweenScopes)
* [braces](#braces)
* [conditionalAssignment](#conditionalAssignment)
* [consecutiveBlankLines](#consecutiveBlankLines)
* [consecutiveSpaces](#consecutiveSpaces)
* [consistentSwitchCaseSpacing](#consistentSwitchCaseSpacing)
* [contentBuilder](#contentBuilder)
* [docComments](#docComments)
* [docCommentsBeforeModifiers](#docCommentsBeforeModifiers)
* [duplicateImports](#duplicateImports)
* [elseOnSameLine](#elseOnSameLine)
* [emptyBraces](#emptyBraces)
* [enumNamespaces](#enumNamespaces)
* [environmentEntry](#environmentEntry)
* [explicitSelfCapture](#explicitSelfCapture)
* [extensionAccessControl](#extensionAccessControl)
* [extensionAttributes](#extensionAttributes)
* [fileHeader](#fileHeader)
* [fileMacro](#fileMacro)
* [genericExtensions](#genericExtensions)
* [guardCase](#guardCase)
* [headerFileName](#headerFileName)
* [hoistAwait](#hoistAwait)
* [hoistPatternLet](#hoistPatternLet)
* [hoistTry](#hoistTry)
* [ifCase](#ifCase)
* [implicitMemberExpressions](#implicitMemberExpressions)
* [indent](#indent)
* [initCoderUnavailable](#initCoderUnavailable)
* [leadingDelimiters](#leadingDelimiters)
* [linebreakAtEndOfFile](#linebreakAtEndOfFile)
* [linebreaks](#linebreaks)
* [modifierOrder](#modifierOrder)
* [modifiersOnSameLine](#modifiersOnSameLine)
* [nestedIf](#nestedIf)
* [noForceTryInTests](#noForceTryInTests)
* [noForceUnwrapInTests](#noForceUnwrapInTests)
* [numberFormatting](#numberFormatting)
* [opaqueGenericParameters](#opaqueGenericParameters)
* [preferForLoop](#preferForLoop)
* [preferKeyPath](#preferKeyPath)
* [redundantAsync](#redundantAsync)
* [redundantBackticks](#redundantBackticks)
* [redundantBlankLines](#redundantBlankLines)
* [redundantBreak](#redundantBreak)
* [redundantClosure](#redundantClosure)
* [redundantCompactMap](#redundantCompactMap)
* [redundantEmptyView](#redundantEmptyView)
* [redundantEnumerated](#redundantEnumerated)
* [redundantEquatable](#redundantEquatable)
* [redundantExtensionACL](#redundantExtensionACL)
* [redundantFileprivate](#redundantFileprivate)
* [redundantGet](#redundantGet)
* [redundantInit](#redundantInit)
* [redundantInternal](#redundantInternal)
* [redundantLet](#redundantLet)
* [redundantLetError](#redundantLetError)
* [redundantMemberwiseInit](#redundantMemberwiseInit)
* [redundantNilInit](#redundantNilInit)
* [redundantObjc](#redundantObjc)
* [redundantOptionalBinding](#redundantOptionalBinding)
* [redundantOverload](#redundantOverload)
* [redundantParens](#redundantParens)
* [redundantPattern](#redundantPattern)
* [redundantPublic](#redundantPublic)
* [redundantRawValues](#redundantRawValues)
* [redundantReturn](#redundantReturn)
* [redundantSelf](#redundantSelf)
* [redundantStaticSelf](#redundantStaticSelf)
* [redundantSwiftTestingSuite](#redundantSwiftTestingSuite)
* [redundantSwiftUIGroup](#redundantSwiftUIGroup)
* [redundantSwiftVersionCheck](#redundantSwiftVersionCheck)
* [redundantThrows](#redundantThrows)
* [redundantTypedThrows](#redundantTypedThrows)
* [redundantVariable](#redundantVariable)
* [redundantVoidReturnType](#redundantVoidReturnType)
* [repeatedGuard](#repeatedGuard)
* [semicolons](#semicolons)
* [simplifyGenericConstraints](#simplifyGenericConstraints)
* [sortDeclarations](#sortDeclarations)
* [sortImports](#sortImports)
* [sortTypealiases](#sortTypealiases)
* [spaceAroundBraces](#spaceAroundBraces)
* [spaceAroundBrackets](#spaceAroundBrackets)
* [spaceAroundComments](#spaceAroundComments)
* [spaceAroundGenerics](#spaceAroundGenerics)
* [spaceAroundOperators](#spaceAroundOperators)
* [spaceAroundParens](#spaceAroundParens)
* [spaceInsideBraces](#spaceInsideBraces)
* [spaceInsideBrackets](#spaceInsideBrackets)
* [spaceInsideComments](#spaceInsideComments)
* [spaceInsideGenerics](#spaceInsideGenerics)
* [spaceInsideParens](#spaceInsideParens)
* [strongOutlets](#strongOutlets)
* [strongifiedSelf](#strongifiedSelf)
* [swiftTestingTestCaseNames](#swiftTestingTestCaseNames)
* [todos](#todos)
* [trailingClosures](#trailingClosures)
* [trailingCommas](#trailingCommas)
* [trailingSpace](#trailingSpace)
* [typeSugar](#typeSugar)
* [unusedArguments](#unusedArguments)
* [void](#void)
* [wrap](#wrap)
* [wrapArguments](#wrapArguments)
* [wrapAttributes](#wrapAttributes)
* [wrapMultilineBodies](#wrapMultilineBodies)
* [wrapMultilineStatementBraces](#wrapMultilineStatementBraces)
* [wrapSingleLineComments](#wrapSingleLineComments)
* [yodaConditions](#yodaConditions)

# Opt-in Rules (disabled by default)

* [acronyms](#acronyms)
* [alignAssignments](#alignAssignments)
* [backgroundOverlayContent](#backgroundOverlayContent)
* [blankLineAfterSwitchCase](#blankLineAfterSwitchCase)
* [blankLinesAfterGuardStatements](#blankLinesAfterGuardStatements)
* [blankLinesAroundMultilineStatements](#blankLinesAroundMultilineStatements)
* [blankLinesBeforeComments](#blankLinesBeforeComments)
* [blockComments](#blockComments)
* [commonTypos](#commonTypos)
* [emptyExtensions](#emptyExtensions)
* [forWhere](#forWhere)
* [ifExpressions](#ifExpressions)
* [isEmpty](#isEmpty)
* [markTypes](#markTypes)
* [noExplicitOwnership](#noExplicitOwnership)
* [noGuardInTests](#noGuardInTests)
* [onChangeParameters](#onChangeParameters)
* [organizeDeclarations](#organizeDeclarations)
* [preferContains](#preferContains)
* [preferCountWhere](#preferCountWhere)
* [preferExplicitFalse](#preferExplicitFalse)
* [preferFinalClasses](#preferFinalClasses)
* [preferFirstWhere](#preferFirstWhere)
* [preferFlatMap](#preferFlatMap)
* [preferIfElseExpressions](#preferIfElseExpressions)
* [preferLazyMap](#preferLazyMap)
* [preferMinOverSorted](#preferMinOverSorted)
* [preferNonfailableStringConversions](#preferNonfailableStringConversions)
* [preferStructSwiftTestingSuites](#preferStructSwiftTestingSuites)
* [preferSwiftStringAPI](#preferSwiftStringAPI)
* [preferSwiftTesting](#preferSwiftTesting)
* [privateSwiftUIDynamicProperties](#privateSwiftUIDynamicProperties)
* [propertyTypes](#propertyTypes)
* [redundantExtendedLifetime](#redundantExtendedLifetime)
* [redundantSendable](#redundantSendable)
* [redundantSwiftUIViewMainActor](#redundantSwiftUIViewMainActor)
* [reflowComments](#reflowComments)
* [residualPrint](#residualPrint)
* [singlePropertyPerLine](#singlePropertyPerLine)
* [sortSwitchCases](#sortSwitchCases)
* [testSuiteAccessControl](#testSuiteAccessControl)
* [unusedDeclarations](#unusedDeclarations)
* [unwrap](#unwrap)
* [urlMacro](#urlMacro)
* [validateTestCases](#validateTestCases)
* [wrapCaseBodies](#wrapCaseBodies)
* [wrapClosureBodies](#wrapClosureBodies)
* [wrapDoBodies](#wrapDoBodies)
* [wrapEnumCases](#wrapEnumCases)
* [wrapFunctionBodies](#wrapFunctionBodies)
* [wrapGuardStatementBodies](#wrapGuardStatementBodies)
* [wrapIfExpressionBodies](#wrapIfExpressionBodies)
* [wrapIfStatementBodies](#wrapIfStatementBodies)
* [wrapLoopBodies](#wrapLoopBodies)
* [wrapMultilineConditionalAssignment](#wrapMultilineConditionalAssignment)
* [wrapMultilineFunctionChains](#wrapMultilineFunctionChains)
* [wrapPropertyBodies](#wrapPropertyBodies)
* [wrapSingleLineStrings](#wrapSingleLineStrings)
* [wrapSwitchCases](#wrapSwitchCases)

# Deprecated Rules (do not use)

* [privateStateVariables](#privateStateVariables)
* [redundantProperty](#redundantProperty)
* [redundantType](#redundantType)
* [redundantViewBuilder](#redundantViewBuilder)
* [sortedImports](#sortedImports)
* [sortedSwitchCases](#sortedSwitchCases)
* [specifiers](#specifiers)
* [throwingTests](#throwingTests)
* [unusedPrivateDeclarations](#unusedPrivateDeclarations)
* [wrapConditionalBodies](#wrapConditionalBodies)

----------

## acronyms

Capitalize acronyms when the first character is capitalized.

Option | Description
--- | ---
`--acronyms` | Acronyms to auto-capitalize. Defaults to "ID,URL,UUID"
`--preserve-acronyms` | List of symbols to be ignored by the acronyms rule
`--acronym-visibility` | Capitalize acronyms at or below this visibility threshold: "public", "package", "internal" (default) or "file"

<details>
<summary>Examples</summary>

```diff
- let destinationUrl: URL
+ let destinationURL: URL
```

```diff
- let screenIds: [String]
+ let screenIDs: [String]
```

```diff
- let entityUuid: UUID
+ let entityUUID: UUID
```

</details>
<br/>

## alignAssignments

Align the `=` of neighboring property declarations, enum case raw values, and assignment statements.

Option | Description
--- | ---
`--align-assignments` | Assignments to align with each other: "consecutive" (default) or "scope"

<details>
<summary>Examples</summary>

Assignments in the same scope are aligned until a blank line:

```diff
  struct DeathStar {
-     let capacity = 25_000
+     let capacity            = 25_000
      let commander: Person
-     var isIndestructible = false
+     var isIndestructible    = false
      var hasOnlyOneWeakPoint = true

      var shieldStrength = 1.0
-     var crew = [Person]()
+     var crew           = [Person]()
  }
```

With `--align-assignments scope`, all assignments in the same scope are aligned,
even when separated by blank lines:

```diff
  struct DeathStar {
-     let capacity = 25_000
+     let capacity         = 25_000
      let commander: Person

      var isIndestructible = false
  }
```

Assignments are not aligned if doing so would exceed the `--max-width`.

</details>
<br/>

## andOperator

Prefer comma over `&&` in `if`, `guard` or `while` conditions.

<details>
<summary>Examples</summary>

```diff
- if isValid && isEnabled {
+ if isValid, isEnabled {
```

```diff
- guard user.isLoggedIn && user.hasPermission else {
+ guard user.isLoggedIn, user.hasPermission else {
```

</details>
<br/>

## anyObjectProtocol

Prefer `AnyObject` over `class` in protocol definitions.

<details>
<summary>Examples</summary>

```diff
- protocol Foo: class {}
+ protocol Foo: AnyObject {}
```

</details>
<br/>

## applicationMain

Replace obsolete `@UIApplicationMain` and `@NSApplicationMain` attributes
with `@main`.

<details>
<summary>Examples</summary>

```diff
- @UIApplicationMain
+ @main
  class AppDelegate: UIResponder, UIApplicationDelegate {}
```

</details>
<br/>

## assertionFailures

Changes all instances of `assert(false, ...)` to `assertionFailure(...)`
and `precondition(false, ...)` to `preconditionFailure(...)`.

<details>
<summary>Examples</summary>

```diff
- assert(false, "message")
+ assertionFailure("message")
```

```diff
- precondition(false, "message")
+ preconditionFailure("message")
```

</details>
<br/>

## availabilityConditions

Omit redundant zero minor versions in platform availability checks and attributes.

<details>
<summary>Examples</summary>

```diff
- if #available(iOS 26.0, macOS 26.1, *) {
+ if #available(iOS 26, macOS 26.1, *) {
```

```diff
- @available(iOS, introduced: 18.0, deprecated: 26.0.1)
+ @available(iOS, introduced: 18, deprecated: 26.0.1)
```

</details>
<br/>

## backgroundOverlayContent

Prefer the SwiftUI `background(alignment:content:)` and `overlay(alignment:content:)`
modifiers over the deprecated `background(_:alignment:)` and `overlay(_:alignment:)` modifiers.
Requires `--swift-version 5.5` or later. These modifiers are available from iOS 15,
macOS 12, tvOS 15 and watchOS 8, so only enable this rule for those deployment targets.

<details>
<summary>Examples</summary>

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

</details>
<br/>

## blankLineAfterImports

Insert blank line after import statements.

<details>
<summary>Examples</summary>

```diff
  import A
  import B
+
  class Foo {
    // foo
  }
```

</details>
<br/>

## blankLineAfterSwitchCase

Insert a blank line after switch cases (excluding the last case,
which is followed by a closing brace), or remove them with
`--blank-line-after-switch-case never`.

Option | Description
--- | ---
`--blank-line-after-switch-case` | Insert line After switch cases: "always", "multiline-only" (default) or "never"

<details>
<summary>Examples</summary>

`--blank-line-after-switch-case multiline-only` (default)

```diff
  switch action {
  case .engageWarpDrive:
      navigationComputer.destination = targetedDestination
      warpDrive.activate()
+
  case .handleIncomingEnergyBlast:
      energyShields.engage()
  }
```

`--blank-line-after-switch-case always`

```diff
  switch action {
  case .engageWarpDrive:
      warpDrive.activate()
+
  case .handleIncomingEnergyBlast:
      energyShields.engage()
  }
```

`--blank-line-after-switch-case never`

```diff
  switch action {
  case .engageWarpDrive:
      navigationComputer.destination = targetedDestination
      warpDrive.activate()
-
  case .handleIncomingEnergyBlast:
      energyShields.engage()
  }
```

</details>
<br/>

## blankLinesAfterGuardStatements

Remove blank lines between consecutive guard statements, and insert a blank after the last guard statement.

Option | Description
--- | ---
`--line-between-guards` | Insert line between guards: "true" or "false" (default)

<details>
<summary>Examples</summary>

`--line-between-guards false` (default)

```diff
  guard let foo else { return }
-
  guard let bar else { return }
+
  print(foo, bar)
```

`--line-between-guards true`

```diff
  guard let foo else { return }
+
  guard let bar else { return }
+
  print(foo, bar)
```

</details>
<br/>

## blankLinesAroundMark

Insert blank line before and after `MARK:` comments.

Option | Description
--- | ---
`--line-after-marks` | Insert blank line after "MARK:": "true" (default) or "false"

<details>
<summary>Examples</summary>

```diff
  func foo() {
    // foo
  }
+
  // MARK: bar
+
  func bar() {
    // bar
  }
```

</details>
<br/>

## blankLinesAroundMultilineStatements

Insert blank lines before and after multiline statements.

<details>
<summary>Examples</summary>

```diff
  func prepareOrders() {
      let orders = loadOrders(
          from: warehouse,
          limit: 100
      )
+
      guard !orders.isEmpty else {
          return
      }
+
      for order in orders {
          order.prepare()
      }
  }
```

</details>
<br/>

## blankLinesAtEndOfScope

Remove or insert trailing blank line at the end of a scope.

Option | Description
--- | ---
`--type-blank-lines` | Blank lines in type declarations: "remove" (default), "insert", "preserve", "consistent", "start-only" or "end-only"
`--scope-blank-lines` | Blank lines in function bodies, closures, and statement blocks: "remove" (default) or "preserve"

<details>
<summary>Examples</summary>

```diff
  func foo() {
    // foo
-
  }

  func foo() {
    // foo
  }
```

With `--type-blank-lines insert`:

```diff
  struct Foo {
      let bar: Bar
+
  }
```

With `--type-blank-lines end-only`:

```diff
  struct Foo {
      let bar: Bar
+
  }
```

With `--type-blank-lines consistent`:

```diff
  // Blank line at start → blank line added at end
  struct Foo {

      let bar: Bar
+
  }

  // No blank line at start → blank line removed at end
  struct Bar {
      let foo: Foo
-
  }
```

</details>
<br/>

## blankLinesAtStartOfScope

Remove leading blank line at the start of a scope.

Option | Description
--- | ---
`--type-blank-lines` | Blank lines in type declarations: "remove" (default), "insert", "preserve", "consistent", "start-only" or "end-only"
`--scope-blank-lines` | Blank lines in function bodies, closures, and statement blocks: "remove" (default) or "preserve"

<details>
<summary>Examples</summary>

```diff
  func foo() {
-
    // foo
  }

  func foo() {
    // foo
  }
```

With `--type-blank-lines insert`:

```diff
  struct Foo {
+
      let bar: Bar
  }
```

With `--type-blank-lines consistent`:

```diff
  // Blank line at start → blank line added at end
  struct Foo {

      let bar: Bar
+
  }

  // No blank line at start → blank line removed at end
  struct Bar {
      let foo: Foo
-
  }
```

With `--type-blank-lines start-only`:

```diff
  struct Foo {
+
      let bar: Bar
  }
```

With `--type-blank-lines start-only` and `--scope-blank-lines preserve`:

```diff
  struct Foo {
+
      func bar() {

          baz()
      }
  }
```

</details>
<br/>

## blankLinesBeforeComments

Insert blank lines before comments that appear before statements or declarations.

<details>
<summary>Examples</summary>

```diff
  let destination = solarSystem.planets[0]
+
  // Refuel before departing for the next planet.
  spacecraft.refuel()
  spacecraft.launch(toward: destination)
```

```diff
  struct SolarSystem {
      /// The inner terrestrial planets
      let innerPlanets = [mercury, venus, earth, mars]
+
      /// The outer gas giants
      let outerPlanets = [jupiter, saturn, uranus, neptune]
+
      /// Minor dwarf planets in the asteroid belt and kuiper belt
      let dwarfPlanets = [ceres, pluto, eris]
  }
```

</details>
<br/>

## blankLinesBetweenChainedFunctions

Remove blank lines between chained functions but keep the linebreaks.

<details>
<summary>Examples</summary>

```diff
  [0, 1, 2]
      .map { $0 * 2 }
-
      .map { $0 * 3 }
```

</details>
<br/>

## blankLinesBetweenImports

Remove blank lines between import statements.

<details>
<summary>Examples</summary>

```diff
  import A
-
  import B
  import C
-
  @testable import D
  import E
```

</details>
<br/>

## blankLinesBetweenScopes

Insert blank line before class, struct, enum, extension, protocol or function
declarations.

<details>
<summary>Examples</summary>

```diff
  func foo() {
    // foo
  }
+
  func bar() {
    // bar
  }
```

</details>
<br/>

## blockComments

Convert block comments to consecutive single line comments.

<details>
<summary>Examples</summary>

```diff
- /*
-  * foo
-  * bar
-  */

+ // foo
+ // bar
```

```diff
- /**
-  * foo
-  * bar
-  */

+ /// foo
+ /// bar
```

</details>
<br/>

## braces

Wrap braces in accordance with selected style (K&R or Allman).

Option | Description
--- | ---
`--allman` | Use Allman indentation style: "true" or "false" (default)

<details>
<summary>Examples</summary>

```diff
- if x
- {
    // foo
  }
+ if x {
    // foo
  }
```

```diff
- else
- {
    // bar
  }
+ else {
    // bar
  }
```

`--allman true`

```diff
- if x {
+ if x
+ {
      // foo
  }
```

</details>
<br/>

## commonTypos

Correct common spelling mistakes in comments and identifiers.

Option | Description
--- | ---
`--typo-visibility` | Correct typos at or below this visibility threshold: "public", "package", "internal" or "file" (default)
`--typos` | Comma-delimited list of typo=correction mappings
`--ignore-typos` | Comma-delimited list of typos to ignore
`--prefer-us-spelling` | Prefer US spellings: "true" or "false" (default)
`--preserve-iff` | Preserve 'iff' ('if and only if') instead of correcting to 'if': "true" (default) or "false"

<details>
<summary>Examples</summary>

```diff
- // Retreive the cached value if it exists
- private func retreiveCachedValue() -> Value? { ... }
+ // Retrieve the cached value if it exists
+ private func retrieveCachedValue() -> Value? { ... }
```

With `--prefer-us-spelling true`:

```diff
- // Initialise the favourite colour
- private let favouriteColour = "blue"
+ // Initialize the favorite color
+ private let favoriteColor = "blue"
```

US spelling corrections respect `--typo-visibility` and `--ignore-typos`.
Explicit `--typos` mappings take precedence over US spelling preferences.

By default, `iff` is preserved as shorthand for "if and only if".
Use `--preserve-iff false` to correct it to `if` instead.
Explicit `--typos` mappings and `--ignore-typos` take precedence over this preference.

</details>
<br/>

## conditionalAssignment

Assign properties using if / switch expressions.

Option | Description
--- | ---
`--conditional-assignment` | Use if/switch expressions for conditional assignment: "after-property" (default) or "always"

<details>
<summary>Examples</summary>

```diff
- let foo: String
- if condition {
-     foo = "foo"
- } else {
-     foo = "bar"
- }

+ let foo = if condition {
+     "foo"
+ } else {
+     "bar"
+ }
```

```diff
- let foo: String
- switch condition {
- case true:
-     foo = "foo"
- case false:
-     foo = "bar"
- }

+ let foo = switch condition {
+ case true:
+     "foo"
+ case false:
+     "bar"
+ }
```

```diff
  // With --condassignment always (disabled by default)
- switch condition {
+ foo.bar = switch condition {
  case true:
-     foo.bar = "baaz"
+     "baaz"
  case false:
-     foo.bar = "quux"
+     "quux"
  }
```

</details>
<br/>

## consecutiveBlankLines

Replace consecutive blank lines with a single blank line.

<details>
<summary>Examples</summary>

```diff
  func foo() {
    let x = "bar"
-

    print(x)
  }
```

</details>
<br/>

## consecutiveSpaces

Replace consecutive spaces with a single space.

<details>
<summary>Examples</summary>

```diff
- let     foo = 5
+ let foo = 5
```

</details>
<br/>

## consistentSwitchCaseSpacing

Ensures consistent spacing among all of the cases in a switch statement.

Option | Description
--- | ---
`--blank-line-after-switch-case` | Insert line After switch cases: "always", "multiline-only" (default) or "never"

<details>
<summary>Examples</summary>

```diff
  switch action {
  case .engageWarpDrive:
      warpDrive.activate()

  case .enableArtificialGravity:
      artificialGravityEngine.enable()
+
  case .handleIncomingEnergyBlast:
      energyShields.engage()
  }
```

```diff
  switch self {
  case .mercury:
      "Mercury"
-
  case .venus:
      "Venus"
  case .earth:
      "Earth"
  }
```

</details>
<br/>

## contentBuilder

Use implicit or explicit SwiftUI result builder attributes like `@ContentBuilder`.

Option | Description
--- | ---
`--content-builder` | SwiftUI result builder attributes: "implicit" (default) or "explicit"
`--prefer-content-builder` | Replace legacy builders like @ViewBuilder with @ContentBuilder: "true" or "false" (default)

<details>
<summary>Examples</summary>

With `--content-builder implicit` (default), removes result builder
attributes that Swift applies implicitly, or that aren't needed:

```diff
  struct MyView: View {
-   @ContentBuilder
    var body: some View {
      helper
    }

-   @ContentBuilder
    var helper: some View {
      VStack {
        Text("baaz")
        Text("quux")
      }
    }

    // Not redundant - multiple top-level views
    @ContentBuilder
    var helper2: some View {
      Text("foo")
      Text("bar")
    }
  }
```

With `--content-builder explicit`, instead adds an explicit result builder
attribute to declarations that return SwiftUI content:

```diff
  struct MyView: View {
+   @ContentBuilder
    var body: some View {
      content
    }

+   @ContentBuilder
    var content: some View {
      if showDetail {
        Text("foo")
      }
    }

    // Not applied: an explicit `return` disables the result builder transform
    var footer: some View {
      return Text("bar")
    }
  }
```

With `--prefer-content-builder true`, replaces legacy result builders with the
equivalent `@ContentBuilder`, which requires Swift 6.4 or later. This can be
combined with either `--content-builder` mode:

```diff
  struct MyView: View {
-   @ViewBuilder
+   @ContentBuilder
    var content: some View {
      Text("foo")
      Text("bar")
    }

-   @ToolbarContentBuilder
+   @ContentBuilder
    var toolbarItems: some ToolbarContent {
      ToolbarItem { Button("Save") {} }
      ToolbarItem { Button("Cancel") {} }
    }
  }
```

</details>
<br/>

## docComments

Use doc comments for API declarations, otherwise use regular comments.

Option | Description
--- | ---
`--doc-comments` | Doc comment placement: "preserve", "before-declarations" (default), "before-non-local-declarations" or "before-declarations-and-local-functions"
`--excluded-declaration-types` | Declarations whose comments are left as-is, e.g. `case,var`

<details>
<summary>Examples</summary>

```diff
- // A placeholder type used to demonstrate syntax rules
+ /// A placeholder type used to demonstrate syntax rules
  class Foo {
-     // This function doesn't really do anything
+     /// This function doesn't really do anything
      func bar() {
-         /// TODO: implement Foo.bar() algorithm
+         // TODO: implement Foo.bar() algorithm
      }
  }
```

</details>
<br/>

## docCommentsBeforeModifiers

Place doc comments before any declaration modifiers or attributes.

<details>
<summary>Examples</summary>

```diff
+ /// Doc comment on this function declaration
  @MainActor
- /// Doc comment on this function declaration
  func foo() {}
```

</details>
<br/>

## duplicateImports

Remove duplicate import statements.

<details>
<summary>Examples</summary>

```diff
  import Foo
  import Bar
- import Foo
```

```diff
  import B
  #if os(iOS)
    import A
-   import B
  #endif
```

</details>
<br/>

## elseOnSameLine

Place `else`, `catch` or `while` keyword in accordance with current style (same or
next line).

Option | Description
--- | ---
`--else-position` | Placement of else/catch: "same-line" (default) or "next-line"
`--guard-else` | Placement of else in guard statements: "same-line", "next-line" or "auto" (default)

<details>
<summary>Examples</summary>

```diff
  if x {
    // foo
- }
- else {
    // bar
  }

  if x {
    // foo
+ } else {
    // bar
  }
```

```diff
  do {
    // try foo
- }
- catch {
    // bar
  }

  do {
    // try foo
+ } catch {
    // bar
  }
```

```diff
  repeat {
    // foo
- }
- while {
    // bar
  }

  repeat {
    // foo
+ } while {
    // bar
  }
```

</details>
<br/>

## emptyBraces

Remove whitespace inside empty braces.

Option | Description
--- | ---
`--empty-braces` | Empty brace spacing: "spaced", "no-space" (default) or "linebreak"

<details>
<summary>Examples</summary>

```diff
- func foo() {
-
- }

+ func foo() {}
```

</details>
<br/>

## emptyExtensions

Remove empty, non-protocol-conforming extensions.

<details>
<summary>Examples</summary>

```diff
- extension String {}
-
  extension String: Equatable {}
```

</details>
<br/>

## enumNamespaces

Convert types used for hosting only static members into enums (an empty enum is
the canonical way to create a namespace in Swift as it can't be instantiated).

Option | Description
--- | ---
`--enum-namespaces` | Change types used as namespaces to enums: "always" (default) or "structs-only"

<details>
<summary>Examples</summary>

```diff
- class FeatureConstants {
+ enum FeatureConstants {
      static let foo = "foo"
      static let bar = "bar"
  }
```

</details>
<br/>

## environmentEntry

Updates SwiftUI `EnvironmentValues` definitions to use the @Entry macro.

<details>
<summary>Examples</summary>

```diff
- struct ScreenNameEnvironmentKey: EnvironmentKey {
-   static var defaultValue: Identifier? {
-      .init("undefined") 
-     }
-   }

   extension EnvironmentValues {
-    var screenName: Identifier? {
-      get { self[ScreenNameEnvironmentKey.self] }
-      set { self[ScreenNameEnvironmentKey.self] = newValue }
-    }
+    @Entry var screenName: Identifier? = .init("undefined")
   }
```

</details>
<br/>

## explicitSelfCapture

Add `[self]` to closures that explicitly reference `self`.

Option | Description
--- | ---
`--explicit-self-capture` | Add `[self]` for any explicit reference or only for multiple references: "always" or "multiple-only" (default)

<details>
<summary>Examples</summary>

```diff
- run { self.refresh(self.value) }
+ run { [self] in self.refresh(self.value) }
```

By default, the closure body must contain at least two explicit references to `self`.
Use `--explicit-self-capture always` to add a capture for a single reference as well.
The rule preserves existing captures and skips contexts
where capturing a value would change how mutable `self` is accessed.

On Swift 5.3 and later, the `redundantSelf` rule can remove `self.` from the body after capture.

</details>
<br/>

## extensionAccessControl

Configure the placement of an extension's access control keyword.

Option | Description
--- | ---
`--extension-acl` | Access control keyword placement: "on-extension" (default) or "on-declarations"

<details>
<summary>Examples</summary>

`--extension-acl on-extension` (default)

```diff
- extension Foo {
-     public func bar() {}
-     public func baz() {}
  }

+ public extension Foo {
+     func bar() {}
+     func baz() {}
  }
```

`--extension-acl on-declarations`

```diff
- public extension Foo {
-     func bar() {}
-     func baz() {}
-     internal func quux() {}
  }

+ extension Foo {
+     public func bar() {}
+     public func baz() {}
+     func quux() {}
  }
```

</details>
<br/>

## extensionAttributes

Hoist common member attributes onto the extension.

Option | Description
--- | ---
`--type-attributes` | Placement for type @attributes: "prev-line", "same-line" or "preserve" (default)

<details>
<summary>Examples</summary>

```diff
- extension Foo {
-     @MainActor func bar() {}
-     @MainActor func baz() {}
- }

+ @MainActor
+ extension Foo {
+     func bar() {}
+     func baz() {}
+ }
```

</details>
<br/>

## fileHeader

Use specified source file header template for all files.

Option | Description
--- | ---
`--header` | Header comments: "strip", "ignore" (default), or the text you wish use
`--date-format` | File header date format: "system" (default), "iso", "dmy", "mdy" or custom
`--timezone` | File header date timezone: "system" (default) or a valid identifier/abbreviation

<details>
<summary>Examples</summary>

You can use the following tokens in the text:

Token | Description
--- | ---
`{file}` | File name
`{year}` | Current year
`{created}` | File creation date
`{created.year}` | File creation year
`{author}` | Name and email of the user who first committed the file
`{author.name}` | Name of the user who first committed the file
`{author.email}` | Email of the user who first committed the file

**Example**:

`--header \n {file}\n\n Copyright © {created.year} {author.name}.\n`

```diff
- // SomeFile.swift

+ //
+ //  SomeFile.swift
+ //  Copyright © 2023 Tim Apple.
+ //
```

You can use the following built-in formats for `--date-format`:

Token | Description
--- | ---
system | Use the local system locale
iso | ISO 8601 (yyyy-MM-dd)
dmy | Date/Month/Year (dd/MM/yyyy)
mdy | Month/Day/Year (MM/dd/yyyy)

Custom formats are defined using
[Unicode symbols](https://www.unicode.org/reports/tr35/tr35-31/tr35-dates.html#Date_Field_Symbol_Table).

`--date-format iso`

```diff
- // Created {created}
+ // Created 2023-08-10
```

`--date-format dmy`

```diff
- // Created {created}
+ // Created 10/08/2023
```

`--date-format mdy`

```diff
- // Created {created}
+ // Created 08/10/2023
```

`--date-format 'yyyy.MM.dd.HH.mm'`

```diff
- // Created {created}
+ // Created 2023.08.10.11.00
```

Setting a time zone enforces consistent date formatting across environments
around the world. By default the local system locale is used and for convenience
`gmt` and `utc` can be used. The time zone can be further customized by
setting it to a abbreviation/time zone identifier supported by the Swift
standard library.

`--date-format 'yyyy-MM-dd HH:mm ZZZZ' --timezone utc`

```diff
- // Created {created}
+ // Created 2023-08-10 11:00 GMT
```

`--date-format 'yyyy-MM-dd HH:mm ZZZZ' --timezone Pacific/Fiji`

```diff
- // Created 2023-08-10 11:00 GMT
+ // Created 2023-08-10 23:00 GMT+12:00
```

</details>
<br/>

## fileMacro

Prefer either #file or #fileID, which have the same behavior in Swift 6 and later.

Option | Description
--- | ---
`--file-macro` | File macro to prefer: "#file" (default) or "#fileID"

<details>
<summary>Examples</summary>

```diff
  // --filemacro #file
- func foo(file: StaticString = #fileID) { ... }
+ func foo(file: StaticString = #file) { ... }

  // --filemacro #fileID
- func foo(file: StaticString = #file) { ... }
+ func foo(file: StaticString = #fileID) { ... }
```

</details>
<br/>

## forWhere

Prefer a `where` clause or nested `if` statement when filtering a `for` loop.

Option | Description
--- | ---
`--for-where` | Use a where clause instead of a nested if to filter for loops: "always" (default) or "never"

<details>
<summary>Examples</summary>

`--for-where always` (default)

```diff
- for child in visibleChildren {
-     if !child.buildPreview(progress) {
+ for child in visibleChildren where !child.buildPreview(progress) {
          return false
-     }
  }
```

`--for-where never`

```diff
- for child in visibleChildren where !child.buildPreview(progress) {
+ for child in visibleChildren {
+     if !child.buildPreview(progress) {
          return false
+     }
  }
```

</details>
<br/>

## genericExtensions

Use angle brackets (`extension Array<Foo>`) for generic type extensions
instead of type constraints (`extension Array where Element == Foo`).

Option | Description
--- | ---
`--generic-types` | Semicolon-delimited list of generic types and type parameters. For example: "LinkedList<Element>;StateStore<State, Action>"

<details>
<summary>Examples</summary>

```diff
- extension Array where Element == Foo {}
- extension Optional where Wrapped == Foo {}
- extension Dictionary where Key == Foo, Value == Bar {}
- extension Collection where Element == Foo {}
+ extension Array<Foo> {}
+ extension Optional<Foo> {}
+ extension Dictionary<Key, Value> {}
+ extension Collection<Foo> {}

  // With `typeSugar` also enabled:
+ extension [Foo] {}
+ extension Foo? {}
+ extension [Key: Value] {}

  // Also supports user-defined types!
- extension LinkedList where Element == Foo {}
- extension Reducer where
-     State == FooState,
-     Action == FooAction,
-     Environment == FooEnvironment {}
+ extension LinkedList<Foo> {}
+ extension Reducer<FooState, FooAction, FooEnvironment> {}
```

</details>
<br/>

## guardCase

Convert guard case statements followed by a return to switch statements.

<details>
<summary>Examples</summary>

```diff
  func isLoading(_ state: State) -> Bool {
-     guard case .loading = state else { return false }
-     return true
+     switch state {
+     case .loading:
+         return true
+     default:
+         return false
+     }
  }
```

</details>
<br/>

## headerFileName

Ensure file name in header comment matches the actual file name.

<details>
<summary>Examples</summary>

For a file named `Bar.swift`:

```diff
- //  Foo.swift
+ //  Bar.swift
  //  SwiftFormat
  //
  //  Created by Nick Lockwood on 5/3/23.

  struct Bar {}
```

</details>
<br/>

## hoistAwait

Move inline `await` keyword(s) to start of expression.

Option | Description
--- | ---
`--async-capturing` | List of functions with async @autoclosure arguments (detected automatically when declared in the same file, or in other project files when project indexing is available)

<details>
<summary>Examples</summary>

```diff
- greet(await forename, await surname)
+ await greet(forename, surname)
```

```diff
- let foo = String(try await getFoo())
+ let foo = await String(try getFoo())
```

</details>
<br/>

## hoistPatternLet

Reposition `let` or `var` bindings within pattern.

Option | Description
--- | ---
`--pattern-let` | Placement of let/var in patterns: "hoist" (default) or "inline"

<details>
<summary>Examples</summary>

```diff
- (let foo, let bar) = baz()
+ let (foo, bar) = baz()
```

```diff
- if case .foo(let bar, let baz) = quux {
    // inner foo
  }

+ if case let .foo(bar, baz) = quux {
    // inner foo
  }
```

</details>
<br/>

## hoistTry

Move inline `try` keyword(s) to start of expression.

Option | Description
--- | ---
`--throw-capturing` | List of functions with throwing @autoclosure arguments (detected automatically when declared in the same file, or in other project files when project indexing is available)

<details>
<summary>Examples</summary>

```diff
- foo(try bar(), try baz())
+ try foo(bar(), baz())
```

```diff
- let foo = String(try await getFoo())
+ let foo = try String(await getFoo())
```

</details>
<br/>

## ifCase

Convert if case statements to switch statements or expressions.

Option | Description
--- | ---
`--exhaustive-only` | Convert only exhaustive if case statements: "true" (default) or "false"

<details>
<summary>Examples</summary>

`--exhaustive-only true`:

```diff
- if case let .success(value) = result {
+ switch result {
+ case let .success(value):
      handle(value)
- } else {
+ default:
      handle(fallback)
  }
```

`--exhaustive-only false`:

```diff
- if case let .success(value) = result {
+ switch result {
+ case let .success(value):
      handle(value)
+ default:
+     break
  }
```

</details>
<br/>

## ifExpressions

Prefer if expressions over ternary operators where the result type is known, and over `Optional.map` with a `??` default value.

Option | Description
--- | ---
`--single-line-ternary` | Single-line ternary handling: "convert" (default) or "preserve"

<details>
<summary>Examples</summary>

```diff
  func foo(_ condition: Bool) -> String {
-     condition ? "foo" : "bar"
+     if condition {
+         "foo"
+     } else {
+         "bar"
+     }
  }
```

```diff
- let width: Double = isExpanded ? 20 : 10
+ let width: Double = if isExpanded { 20 } else { 10 }
```

```diff
  func label(for count: Int?) -> String {
-     count.map { "\($0) items" } ?? "No items"
+     if let count { "\(count) items" } else { "No items" }
  }
```

```diff
- let width: Double = size.map { $0.width * scale } ?? 0
+ let width: Double = if let size { size.width * scale } else { 0 }
```

</details>
<br/>

## implicitMemberExpressions

Control explicit type qualifiers on static members and constructors.

Option | Description
--- | ---
`--init-types` | Explicit constructor type names: "always", "auto" (default) or "inferred"
`--init-type-min-length` | Minimum type name length for shortening to .init (default is 5)

<details>
<summary>Examples</summary>

Shortens static members such as `Bar.member` to `.member` whenever the expected
type can be resolved, including assignments and function arguments. The type can
come from the current file or the project index.

```diff
  // Static members are shortened with any --init-types setting
  var value: Bar
- value = Bar.member
+ value = .member

  // --init-types auto
  func makeView() -> CustomView {
-     CustomView()
+     .init()
  }

  // auto leaves separate assignments unchanged
  var view: CustomView
  view = CustomView()

  // --init-types inferred also shortens separate assignments
  var view: CustomView
- view = CustomView()
+ view = .init()

  // --init-types always
  func makeView() -> CustomView {
-     .init()
+     CustomView()
  }
```

The `--init-types` option controls constructor calls only:

- `auto` (default): use `.init()` when the type is written in the enclosing
  declaration, such as a function's return type or a variable's type annotation.
- `inferred`: shorten assignments and function arguments when their expected
  type can be found elsewhere in the file or project.
- `always`: always write the constructor type name explicitly, expanding `.init()`
  to `CustomView()` when the type can be determined.

Expressions are left unchanged if the expected type is unknown or ambiguous.

Constructor shortening is only applied to type names of >= 5 characters by default.
Change this with `--init-type-min-length`, or set it to `0` to allow any length.
This limit does not apply to static members.

</details>
<br/>

## indent

Indent code in accordance with the scope level.

Option | Description
--- | ---
`--indent` | Number of spaces to indent, or "tab" to use tabs
`--tab-width` | The width of a tab character. Defaults to "unspecified"
`--smart-tabs` | Align code independently of tab-width: "enabled" (default) or "disabled"
`--indent-case` | Indent cases inside a switch statement: "true" or "false" (default)
`--ifdef` | #if statement indenting: "indent" (default), "no-indent", "preserve" or "outdent"
`--xcode-indentation` | Match Xcode indenting: "enabled" or "disabled" (default)
`--indent-strings` | Indent multiline strings: "true" or "false" (default)
`--indent-blank-lines` | Indent blank lines: "true" or "false" (default)

<details>
<summary>Examples</summary>

```diff
  if x {
-     // foo
  } else {
-     // bar
-       }

  if x {
+   // foo
  } else {
+   // bar
+ }
```

```diff
  let array = [
    foo,
-     bar,
-       baz
-   ]

  let array = [
    foo,
+   bar,
+   baz
+ ]
```

```diff
  switch foo {
-   case bar: break
-   case baz: break
  }

  switch foo {
+ case bar: break
+ case baz: break
  }
```

**Member chains**

By default, a member chain on a new line is aligned with the previous line
when that line's code consists only of closing parentheses, brackets or braces.
If there is other code on that line, such as an inline trailing closure,
the member chain is indented one level:

```swift
let a = Foo(
    x: 1
)
.load(2)

let b = [
    1,
    2,
]
.map { $0 }

let c = Foo(
    x: 1
) { $0 }
    .load(2)
```

Wrapping the trailing closure puts its closing brace on a separate line,
so the member chain is aligned with that brace:

```swift
let d = Foo(
    x: 1
) {
    $0
}
.load(2)
```

With `--xcode-indentation enabled`, the member chain after the standalone `]`
in the array example is indented one level. Chains after a standalone `)`
or `}` remain aligned with that line, as shown above.

</details>
<br/>

## initCoderUnavailable

Add `@available(*, unavailable)` attribute to required `init(coder:)` when
it hasn't been implemented.

Option | Description
--- | ---
`--init-coder-nil` | Replace fatalError with nil in unavailable init?(coder:): "true" or "false" (default)

<details>
<summary>Examples</summary>

```diff
+ @available(*, unavailable)
  required init?(coder aDecoder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
```

</details>
<br/>

## isEmpty

Prefer `isEmpty` over comparing `count` against zero.

<details>
<summary>Examples</summary>

```diff
- if foo.count == 0 {
+ if foo.isEmpty {
```

```diff
- if foo.count > 0 {
+ if !foo.isEmpty {
```

```diff
- if foo?.count == 0 {
+ if foo?.isEmpty == true {
```

***NOTE:*** In rare cases, the `isEmpty` rule may insert an `isEmpty` call for
a type that doesn't implement that property, breaking the program.

</details>
<br/>

## leadingDelimiters

Move leading delimiters to the end of the previous line.

<details>
<summary>Examples</summary>

```diff
- guard let foo = maybeFoo // first
-     , let bar = maybeBar else { ... }

+ guard let foo = maybeFoo, // first
+      let bar = maybeBar else { ... }
```

</details>
<br/>

## linebreakAtEndOfFile

Add empty blank line at end of file.

<details>
<summary>Examples</summary>

```diff
  struct Foo {↩
      let bar: Bar↩
- }
+ }↩
+
```

</details>
<br/>

## linebreaks

Use specified linebreak character for all linebreaks (CR, LF or CRLF).

Option | Description
--- | ---
`--linebreaks` | Linebreak character to use: "cr", "crlf" or "lf" (default)

<details>
<summary>Examples</summary>

```diff
- let foo = "bar"\r\n
+ let foo = "bar"\n
  let baz = "qux"
```

</details>
<br/>

## markTypes

Add a MARK comment before top-level types and extensions.

Option | Description
--- | ---
`--mark-types` | Mark types: "always" (default), "never" or "if-not-empty"
`--type-mark` | Template for type mark comments. Defaults to "MARK: - %t"
`--mark-extensions` | Mark extensions: "always" (default), "never" or "if-not-empty"
`--extension-mark` | Mark for standalone extensions. Defaults to "MARK: - %t + %c"
`--grouped-extension` | Mark for extension grouped with extended type. ("MARK: %c")

<details>
<summary>Examples</summary>

```diff
+ // MARK: - FooViewController
+
  final class FooViewController: UIViewController { }

+ // MARK: UICollectionViewDelegate
+
  extension FooViewController: UICollectionViewDelegate { }

+ // MARK: - String + FooProtocol
+
  extension String: FooProtocol { }
```

</details>
<br/>

## modifierOrder

Use consistent ordering for member modifiers.

Option | Description
--- | ---
`--modifier-order` | Comma-delimited list of modifiers in preferred order

<details>
<summary>Examples</summary>

```diff
- lazy public weak private(set) var foo: UIView?
+ public private(set) lazy weak var foo: UIView?
```

```diff
- final public override func foo()
+ override public final func foo()
```

```diff
- convenience private init()
+ private convenience init()
```

**NOTE:** If the `--modifier-order` option isn't set, the default order will be:
`override`, `private`, `fileprivate`, `internal`, `package`, `public`, `open`, `private(set)`, `fileprivate(set)`, `internal(set)`, `package(set)`, `public(set)`, `open(set)`, `final`, `dynamic`, `optional`, `required`, `indirect`, `isolated`, `nonisolated`, `nonisolated(unsafe)`, `lazy`, `weak`, `unowned`, `unowned(safe)`, `unowned(unsafe)`, `static`, `class`, `borrowing`, `consuming`, `__consuming`, `mutating`, `nonmutating`, `prefix`, `infix`, `postfix`, `async`, `convenience`

</details>
<br/>

## modifiersOnSameLine

Ensure that all modifiers are on the same line as the declaration keyword.

<details>
<summary>Examples</summary>

```diff
- @MainActor
- public
- private(set)
- var foo: Foo

+ @MainActor
+ public private(set) var foo: Foo
```

```diff
- nonisolated
- func bar() {}

+ nonisolated func bar() {}
```

</details>
<br/>

## nestedIf

Merge nested if statements using comma-delimited conditions or else-if chains.

<details>
<summary>Examples</summary>

```diff
- if isValid {
-     if isEnabled {
+ if isValid, isEnabled {
          performAction()
-     }
  }
```

```diff
  if isValid {
      performAction()
- } else {
-     if isEnabled {
-         performFallback()
-     }
+ } else if isEnabled {
+     performFallback()
  }
```

</details>
<br/>

## noExplicitOwnership

Don't use explicit ownership modifiers (borrowing / consuming).

<details>
<summary>Examples</summary>

```diff
- borrowing func foo(_ bar: consuming Bar) { ... }
+ func foo(_ bar: Bar) { ... }
```

</details>
<br/>

## noForceTryInTests

Write tests that use `throws` instead of using `try!`.

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
-     @Test func doSomething() {
-         try! MyFeature().doSomething()
+     @Test func doSomething() throws {
+         try MyFeature().doSomething()
      }
  }
```

```diff
  import XCTest

  class MyFeatureTests: XCTestCase {
-     func test_doSomething() {
-         try! MyFeature().doSomething()
+     func test_doSomething() throws {
+         try MyFeature().doSomething()
      }
  }
```

</details>
<br/>

## noForceUnwrapInTests

Use XCTUnwrap or #require in test cases, rather than force unwrapping.

Option | Description
--- | ---
`--literal-force-unwraps` | Comma-delimited list of functions or types that may be force unwrapped when called with only literal arguments. Defaults to "URL,UnicodeScalar,Unicode.Scalar"

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
-     @Test func myFeature() {
-         let value = foo.bar!.value
+     @Test func myFeature() throws {
+         let value = try #require(foo.bar?.value)
      }
  }
```

```diff
  import XCTest

  class MyFeatureTests: XCTestCase {
-     func testMyFeature() {
-         let value = foo.bar!.value
+     func testMyFeature() throws {
+         let value = try XCTUnwrap(foo.bar?.value)
          let url = URL(string: "https://example.com")!
      }
  }
```

</details>
<br/>

## noGuardInTests

Convert guard statements and trailing if statements in unit tests to
`try #require(...)` or `try XCTUnwrap(...)` / `XCTAssert(...)`.

Option | Description
--- | ---
`--guard-like-if-statements` | Convert guard-like trailing if statements in tests: "convert" or "preserve" (default)
`--boolean-guards-in-tests` | Boolean guards: "preserve-xctest" (default), "preserve" or "convert"

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct SomeTests {
      @Test
-     func something() {
+     func something() throws {
-         guard let value = optionalValue, value.matchesCondition else { return }
+         let value = try #require(optionalValue)
+         try #require(value.matchesCondition)
      }
  }
```

```diff
  import XCTest

  final class SomeTestCase: XCTestCase {
-     func test_something() {
+     func test_something() throws {
-         guard let value = optionalValue, value.matchesCondition else { return }
+         let value = try XCTUnwrap(optionalValue)
+         XCTAssert(value.matchesCondition)
      }
  }
```

</details>
<br/>

## numberFormatting

Use consistent grouping and letter case for numeric literals. Groups will be
separated by `_` delimiters to improve readability. For each numeric type you
can specify a group size (the number of digits in each group) and a threshold
(the minimum number of digits in a number before grouping is applied). The case
of letters in hex literals and of the exponent marker is also normalized.

Option | Description
--- | ---
`--decimal-grouping` | Decimal grouping and threshold (default: 3,6) or "none", "ignore"
`--binary-grouping` | Binary grouping and threshold (default: 4,8) or "none", "ignore"
`--octal-grouping` | Octal grouping and threshold (default: 4,8) or "none", "ignore"
`--hex-grouping` | Hex grouping and threshold (default: 4,8) or "none", "ignore"
`--fraction-grouping` | Grouping of decimal digits after the '.': "enabled" or "disabled" (default)
`--exponent-grouping` | Grouping of exponent digits: "enabled" or "disabled" (default)
`--hex-literal-case` | Case for letters in hex literals: "uppercase" (default) or "lowercase"
`--exponent-case` | Case for 'e' in exponent literals: "uppercase" or "lowercase" (default)

<details>
<summary>Examples</summary>

```diff
- let color = 0xFF77A5
+ let color = 0xff77a5
```

```diff
- let big = 123456.123
+ let big = 123_456.123
```

</details>
<br/>

## onChangeParameters

Prefer the SwiftUI `onChange(of:)` closure with no parameters
when neither the old value nor the new value is used.

<details>
<summary>Examples</summary>

```diff
  ScrollView { content }
-   .onChange(of: store.items) { _, _ in
+   .onChange(of: store.items) {
      scrollToBottom()
    }
```

The closure is preserved when it uses the old value or the new value:

```swift
Toggle("Notifications", isOn: $isOn)
  .onChange(of: isOn) { _, newValue in
    service.update(isEnabled: newValue)
  }
```

</details>
<br/>

## opaqueGenericParameters

Use opaque generic parameters (`some Protocol`) instead of generic parameters
with constraints (`T where T: Protocol`, etc) where equivalent. Also supports
primary associated types for common standard library types, so definitions like
`T where T: Collection, T.Element == Foo` are updated to `some Collection<Foo>`.

Option | Description
--- | ---
`--some-any` | Use `some Any` types: "true" (default) or "false"

<details>
<summary>Examples</summary>

```diff
- func handle<T: Fooable>(_ value: T) {
+ func handle(_ value: some Fooable) {
      print(value)
  }

- func handle<T: Collection>(_ value: T) where T.Element == Foo {
+ func handle(_ value: some Collection<Foo>) {
      print(value)
  }

  // With `--some-any enabled` (the default)
- func handle<T>(_ value: T) {
+ func handle(_ value: some Any) {
      print(value)
  }
```

</details>
<br/>

## organizeDeclarations

Organize declarations within class, struct, enum, actor, and extension bodies.

Option | Description
--- | ---
`--category-mark` | Template for category mark comments. Defaults to "MARK: %c"
`--mark-categories` | Insert MARK comments between categories: "true" (default) or "false"
`--before-marks` | Declarations placed before first mark (e.g. `typealias,struct`)
`--lifecycle` | Names of additional Lifecycle methods (e.g. `viewDidLoad`)
`--organize-types` | Declarations to organize (default: `class,actor,struct,enum`)
`--struct-threshold` | Minimum line count to organize struct body. Defaults to 0
`--class-threshold` | Minimum line count to organize class body. Defaults to 0
`--enum-threshold` | Minimum line count to organize enum body. Defaults to 0
`--extension-threshold` | Minimum line count to organize extension body. Defaults to 0
`--mark-struct-threshold` | Minimum line count to add MARK comments in struct body. Defaults to 0
`--mark-class-threshold` | Minimum line count to add MARK comments in class body. Defaults to 0
`--mark-enum-threshold` | Minimum line count to add MARK comments in enum body. Defaults to 0
`--mark-extension-threshold` | Minimum line count to add MARK comments in extension body. Defaults to 0
`--organization-mode` | Organize declarations by: "visibility" (default) or "type"
`--type-body-marks` | MARK comments in type bodies: "preserve" (default) or "remove"
`--visibility-order` | Order for visibility groups inside declaration
`--type-order` | Order for declaration type groups inside declaration
`--visibility-marks` | Marks for visibility groups (public:Public Fields,..)
`--type-marks` | Marks for declaration type groups (classMethod:Baaz,..)
`--group-blank-lines` | Require a blank line after each subgroup. Default: true
`--sort-swiftui-properties` | SwiftUI property sorting: "none" (default), "alphabetize" or "first-appearance-sort"
`--property-wrapper-exclusions` | Comma-delimited attribute base names to skip when grouping property wrappers (optional @ prefix)

<details>
<summary>Examples</summary>

Default value for `--visibility-order` when using `--organization-mode visibility`:
`beforeMarks, instanceLifecycle, open, public, package, internal, fileprivate, private`

Default value for `--visibility-order` when using `--organization-mode type`:
`open, public, package, internal, fileprivate, private`

**NOTE:** When providing custom arguments for `--visibility-order` the following entries must be included:
`open, public, package, internal, fileprivate, private`

Default value for `--type-order` when using `--organization-mode visibility`:
`nestedType, staticProperty, staticPropertyWithBody, classPropertyWithBody, overriddenProperty, swiftUIPropertyWrapper, instanceProperty, instancePropertyWithBody, swiftUIProperty, swiftUIMethod, overriddenMethod, staticMethod, classMethod, instanceMethod`

Default value for `--type-order` when using `--organization-mode type`:
`beforeMarks, nestedType, staticProperty, staticPropertyWithBody, classPropertyWithBody, overriddenProperty, swiftUIPropertyWrapper, instanceProperty, computedProperty, instanceLifecycle, swiftUIProperty, swiftUIMethod, overriddenMethod, staticMethod, classMethod, instanceMethod`

**NOTE:** The follow declaration types must be included in either `--type-order` or `--visibility-order`:
`beforeMarks, nestedType, instanceLifecycle, instanceProperty, instanceMethod`

**NOTE:** The Swift compiler automatically synthesizes a memberwise `init` for `struct` types.

To allow SwiftFormat to reorganize your code effectively, you must explicitly declare an `init`.
Without this declaration, only functions will be reordered, while properties will remain in their original order. 

Add `propertyWrapper` to `--type-order` to group stored instance variables by their first eligible attribute,
such as `@Fetch`, `@Shared`, or `@Presents`. Groups follow first appearance, match names case-sensitively,
retain module qualification, and ignore attribute arguments. SwiftFormat treats unqualified attributes
that start with a lowercase letter or an underscore after `@` as built-in attributes and skips them.

Use `--property-wrapper-exclusions` to configure which additional attributes to skip. Supply a comma-delimited
list of case-sensitive base names with an optional `@` and omit module qualification, such as
`@MainActor,IBOutlet`.
The list is empty by default.

In `type` mode, the position of `propertyWrapper` in `--type-order` places the wrapper groups relative to
other declaration types. In `visibility` mode, `--type-order` places the groups within each access level.
Add `propertyWrapper` to `--visibility-order` in `visibility` mode to group across access levels.

`--group-blank-lines` controls spacing between wrapper groups. Wrapper grouping takes precedence over
`--sort-swiftui-properties` for grouped properties. For structs without an explicit initializer, grouping
is skipped if it would change the synthesized memberwise parameter order.

`--organization-mode visibility` (default)

```diff
  public class Foo {
-     public func c() -> String {}
-
-     public let a: Int = 1
-     private let g: Int = 2
-     let e: Int = 2
-     public let b: Int = 3
-
-     public func d() {}
-     func f() {}
-     init() {}
-     deinit() {}
  }

  public class Foo {
+
+     // MARK: Lifecycle
+
+     init() {}
+     deinit() {}
+
+     // MARK: Public
+
+     public let a: Int = 1
+     public let b: Int = 3
+
+     public func c() -> String {}
+     public func d() {}
+
+     // MARK: Internal
+
+     let e: Int = 2
+
+     func f() {}
+
+     // MARK: Private
+
+     private let g: Int = 2
+
  }
```

`--organization-mode type`

```diff
  public class Foo {
-     public func c() -> String {}
-
-     public let a: Int = 1
-     private let g: Int = 2
-     let e: Int = 2
-     public let b: Int = 3
-
-     public func d() {}
-     func f() {}
-     init() {}
-     deinit() {}
  }

  public class Foo {
+
+     // MARK: Properties
+
+     public let a: Int = 1
+     public let b: Int = 3
+
+     let e: Int = 2
+
+     private let g: Int = 2
+
+     // MARK: Lifecycle
+
+     init() {}
+     deinit() {}
+
+     // MARK: Functions
+
+     public func c() -> String {}
+     public func d() {}
+
  }
```

</details>
<br/>

## preferContains

Prefer `contains` over `count(where:) > 0`, `count(where:) == 0`, `filter(_:).isEmpty`, `first(where:) != nil`, and `range(of:) != nil`.

<details>
<summary>Examples</summary>

```diff
- if messages.count(where: { $0.isUnread }) == 0 {
+ if !messages.contains(where: { $0.isUnread }) {
```

```diff
- let hasNegative = numbers.count { $0 < 0 } > 0
+ let hasNegative = numbers.contains { $0 < 0 }
```

```diff
- if messages.filter({ $0.isUnread }).isEmpty {
+ if !messages.contains(where: { $0.isUnread }) {
```

```diff
- if numbers.first(where: { $0 < 0 }) != nil {
+ if numbers.contains(where: { $0 < 0 }) {
```

```diff
- if text.range(of: "needle") != nil {
+ if text.contains("needle") {
```

</details>
<br/>

## preferCountWhere

Prefer `count(where:)` over `filter(_:).count`.

<details>
<summary>Examples</summary>

```diff
- planets.filter { !$0.moons.isEmpty }.count
+ planets.count(where: { !$0.moons.isEmpty })
```

</details>
<br/>

## preferExplicitFalse

Prefer `== false` over `!` prefix negation.

<details>
<summary>Examples</summary>

```diff
- if !flag {
+ if flag == false {
```

```diff
- guard !array.isEmpty else { return }
+ guard array.isEmpty == false else { return }
```

</details>
<br/>

## preferFinalClasses

Prefer defining `final` classes. To suppress this rule, add "Base" to the class name, add a doc comment mentioning "base class" or "subclass", make the class `open`, or use a `// swiftformat:disable:next preferFinalClasses` directive.

<details>
<summary>Examples</summary>

```diff
- class Foo {}
+ final class Foo {}
```

```diff
- public class Bar {}
+ public final class Bar {}
```

```diff
  // Preserved classes:
  open class Baz {}

  class BaseClass {}

  class MyClass {} // Subclassed in this file
  class MySubclass: MyClass {}

  /// Base class to be subclassed by other features
  class MyCustomizationPoint {}
```

</details>
<br/>

## preferFirstWhere

Prefer `first(where:)` over `filter(_:).first`.

<details>
<summary>Examples</summary>

```diff
- planets.filter { $0.hasMoons }.first
+ planets.first(where: { $0.hasMoons })

- planets.filter({ $0.hasMoons }).first
+ planets.first(where: { $0.hasMoons })
```

</details>
<br/>

## preferFlatMap

Prefer `flatMap { ... }` over `map { ... }.reduce([], +)`.

<details>
<summary>Examples</summary>

```diff
- let allItems = sections.map { $0.items }.reduce([], +)
+ let allItems = sections.flatMap { $0.items }

- let allItems = sections.map({ $0.items }).reduce([], +)
+ let allItems = sections.flatMap({ $0.items })
```

</details>
<br/>

## preferForLoop

Convert functional `forEach` calls to for loops.

Option | Description
--- | ---
`--anonymous-for-each` | Convert anonymous forEach closures to for loops: "ignore" or "convert" (default)
`--single-line-for-each` | Convert single-line forEach closures to for loops: "ignore" (default) or "convert"

<details>
<summary>Examples</summary>

```diff
  let strings = ["foo", "bar", "baaz"]
- strings.forEach { placeholder in
+ for placeholder in strings {
      print(placeholder)
  }

  // Supports anonymous closures
- strings.forEach {
-     print($0)
+ for string in strings {
+     print(string)
  }

  // Doesn't affect long multiline functional chains
  placeholderStrings
      .filter { $0.style == .fooBar }
      .map { $0.uppercased() }
      .forEach { print($0) }
```

</details>
<br/>

## preferIfElseExpressions

Join consecutive value-returning `if` statements and their fallback into an `if` / `else if` / `else` chain.

<details>
<summary>Examples</summary>

```diff
  func title(_ value: String?, _ subtitle: String?) -> String {
      if let value {
          return value
-     }
-     if let subtitle {
+     } else if let subtitle {
          return subtitle
+     } else {
+         return "Untitled"
      }
-     return "Untitled"
  }
```

</details>
<br/>

## preferKeyPath

Convert trivial `map { $0.foo }` closures to keyPath-based syntax.

<details>
<summary>Examples</summary>

```diff
- let barArray = fooArray.map { $0.bar }
+ let barArray = fooArray.map(\.bar)

- let barArray = fooArray.compactMap { $0.optionalBar }
+ let barArray = fooArray.compactMap(\.optionalBar)
```

Closures for `compactMap` and `flatMap` are converted only when the return type
can be determined. This uses the project index when available, otherwise it is
limited to declarations in the current file.

</details>
<br/>

## preferLazyMap

Prefer `lazy.map` over `map` before single-pass operations like `min()`.

<details>
<summary>Examples</summary>

```diff
- let minY = vertices.map { $0.y }.min()
+ let minY = vertices.lazy.map { $0.y }.min()

- let names = users.map { $0.name }.joined(separator: ", ")
+ let names = users.lazy.map { $0.name }.joined(separator: ", ")

- let hasEmpty = rows.map { $0.title }.contains(where: { $0.isEmpty })
+ let hasEmpty = rows.lazy.map { $0.title }.contains(where: { $0.isEmpty })
```

</details>
<br/>

## preferMinOverSorted

Prefer `min()` over `sorted().first`.

<details>
<summary>Examples</summary>

```diff
- let smallest = values.sorted().first
+ let smallest = values.min()

- let earliest = events.sorted(by: { $0.date < $1.date }).first
+ let earliest = events.min(by: { $0.date < $1.date })
```

</details>
<br/>

## preferNonfailableStringConversions

Replace unwrapped `data(using: .utf8)` and `String(data:encoding: .utf8)` conversions with the nonfailable `Data(_:)` and `String(decoding:as:)` equivalents.

<details>
<summary>Examples</summary>

```diff
- let data = string.data(using: .utf8)!
+ let data = Data(string.utf8)

- let string = String(data: data, encoding: .utf8)!
+ let string = String(decoding: data, as: UTF8.self)

- let data = try XCTUnwrap(string.data(using: .utf8))
+ let data = Data(string.utf8)

- guard let string = String(data: data, encoding: .utf8) else { return }
+ let string = String(decoding: data, as: UTF8.self)
```

</details>
<br/>

## preferStructSwiftTestingSuites

Use structs for Swift Testing suites where possible.

<details>
<summary>Examples</summary>

```diff
  import Testing

- final class FeatureTests {
+ struct FeatureTests {
      @Test func featureWorks() {}
  }
```

</details>
<br/>

## preferSwiftStringAPI

Replace Objective-C bridged String methods with Swift equivalents.

<details>
<summary>Examples</summary>

```diff
- str.replacingOccurrences(of: "foo", with: "bar")
+ str.replacing("foo", with: "bar")
```

</details>
<br/>

## preferSwiftTesting

Prefer the Swift Testing library over XCTest.

Option | Description
--- | ---
`--xctest-symbols` | Comma-delimited list of symbols that depend on XCTest
`--default-test-suite-attributes` | Comma-delimited list of attributes to add when converting from XCTest. e.g. "@MainActor,@Suite(.serialized)"

<details>
<summary>Examples</summary>

```diff
  @testable import MyFeatureLib
- import XCTest
+ import Testing
+ import Foundation

- final class MyFeatureTests: XCTestCase {
-     func testMyFeatureHasNoBugs() {
-         let myFeature = MyFeature()
-         myFeature.runAction()
-         XCTAssertFalse(myFeature.hasBugs, "My feature has no bugs")
-         XCTAssertEqual(myFeature.crashes.count, 0, "My feature doesn't crash")
-         XCTAssertNil(myFeature.crashReport)
-     }
- }
+ final class MyFeatureTests { 
+     @Test func myFeatureHasNoBugs() {
+         let myFeature = MyFeature()
+         myFeature.runAction()
+         #expect(!myFeature.hasBugs, "My feature has no bugs")
+         #expect(myFeature.crashes.isEmpty, "My feature doesn't crash")
+         #expect(myFeature.crashReport == nil)
+     }
+ }

- final class MyFeatureTests: XCTestCase {
-     var myFeature: MyFeature!
- 
-     override func setUp() async throws {
-         myFeature = try await MyFeature()
-     }
- 
-     override func tearDown() {
-         myFeature = nil
-     }
- 
-     func testMyFeatureWorks() {
-         myFeature.runAction()
-         XCTAssertTrue(myFeature.worksProperly)
-         XCTAssertEqual(myFeature.screens.count, 8)
-     }
- }
+ final class MyFeatureTests {
+     var myFeature: MyFeature!
+ 
+     init() async throws {
+         myFeature = try await MyFeature()
+     }
+ 
+     deinit {
+         myFeature = nil
+     }
+ 
+     @Test func myFeatureWorks() {
+         myFeature.runAction()
+         #expect(myFeature.worksProperly)
+         #expect(myFeature.screens.count == 8)
+     }
+ }
```

</details>
<br/>

## privateStateVariables

Adds `private` access control to SwiftUI state properties without existing access control modifiers.

*Note: privateStateVariables rule is deprecated. Renamed to `privateSwiftUIDynamicProperties`.*

## privateSwiftUIDynamicProperties

Adds `private` access control to SwiftUI dynamic properties without existing access control modifiers. Wrappers listed in `--preserve-swiftui-property-wrapper-access-control` are left alone.

Option | Description
--- | ---
`--preserve-swiftui-property-wrapper-access-control` | Comma-delimited list of SwiftUI property wrappers whose access control should be preserved, because the value is provided by the parent view

<details>
<summary>Examples</summary>

```diff
- @State var isEnabled = true
+ @State private var isEnabled = true
```

```diff
- @AppStorage("isEnabled") var isEnabled = true
+ @AppStorage("isEnabled") private var isEnabled = true
```

```diff
- @Environment(\.colorScheme) var colorScheme
+ @Environment(\.colorScheme) private var colorScheme
```

`@Binding`, `@Bindable`, `@ObservedObject`, `@FocusState.Binding` and
`@AccessibilityFocusState.Binding` properties are preserved by default,
because the parent view provides them and making them `private` would
also make the synthesized memberwise initializer private.

</details>
<br/>

## propertyTypes

Control type annotations in variable declarations.

Option | Description
--- | ---
`--property-types` | Types in property declarations: "explicit", "inferred" or "infer-locals-only" (default)
`--property-types-mode` | Move type annotations always or only remove redundant annotations: "always" (default) or "redundant-only"
`--inferred-types` | Prefer inferred types: "exclude-cond-exprs" or "always" (default)
`--preserved-property-types` | Comma-delimited list of symbols to be ignored and preserved as-is by the propertyTypes rule

<details>
<summary>Examples</summary>

`--preserved-property-types` adds symbols to preserve as-is, in addition to
the default `Package` exclusion. An empty value keeps the default exclusion.

```diff
  // --property-types inferred
- let view: CustomView = CustomView()
+ let view = CustomView()

  // --property-types explicit
- let view = CustomView()
+ let view: CustomView = CustomView()
```

`infer-locals-only` uses inferred types in local scopes and explicit annotations on
stored properties and globals. `--property-types-mode redundant-only` only removes
redundant annotations, without moving a type that appears only once.

Use `implicitMemberExpressions` to also shorten constructors to
`.init()`. The `--init-types` and `--init-type-min-length` options control
constructor spelling independently of annotation placement.

</details>
<br/>

## redundantAsync

Remove redundant `async` keyword from function declarations that don't contain any await expressions.

Option | Description
--- | ---
`--redundant-async` | Remove redundant async from functions: "tests-only" (default) or "always"

<details>
<summary>Examples</summary>

```diff
  // With --redundant-async tests-only (default)
  import Testing

- @Test func myFeature() async {
+ @Test func myFeature() {
      #expect(foo == 1)
  }
```

```diff
  import XCTest

  class TestCase: XCTestCase {
-     func testMyFeature() async {
+     func testMyFeature() {
          XCTAssertEqual(foo, 1)
      }
  }
```

Also supports `--redundant-async always`.
This will cause warnings anywhere the updated method is called with `await`, since `await` is now redundant at the callsite.

```diff
  // With --redundant-async always
- func myNonAsyncMethod() async -> Int {
+ func myNonAsyncMethod() -> Int {
      return 0
  }

  // Possibly elsewhere in codebase:
  let value = await myNonAsyncMethod()
+             `- warning: no 'async' operations occur within 'await' expression
```

</details>
<br/>

## redundantBackticks

Remove redundant backticks around identifiers.

<details>
<summary>Examples</summary>

```diff
- let `infix` = bar
+ let infix = bar
```

```diff
- func foo(with `default`: Int) {}
+ func foo(with default: Int) {}
```

</details>
<br/>

## redundantBlankLines

Remove redundant blank lines within declaration and control-flow headers, and between expression prefixes and their operands.

<details>
<summary>Examples</summary>

```diff
  @MainActor
-
  struct Foo {
      @State
-
      var bar = 0
  }
```

```diff
  public
-
  final class Foo {}

  let value = try
-
      await load()
```

```diff
  let value:
-
      Int =
-
      0

  func foo() -> some
-
      View { content }
```

Ordinary line wrapping is preserved. Blank lines between statements, arguments,
collection elements, and at scope boundaries are left to other rules.

</details>
<br/>

## redundantBreak

Remove redundant `break` in switch case.

<details>
<summary>Examples</summary>

```diff
  switch foo {
    case bar:
        print("bar")
-       break
    default:
        print("default")
-       break
  }
```

</details>
<br/>

## redundantClosure

Removes redundant closures bodies, containing a single statement,
which are called immediately.

<details>
<summary>Examples</summary>

```diff
- let foo = { Foo() }()
+ let foo = Foo()
```

```diff
- lazy var bar = {
-     Bar(baaz: baaz, quux: quux)
- }()
+ lazy var bar = Bar(baaz: baaz, quux: quux)
```

</details>
<br/>

## redundantCompactMap

Replace `compactMap` with `map` when the transform returns non-optional values.

<details>
<summary>Examples</summary>

```diff
  func name(for value: Value) -> String { ... }
- let names = values.compactMap { name(for: $0) }
+ let names = values.map { name(for: $0) }
- let names = values.compactMap(name(for:))
+ let names = values.map(name(for:))
- let names = values.compactMap(name)
+ let names = values.map(name)
```

Uses project-indexed return types when available, otherwise declarations in the current file.
Transforms with optional or unresolved results are preserved.

</details>
<br/>

## redundantEmptyView

Remove redundant `else { EmptyView() }` branches in SwiftUI result builders.

<details>
<summary>Examples</summary>

```diff
  var body: some View {
      if condition {
          Text("Hello")
-     } else {
-         EmptyView()
      }
  }
```

</details>
<br/>

## redundantEnumerated

Remove `.enumerated()` from for loops where the index is unused.

<details>
<summary>Examples</summary>

```diff
- for (_, element) in elements.enumerated() {
+ for element in elements {
      print(element)
  }
```

</details>
<br/>

## redundantEquatable

Omit a hand-written Equatable implementation when the compiler-synthesized conformance would be equivalent.

Option | Description
--- | ---
`--equatable-macro` | For example: "@Equatable,EquatableMacroLib"

<details>
<summary>Examples</summary>

```diff
  struct Foo: Equatable {
      let bar: Bar
      let baaz: Baaz

-     static func ==(lhs: Foo, rhs: Foo) -> Bool {
-         lhs.bar == rhs.bar 
-             && lhs.baaz == rhs.baaz
-     }
  }
```

If your project includes a macro that generates the `static func ==` implementation
for the attached class, you can specify `--equatable-macro @Equatable,MyMacroLib`
and this rule will also migrate eligible classes to use your macro instead of
a hand-written Equatable conformance:

```diff
  // --equatable-macro @Equatable,MyMacroLib
  import FooLib
+ import MyMacroLib

+ @Equatable
+ class Bar {
- class Bar: Equatable {
      let baaz: Baaz

-     static func ==(lhs: Bar, rhs: Bar) -> Bool {
-         lhs.baaz == rhs.baaz
-     }
  }
```

</details>
<br/>

## redundantExtendedLifetime

Remove redundant `withExtendedLifetime` calls and `_ = value` statements in tests.

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
      @Test
      func myFeature() {
          let observer = Observer()
-         defer { withExtendedLifetime(observer) {} }
          observer.start()
          #expect(observer.isRunning)
-         withExtendedLifetime(observer) {}
-         _ = observer
      }
  }
```

</details>
<br/>

## redundantExtensionACL

Remove redundant access control modifiers.

<details>
<summary>Examples</summary>

```diff
  public extension URL {
-   public func queryParameter(_ name: String) -> String { ... }
  }

  public extension URL {
+   func queryParameter(_ name: String) -> String { ... }
  }
```

</details>
<br/>

## redundantFileprivate

Prefer `private` over `fileprivate` where equivalent.

<details>
<summary>Examples</summary>

```diff
  struct Foo {
-     fileprivate let bar = "bar"
+     private let bar = "bar"
  }

  extension Foo {
      func printBar() {
          print(bar)
      }
  }
```

</details>
<br/>

## redundantGet

Remove unneeded `get` clause inside computed properties.

<details>
<summary>Examples</summary>

```diff
  var foo: Int {
-   get {
-     return 5
-   }
  }

  var foo: Int {
+   return 5
  }
```

</details>
<br/>

## redundantInit

Remove explicit `init` if not required.

<details>
<summary>Examples</summary>

```diff
- String.init("text")
+ String("text")
```

</details>
<br/>

## redundantInternal

Remove redundant internal access control.

<details>
<summary>Examples</summary>

```diff
- internal class Foo {
+ class Foo {
-     internal let bar: String
+     let bar: String
  }
```

</details>
<br/>

## redundantLet

Remove redundant `let`/`var` from ignored variables.

<details>
<summary>Examples</summary>

```diff
- let _ = foo()
+ _ = foo()
```

</details>
<br/>

## redundantLetError

Remove redundant `let error` from `catch` clause.

<details>
<summary>Examples</summary>

```diff
- do { ... } catch let error { log(error) }
+ do { ... } catch { log(error) }
```

</details>
<br/>

## redundantMemberwiseInit

Remove explicit internal memberwise initializers that are redundant.

Option | Description
--- | ---
`--prefer-synthesized-init-for-internal-structs` | For internal structs, remove private access control from properties to enable the synthesized initializer: "never" (default), "always", or comma-separated list of conformances (e.g. "View,ViewModifier")

<details>
<summary>Examples</summary>

```diff
  struct User {
      var name: String
      var age: Int

-     init(name: String, age: Int) {
-         self.name = name
-         self.age = age
-     }
  }
```

```diff
  struct MyView<Content: View>: View {
+     @ContentBuilder let content: Content
-     let content: Content
-
-     init(@ContentBuilder content: () -> Content) {
-         self.content = content()
-     }

      var body: some View {
          content
      }
  }
```

`--prefer-synthesized-init-for-internal-structs View,ViewModifier`:

```diff
  struct ProfileView: View {
-     init(user: User, settings: Settings) {
-         self.user = user
-         self.settings = settings
-     }
-
-     private let user: User
-     private let settings: Settings
+     let user: User
+     let settings: Settings

      var body: some View { ... }
  }
```

</details>
<br/>

## redundantNilInit

Remove/insert redundant `nil` default value (Optional vars are nil by default).

Option | Description
--- | ---
`--nil-init` | Explicit nil init value for Optional properties: "remove" (default) or "insert"

<details>
<summary>Examples</summary>

`--nil-init remove`

```diff
- var foo: Int? = nil
+ var foo: Int?
```

```diff
  // doesn't apply to `let` properties
  let foo: Int? = nil
```

```diff
  // doesn't affect non-nil initialization
  var foo: Int? = 0
```

`--nil-init insert`

```diff
- var foo: Int?
+ var foo: Int? = nil
```

</details>
<br/>

## redundantObjc

Remove redundant `@objc` annotations.

<details>
<summary>Examples</summary>

```diff
- @objc @IBOutlet var label: UILabel!
+ @IBOutlet var label: UILabel!
```

```diff
- @IBAction @objc func goBack() {}
+ @IBAction func goBack() {}
```

```diff
- @objc @NSManaged private var foo: String?
+ @NSManaged private var foo: String?
```

</details>
<br/>

## redundantOptionalBinding

Remove redundant identifiers in optional binding conditions.

Option | Description
--- | ---
`--redundant-optional-binding` | Bindings to simplify: "same-name-only" (default) or "always"

<details>
<summary>Examples</summary>

```diff
- if let foo = foo {
+ if let foo {
      print(foo)
  }

- guard let self = self else {
+ guard let self else {
      return
  }
```

```diff
  // With --redundant-optional-binding always
- if let f = foo {
-     print(f)
+ if let foo {
+     print(foo)
  }
```

</details>
<br/>

## redundantOverload

Replace forwarding overloads with default arguments.

Option | Description
--- | ---
`--overload-visibility` | Remove redundant overloads at or below this visibility threshold: "public", "package", "internal" (default) or "file"

<details>
<summary>Examples</summary>

```diff
  struct Loader {
-     func load(path: String, timeout: TimeInterval) { ... }
+     func load(path: String, timeout: TimeInterval = 30) { ... }
-     func load(path: String) {
-         load(path: path, timeout: 30)
-     }
  }
```

With `--swift-version 5.1` or later:

```diff
  enum Result<Value> {
-     case success(value: Value, cached: Bool)
+     case success(value: Value, cached: Bool = false)
  }

  extension Result {
-     static func success(value: Value) -> Self {
-         .success(value: value, cached: false)
-     }
  }
```

</details>
<br/>

## redundantParens

Remove redundant parentheses.

<details>
<summary>Examples</summary>

```diff
- if (foo == true) {}
+ if foo == true {}
```

```diff
- while (i < bar.count) {}
+ while i < bar.count {}
```

```diff
- queue.async() { ... }
+ queue.async { ... }
```

```diff
- let foo: Int = ({ ... })()
+ let foo: Int = { ... }()
```

```diff
- @Test()
+ @Test
```

</details>
<br/>

## redundantPattern

Remove redundant pattern matching parameter syntax.

<details>
<summary>Examples</summary>

```diff
- if case .foo(_, _) = bar {}
+ if case .foo = bar {}
```

```diff
- let (_, _) = bar
+ let _ = bar
```

</details>
<br/>

## redundantProperty

Simplifies redundant variable definitions that are immediately returned.

*Note: redundantProperty rule is deprecated. Renamed to `redundantVariable`.*

## redundantPublic

Remove redundant public access control from declarations in internal or private types.

<details>
<summary>Examples</summary>

```diff
  struct Foo {
-     public func baz() {}
+     func baz() {}
  }

  extension Foo {
-     public func quux() {}
+     func quux() {}
  }
```

</details>
<br/>

## redundantRawValues

Remove redundant raw string values for enum cases.

<details>
<summary>Examples</summary>

```diff
  enum Foo: String {
-   case bar = "bar"
    case baz = "quux"
  }

  enum Foo: String {
+   case bar
    case baz = "quux"
  }
```

</details>
<br/>

## redundantReturn

Remove unneeded `return` keyword.

<details>
<summary>Examples</summary>

```diff
- array.filter { return $0.foo == bar }
+ array.filter { $0.foo == bar }

  var foo: String {
-     return "foo"
+     "foo"
  }

  func foo(_ condition: Bool) -> String {
      if condition {
-         return "foo"
+         "foo"
      } else {
-         return "bar"
+         "bar"
      }
  }
```

</details>
<br/>

## redundantSelf

Insert/remove explicit `self` where applicable.

Option | Description
--- | ---
`--self` | Explicit self: "insert", "remove" (default) or "init-only"
`--self-required` | Comma-delimited list of functions / types with @autoclosure arguments or where self is required in the type body. Supports * wildcards

<details>
<summary>Examples</summary>

```diff
  func rename(title: String) {
    self.title = title
-   self.subtitle = nil
  }

  func rename(title: String) {
    self.title = title
+   subtitle = nil
  }
```

In the rare case of functions with `@autoclosure` arguments, `self` may be
required at the call site. SwiftFormat detects project-defined functions when
project indexing is available. You can use the `--self-required` command-line
option to specify external or otherwise unavailable methods that should be ignored.

An example of such a method is the `expect()` function in the Nimble unit
testing framework (https://github.com/Quick/Nimble), which is common enough that
SwiftFormat excludes it by default.

The default `--self-required` list includes the `Logger` methods `notice`,
`info`, `debug`, `error`, `warning`, `fault`, `log`, `trace`, and `critical`,
preserving `self` in their string interpolations. Names passed to
`--self-required` extend this list without replacing the defaults.

`--self-required` also accepts type names, which preserve `self` within that
type and its extensions (e.g. for `@dynamicMemberLookup` types declared in
another module). Names can include `*` wildcards.

There is also an option to always use explicit `self` but *only* inside `init`,
by using `--self init-only`:

```diff
  init(title: String) {
    self.title = title
-   subtitle = nil
  }

  init(title: String) {
    self.title = title
+   self.subtitle = nil
  }
```

</details>
<br/>

## redundantSendable

Remove redundant explicit Sendable conformance from non-public structs and enums.

<details>
<summary>Examples</summary>

```diff
- struct CacheEntry: Sendable {
+ struct CacheEntry {
      let id: String
  }
```

The conformance is kept if the type conforms to a protocol that inherits from `Sendable`
(like `Error`) in another file. This uses the project index when available.

</details>
<br/>

## redundantStaticSelf

Remove explicit `Self` where applicable.

<details>
<summary>Examples</summary>

```diff
  enum Foo {
      static let bar = Bar()

      static func baaz() -> Bar {
-         Self.bar()
+         bar()
      }
  }
```

</details>
<br/>

## redundantSwiftTestingSuite

Remove redundant @Suite attribute with no arguments.

<details>
<summary>Examples</summary>

```diff
  import Testing

- @Suite
  struct MyFeatureTests {
      @Test func myFeature() { ... }
  }

  // Not redundant - @Suite has arguments
  @Suite(.serialized)
  struct SerializedTests {
      @Test func feature() { ... }
  }
```

</details>
<br/>

## redundantSwiftUIGroup

Remove redundant SwiftUI Group wrapper views in favor of @ViewBuilder.

<details>
<summary>Examples</summary>

```diff
  struct MyView: View {
    var body: some View {
-     Group {
        Text("foo")
        Text("bar")
-     }
    }
  }
```

```diff
  struct MyView: View {
+   @ContentBuilder
    var content: some View {
-     Group {
        Text("foo")
        Text("bar")
-     }
    }
  }
```

```diff
  struct MyView: View {
    var body: some View {
-     Group {
        Text(status)
-     }
      .padding(.horizontal, 8)
    }
  }
```

</details>
<br/>

## redundantSwiftUIViewMainActor

Remove redundant @MainActor attributes from types that conform to SwiftUI.View.

<details>
<summary>Examples</summary>

Requires Swift 6.0 or later, using the SwiftUI SDK from Xcode 16 or later.
Only direct `View` conformances on a type declaration are considered.

```diff
- @MainActor
  struct FooView: View {
      var body: some View { Text("Hello") }
  }

- @MainActor struct BarView: View {
+ struct BarView: View {
      var body: some View { Text("World") }
  }
```

</details>
<br/>

## redundantSwiftVersionCheck

Remove `#if swift(...)` and `#if compiler(...)` checks that are always true or always false for the specified `--swift-version` and `--language-mode`.

<details>
<summary>Examples</summary>

With `--swift-version 5.9` or later:

```diff
- #if compiler(>=5.9)
  @Observable
  final class Model {}
- #else
- final class Model: ObservableObject {}
- #endif
```

```diff
- #if compiler(>=5.5) && canImport(_Concurrency)
+ #if canImport(_Concurrency)
  extension Client {
      func fetch() async throws -> Data { ... }
  }
  #endif
```

`swift(...)` checks use the language mode. For example, a Swift 6 compiler
in Swift 5 mode satisfies `swift(>=5.10)` but not `swift(>=6)`.

</details>
<br/>

## redundantThrows

Remove redundant `throws` keyword from function declarations that don't throw any errors.

Option | Description
--- | ---
`--redundant-throws` | Remove redundant throws from functions: "tests-only" (default) or "always"

<details>
<summary>Examples</summary>

```diff
  // With --redundant-throws tests-only (default)
  import Testing

- @Test func myFeature() throws {
+ @Test func myFeature() {
      #expect(foo == 1)
  }
```

```diff
  import XCTest

  class TestCase: XCTestCase {
-     func testMyFeature() throws {
+     func testMyFeature() {
          XCTAssertEqual(foo, 1)
      }
  }
```

Also supports `--redundant-throws always`.
This will cause warnings anywhere the updated method is called with `try`, since `try` is now redundant at the callsite.

```diff
  // With --redundant-throws always
- func myNonThrowingMethod() throws -> Int {
+ func myNonThrowingMethod() -> Int {
      return 0
  }

  // Possibly elsewhere in codebase:
  let value = try myNonThrowingMethod()
+             `- warning: no calls to throwing functions occur within 'try' expression
```

</details>
<br/>

## redundantType

Remove redundant type from variable declarations.

*Note: redundantType rule is deprecated. Use propertyTypes with --property-types-mode redundant-only instead.*

## redundantTypedThrows

Converts `throws(any Error)` to `throws`, and converts `throws(Never)` to non-throwing.

<details>
<summary>Examples</summary>

```diff
- func foo() throws(Never) -> Int {
+ func foo() -> Int {
      return 0
  }

- func foo() throws(any Error) -> Int {
+ func foo() throws -> Int {
      throw MyError.foo
  }
```

</details>
<br/>

## redundantVariable

Simplifies redundant variable definitions that are immediately returned.

<details>
<summary>Examples</summary>

```diff
  func foo() -> Foo {
-   let foo = Foo()
-   return foo
+   return Foo()
  }
```

</details>
<br/>

## redundantViewBuilder

Remove redundant @ViewBuilder attribute when it's not needed.

*Note: redundantViewBuilder rule is deprecated. Use contentBuilder with `--content-builder implicit` instead.*

## redundantVoidReturnType

Remove explicit `Void` return type.

Option | Description
--- | ---
`--closure-void` | Explicit Void return types in closures: "remove" (default) or "preserve"

<details>
<summary>Examples</summary>

```diff
- func foo() -> Void {
    // returns nothing
  }

+ func foo() {
    // returns nothing
  }
```

</details>
<br/>

## reflowComments

Join the wrapped lines of each paragraph in a comment into a single line.

Option | Description
--- | ---
`--reflow-comments` | Comment kinds to reflow (default: `line,block,doc`)

<details>
<summary>Examples</summary>

`--reflow-comments` chooses which comments are reflowed: `line` (`//`), `block` (`/* */` and `/** */`)
and `doc` (`///`). Paragraphs, lists, tables, headings, fenced code blocks and comment directives such as
`MARK:` or `TODO:` keep their line breaks.

```diff
- /// Returns the number of
- /// items in the list.
- ///
- /// - Parameter filter: Only
- ///   items matching this
- ///   filter are counted.
+ /// Returns the number of items in the list.
+ ///
+ /// - Parameter filter: Only items matching this filter are counted.
  func count(matching filter: Filter) -> Int
```

Combine with `wrapSingleLineComments` and `--max-width` to rewrap `//` and `///` comments to the new width.

</details>
<br/>

## repeatedGuard

Merge consecutive guard statements that have identical bodies.

<details>
<summary>Examples</summary>

```diff
- guard isValid else { return }
- guard isEnabled else { return }
+ guard isValid, isEnabled else { return }
```

</details>
<br/>

## residualPrint

Remove `print(...)` and `debugPrint(...)` statements left over from debugging.

<details>
<summary>Examples</summary>

```diff
  func loadUser(id: String) async throws -> User {
      let user = try await api.user(id: id)
-     print("loaded user:", user)
      return user
  }
```

A `print` that is the only statement in its scope, a `print` at the top level or inside
an `#if` block, and a `print(_:to:)` call that writes to a stream are left alone.

</details>
<br/>

## semicolons

Remove semicolons.

Option | Description
--- | ---
`--semicolons` | Allow semicolons: "inline-only" (default) or "never"

<details>
<summary>Examples</summary>

```diff
- let foo = 5;
+ let foo = 5
```

```diff
- let foo = 5; let bar = 6
+ let foo = 5
+ let bar = 6
```

```diff
  if foo {
-     bar(); baz()
+     bar()
+     baz()
  }
```

```diff
  // semicolon is not removed if it would affect the behavior of the code
  return;
  goto(fail)
```

</details>
<br/>

## simplifyGenericConstraints

Use inline generic constraints (`<T: Foo>`) instead of where clauses
(`<T> where T: Foo`) for simple protocol conformance constraints.

<details>
<summary>Examples</summary>

```diff
- struct Foo<T, U> where T: Hashable, U: Codable {}
+ struct Foo<T: Hashable, U: Codable> {}

- func process<T>(_ value: T) where T: Codable {}
+ func process<T: Codable>(_ value: T) {}
```

</details>
<br/>

## singlePropertyPerLine

Use a separate let/var declaration on its own line for every property definition.

<details>
<summary>Examples</summary>

```diff
- let a, b, c: Int
+ let a: Int
+ let b: Int
+ let c: Int
```

```diff
- public var foo = 10, bar = false
+ public var foo = 10
+ public var bar = false
```

```diff
- var (foo, bar) = ("foo", "bar")
+ var foo = "foo"
+ var bar = "bar"
```

```diff
- private let (foo, bar): (Int, Bool) = (10, false)
+ private let foo: Int = 10
+ private let bar: Bool = false
```

```diff
  // Preserved:
  let (foo, bar) = methodCallWithPossibleSideEffects()
```

</details>
<br/>

## sortDeclarations

Sorts the body of declarations with // swiftformat:sort
and declarations between // swiftformat:sort:begin and
// swiftformat:sort:end comments.

Option | Description
--- | ---
`--sorted-patterns` | List of patterns to sort alphabetically without `:sort` mark

<details>
<summary>Examples</summary>

```diff
  // swiftformat:sort
  enum FeatureFlags {
-     case fooFeature
-     case barFeature
+     case barFeature
+     case fooFeature
  }

  /// With --sortedpatterns Feature
  enum FeatureFlags {
-     case fooFeature
-     case barFeature
+     case barFeature
+     case fooFeature
  }

  enum FeatureFlags {
      // swiftformat:sort:begin
-     case fooFeature
-     case barFeature
+     case barFeature
+     case fooFeature
      // swiftformat:sort:end

      var anUnsortedProperty: Foo {
          Foo()
      }
  }

  // swiftformat:sort
  let featureFlags = [
-     fooFeature,
-     barFeature,
+     barFeature,
+     fooFeature,
  ]
```

</details>
<br/>

## sortImports

Sort and group import statements.

Option | Description
--- | ---
`--import-grouping` | Comma-delimited list of import sorting/grouping options: "alpha", "access-control", "length", "testable-first", "testable-last", "attributes-last". Defaults to "access-control,alpha"
`--hoist-imports` | Hoist file-scope imports to top of file

<details>
<summary>Examples</summary>

```diff
- import Foo
- import Bar
+ import Bar
+ import Foo

  #if os(iOS)
-   import Foo-iOS
-   import Bar-iOS
+   import Bar-iOS
+   import Foo-iOS
  #endif
```

</details>
<br/>

## sortSwitchCases

Sort switch cases alphabetically.

Option | Description
--- | ---
`--locale` | Locale for sorting: "en_US" (default), "system", or any valid locale identifier

<details>
<summary>Examples</summary>

```diff
  switch self {
- case .b, .a, .c, .e, .d:
+ case .a, .b, .c, .d, .e:
      return nil
  }
```

</details>
<br/>

## sortTypealiases

Sort protocol composition typealiases alphabetically.

<details>
<summary>Examples</summary>

```diff
- typealias Placeholders = Foo & Bar & Baaz
+ typealias Placeholders = Baaz & Bar & Foo

  typealias Dependencies
-     = FooProviding
+     = BaazProviding
      & BarProviding
-     & BaazProviding
+     & FooProviding
```

</details>
<br/>

## sortedImports

Sort import statements alphabetically.

*Note: sortedImports rule is deprecated. Renamed to `sortImports`.*

## sortedSwitchCases

Sort switch cases alphabetically.

*Note: sortedSwitchCases rule is deprecated. Renamed to `sortSwitchCases`.*

## spaceAroundBraces

Add or remove space around curly braces.

<details>
<summary>Examples</summary>

```diff
- foo.filter{ return true }.map{ $0 }
+ foo.filter { return true }.map { $0 }
```

```diff
- foo( {} )
+ foo({})
```

</details>
<br/>

## spaceAroundBrackets

Add or remove space around square brackets.

<details>
<summary>Examples</summary>

```diff
- foo as[String]
+ foo as [String]
```

```diff
- foo = bar [5]
+ foo = bar[5]
```

</details>
<br/>

## spaceAroundComments

Add space before and/or after comments.

<details>
<summary>Examples</summary>

```diff
- let a = 5// assignment
+ let a = 5 // assignment
```

```diff
- func foo() {/* ... */}
+ func foo() { /* ... */ }
```

</details>
<br/>

## spaceAroundGenerics

Remove space around angle brackets.

<details>
<summary>Examples</summary>

```diff
- Foo <Bar> ()
+ Foo<Bar>()
```

</details>
<br/>

## spaceAroundOperators

Add or remove space around operators or delimiters.

Option | Description
--- | ---
`--operator-func` | Operator function spacing: "spaced" (default), "no-space" or "preserve"
`--no-space-operators` | Comma-delimited list of operators without surrounding space
`--ranges` | Range operator spacing: "spaced" (default), "no-space" or "preserve"
`--type-delimiter` | Type delimiter spacing: "spaced", "space-after" (default) or "no-space"

<details>
<summary>Examples</summary>

```diff
- foo . bar()
+ foo.bar()
```

```diff
- a+b+c
+ a + b + c
```

```diff
- func ==(lhs: Int, rhs: Int) -> Bool
+ func == (lhs: Int, rhs: Int) -> Bool
```

</details>
<br/>

## spaceAroundParens

Add or remove space around parentheses.

<details>
<summary>Examples</summary>

```diff
- init (foo)
+ init(foo)
```

```diff
- switch(x){
+ switch (x) {
```

</details>
<br/>

## spaceInsideBraces

Add space inside curly braces.

<details>
<summary>Examples</summary>

```diff
- foo.filter {return true}
+ foo.filter { return true }
```

</details>
<br/>

## spaceInsideBrackets

Remove space inside square brackets.

<details>
<summary>Examples</summary>

```diff
- [ 1, 2, 3 ]
+ [1, 2, 3]
```

</details>
<br/>

## spaceInsideComments

Add leading and/or trailing space inside comments.

<details>
<summary>Examples</summary>

```diff
- let a = 5 //assignment
+ let a = 5 // assignment
```

```diff
- func foo() { /*...*/ }
+ func foo() { /* ... */ }
```

</details>
<br/>

## spaceInsideGenerics

Remove space inside angle brackets.

<details>
<summary>Examples</summary>

```diff
- Foo< Bar, Baz >
+ Foo<Bar, Baz>
```

</details>
<br/>

## spaceInsideParens

Remove space inside parentheses.

<details>
<summary>Examples</summary>

```diff
- ( a, b)
+ (a, b)
```

</details>
<br/>

## specifiers

Use consistent ordering for member modifiers.

*Note: specifiers rule is deprecated. Renamed to `modifierOrder`.*

## strongOutlets

Remove `weak` modifier from `@IBOutlet` properties.

<details>
<summary>Examples</summary>

As per [Apple's recommendation](https://developer.apple.com/videos/play/wwdc2015/407/) (32:30).

```diff
- @IBOutlet weak var label: UILabel!
+ @IBOutlet var label: UILabel!
```

</details>
<br/>

## strongifiedSelf

Remove backticks around `self` in Optional unwrap expressions.

<details>
<summary>Examples</summary>

```diff
- guard let `self` = self else { return }
+ guard let self = self else { return }
```

</details>
<br/>

## swiftTestingTestCaseNames

Format Swift Testing @Test and @Suite names.

Option | Description
--- | ---
`--test-case-name-format` | Swift Testing test case name format: "preserve", "raw-identifiers" (default) or "standard-identifiers"
`--suite-name-format` | Swift Testing suite name format: "preserve" (default), "raw-identifiers" or "standard-identifiers"

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
-     @Test func testMyFeatureHasNoBugs() { ... }
+     @Test func `my feature has no bugs`() { ... }

-     @Test func `test feature works as expected`(_ feature: Feature) { ... }
+     @Test func `feature works as expected`(_ feature: Feature) { ... }
  }
```

</details>
<br/>

## testSuiteAccessControl

Test methods should have the configured access control (default internal), and other properties / functions in a test suite should be private.

Option | Description
--- | ---
`--test-case-access-control` | Access control for test methods: "open", "public", "package", "internal" (default), "fileprivate" or "private"

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
-     @Test public func featureWorks() { ... }
+     @Test func featureWorks() { ... }

-     func helperMethod() { ... }
+     private func helperMethod() { ... }
  }
```

```diff
  import XCTest

  final class MyTests: XCTestCase {
-     public func testExample() { ... }
+     func testExample() { ... }

-     func helperMethod() { ... }
+     private func helperMethod() { ... }
  }
```

</details>
<br/>

## throwingTests

Write tests that use `throws` instead of using `try!`.

*Note: throwingTests rule is deprecated. Renamed to `noForceTryInTests`.*

## todos

Use correct formatting for `TODO:`, `MARK:` or `FIXME:` comments.

<details>
<summary>Examples</summary>

```diff
- /* TODO fix this properly */
+ /* TODO: fix this properly */
```

```diff
- // MARK - UIScrollViewDelegate
+ // MARK: - UIScrollViewDelegate
```

</details>
<br/>

## trailingClosures

Use trailing closure syntax where applicable.

Option | Description
--- | ---
`--trailing-closures` | Comma-delimited list of functions that use trailing closures
`--never-trailing` | List of functions that should never use trailing closures

<details>
<summary>Examples</summary>

```diff
- DispatchQueue.main.async(execute: { ... })
+ DispatchQueue.main.async { ... }
```

When project indexing is available, labeled closure arguments are converted
for project-defined function signatures that are known to be unambiguous.

```diff
- withAnimation(.spring, {
-   isVisible = true
- }, completion: {
-   handleCompletion()
- })
+ withAnimation(.spring) {
+   isVisible = true
+ } completion: {
+   handleCompletion()
+ }
```

</details>
<br/>

## trailingCommas

Add or remove trailing commas in comma-separated lists.

Option | Description
--- | ---
`--trailing-commas` | Include trailing commas: "never", "always" (default), "collections-only" or "multi-element-lists"

<details>
<summary>Examples</summary>

```diff
  let array = [
    foo,
    bar,
-   baz
+   baz,
  ]
```

```diff
  func foo(
      bar: Int,
-     baaz: Int
+     baaz: Int,
  ) {}
```

```diff
  struct Foo<
      Bar,
      Baaz,
-     Quux
+     Quux,
  > {}
```

`--trailing-commas multi-element-lists`

```diff
  let foo = [
-     bar,
+     bar
  ]

  foo(
-     bar,
+     bar
  )
```

</details>
<br/>

## trailingSpace

Remove trailing space at end of a line.

Option | Description
--- | ---
`--trim-whitespace` | Trim trailing whitespace: "always" (default) or "nonblank-lines"

<details>
<summary>Examples</summary>

```diff
- let foo: Foo␣
+ let foo: Foo
- ␣␣␣␣
+
- func bar() {␣␣
+ func bar() {
  ␣␣␣␣print("foo")
  }
```

</details>
<br/>

## typeSugar

Prefer shorthand syntax for Arrays, Dictionaries and Optionals.

Option | Description
--- | ---
`--short-optionals` | Prefer ? shorthand for optionals: "preserve-struct-inits" (default) or "always"

<details>
<summary>Examples</summary>

```diff
- var foo: Optional<String>
+ var foo: String?
```

```diff
- var foo: Array<String>
+ var foo: [String]
```

```diff
- var foo: Dictionary<String, Int>
+ var foo: [String: Int]
```

By default, preserves `Optional` types that affect a struct's synthesized memberwise initializer:

```swift
struct Foo {
    var bar: Optional<String>
}
```

With `var bar: Optional<String>`, `Foo`'s initializer is `init(bar: String?)`. If updated to `var bar String?`, `Foo`'s initializer would become `init(bar: String? = nil)`, which may be unexpected.

</details>
<br/>

## unusedArguments

Mark unused function arguments with `_`.

Option | Description
--- | ---
`--strip-unused-args` | Strip unused arguments: "unnamed-only", "closure-only" or "always" (default)

<details>
<summary>Examples</summary>

```diff
- func foo(bar: Int, baz: String) {
    print("Hello \(baz)")
  }

+ func foo(bar _: Int, baz: String) {
    print("Hello \(baz)")
  }
```

```diff
- request { response, data in
    self.data += data
  }

+ request { _, data in
    self.data += data
  }
```

```diff
- for (key, value) in dictionary {
    print(key)
  }

+ for (key, _) in dictionary {
    print(key)
  }
```

</details>
<br/>

## unusedDeclarations

Remove unused declarations.

Option | Description
--- | ---
`--preserve-decls` | Comma separated list of declaration names to exclude
`--unused-visibility` | Remove unused declarations at or below this visibility threshold: "public", "package", "internal" or "file" (default)

<details>
<summary>Examples</summary>

```diff
  struct Foo {
-     fileprivate var foo = "foo"
-     fileprivate var baz = "baz"
      var bar = "bar"
  }
```

</details>
<br/>

## unusedPrivateDeclarations

Remove unused private and fileprivate declarations.

*Note: unusedPrivateDeclarations rule is deprecated. Renamed to `unusedDeclarations`.*

## unwrap

Avoid wrapping simple expressions and declaration signatures that fit on a single line.

<details>
<summary>Examples</summary>

```diff
- func greet(
-     name: String
- ) -> String {
-     greeting(
-         for: name
-     )
+ func greet(name: String) -> String {
+     greeting(for: name)
  }
```

```diff
- extension Array
-     where Element: Equatable {
+ extension Array where Element: Equatable {
      var hasEqualEndpoints: Bool {
          first == last
      }
  }
```

```diff
- func distance(
-     to planet: Planet
- ) -> Planet {
+ func distance(to planet: Planet) -> Planet {
      ...
  }
```

```diff
- func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.
-     Distance
- {
+ func distance(to planet: AstronomyFoundation.Planet) -> AstronomyFoundation.Distance {
      ...
  }
```

```diff
- func explore(
-     planet: Planet =
-         .earth
- ) {
+ func explore(planet: Planet = .earth) {
      ...
  }
```

```diff
- struct SpaceshipView<
-     Content: View
- >: View {
+ struct SpaceshipView<Content: View>: View {
      ...
  }
```

```diff
- solarSystem =
-     SolarSystem(star: sun)
+ solarSystem = SolarSystem(star: sun)
```

```diff
- let distance = planet.distance(
-     to: sun
- )
+ let distance = planet.distance(to: sun)
```

</details>
<br/>

## urlMacro

Replace force-unwrapped `URL(string:)` initializers with the configured `#URL(_:)` macro.

Option | Description
--- | ---
`--url-macro` | For example: --url-macro "#URL,URLFoundation"

<details>
<summary>Examples</summary>

With `--url-macro "#URL,URLFoundation"`:

```diff
  import Foundation
+ import URLFoundation

- let url = URL(string: "https://example.com")!
+ let url = #URL("https://example.com")
```

```diff
- let url = try #require(URL(string: "https://example.com"))
+ let url = #URL("https://example.com")
```

</details>
<br/>

## validateTestCases

Ensure test case methods have the correct `@Test` attribute or `test` prefix.

<details>
<summary>Examples</summary>

```diff
  import Testing

  struct MyFeatureTests {
-     func testMyFeatureWorksCorrectly() {
+     @Test func myFeatureWorksCorrectly() {
          #expect(myFeature.worksCorrectly)
      }
  }
```

```diff
  import XCTest

  final class MyTests: XCTestCase {
-     func myFeatureWorksCorrectly() {
+     func testMyFeatureWorksCorrectly() {
          XCTAssertTrue(myFeature.worksCorrectly)
      }
  }
```

</details>
<br/>

## void

Use `Void` for type declarations and `()` for values.

Option | Description
--- | ---
`--void-type` | How Void types are represented: "Void" (default) or "tuple"

<details>
<summary>Examples</summary>

```diff
- let foo: () -> ()
+ let foo: () -> Void
```

```diff
- let bar: Void -> Void
+ let bar: () -> Void
```

```diff
- callback = { _ in Void() }
+ callback = { _ in () }
```

</details>
<br/>

## wrap

Wrap lines that exceed the specified maximum width.

Option | Description
--- | ---
`--max-width` | Maximum length of a line before wrapping. Defaults to "none"
`--list-wrap-threshold` | Line length triggering wrap for comma-separated lists, in addition to --max-width. Defaults to "none"
`--no-wrap-operators` | Comma-delimited list of operators that shouldn't be wrapped
`--asset-literals` | Formatting of color/image literals: "actual-width" or "visual-width" (default)
`--wrap-ternary` | Ternary expression wrapping: "default" (wrap if needed) or "before-operators"
`--wrap-string-interpolation` | Wrap string interpolation if it exceeds max width: "true" or "false" (default)

<details>
<summary>Examples</summary>

`--max-width 40`

```diff
- let foo = bar(baz: 1, quux: 2) + bar(baz: 3, quux: 4)
+ let foo = bar(baz: 1, quux: 2) +
+     bar(baz: 3, quux: 4)
```

</details>
<br/>

## wrapArguments

Align wrapped function arguments or collection elements.

Option | Description
--- | ---
`--wrap-arguments` | Function argument wrapping: "before-first", "after-first", "preserve" (default) or "disabled"
`--wrap-parameters` | Function call parameter wrapping: "before-first", "after-first", "preserve" or "disabled"
`--wrap-collections` | Collection literal element wrapping: "before-first", "after-first", "preserve" (default) or "disabled"
`--closing-paren` | Closing paren placement: "balanced" (default) or "same-line"
`--call-site-paren` | Closing paren placement at function call sites: "balanced" or "same-line"
`--wrap-return-type` | Function return type wrapping: "preserve" (default), "if-multiline" or "never"
`--wrap-conditions` | Conditional expression wrapping: "before-first", "after-first", "preserve" (default) or "disabled"
`--wrap-type-aliases` | Typealias wrapping: "before-first", "after-first", "preserve" (default) or "disabled"
`--wrap-generic-requirements` | Generic where clause requirement wrapping: "before-first", "after-first", "preserve" (default) or "disabled"
`--wrap-where-clause` | Generic where clause keyword wrapping: "preserve" (default), "if-multiline" or "never"
`--wrap-effects` | Function effects (throws, async) wrapping: "preserve" (default), "if-multiline" or "never"
`--wrap-string-interpolation` | Wrap string interpolation if it exceeds max width: "true" or "false" (default)
`--allow-partial-wrapping` | Allow partial argument wrapping: "true" (default) or "false"

<details>
<summary>Examples</summary>

**NOTE:** For backwards compatibility with previous versions, if no value is
provided for `--wrap-parameters`, the value for `--wrap-arguments` will be used.

`--wrap-arguments before-first`

```diff
- foo(bar: Int,
-     baz: String)

+ foo(
+   bar: Int,
+   baz: String
+ )
```

```diff
- class Foo<Bar,
-           Baz>

+ class Foo<
+   Bar,
+   Baz
+ >
```

`--wrap-parameters after-first`

```diff
- func foo(
-   bar: Int,
-   baz: String
- ) {
    ...
  }

+ func foo(bar: Int,
+          baz: String)
+ {
    ...
  }
```

`--wrap-collections before-first`:

```diff
- let foo = [bar,
             baz,
-            quuz]

+ let foo = [
+   bar,
    baz,
+   quuz
+ ]
```

`--wrap-generic-requirements before-first`:

```diff
- extension Foo where Bar: Baaz, Quux: Quuz {}
+ extension Foo where
+     Bar: Baaz,
+     Quux: Quuz {}
```

`--wrap-where-clause if-multiline`:

```diff
- extension Foo: Bar where Baaz: Quux,
+ extension Foo: Bar
+     where Baaz: Quux,
      Quuz: Corge {}
```

</details>
<br/>

## wrapAttributes

Wrap @attributes onto a separate line, or keep them on the same line.

Option | Description
--- | ---
`--func-attributes` | Placement for function @attributes: "prev-line", "same-line" or "preserve" (default)
`--type-attributes` | Placement for type @attributes: "prev-line", "same-line" or "preserve" (default)
`--stored-var-attributes` | Placement for stored var @attributes: "prev-line", "same-line" or "preserve" (default)
`--computed-var-attributes` | Placement for computed var @attributes: "prev-line", "same-line" or "preserve" (default)
`--complex-attributes` | Placement for complex @attributes: "prev-line", "same-line" or "preserve" (default)
`--non-complex-attributes` | List of @attributes to exclude from --complexattributes options

<details>
<summary>Examples</summary>

`--func-attributes prev-line`

```diff
- @objc func foo() {}

+ @objc
+ func foo() { }
```

`--func-attributes same-line`

```diff
- @objc
- func foo() { }

+ @objc func foo() {}
```

`--type-attributes prev-line`

```diff
- @objc class Foo {}

+ @objc
+ class Foo { }
```

`--type-attributes same-line`

```diff
- @objc
- enum Foo { }

+ @objc enum Foo {}
```

</details>
<br/>

## wrapCaseBodies

Wrap the bodies of inline switch cases onto a new line.

<details>
<summary>Examples</summary>

```diff
- case .foo: return bar
+ case .foo:
+     return bar
```

</details>
<br/>

## wrapClosureBodies

Wrap single-line closure bodies for configured functions onto multiple lines.

Option | Description
--- | ---
`--wrap-closure-bodies` | Comma-delimited list of functions whose closure bodies should wrap, or "always". Defaults to "Task,Task.detached"

<details>
<summary>Examples</summary>

The default `--wrap-closure-bodies Task,Task.detached` wraps Task closures.
Supply a comma-delimited list of function names to select other closures,
or use `--wrap-closure-bodies always` to wrap all closure bodies.
Names match by dotted-component suffix, so `Task` also matches `Swift.Task`.

```diff
- Task { await someOperation() }
+ Task {
+     await someOperation()
+ }
```

</details>
<br/>

## wrapConditionalBodies

Wrap the bodies of inline conditional statements onto a new line.

*Note: wrapConditionalBodies rule is deprecated. Use wrapIfStatementBodies, wrapGuardStatementBodies, or wrapIfExpressionBodies instead.*

## wrapDoBodies

Wrap the bodies of inline do and catch statements onto multiple lines.

<details>
<summary>Examples</summary>

```diff
- do { try performOperation() } catch { handleError(error) }
+ do {
+     try performOperation()
+ } catch {
+     handleError(error)
+ }
```

</details>
<br/>

## wrapEnumCases

Rewrite comma-delimited enum cases to one case per line.

Option | Description
--- | ---
`--wrap-enum-cases` | Enum case wrapping: "always" (default) or "with-values"
`--wrap-single-line-enum-cases` | Wrap comma-delimited enum cases following the opening brace: "true" or "false" (default)

<details>
<summary>Examples</summary>

```diff
  enum Foo {
-   case bar, baz
  }

  enum Foo {
+   case bar
+   case baz
  }
```

With `--wrap-single-line-enum-cases true`:

```diff
- package enum Action { case delete, suspend, resume }
+ package enum Action {
+     case delete
+     case suspend
+     case resume
+ }
```

</details>
<br/>

## wrapFunctionBodies

Wrap single-line function, init, and subscript bodies onto multiple lines.

<details>
<summary>Examples</summary>

```diff
- func foo() { print("bar") }
+ func foo() {
+     print("bar")
+ }
```

</details>
<br/>

## wrapGuardStatementBodies

Wrap the bodies of guard statements onto a new line.

<details>
<summary>Examples</summary>

```diff
- guard let foo = bar else { return baz }
+ guard let foo = bar else {
+     return baz
+ }
```

</details>
<br/>

## wrapIfExpressionBodies

Wrap the bodies of if expressions onto a new line.

<details>
<summary>Examples</summary>

```diff
- let foo = if condition { bar } else { baz }
+ let foo = if condition {
+     bar
+ } else {
+     baz
+ }
```

</details>
<br/>

## wrapIfStatementBodies

Wrap the bodies of if statements onto a new line.

<details>
<summary>Examples</summary>

```diff
- if foo { return bar }
+ if foo {
+     return bar
+ }
```

```diff
- if foo { return bar } else if baz { return qux } else { return quux }
+ if foo {
+     return bar
+ } else if baz {
+     return qux
+ } else {
+     return quux
+ }
```

</details>
<br/>

## wrapLoopBodies

Wrap the bodies of inline loop statements onto a new line.

<details>
<summary>Examples</summary>

```diff
- for foo in array { print(foo) }
+ for foo in array {
+     print(foo)
+ }
```

```diff
- while let foo = bar.next() { print(foo) }
+ while let foo = bar.next() {
+     print(foo)
+ }
```

</details>
<br/>

## wrapMultilineBodies

Wrap inline portions of multiline statement, declaration, closure and switch case bodies onto their own lines.

<details>
<summary>Examples</summary>

```diff
- if foo { bar()
+ if foo {
+     bar()
      baz()
  }
```

```diff
- values.map { value in bar(value)
+ values.map { value in
+     bar(value)
      baz(value)
  }
```

```diff
- case .foo: bar()
+ case .foo:
+     bar()
      baz()
```

</details>
<br/>

## wrapMultilineConditionalAssignment

Wrap multiline conditional assignment expressions after the assignment operator.

<details>
<summary>Examples</summary>

```diff
- let planetLocation = if let star = planet.star {
-     "The \(star.name) system"
- } else {
-     "Rogue planet"
- }
+ let planetLocation =
+     if let star = planet.star {
+         "The \(star.name) system"
+     } else {
+         "Rogue planet"
+     }
```

</details>
<br/>

## wrapMultilineFunctionChains

Wraps chained function calls to either all on the same line, or one per line.

<details>
<summary>Examples</summary>

```diff
  let evenSquaresSum = [20, 17, 35, 4]
-   .filter { $0 % 2 == 0 }.map { $0 * $0 }
    .reduce(0, +)

  let evenSquaresSum = [20, 17, 35, 4]
+   .filter { $0 % 2 == 0 }
+   .map { $0 * $0 }
    .reduce(0, +)
```

</details>
<br/>

## wrapMultilineStatementBraces

Wrap the opening brace of multiline statements.

<details>
<summary>Examples</summary>

```diff
  if foo,
-   bar {
    // ...
  }

  if foo,
+   bar
+ {
    // ...
  }
```

```diff
  func foo(
    bar: Int,
-   baz: Int) {
    // ...
  }

  func foo(
    bar: Int,
+   baz: Int)
+ {
    // ...
  }
```

</details>
<br/>

## wrapPropertyBodies

Wrap single-line property bodies onto multiple lines.

<details>
<summary>Examples</summary>

```diff
- var bar: String { "bar" }
+ var bar: String {
+     "bar"
+ }

- var foo: Int { didSet { bar() } }
+ var foo: Int {
+     didSet { bar() }
+ }
```

</details>
<br/>

## wrapSingleLineComments

Wrap single line `//` comments that exceed the specified `--max-width`.

<details>
<summary>Examples</summary>

`--max-width 40`

```diff
- // This is a long comment that exceeds the maximum column width
+ // This is a long comment that exceeds
+ // the maximum column width
```

</details>
<br/>

## wrapSingleLineStrings

Wrap single-line string literals that exceed the specified `--max-width`.

<details>
<summary>Examples</summary>

`--max-width 40 --indent-strings enabled`

```diff
- let message = "This is a long string that exceeds the maximum width"
+ let message = """
+     This is a long string that exceeds \
+     the maximum width
+     """
```

</details>
<br/>

## wrapSwitchCases

Wrap comma-delimited switch cases onto multiple lines.

<details>
<summary>Examples</summary>

```diff
  switch foo {
-   case .bar, .baz:
      break
  }

  switch foo {
+   case .foo,
+        .bar:
      break
  }
```

</details>
<br/>

## yodaConditions

Prefer constant values to be on the right-hand-side of expressions.

Option | Description
--- | ---
`--yoda-swap` | Swap yoda expression operands: "literals-only" or "always" (default)

<details>
<summary>Examples</summary>

```diff
- if 5 == foo,
+ if foo == 5,
-    nil != bar,
+    bar != nil,
-    .default == baaz,
+    baaz == .default,
  { ... }
```

</details>
<br/>
