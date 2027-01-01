# clotainer: rules for agents

clotainer is a macOS app. It shows git projects and worktrees, and runs VS Code or a terminal for each worktree in its own Linux container. Read `docs/content/` for what the app does.

## Where code goes

- `WorkspaceCore/` is a Swift package. It holds all logic: git, containers, settings, parsers. Its tests are in `WorkspaceCore/Tests/WorkspaceCoreTests/`.
- `clotainer/` is the app target: SwiftUI views and `AppModel`. Views stay thin and call `WorkspaceCore`. If a view needs a decision, put the decision in `WorkspaceCore` and test it there.
- The Xcode project uses synchronized folders. A new file in `clotainer/` is part of the build without a project file edit. If the first build cannot find the new file, build again.
- Each source file stays under 300 lines. If a change makes a file longer, split it along a feature seam in the same change, like `AppModel+BranchSync.swift`.

## Checks

Run both before each commit. Both must be green.

1. Tests with coverage: `cd WorkspaceCore && swift test --enable-code-coverage`. Each logic file keeps 90% or more line coverage. To see it per file:
   `xcrun llvm-cov report "$(swift build --show-bin-path)/WorkspaceCoreTests.xctest/Contents/MacOS/WorkspaceCoreTests" -instr-profile "$(swift build --show-bin-path)/codecov/default.profdata"`
2. App build: build the scheme `clotainer` with the Xcode tools. The build needs `Vendor/GhosttyKit/GhosttyKit.xcframework`. If it is missing, run `scripts/get-ghostty.sh`.
3. No errors and no warnings in the app build and in `swift build` of `WorkspaceCore`. Read the warnings in the build log, also in files that the change did not touch, and fix them in the same change without a question. An incremental build shows only the warnings of the files it compiles.

A new or changed behavior gets one test that fails without the change. Git and container calls go through `FakeRunner` in the tests.

The developer runs the app and judges how it looks and feels. End each change with the list of checks for them to do by hand.

## Rules a change can break

- **Container image:** the image files are in `WorkspaceCore/Sources/WorkspaceCore/ImageFiles.swift`. If you change them, increase `ImageFiles.version`, and name the new version in the changelog. Put a new image file in its own `ImageFiles+<topic>.swift`, because `ImageFiles.swift` is near 300 lines. The image must build and start on each `LinuxSystem`, so use only packages that all of them have. The versions of **Tools** come from files that a container can write, so `ToolVersion` accepts only digits and dots. Scripts of the app run `/usr/local/bin/node`, not the version of the project.
- **Saved data:** `AppSettings` keys keep their names and meaning. A new key decodes with a default, so old settings files keep loading. The keys `firewallEnabled` and `extraAllowedHosts` of version 0.3 and older stay unread: **Network Access** of each project replaces them. The key `gitHost` stays unread too: the containers push only to `GitHubProjects.host` with the token of the GitHub CLI sign-in.
- **Old app name:** up to version 0.3 the app was Worktree Workspace. Keep the data move from `WorktreeWorkspace` and the container prefix `ww-`.
- **Deploy keys:** `AppSettings.gitAccess` decides how a sandbox signs in to GitHub. A project in `deployKeyRepositories` never gets the token of the GitHub CLI sign-in, also not after an error or in a group. A container can write `origin`, so the repository changes only when the user approves it. A private key stays in `deploy-keys`, which no sandbox can read, and goes only to its own folder: as a read-only mount to a container, never as a variable or an argument. `deployKeys` keeps a key until GitHub deleted it.
- **VS Code icon:** use the icon only with the words "Open in VS Code". It is a trademark of Microsoft.
- **Git on the Mac:** the containers can write the `.git` folder. Run git through `HostGit.arguments`, so the hooks of the project do not run on the Mac. Diffs use the options in `GitDiff.swift` without external programs.
- **Claude on the Mac:** text from a worktree can hold instructions. Give Claude no tools for it, like `WorkingChanges.claudeScript`. The chat of **Claude** (`ClaudeChat.script`) gets only the read tools and no MCP servers, and shows no images of an answer.
- **Folders without a container:** `LocalEditor` runs one `code serve-web` of the VS Code app on the Mac for all of them, behind the proxy at `/local`. Keep the folder trust of VS Code on there, and keep the token in a file with mode 0600, not in the arguments. A SIGINT to the CLI leaves its VS Code server running, so a stop ends all processes with the `local-editor` folder in their command line (`LocalEditor.stopAll`).
- **Mac sandbox:** `MacSandbox` runs a folder with `sandbox-exec` and denies all that `MacSandbox.profile` does not list. Do not add a service that acts for a program outside the sandbox, like LaunchServices, AppleEvents, the clipboard or `securityd.xpc`. A program in the sandbox can replace each file in its data by a link, so the app does not write there: `MacSandbox.startScript` does it in the sandbox. Of the temporary and cache folders in `/var/folders`, a sandbox writes only its own part (`MacSandbox.systemFolders`), because programs outside trust the rest. The sandboxes use the Claude Code folder of the containers (`MacSandbox.claudePath`), so a container can write there too. Give paths as parameters, never in the text of the profile. Each sandbox has its own token and its own web storage (`storageID`): with the cookie of `/local`, it could open a terminal without a sandbox. So a request to an editor uses no shared cookies. Secrets go to the server as variables, not as arguments. `MacSandboxTests` run the real `sandbox-exec`.
- **Tasks:** Claude Code of a `ProjectTask` runs in the sandbox of its worktree, without a permission mode of the app. The hooks (`ProjectTask.settings`) and Claude write the state and the report into `.clotainer` of the worktree. A sandbox can write there: read these files only with `ProjectFile`, show the texts only as plain text, and keep the replacement of changed files in `ProjectTask.prepare`, because changed hooks could run on the Mac after a switch of the sandbox. Keep `ProjectTask.command` short: a terminal takes at most 1024 bytes before its shell runs. So a follow-up goes into a new file (`ProjectTask.addFollowUp`). The app writes into an existing `.clotainer` only with `ProjectTask.replaceFile`, which follows no links. Do not type a text of the user into the terminal of a task: if Claude Code ended there, the shell would run it. The results of the build, the unit tests and the coverage come only from `ProjectTask.checkScript`, the `Stop` hook in the sandbox, and never from the report of Claude. The script runs only commands of the project files, in a POSIX shell, and always ends with 0. If you change `ProjectTask.settings`, `ProjectTask.checkScript` or `ProjectTask.prompt`, `prepare` writes the new files into the old worktrees at the next start. **Chat** (`ProjectTask.chat`) reads the saved conversation in the Claude Code folder, which a sandbox can write too: open it only on a path without links, and show no images of it. An attachment (`ProjectTask.attach`) is a normal file, never a link, because a link of a container could give it a secret of the Mac.
- **Merge of tasks:** `TaskMerge` makes all merges with `git merge-tree`, which changes no folder, and then moves the main checkout forward one time with `--ff-only`. Keep this order: a conflict must leave the main checkout and its files that are not committed as they are. The app pushes only when the user selected **Push**.
- **Command buttons:** the shells of the app report each command that succeeds or that the user stops with Ctrl-C (status 130) as a terminal title with `TerminalCommand.mark`, or `markIn` with the subfolder relative to the folder where the shell started (`FolderCommand`) (`fishInit`, `zshCommandReport` in `/etc/zshrc` of a VM, and the start files of `writeShellFiles` for zsh and bash on the Mac). The `.zshenv` of the app gives zsh back the `ZDOTDIR` of the user, so zsh still reads the start files of the user. Each program in the terminal can send such a title, so a button runs each command with Return only in a shell of a container, a VM or a Mac sandbox (`TerminalProfile.runs`). In a shell on the Mac, it runs only the commands of the project files, and only if the folder runs on the Mac: a container can write these files. It only types the other commands. Return goes as a key press (`pressReturn`): in the typed text, it would be part of the paste.
- **Project commands:** the names of scripts, makefile targets and schemes come from files that a container can write (`ProjectActions`). Put them into a command only with `TerminalCommand.quoted`, and leave out names with a line break. Read the files only with `ProjectFile.read`, and never run a tool like `make` to list the names. The label of a button (`FolderCommand.label`) comes from these files too, so its tooltip always shows the real command.
- **VS Code settings:** the machine settings of VS Code come from `EditorSettings`, the same for a container, a VM and a folder on the Mac. A value `NSNull` (`null` in `machine-settings.js`) removes a setting that the app set before.
- **Forwarded ports:** a program in the container writes the files that the relay and `xdg-open` give the app (`ContainerPortReport`). The Mac listens only on `127.0.0.1` and on ports from 1024 up, and opens only pages of forwarded servers in the container. `ServerPage` asks a new server for its page: it reads only the head of the answer and follows no redirect. The firewall of the container lets in TCP only from the gateway, the Mac. The setting `forwardedPorts` of version 0.3 and older stays unread: `portMappings` of each folder replaces it.
- **Links from web pages:** each web page can send an `x-github-client` link. `RepositoryLink` accepts only plain names of a github.com repository, and a clone starts only with **Clone** in **Clone from GitHub**. Only an address that the user types on **Home** can name another git host (`RepositoryLink(address:)`): only the schemes in `RepositoryLink.schemes`, no password, and git gets it after `--`.
- **Groups:** a `FolderGroup` is a folder in `~/Library/Application Support/clotainer/groups` with a link to each of its folders (`FolderGroup.writeLinks`, before each start). The links only work where the folders have the same path, so a container mounts all folders of the group (`EditorTarget.mounts`), and a VM links each shared folder to its path on the Mac (`TartVM.setupScript`). A group has no git data: it has no **Git** and no **GitHub** tab, and git calls must not run on its folder. A rename keeps the folder of the group in `FolderGroup.folder`, because the settings and the editor of the group use its path.
- **App updates:** `AppUpdate` installs only an app that fits `AppUpdate.requirement`: the bundle ID and the Developer ID of the team. It checks this again right before the install. A release with another certificate team or bundle ID, tag format (`v0.4.0`) or dmg name does not reach the installed apps.
- **Privacy:** a call to a public service sends only the data it needs, like the address for `rdap.org`.

## Design

The app looks like a professional tool of macOS: compact, calm and the same in all views. These rules apply to each new and changed view. If a rule and the Human Interface Guidelines of Apple disagree, ask the developer.

**Principles**

- The content comes first. Use space and alignment to group things. Do not put a card in a card, and add a border, a separator or a shadow only if the view is not clear without it. Only things that float over the page have a shadow.
- Consistency is more important than a special look for one view. First use a part that exists. If it does not fit, change the part for all views.
- Do not force each view into the same layout. A list, a form and a diff each keep the layout that fits them.

**Actions**

- Each page or group of actions has at most one main action. It is the only `.filled` button, in the accent color. In **Overview** it is **New Branch**, or **Push** if **New Branch** does not show.
- All other buttons with a border are `.outlined`, the default that `ContentView` sets. Tools that are only useful at times are `.quiet`, without a border. An icon alone is `.icon`, and a text button in the title row of a card is `.cardAction`. All are in `ButtonStyles.swift`.
- A delete has the role `.destructive`, which makes it red, and it is not next to the main action. It asks before it deletes.
- Actions that people use often show directly. Rare actions go into a **…** menu or a context menu.
- A title is one to three words, like **Fetch**. An optional explanation goes into the tooltip (`help`), not under the title. Information that people need to decide stays visible.

**Sizes and gaps**

- All sizes are in `Metrics`. Do not write a number for a height, a radius or a gap that has a name there. Native controls keep their own size.
- A button is 32 points high, or 24 with `.controlSize(.small)` in a row, a bar or next to a text field. A toolbar is 48 points high. Buttons have a radius of 8 points and cards of 12.
- The gap is 8 points in a group of controls, 16 between groups and 12 between cards. A page has a margin of 24.
- Each view works in a narrow and in a wide window. Use `ViewThatFits`: first move rare actions into a menu, then hide the titles of buttons. Do not cut the title of a button.

**Text**

- Use the text styles of the system, not sizes in points. Only icons have a size. The title of a page is `.title2` semibold, and the title of a card is `.headline`.
- Semibold is for titles and states, medium for buttons, and regular for the rest. Secondary text is `.secondary`, and smaller if it is under a title. Do not make it lighter than that.

**Icons and colors**

- Use SF Symbols with one color. Icons, counts and branch names in cards are gray.
- Colors come from `theme` or from the system, so that **Light**, **Dark** and **Retro** work. No gradients, and no color that only decorates.
- The accent color is for the main action, the selection, links and the icon of the page. Green is success, orange is a warning, red is an error or a delete. A color never says something alone: add an icon or a word.
- A link that opens the browser is blue and needs `.buttonStyle(.link)`.

**States**

- Each button shows when the pointer is over it, when it is pressed and when it is off. The shared styles do this. The tooltip of a button that is off says why.
- The progress shows in the button that started it: `ActionButton` shows a wheel in place of its icon, and the title stays. A view does not jump while it loads: keep the last state, or keep the place free.
- An icon without a title has a tooltip and an accessibility label. A new view keeps the keyboard shortcuts.
- Use the menus, dialogs and popovers of macOS.

**Shared parts**

- `PageHeader` and `PageIcon`, `OverviewToolbar`, `CardStack` with `CardHeader`, `SettingRow`, `NoticeBars` and `ReadyToast`.
- `ActionButton` (icon, title, count and wheel), `MenuLabel` (a menu needs it for its arrow), `CloseButton`, `CountBadge`, `RowIcon`, `chip()`, `FolderLine` and `FilterField`.

## Views

- Show information and settings as a view in the main window. A main view gets a place in the sidebar, like **Terminal** and **Settings** at its bottom. A sub view replaces the content of its parent view, like **Network Access**, **Chat** of a task, **Before You Start**, **Clone from GitHub** (also with only the repository of a link or of **Home**), **New Worktree**, the pages of **Settings** and the network log. **Back** (⌘[) and **Forward** (⌘]) in the toolbar go through the visited pages (`AppPlace`, `NavigationHistory`). A new page or sub view gets its value in `AppPlace`. A form, like **New Worktree**, is not in it: **Back** closes it (`AppModel.closeSubView`). Each sub view has its name and the pages above it in `AppModel.subViewPath`, which `SubViewBar` shows as breadcrumbs. A click on a view at the top of the window (`AppModel.show`) or on the selected row of the sidebar (`AppModel.showOverview`) closes the sub view.
- The header of a page is `PageHeader`: the icon, the name, the lines under it, and the controls at the right, like **Refresh** on **Home** and **Update Automatically** in **Overview**. A pencil after the title of **Home** and **Overview** edits the cards (`PageEditButton`). In a group, that button has sliders, because the pencil after its name opens **Edit Group**, like **Edit** in its **Folders** card. The branch in the header of **Overview** is a menu that switches the folder to another branch (`BranchMenu`).
- The actions of **Overview** are one row under the header, `OverviewToolbar`, without a card around it: the state of the branch, **Fetch**, **Push** and the button of the main branch, a separator, **Folder Sizes** and **Open on Mac**, and at the right **Check Out** and **New Branch**. In a narrow window, the actions in the middle move into the **…** menu, then the buttons show only their icons. A page with few actions has them at the right of its header. Do not make cards out of actions.
- Each card of **Home** and **Overview** is a `PageItem` of its `PageSection`, so a drag moves it, `PageEditButton` hides it, and **Settings** does both. Do not add a card outside of them. The content of a card is a `CardStack` with its `CardHeader` first, and the page gives it a `cardName`, so that a click on the title collapses the card. A drag of the header moves the card: the view of the card has `cardPlace`, and the page shows its cards in a `CardOrder`, and a header without `CardHeader` needs `cardHandle`.
- The icons of the sidebar are in one line, and the names in the next. Each row, also **Home** and the buttons at the bottom, uses `SidebarIcon` and the widths of `SidebarColumns`. A folder below its project starts under the name of the project, and a changed file under the name of its folder. Do not use `Label` or another width or spacing there.
- Settings in a card are rows of `SettingRow`: the labels are in one column and the values in the next. A label is at the first line of its value. The title of a group of rows is above them. A group with many settings first shows only their values, and **Edit** shows the controls, like `SandboxSettings`.
- Show git commits always as the git graph, with the lines and the pictures of the authors: `CommitGraphList` in a card, `CommitGraphRow` in another list. Do not make a plain text list of commits. `TaskGraph` in **Tasks** shows branches, with only a point for each commit. The view around it has `showsCommitDetails()`, so the details show under the pointer.
- A click on a row of a card shows what the row is about, without an **Open** button. A delete of a row is a trash button. Other actions of a row are in its context menu.
- Use a dialog (alert, confirmation, sheet) only to approve an action, like a delete. An error or a question shows as a bar at the top of the content (`NoticeBars`). Do not change the view because a background task ended: a toast at the bottom says so and offers the view (`ReadyToast`). An image shows large in the panel over the page (`TaskStore.imagePreview`). **Open Quickly** is a command palette and stays a sheet (⌘G), or the suggestions of the search field **Search** in the toolbar (`ToolbarSearch`).
- A view fills the main window, so its scroll bar is at the window edge. To keep rows narrow, give the scroll content margins, not the view a frame, like **Settings**.
- A terminal that runs a command, like an install or **Ask Claude…**, types the command into the shell on the Mac of the **Terminal** setting, fish by default (`TerminalSurfaceView(typing:in:)`). The shell stays when the command ends, and ↑ gives the command again. So a command line must work in zsh, bash and fish.

## Words

Write the name of the app always in lower case: clotainer. Where there is room, use "clotainer - containers for agents" (`AppFolders.title`).

UI text, docs and comments use Simplified Technical English: short sentences, active voice, simple words, one name for one thing. Write UI names in bold in docs, like **Overview**.

## Finishing a change

- **Changelog:** a change a user can see gets a line at the top of the newest section in `CHANGELOG.md`. Say what the app does now.
- **Documentation:** a new or changed feature, control or setting updates its page in `docs/content/`. After a change there, run `npm run build` in `docs`: it fails on a broken link. `README.md` has only the introduction, which the first page of the documentation also shows down to `## Documentation`. `DEVELOPMENT.md` has the development and the release of the app.
- **Backlog:** `todo.md` lists open items as `[ ]` and done items as `[x]`. Done items stay.
- **Version:** each commit raises `CURRENT_PROJECT_VERSION` in `Config/Version.xcconfig` by 1, in the same commit. `MARKETING_VERSION` changes only for a release: `scripts/make-dmg.sh` sets it. Set both only in this file, not in Xcode or in `project.pbxproj`.
- **Commit:** one item per commit, with an imperative subject of about 60 characters and no scope prefix. Push only when the developer asks.
