# Script: Code Grail in 2½ minutes

About 350 spoken words. Record each scene on its own, and do a scene again if it does not work. Read the words aloud one time first, and change what does not sound like you.

## Before you record

- Use a small npm project that is cloned and installed, with a short README. The script calls it `my-app`.
- Have a second project next to it, called `other-project`.
- Sign in to Claude Code in the Mac sandbox, and run `gh auth login`.
- Pick a repository with an open pull request for scene 5. Create its worktree one time first, so the image and the container start fast. Then remove the worktree.
- Close all other apps, turn on Do Not Disturb, and make the text in VS Code and the terminal larger.
- Hide private repositories: **Home** and the sidebar show their names.

## Scenes

### 1. The problem (0:00–0:20)

**Screen:** the terminal of `my-app` in Code Grail. Type `ls ../other-project`. macOS refuses it.

> I let Claude work on many projects at the same time. But I don't want it to read everything on my Mac.
> So here, it can't. This terminal belongs to one project. If I try to open the project next to it, macOS says no.
> I'm Christian, and this is Code Grail.

### 2. One window (0:20–0:40)

**Screen:** click two or three projects in the sidebar, then stop on **Home**.

> Code Grail is a free Mac app that puts all your git projects in one window. Each project has its own VS Code, its own terminal, its git history and its GitHub page.
> You don't search through ten VS Code windows anymore. You just click the project.

### 3. Clone and choose a sandbox (0:40–1:05)

**Screen:** **Home**, then **Clone…** on a repository. Click each sandbox option one time, go back to **Mac Sandbox**, click **Clone**.

> When I clone a project, I choose where it runs. The Mac Sandbox is the default. It starts in seconds and uses the tools I already have.
> For code I don't trust, I take a Linux container. That needs no Docker: it uses Apple's own container tool. And if I need a separate macOS, there is a virtual machine.

### 4. Let Claude work (1:05–1:45)

**Screen:** `my-app`, **VS Code**. Ask Claude Code for a small change in the README. Cut the wait. Open **Git**, show the diff, click **Write with Claude, Commit and Push**.

> This is the real VS Code, with my extensions. I ask Claude for a change, and it works only on the files of this project.
> In the Git view, I see exactly what it changed. If I don't like it, I discard it. If I like it, Claude writes the commit message, and one click commits and pushes.

### 5. Work on a pull request (1:45–2:10)

**Screen:** `…` next to a project, **New Worktree**, **Check Out Pull Request**. Pick one, select **Container**, click **Create**. Show the two rows in the sidebar.

> Now a pull request comes in. I don't stop my work. I check it out into its own worktree, with its own sandbox.
> My main branch stays as it is, and I can work on both at the same time. When I'm done, I remove the worktree.

### 6. What the sandbox does not do (2:10–2:25)

**Screen:** **Overview**, the **Sandbox** card with **Show More** open.

> To be clear about the limits: the sandbox protects your files. By default, the network is open, and an agent can push with your GitHub sign-in.
> In a container, you can limit the network to the hosts you allow.

### 7. The end (2:25–2:35)

**Screen:** the README on GitHub with the download link.

> Code Grail is free, for Macs with Apple silicon and macOS 26. The download link is below. Try it, and tell me what is missing.

## YouTube text for the short video

**Title:** Run Claude Code in a sandbox for each project: Code Grail for Mac

**Description:**

```text
Code Grail is a free Mac app that puts all your git projects in one window. Each project gets its own VS Code and terminal, in its own sandbox: on your Mac, in a Linux container or in a macOS VM.

Download: https://github.com/cgrail/code-grail/releases/latest/download/CodeGrail.dmg
Documentation: https://grails.de/code-grail/
Source: https://github.com/cgrail/code-grail

You need a Mac with Apple silicon and macOS 26 or later. The default Mac Sandbox needs the VS Code app.

0:00 One project cannot read another
0:20 All projects in one window
0:40 Clone and choose a sandbox
1:05 Let Claude work, then review and commit
1:45 A pull request in its own worktree
2:10 What the sandbox does not protect
2:25 Download
```

Change the chapter times after the edit. Correct the captions too: YouTube wrote "cloud code", "code gra" and "Rail Skill" in the first video.
