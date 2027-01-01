![](EditorExtension/Application/Assets.xcassets/AppIcon.appiconset/icon_256x256.png)

[![Rules Documentation](https://img.shields.io/badge/Rules_documentation-swiftformat%2einfo%2Frules-blue.svg)](https://swiftformat.info/rules)
[![Build](https://github.com/nicklockwood/SwiftFormat/actions/workflows/build.yml/badge.svg)](https://github.com/nicklockwood/SwiftFormat/actions/workflows/build.yml)
[![Codecov](https://codecov.io/gh/nicklockwood/SwiftFormat/graphs/badge.svg)](https://codecov.io/gh/nicklockwood/SwiftFormat)
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fnicklockwood%2FSwiftFormat%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/nicklockwood/swiftformat)
[![License](https://img.shields.io/badge/license-MIT-lightgrey.svg)](https://opensource.org/licenses/MIT)
[![Mastodon](https://img.shields.io/badge/mastodon-@nicklockwood@mastodon.social-636dff.svg)](https://mastodon.social/@nicklockwood)
[![PayPal](https://img.shields.io/badge/paypal-donate-00457C.svg)](https://www.paypal.com/cgi-bin/webscr?cmd=_s-xclick&hosted_button_id=9ZGWNK5FEZFF6&source=url)

Table of Contents
-----------------

- [What?](#what-is-this)
- [Why?](#why-would-i-want-to-do-that)
- [How?](#how-do-i-install-it)
    - [Command-line tool](#command-line-tool)
    - [Xcode source editor extension](#xcode-source-editor-extension)
    - [Xcode build phase](#xcode-build-phase)
    - [Swift Package Manager plugin](#swift-package-manager-plugin)
    - [Via Applescript](#via-applescript)
    - [VSCode plugin](#vscode-plugin)
    - [Sublime Text plugin](#sublime-text-plugin)
    - [Nova plugin](#nova-plugin)
    - [Git pre-commit hook](#git-pre-commit-hook)
    - [GitHub Actions](#github-actions)
    - [On CI using Danger](#on-ci-using-danger)
    - [Bazel build](#bazel-build)
    - [Docker](#docker)
    - [Prerelease Builds](#prerelease-builds)
- [Configuration](#configuration)
    - [Options](#options)
    - [Rules](#rules)
    - [Swift version](#swift-version)
    - [Config file](#config-file)
    - [Globs](#globs)
    - [Linting](#linting)
    - [Error codes](#error-codes)
    - [Cache](#cache)
    - [Project indexing](#project-indexing)
    - [Snapshot](#snapshot)
    - [File headers](#file-headers)
    - [Markdown formatting](#markdown-formatting)
- [FAQ](#faq)
- [Known issues](#known-issues)
- [Tip Jar](#tip-jar)
- [Credits](#credits)


What is this?
----------------

SwiftFormat is a code library and command-line tool for reformatting Swift code on macOS, Linux or Windows.

SwiftFormat goes above and beyond what you might expect from a code formatter. In addition to adjusting white space it can insert or remove implicit `self`, remove redundant parentheses, and correct many other deviations from the standard Swift idioms.


Why would I want to do that?
-----------------------------

Many programmers have a preferred style for formatting their code, and others seem entirely blind to the existing formatting conventions of a project (to the enragement of their colleagues).

When collaborating on a project, it can be helpful to agree on a common coding style, but enforcing that manually is tedious and error-prone, and can lead to arguments if some participants take it more seriously than others.

Having a tool to automatically enforce a common style eliminates those issues, and lets you focus on the behavior of the code, not its presentation.


How do I install it?
---------------------

That depends - There are several ways you can use SwiftFormat:

1. As a command-line tool that you run manually, or as part of some other toolchain
2. As a Source Editor Extension that you can invoke via the Editor > SwiftFormat menu within Xcode
3. As a build phase in your Xcode project, so that it runs every time you press Cmd-R or Cmd-B, or
4. As a Git pre-commit hook, so that it runs on any files you've changed before you check them in


Command-line tool
-------------------

**Installation:**

You can install the `swiftformat` command-line tool on macOS or Linux using [Homebrew](https://brew.sh/). Assuming you already have Homebrew installed, just type:

```bash
$ brew install swiftformat
```

To update to the latest version once installed:

```bash
$ brew upgrade swiftformat
```

Alternatively, you can install the tool on macOS or Linux by using [Mint](https://github.com/yonaskolb/Mint) as follows:

```bash
$ mint install nicklockwood/SwiftFormat
```

If you use Nix, you can add SwiftFormat to a `devShell` using `nixpkgs`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs = { nixpkgs, ... }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs { inherit system; };
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.swiftformat
        ];
      };
    };
}
```

If you need to pin SwiftFormat to a specific version in your `devShell`, you can use [`acevif/swiftformat-nix`](https://github.com/acevif/swiftformat-nix):

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    swiftformat-nix.url = "github:acevif/swiftformat-nix";
  };

  outputs = { nixpkgs, swiftformat-nix, ... }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs { inherit system; };
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          swiftformat-nix.packages.${system}.swiftformat_0_58_7
        ];
      };
    };
}
```

Replace `aarch64-darwin` with your system, and replace `swiftformat_0_58_7` with the version you want to install.

Or if you prefer, you can check out and build SwiftFormat manually on macOS, Linux or Windows as follows:

```bash
$ git clone https://github.com/nicklockwood/SwiftFormat
$ cd SwiftFormat
$ swift build -c release
```

Prebuilt command-line binaries are available from [GitHub Releases](https://github.com/nicklockwood/SwiftFormat/releases). As of 0.64.0, the repository no longer includes a prebuilt binary, and new releases are no longer distributed through CocoaPods.

Another option is to include the binary artifactbundle in your `Package.swift`:

```swift
.binaryTarget(
    name: "swiftformat",
    url: "https://github.com/nicklockwood/SwiftFormat/releases/download/0.64.0/swiftformat.artifactbundle.zip",
    checksum: "CHECKSUM"
),
``` 

If you would prefer not to use a package manager, you can build the command-line app manually:

1. open `SwiftFormat.xcodeproj` and build the `SwiftFormat (Application)` scheme.

2. Drag the `swiftformat` binary into `/usr/local/bin/` (this is a hidden folder, but you can use the Finder's `Go > Go to Folder...` menu to open it).

3. Open `~/.bash_profile` in your favorite text editor (this is a hidden file, but you can type `open ~/.bash_profile` in the terminal to open it).

4. Add the following line to the file: `alias swiftformat="/usr/local/bin/swiftformat --indent 4"` (you can omit the `--indent 4`, or replace it with something else. Run `swiftformat --help` to see the available options).

5. Save the `.bash_profile` file and run the command `source ~/.bash_profile` for the changes to take effect.

**Usage:**

If you followed the installation instructions above, you can now just type

```bash
$ swiftformat .
```

(that's a space and then a period after the command) in the terminal to format any Swift files in the current directory. In place of the `.`, you can instead type an absolute or relative path to the file or directory that you want to format.

**WARNING:** `swiftformat .` will overwrite any Swift files it finds in the current directory, and any subfolders therein. If you run it in your home directory, it will probably reformat every Swift file on your hard drive.

To use it safely, do the following:

1. Choose a file or directory that you want to apply the changes to.

2. Make sure that you have committed all your changes to that code safely in git (or whatever source control system you use).

3. (Optional) In Terminal, type `swiftformat --infer-options "/path/to/your/code/"`. This will suggest a set of formatting options to use that match your existing project style (but you are free to ignore these and use the defaults, or your own settings if you prefer).

    The path can point to either a single Swift file or a directory of files. It can be either be absolute, or relative to the current directory. The `""` quotes around the path are optional, but if the path contains spaces then you either need to use quotes, or escape each space with `\`. You may include multiple paths separated by spaces.

4. In Terminal, type `swiftformat "/path/to/your/code/"`. The same rules apply as above with respect to paths, and multiple space-delimited paths are allowed.

    If you used `--infer-options` to generate a suggested set of options in step 3, you should copy and paste them into the command, either before or after the path(s) to your source files.

    If you have created a [config file](#config-file), you can specify its path using `--config "/path/to/your/config-file/"`. Alternatively, if you name the file `.swiftformat` and place it inside the project you are formatting, it will be picked up automatically.

5. Press enter to begin formatting. Once the formatting is complete, use your source control system to check the changes, and verify that no undesirable changes have been introduced. If they have, revert the changes, tweak the options and try again.

6. (Optional) commit the changes.

Following these instructions *should* ensure that you avoid catastrophic data loss, but in the unlikely event that it wipes your hard drive, **please note that I accept no responsibility**.

**Using Standard Input/Output:**

If you prefer, you can use unix pipes to include SwiftFormat as part of a command chain. For example, this is an alternative way to format a file:

```bash
$ cat /path/to/file.swift | swiftformat --output /path/to/file.swift
```

Omitting the `--output /path/to/file.swift` will print the formatted file to Standard Output (stdout). You can also pass "stdout" explicitly as the output path:

```bash
$ cat /path/to/file.swift | swiftformat --output stdout
```

Or you can use `>` to specify the output path as follows:

```bash
$ cat /path/to/file.swift | swiftformat > /path/to/file.swift
```

If you do not supply an input file, SwiftFormat will automatically take its input from Standard Input (stdin), but will time-out if no input is received immediately and display the help screen. To make it explicit, pass "stdin" as the input path:

```bash
$ cat /path/to/file.swift | swiftformat stdin
```

When using stdin, SwiftFormat does not have access to the file path of the input, so features that rely on the file location (such as inserting the creation date into header comments, or detecting `.swiftformat` configuration files in the file path) will not work. To solve this, you can provide the file path using the `--stdin-path` argument:

```bash
$ cat /path/to/file.swift | swiftformat stdin --stdinpath /path/to/file.swift
```


Xcode source editor extension
-----------------------------

**Installation:**

Like the command-line tool, you can install the SwiftFormat for Xcode extension application via [Homebrew](https://brew.sh/). Assuming you already have Homebrew installed, type:

```bash
$ brew install --cask swiftformat-for-xcode
```

This will install SwiftFormat for Xcode in your Applications folder. Double-click the app to launch it, and then follow the on-screen instructions.

**NOTE:** The app should be correctly signed, but if you get a Gatekeeper warning when trying to open it you can bypass this by right-clicking (or control-clicking) the app and selecting `Open`.

To update to the latest version once installed use:

```bash
$ brew upgrade --cask swiftformat-for-xcode
```

Alternatively, if you prefer not to use Homebrew, you'll find the latest version of the SwiftFormat for Xcode application on the [GitHub Releases](https://github.com/nicklockwood/SwiftFormat/releases) page. Download and unpack the zip archive, then drag `SwiftFormat for Xcode.app` into your `Applications` folder.

**Usage:**

Once you have launched the app and restarted Xcode, you'll find a SwiftFormat option under Xcode's Editor menu. If the SwiftFormat menu does not appear [this thread](https://github.com/nicklockwood/SwiftFormat/issues/494) may help. 

You can configure the formatting [rules](#rules) and [options](#options) using the SwiftFormat for Xcode host application. There is currently no way to override these per-project, however, you can import and export different configurations using the File menu. You will need to do this again each time you switch projects.

The format of the configuration file is described in the [Config section](#config-file) below.

Before upgrading, choose **File > Save** to back up your settings. To include your saved formatting options, turn off **Infer Options Automatically** before saving. You can turn it back on after saving. If you switch back to an older version, repeat this backup first. Older versions cannot see changes saved in the new app group.

If macOS prevents the updated app from reading the old shared preferences, choose **File > Open** in SwiftFormat for Xcode and select the saved `.swiftformat` file. Turn **Infer Options Automatically** back on if you used it before.

**Note:** SwiftFormat for Xcode cannot automatically detect changes to an imported configuration file. If you update the `.swiftformat` file for your project, you will need to manually re-import that file into SwiftFormat for Xcode in order for the Xcode source editor extension to use the new configuration.


Xcode build phase
-------------------

**NOTE:** Adding this script will overwrite your source files as you work on them, which has the annoying side-effect of clearing the undo history. You may wish to add the script to your test target rather than your main target, so that it is invoked only when you run the unit tests, and not every time you build the app.

Alternatively, you might want to consider running SwiftFormat in [lint](#linting) mode as part of your normal build, and then running a formatting pass manually, or as part of a less-frequent build target (such as the tests).

### Using Swift Package Manager

To set up SwiftFormat as an Xcode build phase, do the following:

#### 1) Create a BuildTools folder and Package.swift

1. Create a folder called `BuildTools` in the same folder as your xcodeproj file
2. In this folder, create a file called `Package.swift`, with the following contents:
```swift
// swift-tools-version:5.1
import PackageDescription

let package = Package(
    name: "BuildTools",
    platforms: [.macOS(.v10_11)],
    dependencies: [
        .package(url: "https://github.com/nicklockwood/SwiftFormat", from: "0.64.8"),
    ],
    targets: [.target(name: "BuildTools", path: "")]
)
```
3. If you are running Xcode 11.4 or later, in the `BuildTools` folder create a file called `Empty.swift` with nothing in it. This is to satisfy a change in Swift Package Manager.

#### 2) Add a Build phase to your app target

1. Click on your project in the file list, choose your target under `TARGETS`, click the `Build Phases` tab
2. Add a `New Run Script Phase` by clicking the little plus icon in the top left
3. Uncheck the `Based on dependency analysis` checkbox
4. Drag the new `Run Script` phase **above** the `Compile Sources` phase, expand it and paste the following script:

    ```bash
    cd BuildTools
    SDKROOT=(xcrun --sdk macosx --show-sdk-path)
    #swift package update #Uncomment this line temporarily to update the version used to the latest matching your BuildTools/Package.swift file
    swift run -c release swiftformat "$SRCROOT"
    ```

You can also use `swift run -c release --package-path BuildTools swiftformat "$SRCROOT"` if you need a more complex script and `cd BuildTools` breaks stuff.

**NOTE:** You may wish to check BuildTools/Package.swift into your source control so that the version used by your run-script phase is kept in version control. It is recommended to add the following to your .gitignore file: `BuildTools/.build` and `BuildTools/.swiftpm`.

**NOTE (2):** If you are using Xcode 15 or later, make sure that the `ENABLE_USER_SCRIPT_SANDBOXING` (aka "User Script Sandboxing") option is set to NO, otherwise SwiftFormat won't be able to run correctly.

### Alternative: Locally installed SwiftFormat

Alternatively, you could use a locally installed swiftformat command-line tool instead by putting the following in your Run Script build phase:

```bash
if which swiftformat >/dev/null; then
  swiftformat .
else
  echo "warning: SwiftFormat not installed, download from https://github.com/nicklockwood/SwiftFormat"
fi
```

This is not recommended for shared projects however, as different team members using different versions of SwiftFormat may result in noise in the commit history as code gets reformatted inconsistently.

If you installed SwiftFormat via Homebrew on Apple Silicon, you might experience this warning:

> warning: SwiftFormat not installed, download from https://github.com/nicklockwood/SwiftFormat

That is because Homebrew on Apple Silicon installs the binaries into the `/opt/homebrew/bin`
folder by default. To instruct Xcode where to find SwiftFormat, you can either add
`/opt/homebrew/bin` to the `PATH` environment variable in your build phase

```bash
if [[ "$(uname -m)" == arm64 ]]; then
    export PATH="/opt/homebrew/bin:$PATH"
fi

if which swiftformat > /dev/null; then
  swiftformat .
else
  echo "warning: SwiftFormat not installed, download from https://github.com/nicklockwood/SwiftFormat"
fi
```

or you can create a symbolic link in `/usr/local/bin` pointing to the actual binary:

```bash
ln -s /opt/homebrew/bin/swiftformat /usr/local/bin/swiftformat
```

Swift Package Manager plugin
-----------------------------

You can use `SwiftFormat` as a SwiftPM command plugin.

**NOTE:** Swift 5.6 or higher is required. Add the package to your dependencies in your `Package.swift` file.

```swift
dependencies: [
    // ...
    .package(url: "https://github.com/nicklockwood/SwiftFormat", from: "0.64.8"),
]
```

The plugin will find an existing `.swiftformat` in your package root folder and honor it automatically.

### Trigger Plugin From Command-Line

```bash
swift package plugin --allow-writing-to-package-directory swiftformat
```

You can limit the formatting to a particular target with `--target` option.

You can also specify `SwiftFormat` arguments, e.g. `--swift-version`.

Example

```bash
swift package plugin --allow-writing-to-package-directory swiftformat --target MyLibrary --swift-version 5.6 --verbose
```

### Trigger Plugin From Xcode

In Xcode 14 you can trigger the command plugin execution for a Swift package or an Xcode project.

For an Xcode project the project's main directory will be processed and the `--target` option will be ignored.

You can also specify `SwiftFormat` arguments, e.g. `--swift-version`.

![Run plugin in Xcode 14](https://user-images.githubusercontent.com/4176826/179352584-db7f7f42-452c-4a42-a329-01b115a237a7.gif)

Via AppleScript
----------------

To run SwiftFormat on the frontmost Xcode document (project or workspace) you can use the following AppleScript:

```applescript
tell application "Xcode"
    set frontWindow to the first window
    set myPath to path of document of frontWindow
    do shell script "cd " & myPath & ";cd ..; /usr/local/bin/swiftformat ."
end tell
```

Some Apps you can trigger this from are [BetterTouchTool](https://folivora.ai), [Alfred](https://www.alfredapp.com) or [Keyboard Maestro](https://www.keyboardmaestro.com/main/). Another option is to define a QuickAction for Xcode via Automator and then assign a keyboard shortcut for it in the System Preferences.


VSCode integration
-------------------

If you prefer to use Microsoft's [VSCode](https://code.visualstudio.com) editor for writing Swift, SwiftFormat can be integrated using the [Run on Save](https://marketplace.visualstudio.com/items?itemName=emeraldwalk.RunOnSave) extension:

1. Install the SwiftFormat command-line tool
2. Install the VSCode extension: [Run on Save](https://marketplace.visualstudio.com/items?itemName=emeraldwalk.RunOnSave)
3. Add the following to your `.vscode/settings.json`:

```json
{
  "emeraldwalk.runonsave": {
    "commands": [
      {
        "match": "\\.swift$",
        "cmd": "swiftformat ${file}"
      }
    ]
  }
}
```

This will automatically format Swift files on save.


Sublime Text plugin
--------------------

If you prefer to use the [Sublime Text](https://www.sublimetext.com) editor, try the [Sublime-Swift-Format plugin](https://github.com/aerobounce/Sublime-Swift-Format) by [Aerobounce](https://github.com/aerobounce).


Nova plugin
-----------

If you prefer to use the [Nova](https://panic.com/nova) editor, try the [SwiftFormat extension](https://extensions.panic.com/extensions/org.padraig/org.padraig.SwiftFormat/) by [Pádraig Ó Cinnéide](https://mastodon.social/@PadraigOCinneide).


Git pre-commit hook
---------------------

1. Follow the instructions for installing the SwiftFormat command-line tool.

2. Install [git-format-staged](https://github.com/hallettj/git-format-staged).

3. Edit or create a `.git/hooks/pre-commit` file in your project folder. The .git folder is hidden but should already exist if you are using Git with your project, so open it with the terminal, or the Finder's `Go > Go to Folder...` menu.

4. Add the following line in the pre-commit file. The `{}` will be replaced automatically by the path to the Swift file being formatted:

    ```bash
    #!/bin/bash
    git-format-staged --formatter "swiftformat stdin --stdin-path '{}'" "*.swift"
    ```
    
    (Note that this example uses your locally installed version of SwiftFormat, not a separate copy in your project repository. You can replace `swiftformat` with the path to a copy inside your project if you prefer.)
    
5. enable the hook by typing `chmod +x .git/hooks/pre-commit` in the terminal.
 
The pre-commit hook will now run whenever you run `git commit`. Running `git commit --no-verify` will skip the pre-commit hook.

**NOTE:** If you are using Git via a GUI client such as [Tower](https://www.git-tower.com), [additional steps](https://www.git-tower.com/help/mac/faq-and-tips/faq/hook-scripts) may be needed.

**NOTE (2):** Unlike the Xcode build phase approach, git pre-commit hook won't be checked in to source control, and there's no way to guarantee that all users of the project are using the same version of SwiftFormat. For a collaborative project, you might want to consider a *post*-commit hook instead, which would run on your continuous integration server.

GitHub Actions
---------------------

1. SwiftFormat comes preinstalled on all macOS GitHub-hosted runners. If you are self hosting you will need to ensure SwiftFormat is installed on your runner.
2. Create a GitHub Actions workflow using SwiftFormat, passing the `--reporter github-actions-log` command line option. The following example action lints pull requests using SwiftFormat, reporting warnings using the GitHub Actions log.
```yaml
# Lint.yml
name: Lint
on: pull_request

jobs:
  Lint:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - name: SwiftFormat
        run: swiftformat --lint . --reporter github-actions-log
```

On CI using Danger
-------------------

To setup SwiftFormat to be used by your continuous integration system using [Danger](https://danger.systems/ruby/), do the following:

1. Follow the [`instructions`](https://danger.systems/guides/getting_started.html) to setup Danger.
2. Add the [`danger-swiftformat`](https://github.com/garriguv/danger-ruby-swiftformat) plugin to your `Gemfile`.
3. Add the following to your `Dangerfile`:

    ```ruby
    swiftformat.binary_path = "/path/to/swiftformat" # optional
    swiftformat.additional_args = "--indent tab --self insert" # optional
    swiftformat.check_format(fail_on_error: true)
    ```

    **NOTE:** It is recommended to add the `swiftformat` binary to your project directory to ensure the same version is used each time (see the [Xcode build phase](#xcode-build-phase) instructions above).


Bazel Build
-----------

If you use [Bazel](https://bazel.build/) to build your Swift projects and want to ensure that only properly formatted code is merged to your main branch, try [rules_swiftformat](https://github.com/cgrindel/rules_swiftformat). The repository contains Bazel rules and macros that format Swift source files using SwiftFormat, test that the formatted files exist in the workspace directory, and copy the formatted files to the workspace directory.


Docker
-----------

SwiftFormat publishes releases into [GitHub Packages](https://github.com/features/packages) Docker registry. To pull the image call:

```bash
$ docker pull ghcr.io/nicklockwood/swiftformat:latest
```

By default, the container runs `swiftformat .` Therefore, you need to provide a path either via an argument:

```bash
docker run --rm -v /local/source/path:/work ghcr.io/nicklockwood/swiftformat:latest /work
```

or by changing the working dir:

```bash
docker run --rm -v /local/source/path:/work -w /work ghcr.io/nicklockwood/swiftformat:latest
```

To check the installed SwiftFormat version:

```bash
docker run --rm ghcr.io/nicklockwood/swiftformat:latest --version
```

Linting example:

```bash
docker run --rm -v /local/source/path:/work ghcr.io/nicklockwood/swiftformat:latest /work --lint
```

Prerelease Builds
-----------------

***Prerelease builds are subject to breaking changes.***

New rules, options, and fixes are merged to the [`develop`](https://github.com/nicklockwood/SwiftFormat/commits/develop/) branch before being incorporated into an official release. You may want to use a prerelease version of SwiftFormat that includes the latest unreleased changes. See the [prerelease rules documentation](https://swiftformat.info/rules/prerelease) for a list of rules and changes not yet in a tagged release.

**Homebrew:**

The [Homebrew](https://brew.sh/) `--HEAD` option downloads, builds, and installs the latest changes from the `develop` branch. 

You can install a prerelease build via Homebrew by running:

```bash
$ brew install swiftformat --HEAD
```

**Nightly Builds:**

Nightly builds of the `develop` branch are available in the [calda/SwiftFormat-nightly](https://github.com/calda/SwiftFormat-nightly) repo. A new release is published every day, unless there have been no changes to `develop` since the last release. You can download executables for the latest nightly release [here](https://github.com/calda/SwiftFormat-nightly/releases/latest).

Commit SHAs on `develop` are unstable since that branch is occasionally rebased, but artifact URLs and tags in [calda/SwiftFormat-nightly](https://github.com/calda/SwiftFormat-nightly) are stable references that can be used from other repos or tools.

Configuration
-------------

SwiftFormat's configuration is split between **rules** and **options**. Rules are functions in the SwiftFormat library that apply changes to the code. Options are settings that control the behavior of the rules. 


Options
-------

The options available in SwiftFormat can be displayed using the `--options` command-line argument. The default value for each option is indicated in the help text.

Rules are configured by adding `--[option_name] [value]` to your command-line arguments, or by creating a `.swiftformat` [config file](#config-file) and placing it in your project directory.

A given option may affect multiple rules. Use `--rule-info [rule_name]` command for details about which options affect a given rule, or see the [rules documentation](https://swiftformat.info/rules).

You can configure options for specific files or code ranges by using `swiftformat:options` directive in comments inside your Swift file. To temporarily set one or more options inside a source file, use:

```swift
// swiftformat:options --indent 2 --allman true
```

To apply an options override only to a particular line, use the `:this`, `:next` or `:previous` modifiers:

```swift
let indexUrl: URL // swiftformat:options:this --preserve-acronyms url 

// swiftformat:options:next --semicolons inline
doTheThing(); print("Did the thing")
```

Unknown option names or values raise an error by default. Use `--unknown-options warn` to report them as warnings instead, or `--unknown-options ignore` to skip them silently. You can also use `--unknown-options warn/ignore` in your `.swiftformat` [config file](#config-file) to share a single configuration across SwiftFormat versions.


Rules
-----

SwiftFormat includes over 150 rules, and new ones are added all the time. An up-to-date list can be found at [swiftformat.info/rules](https://swiftformat.info/rules) along with documentation for how they are used.

The list of available rules can be displayed within the command-line app using the `--rules` argument. Rules can be either enabled or disabled. Most are enabled by default. Rules are marked with "(enabled by default)", "(disabled by default)", or "(deprecated)" when displayed using `--rules`.

You can use the `--rule-info [rule_name]` command to get information about a specific rule. Pass a comma-delimited list of rule names to get information for multiple rules at once, or use `--rule-info` with no argument for info on all rules.

You can disable rules individually using `--disable` followed by a list of one or more comma-delimited rule names, or enable opt-in rules using `--enable` followed by the rule names:

```bash
--disable redundantSelf,trailingClosures
--enable isEmpty
```

The `explicitSelfCapture` rule adds `[self]` when a closure body contains at least two explicit `self` references.
Use `--explicit-self-capture always` to add the capture for a single reference as well.

If you prefer, you can use multiple `--enable`/`--disable` arguments instead of using commas:

```bash
--disable indent
--disable linebreaks
--disable redundantSelf
```

Alternatively, you can use the line continuation character `\` to wrap a single argument over multiple line:

```bash         
--disable          \
    indent,        \
    linebreaks,    \
    redundantSelf
```

To avoid automatically opting-in to new rules when SwiftFormat is updated, you can disable all rules using:

```bash
--disable all
```

And then individually enable just the rules you want. Alternatively, use the`--rules` argument to *only* enable the rules you specify:

```bash
--rules indent,linebreaks
```

As above, you may include multiple `--rules` arguments, or use the line continuation character `\` to wrap the rules onto separate lines:

```bash
--rules redundantSelf
--rules         \
    indent,     \
    linebreaks
```

To see exactly which rules were applied to a given file, you can use the `--verbose` command-line option to force SwiftFormat to print a more detailed log as it applies the formatting. **NOTE:** running in verbose mode is slower than the default mode.

You can disable rules for specific files or code ranges by using `swiftformat:` directives in comments inside your Swift file. To temporarily disable one or more rules inside a source file, use:

```swift
// swiftformat:disable <rule1> [<rule2> [rule<3> ...]]
```

To enable the rule(s) again, use:

```swift
// swiftformat:enable <rule1> [<rule2> [rule<3> ...]]
```

To disable all rules use:

```swift
// swiftformat:disable all
```

And to enable them all again, use:

```swift
// swiftformat:enable all
```

To temporarily prevent one or more rules being applied to just the next line, use:

```swift
// swiftformat:disable:next <rule1> [<rule2> [rule<3> ...]]
let foo = bar // rule(s) will be disabled for this line
let bar = baz // rule(s) will be re-enabled for this line
```

You can also use `this` or `previous` to enable or disable rules for the current or previous line. There is no need to manually re-enable a rule after using the `next`, `this` or `previous` directives.

**NOTE:** The `swiftformat:enable` directive only serves to counter a previous `swiftformat:disable` directive in the same file. It is not possible to use `swiftformat:enable` to enable a rule that was not already enabled when formatting started.


Swift version
-------------

Most SwiftFormat rules are version-agnostic, but some are applicable only to newer Swift versions. These rules will be disabled automatically if the Swift version is not specified, so to make sure that the full functionality is available you should specify the version of Swift that is used by your project.

You can specify the Swift compiler version in one of two ways:

You can specify your project's Swift compiler version using the `--swift-version` command line argument. You can also add the `--swift-version` option to your `.swiftformat` file.

Another option is to add a `.swift-version` file to your project directory. This is a text file that should contain the minimum Swift version supported by your project, and is also supported by some other tools. Any `.swift-version` files always take precedence over the `--swift-version` argument.

Both the `.swift-version` file and the `--swift-version` option in a `.swiftformat` file are applied hierarchically; If you have submodules in your project that use a different Swift version, you can add separate swift version configurations for those directories.

If you don't specify a Swift version in either of these ways, SwiftFormat will use the `swift-tools-version` declared in your `Package.swift` file, if your project has one. SwiftFormat looks for this file in the directory containing each formatted file and in its parent directories, and uses the nearest one, so you don't need to run it from the root of the package. If the package also has version-specific manifests such as `Package@swift-5.9.swift`, the lowest version is used.

Swift language mode
-------------------

SwiftFormat also allows you to specify the Swift _language mode_ used by your project. This is distinct from the Swift compiler version. For example, you can use the Swift 6.0 compiler with either the Swift 5 language mode or the Swift 6 language mode. Some SwiftFormat rules will behave differently under different Swift language modes.

You can specify your project's Swift language mode using the `--language-mode` command line argument. You can also add the `--language-mode` option to your `.swiftformat` file.

If not specified, SwiftFormat uses the default language mode of the specified Swift compiler version. The default language mode in Swift 5.x and Swift 6.x is the Swift 5 language mode. If your project uses the Swift 6 language mode, you should specify `--language-mode 6`.


Config file
-----------

Although it is possible to configure SwiftFormat directly by using the command-line [options](#options) and [rules](#rules) detailed above, it is sometimes more convenient to create a configuration file, which can be added to your project and shared with other developers.

A SwiftFormat configuration file consists of one or more command-line options, split onto separate lines, e.g:

```
--allman true
--indent tab
--disable elseOnSameLine,semicolons
```

While formatting, SwiftFormat will automatically check inside each subdirectory for the presence of a `.swiftformat` file and will apply any options that it finds there to the files in that directory.

This allows you to override certain rules or formatting options just for a particular directory of files. You can also specify excluded files relative to that directory using `--exclude`, which may be more convenient than specifying them at the top-level:

```
--exclude Pods,Generated
```

The `--exclude` option takes a comma-delimited list of file or directory paths to exclude from formatting. Excluded paths are relative to the config file containing the `--exclude` command. The excluded paths can include wildcards, specified using Unix "Glob" syntax, as [documented below](#globs).

Build directories named `.build`, `Build` or `DerivedData` are excluded by default. To format files inside one of these directories, either pass the directory as an input path, or use the `--unexclude` option:

```
--unexclude Build
```

Config files named ".swiftformat" will be processed automatically, however, you can select an additional configuration file to use for formatting using the `--config "path/to/config/file"` command-line argument. A configuration file selected using `--config` does not need to be named ".swiftformat", and can be located outside of the project directory.

The config file format is designed to be edited by hand. You may include blank lines for readability, and can also add comments using a hash prefix (#), e.g.

```
# format options
--allman true
--indent tab # tabs FTW!

# file options
--exclude Pods

# rules
--disable elseOnSameLine,semicolons
```

You can create multiple configuration sections within a single `.swiftformat` file to apply different formatting options to different parts of your project. Each section should specify a `--filter` to determine which files the configuration applies to. Options in that section are used when formatting files that match the `--filter`, in addition to the base options in the file.

```
--enable indent
--indent 4

[Tests]
--filter **/Tests/**
--enable noForceUnwrapInTests
--enable noForceTryInTests
--indent 2
```

As well as a glob pattern, a `--filter` can match against the creation date recorded in a file's header comment, using `header-creation-date-after:`. The date must be given in `YYYY-MM-DD` format. This is useful for adopting a new rule in newly-created files only, without reformatting your existing code:

```
--swift-version 6.0

[New test files]
--filter header-creation-date-after:2026-08-31
--enable preferSwiftTesting
```

If you would prefer not to edit the configuration file by hand, you can use the [SwiftFormat for Xcode](#xcode-source-editor-extension) app to edit the configuration and export a configuration file. You can also use the swiftformat command-line-tool's `--infer-options` command to generate a config file from your existing project, like this:

```bash
$ cd /path/to/project
$ swiftformat --infer-options . --output .swiftformat
```

Globs
-----

When excluding files from formatting using the `--exclude` option, you may wish to make use of wildcard paths (aka "Globs") to match all files that match a particular naming convention without having to manually list them all.

SwiftFormat's glob syntax is based on Ruby's implementation, which varies slightly from the Unix standard. The following patterns are supported:

* `*` - A single star matches zero or more characters in a filename, but *not* a `/`.

* `**` - A double star will match anything, including one or more `/`.

* `?` - A question mark will match any single character except `/`.

* `[abc]` - Matches any single character inside the brackets.

* `[a-z]` - Matches a single character in the specified range in the brackets.

* `{foo,bar}` - Matches any one of the comma-delimited strings inside the braces.

Examples:

* `foo.swift` - Matches the file "foo.swift" in the same directory as the config file.

* `*.swift` - Matches any Swift file in the same directory as the config file.

* `foo/bar.swift` - Matches the file "bar.swift" in the directory "foo".

* `**/foo.swift` - Matches any file named "foo.swift" in the project.

* `**/*.swift` - Matches any Swift file in the project.

* `**/Generated` - Matches any folder called `Generated` in the project.

* `**/*_generated.swift` - Matches any Swift file with the suffix "_generated" in the project.


Linting
-------

SwiftFormat is primarily designed as a formatter rather than a linter, i.e. it is designed to fix your code rather than tell you what's wrong with it. However, sometimes it can be useful to verify that code has been formatted in a context where it is not desirable to actually change it.

A typical example would be as part of a CI (Continuous Integration) process, where you may wish to have an automated script that checks committed code for style violations. While you can use a separate tool such as [SwiftLint](https://github.com/realm/SwiftLint) for this, it makes sense to be able to validate the formatting against the exact same rules as you are using to apply it.

In order to run SwiftFormat as a linter, you can use the `--lint` command-line option:

```bash
$ swiftformat --lint path/to/project
```

This runs the same rules as format mode, and all the same configuration options apply, however, no files will be modified. Instead, SwiftFormat will format each file in memory and then compare the result against the input and report the lines that required changes.

The `--lint` option is similar to `--dry-run`, but `--lint` returns warnings for every line that required changes, and will return a nonzero error code (see [Error codes](#error-codes) below) if any changes are detected, which is useful if you want it to fail a build step on your CI server.

If you would prefer `--lint` not to fail your build, you can use the `--lenient` option to force SwiftFormat to return success in `--lint` mode even when formatting issues were detected.

```bash
$ swiftformat --lint --lenient path/to/project
```

By default, `--lint` will only report lines that require formatting, but you can use the additional `--verbose` flag to display additional info about which files were checked, even if there were no changes needed.

If you would prefer not to see a warning for each and every formatting change, you can use the `--quiet` flag to suppress all output except errors.

Lint warnings, and the `json` and `xml` reports, list each file by its absolute path. Use the `--relative-paths` flag to list paths relative to the current directory instead, which keeps CI logs and checked-in reports the same on every machine:

```bash
$ swiftformat --lint --relative-paths Sources
Sources/Foo.swift:12:1: error: (emptyBraces) Remove whitespace inside empty braces.
```

SwiftFormat colors its warnings and errors when they are written to a terminal. Use `--color always` to keep the colors when the output is piped or captured, for example in a CI log, or `--color never` to turn them off.

Sometimes you may wish to autoformat some rules, but only lint others. To do that, use the `--lintonly` option in your config file to specify rules that should only be applied in `--lint` mode:

```
--rules braces,indent
--lint-only trailingClosures,unusedArguments
```


Error codes
-----------

The swiftformat command-line tool will always exit with one of the following codes:

* 0 - Success. This code will be returned in the event of a successful formatting run or if `--lint` detects no violations.
* 1 - Lint failure. This code will be returned when running in `--lint` mode, or when autocorrecting in `--strict` mode, if the input requires formatting.
* 70 - Program error. This code will be returned if there is a problem with the input or configuration arguments.


Cache
------

SwiftFormat uses a cache file to avoid reformatting files that haven't changed. For a large project, this can significantly reduce processing time.

By default, the cache is stored in `~/Library/Caches/com.charcoaldesign.swiftformat` on macOS, or `/tmp/com.charcoaldesign.swiftformat` on Linux. Use the command-line option `--cache ignore` to ignore the cached version and re-apply formatting to all files. Alternatively, you can use `--cache clear` to delete the cache (or you can just manually delete the cache file).

The default cache is stored separately for each project. Formatting records are stored in the cache file. Source summaries and query tables used by [project indexing](#project-indexing) are stored in an adjacent `.index-tables` directory, split into partitions so an edit only rebuilds the affected parts of the index. Query tables are loaded only when needed, and body-only edits reuse tables when indexed declarations and references are unchanged. File-local indexes are stored separately in an `.index-files` directory, with one entry per source file. Unchanged caches are not rewritten.

Older caches are upgraded automatically. The previous `.index` source-summary file is removed after a project index has been successfully migrated. `--cache clear` removes all default cache formats, including their associated directories.

You can specify a custom cache file location by passing a path as the `--cache` option value. For example, `--cache project.cache` stores formatting records in `project.cache`, project indexes in `project.cache.index-tables`, and file-local indexes in `project.cache.index-files`. You might want to store these inside your project directory. Formatting records use relative paths and can be shared between users; project index partitions use absolute paths and are rebuilt when the project moves.


Project indexing
----------------

When formatting files from the command line, SwiftFormat can build an index of declarations in the surrounding project. This gives some rules information about code in other files, without compiling the project or requiring a successful build.

Project indexing is enabled automatically (`--project-index auto`, the default) when an enabled rule uses it. For example, it lets `redundantSelf` recognize members declared in extensions in other files, and lets `trailingClosures` convert labeled closure arguments when a project-defined function signature makes the conversion unambiguous.

SwiftFormat searches upwards from each input for a `Package.swift` file or a directory containing an `.xcodeproj` or `.xcworkspace`. If none is found, it uses the input directory, or the containing directory for a single file. It scans Swift files beneath that root and, for Xcode workspaces, beneath the directories of referenced projects. Hidden files, common build directories, and symbolic-link directories are skipped. Files outside the formatting inputs, including files excluded from formatting, may still be read for indexing. Only the selected formatting inputs are modified; when renaming identifiers, format all affected files together to keep declarations and references consistent.

Swift package modules are identified using the conventional `Sources/<target>` and `Tests/<target>` directory layout. For Xcode projects, SwiftFormat reads target membership from source build phases and synchronized source groups, including membership exceptions. Files shared by multiple targets are handled conservatively: cross-file information must be compatible across the file's targets before it is used.

The index is not a replacement for Swift's type checker. Call resolution is conservative and does not infer arbitrary receiver types. External APIs, inherited members, ambiguous overloads, and declarations whose target membership or visibility cannot be established may still require the workarounds described under [Known issues](#known-issues). Standard-input formatting and the Xcode Source Editor Extension do not build a project index.

Index summaries are stored in the regular [cache](#cache), avoiding repeated parsing of unchanged files. SwiftFormat still discovers and reads project files to validate cached summaries, so indexing adds overhead even when formatting only a few files. Changes to indexed declarations or target membership can also invalidate cached formatting for rules that use project information.

To disable indexing and use only the information available in each file, pass `--project-index disabled`:

```sh
swiftformat Sources --project-index disabled
```

Disabling indexing can improve performance for large projects, but removes the cross-file support described above. `--cache ignore` disables caching, not project indexing.


Snapshot
--------

Snapshot files let you adopt SwiftFormat incrementally. SwiftFormat automatically detects `.swiftformat-snapshot` files along each input path and uses the closest one for each file. Encountered snapshot files are logged alongside `.swiftformat` configuration files. Files whose contents match their snapshot are skipped. New and modified files are processed normally, but existing snapshot files are never modified automatically.

Use `--snapshot <path>` to use one specific snapshot instead of automatic discovery. Passing `--snapshot` without a path creates a `.swiftformat-snapshot` fallback at the common root of the inputs for files that do not already have an applicable snapshot. For a single directory input this is the directory itself, and for a single file input it is the containing directory. If multiple inputs do not share a project directory, an explicit path is required.

Unlike the cache, snapshot entries are not tied to a SwiftFormat version, rules, or options. Changing your configuration therefore does not cause unchanged files to be reformatted. Delete the snapshot file and run with `--snapshot` to capture a new snapshot.

The snapshot file uses paths relative to its own location where possible, so it can be checked into the project. SwiftFormat reports an error without modifying source files if an existing snapshot cannot be read or parsed, or uses an unsupported schema version. Snapshots cannot be used with standard input, `--output`, `--line-range`, or `--infer-options`. A missing snapshot cannot be created in dry-run mode.


File headers
-------------

SwiftFormat can be configured to strip or replace the header comments in every file with a template. The "header comment" is defined as a comment block that begins on the first nonblank line in the file, and is followed by at least one blank line. This may consist of a single comment body, or multiple comments on consecutive lines:

```swift
// This is a header comment
```

```swift
// This is a regular comment
func foo(bar: Int) -> Void { ... }
```

The header template is a string that you provide using the `--header` command-line option. Passing a value of `ignore` (the default) will leave the header comments unmodified. Passing `strip` or an empty string `""` will remove them. If you wish to provide a custom header template, the format is as follows:

For a single-line template: `--header "Copyright (c) 2017 Foobar Industries"`

For a multiline comment, mark linebreaks with `\n`: `--header "First line\nSecond line"`

You can optionally include Swift comment markup in the template if you wish: `--header "/*--- Header comment ---*/"`

If you do not include comment markup, each line in the template will be prepended with `//` and a single space.

It is common practice to include the file name, creation date and/or the current year in a comment header copyright notice. To do that, you can use the following placeholders:

* `{file}` - the name of the file
* `{year}` - the current year
* `{created}` - the date on which the file was created
* `{created.year}` - the year in which the file was created
* `{author.name}` - the name of the user who first committed the file
* `{author.email}` - the email of the user who first committed the file 

For example, a header template of:

```bash
--header "{file}\nCopyright (c) {year} Foobar Industries\nCreated by John Smith on {created}."
```

Will be formatted as:

```swift
// SomeFile.swift
// Copyright (c) 2019 Foobar Industries
// Created by John Smith on 01/02/2016.
```

**NOTE:** the `{year}` value and `{created}` date format are determined from the current locale and timezone of the machine running the script. `{author.name}` and `{author.email}` requires the project to be version controlled by git.


Markdown formatting
-------------------

SwiftFormat can format Swift code blocks inside Markdown files (`.md`). This is useful for keeping code examples in documentation, README files, and other markdown content properly formatted.

````diff
  ### Sample README
  
  This is a nice project with lots of cool APIs to know about, including:
  
  ```swift
  func foo(
- bar: Bar,
- baaz: Baaz
+     bar: Bar,
+     baaz: Baaz
  ) -> Foo { ... }
  ```
````

To format Swift code blocks in markdown files, use the `--markdown-files` option with either `strict` or `lenient`:

```bash
$ swiftformat . --markdown-files strict
$ swiftformat . --markdown-files lenient
```

Or add it to your `.swiftformat` config file:

```
--markdown-files strict
```

**Formatting modes:**

SwiftFormat supports two modes for handling markdown files:

- `lenient` (default): Ignores parsing errors in code blocks and continues formatting
- `strict`: Fails if any code blocks contain parsing errors

SwiftFormat's tokenizer is more permissive than the Swift compiler and typically only emits errors when encountering unbalanced scope tokens like `(` or `{`.

**Code block options:**

You can use `no-format` to prevent a code block from being parsed or formatted. This can be specified inline after the opening delimiter:

````md
```swift no-format
func example()
{
    doSomething()
}
```
````

Or as an HTML comment on the line before the code block (useful for markdown renderers that don't support the inline syntax):

````md
<!-- no-format -->
```swift
func example()
{
    doSomething()
}
```
````

You can also specify SwiftFormat command line options to configure the behavior of individual rules:

````md
```swift --indent 2
func example() {
  doSomething()
}
```

```swift --disable redundantSelf
func example() {
    self.doSomething()
}
```
````

FAQ
-----

*Q. How is this different from SwiftLint?*

> A. SwiftLint is primarily designed to find and report code smells and style violations in your code. SwiftFormat is designed to fix them. While SwiftLint can autocorrect some issues, and SwiftFormat has some support for [linting](#linting), their primary functions are different.


*Q. Can SwiftFormat and SwiftLint be used together?*

> A. Absolutely! The style rules encouraged by both tools are quite similar, and SwiftFormat even fixes some style violations that SwiftLint warns about but can't currently autocorrect.


*Q. What platforms does SwiftFormat support?*

> A. SwiftFormat works on macOS 10.13 (High Sierra) and above, and also runs on Ubuntu Linux and Windows.


*Q. What versions of Swift are supported?*

> A. The SwiftFormat framework and command-line tool can be compiled using Swift 5.3 and above, and can format programs written in Swift 4.x or 5. Swift 3.x is no longer actively supported. If you are still using Swift 3.x or earlier and find that SwiftFormat breaks your code, the best solution is probably to revert to an earlier SwiftFormat release, or enable only a small subset of rules. Use the `--swift-version` argument to enable additional rules specific to later Swift versions.


*Q. SwiftFormat made changes I didn't want it to. How can I find out which rules to disable?*

> A. If you run SwiftFormat using the `--verbose` option, it will tell you which rules were applied to each file. You can then selectively disable certain rules using the `--disable` argument (see below).


*Q. Why are chained calls sometimes indented differently?*

> A. By default, a chain aligns with a preceding line containing only closing parentheses, brackets or braces. Other code on that line, such as an inline trailing closure, causes an extra level of indentation. See the [`indent` rule's examples](https://github.com/nicklockwood/SwiftFormat/blob/develop/Rules.md#indent), including how `--xcode-indentation` affects this behavior.


*Q. People on my team have different SwiftFormat versions installed. How can we ensure consistent formatting?

> A. You can specify a `--min-version` argument in your project's .swiftformat` file to fail the build if developers attempt to use an older SwiftFormat version.


*Q. How can I modify the formatting rules?*

> A. Many configuration options are exposed in the command-line interface or `.swiftformat` configuration file. You can either set these manually, or use the `--infer-options` argument to automatically generate the configuration from your existing project.

> If there is a rule that you don't like, and which cannot be configured to your liking via the command-line options, you can disable one or more rules by using the `--disable` argument, followed by the name of the rules, separated by commas. You can display a list of all supported rules using the `--rules` argument, and their behaviors are documented above this section in the README.

> If you are using the Xcode source editor extension, rules and options can be configured using the [SwiftFormat for Xcode](#xcode-source-editor-extension) host application. Unfortunately, due to limitation of the Extensions API, there is no way to configure these on a per-project basis.

> If the options you want aren't exposed, and disabling the rule doesn't solve the problem, the rules are implemented in the file `Rules.swift`, so you can modify them and build a new version of the command-line tool. If you think your changes might be generally useful, make a pull request.


Q. I don't want to be surprised by new rules added when I upgrade SwiftFormat. How can I prevent this?

> A. You can use the `--rules` argument to specify an exclusive list of rules to run. If new rules are added, they won't be enabled if you have specified a `--rules` list in your SwiftFormat configuration.


*Q. Why can't I set the indent width or choose between tabs/spaces in the [SwiftFormat for Xcode](#xcode-source-editor-extension) options?*

> Indent width and tabs/spaces can be configured in Xcode on a per project-basis. You'll find the option under "Text Settings" in the Files inspector of the right-hand sidebar.


*Q. After applying SwiftFormat, my code won't compile. Is that a bug?*

> A. SwiftFormat should ideally never break your code. Check the [known issues](#known-issues), and if it's not already listed there, or the suggested workaround doesn't solve your problem, please [open an issue on GitHub](https://github.com/nicklockwood/SwiftFormat/issues).


*Q. Can I use SwiftFormat to lint my code without changing it?*

> A. Yes, see the [linting](#linting) section above for details.


*Q. Can I use the `SwiftFormat.framework` inside another app?*

> A. Yes, the SwiftFormat framework can be included in an app or test target, and used for many kinds of parsing and processing of Swift source code besides formatting. The SwiftFormat library is available via Swift Package Manager.

*Q. How to create own rule?*

> A. 1) Open `SwiftFormat.xcodeproj`; 2) Add a rule in `Sources/Rules/..`; 3) Add a test in `Tests/Rules/..`; 4) Add an example in `Sources/Examples.swift`; 5) Run all tests.

*Q. How do I run and debug the command line tool in Xcode while developing a new rule?*

> A. You can run the `swiftformat` command line tool via the `Swift Format (Command Line Tool)` scheme, and you can pass in arguments like `/path/to/my/code --config /path/to/my/config` as the `Arguments Passed On Launch` in Xcode's scheme editor. More instructions are available [here](https://github.com/nicklockwood/SwiftFormat/pull/1804#issuecomment-2263079432).

Known issues
---------------

* When using the Xcode Source Editor Extension, the SwiftFormat menu sometimes disappears from Xcode. If this happens, try moving or renaming Xcode temporarily and then changing it back. Failing that, the suggestions in [this thread](https://github.com/nicklockwood/SwiftFormat/issues/494) may help.

* The `enumNamespaces` rule replaces classes that have only static members with an `enum`. If the class is subclassed, or if there is code that depends on the class exposing certain runtime behaviors, this may break the program. To solve this you can either fix it on a per-case basis by adding a `// swiftformat:disable:next enumNamespaces` comment directive above the class declaration, or you can add `--enum-namespaces structs-only` to prevent the rule being applied to classes, or you can just disable the `enumNamespaces` rule completely.

* The `redundantVoidReturnType` rule can inadvertently alter the type signature for closures, for example in cases where the closure calls a `@discardableResult` function. To solve this you can either fix it on a per-case basis by adding a `// swiftformat:disable:next redundantVoidReturnType` comment directive to disable the rule for a specific call site, or you can add `--closure-void preserve` to your [configuration](#configuration) to disable the rule completely for closures (regular functions or methods aren't affected).

* The `propertyTypes` can introduce ambiguous code in certain cases when using `--property-types inferred`. For affected declarations, use `// swiftformat:disable:next propertyTypes`, or exclude static members and types with `--preserved-property-types`.

* When using the `initCoderUnavailable` rule, if an `init` that is marked as unavailable is overridden elsewhere in the program then it will cause a compilation error. The recommended workaround is to remove the override (which shouldn't affect the program behavior if the init was really unused) or use the `// swiftformat:disable:next initCoderUnavailable` comment directive to disable the rule for the overridden init (or just disable the `initCoderUnavailable` rule completely).

* When using the `extensionAccessControl` rule with the `--extension-acl on-extension` option, if you have public methods defined on an internal type defined in another file, the resultant public extension will no longer compile. The recommended solution is to manually remove the `public` modifier (this won't change the program behavior) or disable the `extensionAccessControl` rule.

* When using the `--self remove` option, the `redundantSelf` rule preserves required `self` references in autoclosure arguments of project-defined functions when project indexing is available. For external APIs or calls that cannot be resolved from the available project information, it may still remove required `self` references, changing the meaning of the code or causing it not to compile. Use the `--self-required` option to provide a comma-delimited list of methods to be excluded from the rule. The `expect()` function from the popular [Nimble](https://github.com/Quick/Nimble) unit testing framework is already excluded by default. If you are using the `--self insert` option then this is not an issue.

* The `acronyms` rule renames identifiers within each file without resolving references across the project. Renaming declarations visible outside the file can leave references inconsistent or alter references to external APIs. Use `--acronym-visibility fileprivate` to limit declaration renaming to file-local visibility, or exclude affected words with `--preserve-acronyms`.

* The `redundantOverload` rule replaces forwarding overloads with default arguments. Default arguments preserve ordinary calls but do not preserve the removed overload's function type when it is used as a function value. For example, a reference to a zero-argument overload cannot be replaced by a reference to a one-argument function with a default value. Use `// swiftformat:disable redundantOverload` around declarations whose overloads must remain available as function values.

* If you assign `SomeClass.self` to a variable and then instantiate an instance of the class using that variable, Swift requires that you use an explicit `.init()`, however, the `redundantInit` rule is not currently capable of detecting this situation in all cases, and may remove the `.init`. To work around this issue, use the `// swiftformat:disable:next redundantInit` comment directive to disable the rule for any affected lines of code (or just disable the `redundantInit` rule completely).

* The `--self insert` option recognizes locally declared members and, when project indexing is available, members declared in the same type or its extensions in other files. It still cannot recognize inherited members or members unavailable to the project index, so it cannot insert missing `self` references for those. Note that the reverse is not true: `--self remove` should remove *all* redundant `self` references.

* The `trailingClosures` rule can generate ambiguous code if a function has multiple optional closure arguments, or if multiple functions have signatures differing only by the name of the closure argument. SwiftFormat uses project indexing to convert labeled closure arguments when the call can be resolved to an unambiguous project-defined signature; ambiguous or unresolved calls are not automatically opted in. Calls without project context, including external APIs, remain limited to anonymous closure arguments by default. You can use the `--trailing-closures` and `--never-trailing` arguments to explicitly opt in or out of trailing closure support for specific functions.

* The `isEmpty` rule will convert `count == 0` to `isEmpty` even for types that do not have an `isEmpty` method, such as `NSArray`/`NSDictionary`/etc. Use of Foundation collections in Swift code is pretty rare, but just in case, the rule is disabled by default.

* The `preferForLoop` rule will convert `foo.forEach` to `for item in foo` even for types that do not conform to the `Sequence` protocol and cannot be used with a `for ... in` loop. There are no such types built in, but custom types may have this issue. If `foo` is a local variable, parameter or property declared with an explicit type, and that type declares its own `forEach` method in the project (or in the same file when project indexing is not available), the call is usually left unchanged, but not in every case (for example, not for a type nested in another type). Otherwise you can use `// swiftformat:disable:next preferForLoop` to exclude a specific call.

* The `preferForLoop` rule will convert `[foo, bar].forEach { ... }` to `for item in [foo, bar] { ... }`, but if `foo` and `bar` are implicitly unwrapped optionals, the loop variable will then be optional, which may not compile. The call is left unchanged if an element of the literal is a local variable, parameter or property declared with an explicit implicitly unwrapped type (like `@IBOutlet var label: UILabel!`) in the same file, or a property of the enclosing type declared elsewhere in the project, but not otherwise.

* If a file begins with a comment, the `stripHeaders` rule will remove it if it is followed by a blank line. To avoid this, make sure that the first comment is directly followed by a line of code.

* When running a version of SwiftFormat built using Xcode 10.2 on macOS 10.14.3 or earlier, you may experience a crash with the error "dyld: Library not loaded: @rpath/libswiftCore.dylib". To fix this, you need to install the [Swift 5 Runtime Support for Command Line Tools](https://support.apple.com/kb/DL1998). These tools are included by default in macOS 10.14.4 and later.

* If the project index cannot see the declaration of a generic closure typealias (e.g. `typealias ResultCompletion<T> = (Result<T, Error>) -> Void`) and you use that alias as a parameter type in a generic function (e.g. `func handle<T: Decodable>(_ completion: ResultCompletion<T>)`), the `opaqueGenericParameters` rule may update the function definition to use `some` syntax (e.g. `func handle(_ completion: ResultCompletion<some Decodable>)`). `some` syntax is not permitted in closure parameters, so this will no longer compile. Workarounds include spelling out the closure explicitly in the generic function (instead of using a `typealias`) or disabling the `opaqueGenericParameters` rule (e.g. with `// swiftformat:disable:next opaqueGenericParameters`).

* If compiling for macOS with Xcode 14.0 and configuring SwiftFormat with `--swift-version 5.7`, the `genericExtensions` rule may cause a build failure by updating extensions of the format `extension Collection where Element == Foo` to `extension Collection<Foo>`. This fails to compile for macOS in Xcode 14.0, because the macOS SDK in that version of Xcode [does not include](https://forums.swift.org/t/xcode-14-rc-cannot-specialize-protocol-type/60171) the Swift 5.7 standard library. Workarounds include using `--swift-version 5.6` instead, updating to Xcode 14.1+, or disabling the `genericExtensions` rule (e.g. with `// swiftformat:disable:next genericExtensions`).

* The `redundantEquatable` rule may incorrectly remove a `==` implementation that intentionally overrides a default `==` provided by another protocol. For example, `Strideable` provides a default `==` implementation derived from `distance(to:)`, and a type may override it with a custom `==`. SwiftFormat handles this case when the `Strideable` conformance is defined in the same file, but it cannot detect conformances in a different file, nor default `==` implementations provided by other protocols. As a workaround you can use the `// swiftformat:disable:next redundantEquatable` comment directive to disable the rule for the affected type (or just disable the `redundantEquatable` rule completely).

* The `inheritanceClauses` rule uses the [project index](#project-indexing) to identify the superclass of a class and the raw type of an enum, since both must be the first type in a comma-separated inheritance clause, and a raw type can't be part of a protocol composition. The rule is still applied if the project index is disabled, or if a type isn't found in it, but may then produce code that doesn't compile:
  * With `--inheritance-clauses comma-separated`, `class Foo: Bar & UIViewController` becomes `class Foo: Bar, UIViewController`, since the rule can't tell which of the types is the superclass. To fix this, move the superclass to the start of the inheritance clause.
  * With `--inheritance-clauses protocol-composition`, `enum Foo: ExternalRawType, Bar` becomes `enum Foo: ExternalRawType & Bar`. Standard types like `String` and `Int` are always recognized. For other raw types declared outside of the project, use `// swiftformat:disable:next inheritanceClauses`. This isn't necessary if the raw type is followed by a composition, like `enum Foo: ExternalRawType, Bar & Baaz`, which is left as-is.


Tip Jar
-----------

SwiftFormat is not a commercially-funded product, it's a labor of love given freely to the community. If you find it useful, please consider making a donation.

[![Donate via PayPal](https://www.paypalobjects.com/en_GB/i/btn/btn_donate_LG.gif)](https://www.paypal.com/cgi-bin/webscr?cmd=_s-xclick&hosted_button_id=9ZGWNK5FEZFF6&source=url)


Credits
------------

* [Cal Stephens](https://github.com/calda) - Numerous new formatting rules, options, fixes, and the SwiftFormat website
* [Facundo Menzella](https://github.com/facumenzella) - Several new formatting rules and options
* [Manny Lopez](https://github.com/mannylopez) - Several new formatting rules
* [Miguel Jimenez](https://github.com/miguel-jimenez-0529) - Several new SwiftUI-related formatting rules
* [Jon Parise](https://github.com/jparise) - Several new formatting rules
* [Vincent Bernier](https://github.com/vinceburn) - SwiftFormat for Xcode settings UI
* [Tristan Labelle](https://github.com/tristanlabelle) - Windows installer improvements
* [Eric Horacek](https://github.com/erichoracek) - Several new formatting rules and improvements
* [Anthony Miller](https://github.com/AnthonyMDev) - Improvements to wrap/indent logic
* [Wolfgang Lutz](https://github.com/Lutzifer) - AppleScript integration instructions
* [Saleem Abdulrasool](https://github.com/compnerd) - Windows build workflow
* [Hampus Tågerud](https://github.com/hampustagerud) - Git integration for fileHeader rule
* [Vikram Kriplaney](https://github.com/markiv) - SwiftFormat for Xcode icon and search feature
* [Benedek Kozma](https://github.com/cyberbeni) - Lint-only rules option
* [Tony Arnold](https://github.com/tonyarnold) - SwiftFormat for Xcode
* [Shingo Takagi](https://github.com/zizi4n5) - Several brace-related bug fixes
* [Alejandro Martínez](https://github.com/alexito4) - `redundantInit` rule
* [Ali Akhtarzada](https://github.com/aliak00) - Several path-related CLI enhancements
* [Yonas Kolb](https://github.com/yonaskolb) - Swift Package Manager integration
* [Balázs Kilvády](https://github.com/balitm) - Xcode lint warning integration
* [Arthur Semenyutin](https://github.com/vox-humana) - Docker image
* [Hyperphonic](https://github.com/hyperphonic0) - Xcode 12 compatibility for SwiftFormat
* [Maxime Marinel](https://github.com/bourvill) - Git pre-commit hook script
* [Romain Pouclet](https://github.com/palleas) - Homebrew formula
* [Aerobounce](https://github.com/aerobounce) - Homebrew cask and Sublime Text plugin
* [Juri Pakaste](https://github.com/juri) - Filelist feature
* [Jim Puls](https://github.com/puls) - Big Sur icon update
* [Jonas Boberg](https://github.com/bobergj) - Github actions log reporter
* [Mahdi Bchatnia](https://github.com/inket) - Linux build workflow
* [Marco Eidinger](https://github.com/MarcoEidinger) - Swift Package Manager plugin
* [Daniele Formichelli](https://github.com/danyf90) - JSON reporter
* [Nick Lockwood](https://github.com/nicklockwood) - Everything else

([Full list of contributors](https://github.com/nicklockwood/SwiftFormat/graphs/contributors?all=1))
