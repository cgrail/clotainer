# clotainer - containers for agents

Let Claude Code and other agents work on your code, without access to your personal files.
clotainer is a Mac app that runs VS Code, the terminal and your agents in sandboxes. An agent in it cannot read your documents, your photos, your messages or your other projects.

Each git project and each worktree gets its own sandbox and its own VS Code. So you and your agents work on many projects, branches and pull requests at the same time, all in one window.

**[Download clotainer for Mac](https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg)**

<div align="center">

[![Download clotainer for Mac. The logo: a robot with a laptop in a cage, with secret files and money outside of it](docs/content/images/logo.png)](https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg)

</div>

## Watch the video

See how clotainer runs each project in its own sandbox.

[![Watch the video: Run Claude Code in a sandbox for each project](https://img.youtube.com/vi/S--SMe6OHUU/maxresdefault.jpg)](https://youtu.be/S--SMe6OHUU)

## Features

- **Secure by default:** a new project runs in a **Mac Sandbox**. It starts in seconds and uses the tools that you have on your Mac.
  An agent in it cannot read your personal files, your other projects or the Keychain.
- **More protection when you need it:** a Linux container or a macOS VM keeps its system and its tools apart from your Mac.
  If you know which hosts a project needs, you can also limit its network to them.
- **No Docker:** for containers, the app uses Apple's free `container` tool.
  You do not need Docker Desktop or a Docker license, and you do not need to start a Docker app first.
- **No new sign-in:** the app uses the GitHub CLI `gh` that you already use.
  Clone your repositories with it, and the app uses its sign-in to list, clone, fetch and push.
  You do not sign in to the app, and you do not need a separate GitHub token.
- **Your editor and your agent:** open the project in VS Code with your favorite extensions, for example Claude Code or Codex.
  Or open a terminal in the sandbox. In a container, Claude Code is already installed.
- **Git and GitHub in one window:** see the changes and the git history of the worktree, and commit them.
  The GitHub page opens in the window and goes directly to the project, the branch or the pull request that you work on. A branch that is not on GitHub yet opens the project.
- **A live map of your repositories:** **Home** shows the commits and pull requests of the last day on GitHub as a git graph.
- **Always up to date:** the app fetches all projects when it starts, when it becomes active and every 5 minutes.
  The sidebar shows how many commits each branch is behind or ahead. One click, or a setting, moves the branches forward.
- **Worktrees in one click:** start a new branch for a feature, or check out a remote branch or a pull request.
  Each gets its own worktree and sandbox, so you work on many branches at the same time.
- **One window for all projects:** you do not search with ⌘Tab through many VS Code windows, terminal windows and browser tabs with pull requests.
  Select a worktree in the sidebar, and its editor, terminal, history and GitHub page are there.

**[Download clotainer for Mac](https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg)** (`.dmg`, for Apple silicon and macOS 26 or later)

**Home: what happened in your repositories.** **Live Map** shows the last 24 hours of one GitHub repository as a git graph.
The open pull requests are at the top, and each one has its own color. Below them are the newest commits and merges.
**Home** also shows the last commits of each project, and the newest branches and pull requests.

![The Home page of clotainer: the projects in the sidebar, and Live Map with the pull requests and commits of a repository](docs/content/images/home.png)

**The idea: one sandbox for each project.** VS Code and Claude Code run inside the sandbox of their project.
They cannot read your Downloads, your Photos or your other projects. A worktree, for example for a pull request, gets its own sandbox too.
You do not need Docker: a sandbox runs directly on your Mac, in a Linux container of Apple's `container` tool or in a macOS VM.

![A sketch of clotainer, containers for agents: each project and each worktree runs VS Code and Claude Code in its own sandbox, without access to your other files and projects](docs/content/images/overview.jpg)

**Sandbox: you select the protection.** The **Overview** of each folder compares the four options: how secure they are, what they need and what they protect.
**Mac Sandbox** is the default and fits most projects. Select **Container** for code that you do not trust, and **macOS VM** for tools like Xcode.
**Mac** has no sandbox, so use it only for your own code. Below the options are the settings, for example the tools and the network.

![The Sandbox card in Overview: Mac Sandbox, Container, macOS VM and Mac compared, with the settings and the use of the container below](docs/content/images/sandbox.png)

**Git: check what your agent changed.** The history is at the left, with the picture of each author.
Select a commit to see its changed files, and select a file to see its changes.
Changes that are not committed show above the history, and you can commit them there.

![The Git page of a project: the history with the pictures of the authors, the changed files of a commit and the diff of a file](docs/content/images/git.png)

## Download

**[Download clotainer for Mac](https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg)**

## Documentation

Read the [documentation](https://grails.de/clotainer/): how to start, all features and the settings.

## Development

To build, test and release the app, read [DEVELOPMENT.md](DEVELOPMENT.md).
