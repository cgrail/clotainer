# Script: clotainer in 3:35

About 370 spoken words. This fits your speed in the last video (115 words per minute) and leaves time for the clicks. Record each scene on its own, and do a scene again if it does not work. Read the words aloud one time first, and change what does not sound like you.

## Before you record

- Use a small npm project that is cloned and installed, with a short README. The script calls it `my-app`. Do not use a private project: the last video showed an SSH login and names from one.
- Have a second project next to it, called `other-project`.
- Sign in to Claude Code in the Mac sandbox, and run `gh auth login`.
- Pick a small public repository with an open pull request for scenes 5 and 6. Create its worktree one time first, so the image and the container start fast. Then remove the worktree.
- Close all other apps and browser tabs, and turn on Do Not Disturb.
- Hide private repositories: **Home** and the sidebar show their names.
- Make the text in VS Code and the terminal larger.
- Put the camera picture at the bottom right, and check in each scene that it covers no button and no text that you talk about.
- Record 10 seconds and listen to them. The last video was too quiet.

## Scenes

### 1. The problem (0:00–0:25)

**Screen:** the terminal of `my-app`. Type `ls ../other-project`. macOS refuses it. Then show Claude Code in the same terminal, with the question "What is in my Downloads folder?" already answered: it cannot read it.

> This terminal belongs to one project. If I try to open the project next to it, macOS says no.
> Claude Code runs in the same sandbox. I ask it what is in my Downloads folder, and it can't read that either.
> I'm Christian, and this is clotainer.

### 2. One window (0:25–0:50)

**Screen:** click two or three projects in the sidebar, then stop on **Home**.

> clotainer is a free Mac app that puts all your git projects in one window. Each project has its own VS Code, its own terminal, its git history and its GitHub page.
> You don't search through ten VS Code windows anymore. You just click the project.

### 3. Choose a sandbox (0:50–1:20)

**Screen:** `my-app`, **Overview**, the **Sandbox** card. Point at each option when you name it.

> For each project, I choose where it runs. The Mac Sandbox is the default. It starts in seconds and uses the tools I already have.
> For code I don't trust, I take a Linux container. That needs no Docker: it uses Apple's own container tool.
> And if I need a separate macOS, there is a virtual machine.

### 4. Let Claude work (1:20–2:00)

**Screen:** `my-app`, **VS Code**. Ask Claude Code for a small change in the README. Cut the wait. Open **Git**, show the diff, click **Write with Claude, Commit and Push**.

> This is the real VS Code, with my extensions. I ask Claude for a small change, and I let it work. It can only change the files of this project.
> In the Git view, I see exactly what it changed. If I don't like it, I discard it.
> If I like it, Claude writes the commit message, and one click commits and pushes.

### 5. Work on a pull request (2:00–2:35)

**Screen:** `…` next to the project, **New Worktree**, **Pull Request**. Pick one, select **Container**, click **Create**. Cut the wait. Show the two rows in the sidebar.

> Now a pull request comes in. I don't stop my work. I check it out into its own worktree, and this one runs in a container.
> It has its own files, its own VS Code and its own terminal. My main branch stays as it is, and I can work on both at the same time.

### 6. The pull request on GitHub (2:35–2:50)

**Screen:** the new worktree, **GitHub**. The page of the pull request opens. Load it one time before you record.

> And when I click GitHub, it opens the pull request of this branch. So I read the discussion right next to the code.

### 7. What the sandbox does not do (2:50–3:15)

**Screen:** **Overview** of the worktree, the settings of the container, then **Network Access…**.

> To be clear about the limits: the sandbox protects your files. By default, the network is open, and an agent can push with your GitHub sign-in.
> In a container, you can limit the network to the hosts you allow.

### 8. The end (3:15–3:35)

**Screen:** the README on GitHub with the download link. Stay on it until the end.

> clotainer is free, and the code is on GitHub. You need a Mac with Apple silicon and macOS 26. The download link is below. Try it, and tell me in the comments what is missing.

## Not in this video

**Refresh**, the command buttons, port forwarding, **Disk Space**, **Folder Sizes**, the search and the build from source. Each can be a short video of its own.

## After the edit

- Watch the video one time in full size, and look for private data: names, servers, tokens and browser tabs.
- Set the sound to about -14 LUFS.
- Change the chapter times below. Each chapter needs 10 seconds or more.
- Correct the captions: YouTube wrote "cloud code", "code gra" and "Rail Skill" in the first video.
- A new upload has a new link. Change it in `README.md`; the documentation takes it from there.

## YouTube text

**Title:** Stop Claude Code from Reading Your Whole Mac | clotainer - containers for agents

**Thumbnail:** the terminal with "Operation not permitted", large, and the words "Access denied".

**Description:**

```text
Claude Code can read far more on your Mac than the project it works on. clotainer gives each project its own VS Code and terminal in its own sandbox, so an agent in one project cannot read the others.

Download (free): https://github.com/cgrail/clotainer/releases/latest/download/clotainer.dmg
Documentation: https://grails.de/clotainer/
Source: https://github.com/cgrail/clotainer

What you get:
• A sandbox for each project: Mac Sandbox (the default), a Linux container or a macOS VM
• No Docker: containers use Apple's own container tool
• The real VS Code with your extensions, like Claude Code or Codex
• Git history, diffs and GitHub pages in the same window
• Worktrees for branches and pull requests, so you can work on several at once

What it does not do: by default, the network is open, and an agent can push with your GitHub sign-in. In a container, you can limit the network to the hosts you allow.

You need a Mac with Apple silicon and macOS 26 or later. The default Mac Sandbox needs the VS Code app.

0:00 One project cannot read another
0:25 All projects in one window
0:50 Choose a sandbox
1:20 Let Claude work, then review and commit
2:00 A pull request in its own worktree
2:35 The pull request on GitHub
2:50 What the sandbox does not protect
3:15 Download

What is missing? Tell me in the comments.

#ClaudeCode #macOS #VSCode
```
