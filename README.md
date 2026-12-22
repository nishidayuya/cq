# cq: conversation query

[![License X11](https://img.shields.io/badge/license-X11-blue.svg)](https://raw.githubusercontent.com/nishidayuya/cq/main/LICENSE.txt)
[![Gem Version](https://img.shields.io/gem/v/cq)](https://rubygems.org/gems/cq)
[![Build Status](https://github.com/nishidayuya/cq/actions/workflows/main.yml/badge.svg)](https://github.com/nishidayuya/cq/actions/workflows/main.yml)

cq lists, shows and searches conversation histories of AI coding agents across projects.

```console
$ cq ls
25c8a648-56e2-4d05-8b94-10b70d34e5b6:cc	2026-11-07 16:48	cqの仕様を見直したい
8b578e0c-3f4f-40ea-a5b8-47d1b4ff4667:agy	2026-11-17 02:14	Video Generation Command Example
851394d9-d9d5-4511-bb66-53cf9403ac46:cc	2026-11-17 10:23	Tmuxウィンドウタイトル変更テスト
$ cq show 8513 > session.md
$ cq grep -i tmux
851394d9-d9d5-4511-bb66-53cf9403ac46:cc:tmuxのウィンドウタイトルを変えたい。
```

cq supports these agents:

| Agent | Agent name | History |
| --- | --- | --- |
| [Claude Code](https://claude.com/claude-code) | `cc` | `$CLAUDE_CONFIG_DIR/projects/` (`~/.claude/projects/` by default) |
| The CLI of [Google Antigravity](https://antigravity.google/) (`agy`) | `agy` | `~/.gemini/antigravity-cli/conversations/` |

A session ID is the UUID of the session and the agent name separated by a colon, such as `851394d9-d9d5-4511-bb66-53cf9403ac46:cc`.

Google Antigravity does not publish the format of its histories. cq reads the format that Antigravity CLI has recorded, and may fail to read histories of other versions. cq warns about histories that it cannot read, and skips them.

## Installation

cq is not released to RubyGems.org yet. Install it from the repository:

```bash
git clone https://github.com/nishidayuya/cq.git
cd cq
bundle install
bundle exec rake install
```

cq requires Ruby 3.2 or later.

## Usage

```
cq list [-l]                        # alias: ls
cq show [-v] ID
cq grep [-l] [-i] PATTERN [ID...]
cq skill
cq resume [AGENT_ARGS...] ID
```

Run `cq --help` or `cq COMMAND --help` for the usage.

### `cq list`

Lists sessions of all agents, the least recently updated first. Each line has the session ID, the last updated time and the title, separated by tabs.

| Option | Description |
| --- | --- |
| `-l` | Show also the start time and the project path |

The title is the custom title of the session (Claude Code) or the title of the conversation (Antigravity) if it has one, or the first line of the first user utterance.

### `cq show`

Shows a session in Markdown. You can give a prefix of the UUID of a session, optionally followed by a colon and an agent name: `8513` matches sessions of all agents whose UUIDs start with `8513`, and `8513:agy` matches only those of Antigravity. If the ID matches more than one session, cq shows the candidates and fails.

The header shows the title, the project path, the models that answered in the session and the start and last updated times.

By default, cq shows only what the user and the assistant said. Headings in them are shifted to start from level 3, below the `## User` and `## Assistant` headings.

| Option | Description |
| --- | --- |
| `-v` | Show also thinkings, tool calls, tool results and meta utterances |

### `cq grep`

Searches what the user and the assistant said with a Ruby regular expression, and shows matched lines as `ID:LINE`. Give session IDs after the pattern to search only those sessions.

| Option | Description |
| --- | --- |
| `-l` | Show only the IDs of matched sessions |
| `-i` | Ignore case |

### `cq skill`

Shows a skill file (`SKILL.md`) that teaches AI agents how to use cq. Save it in the skills directory of your agent, or let your agent read it:

```bash
mkdir -p ~/.claude/skills/cq
cq skill > ~/.claude/skills/cq/SKILL.md
```

The skill file is for the installed version of cq. Save it again after updating cq.

### `cq resume`

Resumes a session with its agent in the project path of the session, the working directory where the session started, which `cq list -l` shows. You can give an ID like `cq show`.

| Agent | Command |
| --- | --- |
| Claude Code | `claude AGENT_ARGS... --resume UUID` |
| Antigravity | `agy AGENT_ARGS... --conversation UUID` |

```bash
cq resume 8513
cq resume --model opus 8513
cq resume 8b57:agy
```

The arguments before the ID are passed to the command of the agent as they are. `cq resume -h` and `cq resume --help` show the usage of cq, not of the agent.

For a session in a worktree made with `claude -w`, the project path is the worktree. If the worktree has been removed, cq resumes the session in the directory where the worktree was made from, with a warning.

### Exit status

| Status | Meaning |
| --- | --- |
| 0 | Success |
| 1 | `cq grep` found no match |
| 2 | Error |

### Environment variables

| Variable | Description |
| --- | --- |
| `CLAUDE_CONFIG_DIR` | The configuration directory of Claude Code. Defaults to `~/.claude`. |

See [docs/specification.md](docs/specification.md) for the details.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `bundle exec rake` to run the tests and RuboCop. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/nishidayuya/cq.

## License

cq is available under the X11 License. See [LICENSE.txt](LICENSE.txt).
