---
sidebar_position: 1
title: clotainer - containers for agents
hide_title: true
sidebar_label: Get started
slug: /
---

<!-- README -->

## Requirements

- A Mac with Apple silicon and macOS 26 or later.
- Git, with `user.name` and `user.email` set in the global git config.
  Commits in the containers use the name of your GitHub profile when the GitHub CLI is signed in, and else `user.name`.
- Optional: Apple's `container` tool, to run a project in a Linux container. Install it from <https://github.com/apple/container/releases>. The app works without it, for example with projects in a Mac sandbox or in a VM. When **Container** is selected and the tool is missing, the **Sandbox** card in the **Overview** of each folder, and the page in place of VS Code, show **Download the Container Tool**, **Check Again** and **Ask Claude…**. **Check Again** starts the containers that waited for the tool.
- Optional: the GitHub CLI `gh`, to clone projects from GitHub.
- The VS Code app, to run a folder in a **Mac Sandbox**, the default for new projects, or on the **Mac**. Containers and VMs do not need it. **Before You Start** does not check it.
- Optional: Tart, to run a project in a macOS VM. Install it with `brew trust openai/tools; brew install openai/tools/tart`. **Before You Start** checks it. When **macOS VM** is selected and Tart is missing, the **Sandbox** card in the **Overview** of each folder, and the page in place of VS Code, show the same help: **Install with Homebrew**, **Tart Website**, **Check Again** and **Ask Claude…**. **Check Again** starts the VMs that waited for Tart.

When the app starts the first time, it checks these items and shows the missing ones on the page **Before You Start**.
Later starts show the page only when a required item is missing. **Install** runs the install in a terminal on the page. **Back** (⌘[) or **Continue** closes the page.
Click **Install** to install an item in a terminal, or **Download** to open its download page.
To check again, select **clotainer > Check Requirements…**.

## Install

1. Download [clotainer.dmg](https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg). Older versions are on the [releases page](https://github.com/cgrail/clotainer/releases).
2. Open the file and drag **clotainer** to **Applications**.
3. Start the app from **Applications**. macOS can refuse to run it from another folder.

## Update

**clotainer > About clotainer** shows the version that you have and links to the GitHub repository and to the commit of the release.
The app looks for a new version on GitHub when it starts and every 6 hours, and downloads it in the background.
To check now, select **clotainer > Check for Updates…**. A message at the bottom of the window shows the result.
When the new version is ready, **Update and Restart** shows at the top right of the window.
Click it to install the version and start the app again. This ends the open terminals and stops the containers, like when you quit the app.

After an update, the app deletes the container images that no folder uses, for example the ones of the old version. The open files, the layout and the terminal history of VS Code stay, and the VMs stay too.

If your macOS user cannot change the folder of the app, the button does not show, and **Check for Updates…** says so. Then install the new version by hand, like above.

## Where to go next

To open this documentation from the app, select **Help > clotainer Help** (⌘?).

- [Workspace and overview](overview.md): the workspace folder, the first start, and **Overview**, **Git** and **GitHub**.
- [Projects and worktrees](projects.md): **Home**, the sidebar and new worktrees.
- [Clone projects](clone.md): from GitHub or from another git host.
- [Tasks](tasks.md): Claude Code works on each task in its own worktree.
- [VS Code and the terminal](editor.md): the terminal, its tabs and the settings of the editor.
- [Sandboxes: Mac, containers and VMs](sandbox.md): where your code runs, and what it can reach.
- [Claude](claude.md): the chat, the sign-in and your Claude Code setup.
- [Settings](settings.md): all settings of the app.
