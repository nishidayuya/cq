---
name: cq
description: Lists, shows and searches past conversation histories of Claude Code and Google Antigravity across all projects with the cq command. Use when the user refers to a previous conversation or session, asks what was discussed, decided or investigated before, or wants to find a session to resume.
---

# cq

This skill is for cq %{VERSION}. Run `cq --version` to see the installed version, and `cq COMMAND --help` for the usage of each command.

cq lists, shows and searches the conversation histories of Claude Code and the CLI of Google Antigravity (`agy`) across all projects. It reads the histories in `$CLAUDE_CONFIG_DIR` (`~/.claude` by default) and `~/.gemini/antigravity-cli`, and never changes them.

A session ID is the UUID of the session and the agent name separated by a colon: `UUID:cc` for Claude Code and `UUID:agy` for Antigravity.

## Commands

- `cq list [-l]` (alias: `cq ls`) lists sessions, the least recently updated first, one per line.
  - Without `-l`: `ID<TAB>LAST_UPDATED<TAB>TITLE`
  - With `-l`: `ID<TAB>LAST_UPDATED<TAB>STARTED<TAB>PROJECT_PATH<TAB>TITLE`
  - Times are `YYYY-MM-DD HH:MM` in the local time zone.
- `cq grep [-l] [-i] PATTERN [ID...]` searches what the user and the assistant said with a Ruby regular expression, and prints matched lines as `ID:LINE`.
  - `-l` prints only the IDs of matched sessions.
  - `-i` ignores case.
  - Give IDs after the pattern to search only those sessions.
  - Thinkings, tool calls and tool results are not searched.
- `cq show [-v] ID` prints a session in Markdown: a header with the title, the project path, the models and the times, then `## User` and `## Assistant` sections.
  - `-v` adds thinkings, tool calls, tool results and meta utterances. The output gets much longer.
- `cq resume [AGENT_ARGS...] ID` runs `claude AGENT_ARGS... --resume UUID` (Claude Code) or `agy AGENT_ARGS... --conversation UUID` (Antigravity) in the project path of the session (or, if a session of Claude Code was in a removed worktree, in the directory where the worktree was made from), replacing the cq process. It is for the user to run in a terminal: do not run it yourself.

An ID may be a prefix of the UUID of a session, optionally followed by a colon and an agent name, such as `8513` or `8513:agy`. If an ID matches more than one session, cq fails and lists the candidates on the standard error.

## Exit status

| Status | Meaning |
| --- | --- |
| 0 | Success |
| 1 | `cq grep` found no match. This is not an error. |
| 2 | Error. The message is printed on the standard error as `cq: MESSAGE`. |

## Finding a past conversation

1. Find candidate sessions with `cq grep -l -i 'KEYWORD'`. The user's wording may differ from the conversation, so try several keywords, or alternatives such as `'deploy|release'`, in the language of the conversation.
2. See the matched lines with `cq grep -i 'KEYWORD' ID`, and the project path and the times with `cq list -l | grep ID`.
3. Read the session with `cq show ID`. Sessions can be long: check the length with `cq show ID | wc -l` first, and read only the needed parts with `grep -n` and `sed -n`.
4. To narrow sessions by time or project, filter the columns of `cq list -l`.

## Notes

- The current conversation is also a session, and it is usually the most recently updated one (the last line of `cq list`). Ignore it when it matches.
- To resume a session, the user runs `cq resume ID`.
- Histories may contain secrets pasted by the user. Quote only the parts needed for the task.
