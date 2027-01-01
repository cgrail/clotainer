---
sidebar_position: 5
---

# Tasks

**Tasks** is a list of work for Claude Code. Each task gets its own worktree, so many tasks can run at the same time.
The card is on the page of a project, and in **Overview** of the main checkout.

## Start a task

1. Type what you want in **Describe a task**.
2. To add photos, click the photo button, or drop image files on the card. Click a photo to remove it.
3. If you want pictures of the result, select **Screenshots**.
4. Press Return or Tab. The field is then empty for the next task.

The app makes a branch with a name from the first words of the task, like `add-a-login-page`. The branch starts at the last commit of the main checkout.
The new worktree runs in the default sandbox of the project. When the sandbox runs, Claude Code starts in the terminal of the worktree.
Claude Code uses the permission mode of your own settings. If it asks before each change, the task waits for your answer.
Each task in a container or a VM needs its own memory, see [Sandboxes](sandbox.md).

## See the state of a task

- A wheel: the sandbox starts, or Claude Code works.
- A question mark: Claude Code waits for you. The line under the task shows the question, if Claude wrote one.
- A check mark: the task is ready. The line under the task says what Claude did.
- A pause sign: Claude Code does not run, for example after a restart of the app.
- A warning sign: the start failed. The line under the task says why.

A ready task shows **Build OK**, **Tests OK** and the test coverage, if the project has them. Claude Code reports these results. The app does not run the build or the tests again.
Under the task are the screenshots, if Claude could make them. Click one to show it in the Finder. A container has no browser of its own, so Claude often cannot make screenshots there.

Click a task to show its worktree with the terminal of Claude Code. There you can answer a question, or ask for a change.
Right-click a task for **Show VS Code** and **Start Again**. **Start Again** opens a new Claude Code, which continues from the changes in the worktree.
The trash button removes the task from the list. Its worktree stays. If you remove the worktree, the app also removes the task.

The idle stop does not stop a sandbox while Claude Code works or waits for an answer.

## The files of a task

The app and Claude Code keep the files of a task in the folder `.clotainer` of the worktree: the text, the photos, the report and the screenshots. Git ignores this folder.
Claude Code does not push the branch. Look at the changes in **Git**, then commit and push them there.
