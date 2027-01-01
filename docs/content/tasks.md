---
sidebar_position: 5
---

# Tasks

**Tasks** is a list of work for Claude Code. Each task gets its own worktree, so many tasks can run at the same time.
The card is on the page of a project, and in **Overview** of the main checkout.

## Start a task

1. Type what you want in **Describe a task**.
2. To add photos or other files, click **+** and select **Add Attachments…**, or drop the files on the card. Click a photo to see it large, or its **×** to remove it. Click another file to remove it. You cannot add folders and links.
3. To select the results that you want, click **+**. **Build** and **Unit Tests** are on at the start. **Screenshots** asks for pictures of the result. The selected results show next to **+**. Click one to remove it.
4. To select the agent, click **Claude** at the right. **Claude** uses the model of your Claude Code settings. The others use exactly the model and the version in their name, like **Claude Opus 5.6**. An update of the app adds new versions.
5. Press Return or Tab, or click the arrow. The field is then empty for the next task. The agent and the results stay selected until the app quits.

The app makes a branch with a name from the first words of the task, like `add-a-login-page`. The branch starts at the last commit of the main checkout.
The new worktree runs in the default sandbox of the project. When the sandbox runs, Claude Code starts in the terminal of the worktree.
Claude Code uses the permission mode of your own settings. If it asks before each change, the task waits for your answer.
Each task in a container or a VM needs its own memory, see [Sandboxes](sandbox.md).

## See the state of a task

- A wheel: the sandbox starts, Claude Code works, or the app checks the build and the unit tests.
- A question mark: Claude Code waits for you, or the build or the unit tests failed. The line under the task shows the question, if Claude wrote one.
- A check mark: the task is ready. The line under the task says what Claude did.
- A pause sign: Claude Code does not run, for example after a restart of the app.
- A warning sign: the start failed. The line under the task says why. After a restart of the app, the task shows its last result again.

A ready task shows **Build OK**, **Tests OK** and the test coverage, if the project has them.

- The app builds the project and runs the unit tests itself, in the sandbox of the worktree, each time Claude Code says that the task is ready. The results are the exit codes of the commands, and not a text of Claude. If the build fails, the app does not run the tests. The output is in `.clotainer/checks.log` of the worktree.
- The app reads the coverage from the file of the test tool. It is the line coverage of all files in that file.

| Project | Build | Unit tests | Coverage |
| --- | --- | --- | --- |
| Node.js, also with pnpm, Yarn or Bun | The script `build` | The script `test` | With Jest, with Vitest and its coverage package, or if the script writes `coverage/lcov.info` |
| Swift package | `swift build` | `swift test` | Yes |
| Python | No | `pytest`, or `manage.py test` of Django | With `pytest` and `pytest-cov` |
| Maven or Gradle, also with the wrapper | `mvn package` or `gradle assemble` | `mvn test` or `gradle test` | No |
| Xcode project, in a VM or on the Mac | `xcodebuild` with the first shared scheme | No | No |
| `Makefile` | The target `build` | The target `test` | No |

The app looks in the folder of the worktree first. If it finds no build or no tests there, it looks in the direct subfolders, and then in the `Makefile`.
If a tool is not installed in the sandbox, the task shows no result for it.

Under the task are the screenshots, if Claude could make them. Click one to see it large in a panel over the page. ← and → show the other screenshots. The button with the two arrows makes the panel as large as the page. Esc or a click next to the panel closes it. To zoom, pinch, press + or −, or double-click: a long page then fills the width, and you can scroll it. A container has no browser of its own, so Claude often cannot make screenshots there.

## See the conversation

Click a task to show its **Chat**: your texts, the answers of Claude and the screenshots. While Claude Code works, new answers show after a few seconds. **Chat** does not show each step.
It needs no sandbox, so it also works when the sandbox does not run. The conversation of a task in a VM is only in the VM, so **Chat** cannot show it.

To answer Claude Code or to see each step, click **Continue in Terminal** at the bottom. While Claude Code works, the button is **Show Terminal**. If the terminal is closed, for example after a restart or an update of the app, the app opens the old conversation again.
If Claude Code starts or waits for an answer in the terminal, for example for a permission, a click on the task shows the terminal at once.

Right-click a task for **Show Chat**, **Show Terminal**, **Follow Up**, **Show VS Code** and **Start Again**. **Start Again** tells Claude Code to continue the task in the old conversation.

Claude Code keeps the conversation in its own data. If you moved the worktree to another sandbox, the old conversation can be missing there. **Follow Up** and **Start Again** then start a new one in the same worktree.

## Ask a follow-up question

1. When Claude Code does not work on the task, click the arrow button of the task.
2. Type a question or a change.
3. Press Return.

Claude Code continues the old conversation, and the task shows the new result when it is ready. The Esc key closes the field.

## Bring the changes into the main branch

When a task is ready, click **Merge into main** in its row. The name in the button is the branch of the main checkout.

To merge more tasks together:

1. Select the tasks, in the list or in the graph. **Select All** selects each task that has changes and does not work.
2. To push the branch after the merge, select **Push**. The app pushes one time for all tasks.
3. Click **Merge 2 Tasks into main**.

The app first commits the changes in the worktrees that are not committed. The text of the task and the sentence of Claude Code are the commit message.
With **Push**, the app also gets the new commits of the remote before the merge. The buttons in the rows use the setting **Push** too.

If a task has a conflict, the app merges no task, and the main checkout stays as it is. The message shows the files with the conflict.
Merge the other tasks first. Then use **Follow Up** to ask Claude Code to merge the main branch and to solve the conflicts.

After the merge, the task shows **Merged into main**. Its worktree stays. You can write a follow-up and merge the new changes again.

## The graph

The graph shows a line for each task that is not merged. Each line leaves the main branch and has a point for each commit, up to 8 points.
A dashed point shows changes that are not committed. The sign at the end is the state of the task.
Click a line to select its task for a merge. **Hide Graph** at the top right of the card hides the graph, and **Show Graph** shows it again.

## Remove a task

The trash button removes the task from the list. Its worktree stays. If you remove the worktree, the app also removes the task.

The idle stop does not stop a sandbox while Claude Code works or waits for an answer.

## The files of a task

The app and Claude Code keep the files of a task in the folder `.clotainer` of the worktree: the text, the photos and other attachments, the follow-ups, the report, the results of the build and the unit tests, and the screenshots. Git ignores this folder.
Claude Code does not push the branch. To look at the changes before a merge, open **Git** of the worktree.
