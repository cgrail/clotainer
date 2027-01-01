---
sidebar_position: 9
---

# Settings

Click **Settings** at the bottom of the sidebar, or select **clotainer > Settings…** (⌘,). The settings show in the main window as a list of pages. Click a page to open it. **Back** (⌘[) returns to the list.

## General

- **Folder**: the workspace folder. The default is `clotainer` in your home folder. **Select Workspace Folder…** selects another folder.
- **Default sandbox**: where a new project or group runs: **Mac Sandbox** (the default), **Container**, **macOS VM** or **Mac**. The projects and groups that you have now stay where they are. See [Sandbox](sandbox.md).
- **Open with GitHub Desktop opens**: the app that opens the links of github.com. See [Clone](clone.md).

## Appearance

- **Theme**: **System** (the default, follows macOS), **Light**, **Dark** or **Retro**, for the app, VS Code and the terminal. **Retro** is blue and light blue, like the start screen of an 8-bit home computer. VS Code changes between light and dark at once. **Retro** applies to VS Code when an editor starts again.
- **Accent color**: the color of buttons, links and selected items: **Ocean**, **Grape**, **Forest** or **Graphite**. The default is **Ocean**. **Retro** has its own colors.
- **Terminal colors**: **Dark** (the default) keeps the colors of your Ghostty settings, also when the app is light. **Same as the app** gives the terminal light colors in **Light** and blue colors in **Retro**.

## Editors

- **Open projects in**: VS Code or the terminal, for a folder that runs when you select it.
- **Terminal tabs on the left**: shows the tabs of the terminal in a column on the left.
- **Terminal**: the shell of the first tab of a folder. **fish · Container** (the default) stands for the shell of the sandbox: in a VM or a Mac sandbox, its own shell opens. See [the terminal](editor.md).
- **Assistant in VS Code**: **Claude Code** turns off the chat and the AI features that VS Code has built in, like Copilot. The Claude Code extension stays. **Copilot** keeps them. The default is **Claude Code**. The app writes `chat.disableAIFeatures` to the machine settings of the VS Code server, so it wins over your own VS Code settings.
- **Update branches after each fetch**: moves the branches forward to their upstream branches. Off by default.
- **Start when the app starts**: the app starts the editors of the last used worktrees in the background, so they are ready when you select them. The default is 3. The app remembers the last 4.
- **Stop editors not in use after**: the app stops an editor that you did not select for this time. The default is 30 minutes. If you select the editor again, it starts again with its open files.

## Containers

- **Read-only root file system**: turn it off when a tool must write outside the worktree and the home folder.
- **CPUs** and **Memory**: the limits of each container and VM. A project can have its own **Memory**.
- **Rebuild Image**: builds the images that your projects use again, for example for the newest Claude Code version. It downloads all parts again, so it can take some minutes.

The container settings apply when an editor starts again.

## Views

Drag **VS Code**, **Terminal**, **Git** and **GitHub** to change their order at the top of the window, or select **Move Up** or **Move Down** in the context menu. The shortcuts follow the order. **Overview** is always first, and **VM** comes after **VS Code**. Turn off the views that you do not use. A view that is off has no place at the top of the window and no shortcut, and the shortcuts of the views after it move one number down. A link in a card, like **Show All** in the history, still opens it.

## Home and Overview

These two pages set the cards and the buttons of **Home** and **Overview**. **Overview** also has **Buttons in Overview** and **Worktree Buttons in Overview**. Turn off the cards and the buttons that you do not use. Drag a card or a button to change its place, or select **Move Up** or **Move Down** in the context menu. **Folder Sizes** and **Open on Mac** always show after the other buttons of **Buttons in Overview**. **Refresh** on **Home** and **Update Automatically** in **Overview** have a fixed place, and you can turn them off. The branches still update as set before. The settings apply to all folders. An **Overview** shows only the cards that apply to its folder: for example, a group has only **Sandbox**, **Container** and **Network** after its **Folders**.

### Move a card

On **Home** and **Overview**, drag the title row of a card to move the card. The card moves to its new place at once, with a dotted border, and the other cards make room. Of a tall card, only the top shows until you drop it. Drop the card to keep the new order. Near the top or the bottom of the window, the page scrolls. To cancel, drag the card back to its old place. You can also select **Move Up** or **Move Down** in the context menu of the title row. The **Folders** card of a group and the cards on the page of a project have a fixed place.

### Edit the cards on the page

You can also hide and show the cards on **Home** and **Overview** themselves:

1. Click the pencil next to the title. In a group, click the button with the sliders. The title row of each card gets a **−**.
2. To hide a card, click its **−**. **Hidden Cards** at the top of the page lists it. Click **+** there to show it again.
3. Click the check mark next to the title.

You can also [move the cards](#move-a-card) during the edit. An empty card does not show on the page, so you can hide it only in **Settings**.

The app saves each change at once, in the same settings as above. A change in an **Overview** applies to all folders. **Hidden Cards** lists only the cards that apply to the folder. The buttons of the header change only in **Settings**.

### Collapse a card

Click the title of a card to show only the title. Click it again to show all of the card. The app keeps this after a restart. A change in an **Overview** or on the page of a project applies to all folders and projects. On **Home**, the title **Projects** collapses all projects together. A collapsed sandbox card shows the selected sandbox at the right.

## Network settings of a project

These settings are not in **Settings**, but in the **Sandbox** card of each project.

- **Network Access…** in **Edit** of the **Sandbox** card shows the network rules of the containers and VMs of a project in place of the page, and for a folder with a container its **Port Forwarding**. **Back** (⌘[) returns. Each change saves at once. **Full** is the default: all hosts are allowed, and the firewall is off. **Limited** is for people who know which hosts the project needs. It turns on the firewall, so installs, builds and tools can fail until you allow their hosts. **Limited** allows the hosts of the list, one host per line. Up to version 0.3 the settings had **Firewall** and **More allowed hosts** for all projects. They do not apply anymore: add such hosts to the list of each project. To turn the firewall off, select **Full**. A host does not include its subdomains. In a VM, `*.example.com` allows all subdomains of `example.com`. The firewall of a container skips these lines, because it allows exact host names only. **Allow package managers** adds the registries of npm, Yarn, pip, Cargo, Go, RubyGems, Maven, Gradle, Swift Package Manager, CocoaPods and Homebrew. It is on when you select **Limited** the first time. The rules apply when a container or VM starts again.
- **Forwarded ports** is gone: each container finds its servers, and **Port Forwarding** in **Network Access** of a folder sets its ports. The ports of this setting up to version 0.3 do not apply anymore.
