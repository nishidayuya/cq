# frozen_string_literal: true

require "json"
require "open3"
require "pathname"
require "rbconfig"
require "sqlite3"
require "stringio"
require "test_helper"
require "time"
require "tmpdir"
require "yaml"

class Cq::CliTest < Test::Unit::TestCase
  ID_A = "aaaa1111-0000-4000-8000-000000000001"
  ID_B = "aaaa2222-0000-4000-8000-000000000002"
  ID_C = "cccc3333-0000-4000-8000-000000000003"
  LIB_PATH = Pathname(__dir__) / "../../lib"
  EXE_PATH = Pathname(__dir__) / "../../exe/cq"

  def setup
    @config_path = Pathname(Dir.mktmpdir)
    @home_path = Pathname(Dir.mktmpdir)
  end

  def teardown
    @config_path.rmtree
    @home_path.rmtree
  end

  def test_list_shows_sessions_from_the_least_recently_updated
    write_three_sessions

    assert_equal(
      [
        0,
        "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n" \
        "#{ID_C}:cc\t2026-01-02 09:00\tHello C\n" \
        "#{ID_B}:cc\t2026-01-03 09:00\tHello B\n",
        "",
      ],
      cq("list"),
    )
  end

  def test_list_sorts_sessions_updated_at_the_same_time_by_id
    write_session(ID_C, [user("Hello C", at: "2026-01-01T00:00:00Z")])
    write_session(ID_A, [user("Hello A", at: "2026-01-01T00:00:00Z")])

    assert_equal(
      [
        0,
        "#{ID_A}:cc\t2026-01-01 09:00\tHello A\n" \
        "#{ID_C}:cc\t2026-01-01 09:00\tHello C\n",
        "",
      ],
      cq("list"),
    )
  end

  def test_ls_is_an_alias_of_list
    write_three_sessions

    assert_equal(cq("list"), cq("ls"))
  end

  def test_list_l_shows_also_start_time_and_project_path
    write_conversation_session

    assert_equal(
      [0, "#{ID_A}:cc\t2026-01-01 09:05\t2026-01-01 09:00\t/work/proj\tHello Claude\n", ""],
      cq("list", "-l"),
    )
  end

  def test_list_shows_nothing_without_sessions
    assert_equal([0, "", ""], cq("list"))
  end

  def test_list_ignores_empty_files_and_subagents_and_broken_lines
    write_conversation_session
    (@config_path / "projects/-work-proj/#{ID_B}.jsonl").write("")
    subagent_path = @config_path / "projects/-work-proj/#{ID_A}/subagents/agent-1.jsonl"
    subagent_path.dirname.mkpath
    subagent_path.write("#{JSON.generate(user('Hello subagent', at: '2026-01-05T00:00:00Z'))}\n")
    (@config_path / "projects/-work-proj/#{ID_A}.jsonl").write("{broken\n[1]\n", mode: "a")

    assert_equal([0, "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n", ""], cq("list"))
  end

  def test_list_uses_the_last_custom_title
    write_session(
      ID_A,
      [
        user("Hello", at: "2026-01-01T00:00:00Z"),
        {type: "custom-title", customTitle: "First title", sessionId: ID_A},
        {type: "custom-title", customTitle: "Second title", sessionId: ID_A},
      ],
    )

    assert_equal([0, "#{ID_A}:cc\t2026-01-01 09:00\tSecond title\n", ""], cq("list"))
  end

  def test_list_shows_no_title_without_user_utterances
    write_session(
      ID_A,
      [
        user("Meta", at: "2026-01-01T00:00:00Z", isMeta: true),
        user([{type: "tool_result", tool_use_id: "t1", content: "result"}], at: "2026-01-01T00:01:00Z"),
      ],
    )

    assert_equal([0, "#{ID_A}:cc\t2026-01-01 09:01\t(no title)\n", ""], cq("list"))
  end

  def test_show_shows_utterances
    write_conversation_session

    assert_equal(
      [
        0,
        <<~MARKDOWN,
          # Session: #{ID_A}:cc

          - Title: Hello Claude
          - Project Path: /work/proj
          - Model: claude-opus-5-5
          - Started: 2026-01-01 09:00
          - Last Updated: 2026-01-01 09:05

          ---

          ## User

          Hello Claude
          second line

          ## Assistant

          Hi there

          Done.

          Anything else?
        MARKDOWN
        "",
      ],
      cq("show", ID_A),
    )
  end

  def test_show_v_shows_also_details
    write_conversation_session

    status, stdout, stderr = cq("show", "-v", ID_A)

    assert_equal([0, ""], [status, stderr])
    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## User (meta)

      Meta note

      ## User

      Hello Claude
      second line

      ## Assistant

      > **Thinking:** Let me think
      >
      > hard

      Hi there

      ### Tool Call: Bash

      ```json
      {
        "command": "ls"
      }
      ```

      ### Tool Result

      ```
      a.txt
      ```

      ## Assistant

      Done.

      Anything else?
    MARKDOWN
  end

  def test_show_v_uses_a_fence_longer_than_backticks_in_the_content
    write_session(
      ID_A,
      [user([{type: "tool_result", tool_use_id: "t1", content: "```ruby\np 1\n```"}], at: "2026-01-01T00:00:00Z")],
    )

    _status, stdout, _stderr = cq("show", "-v", ID_A)

    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ### Tool Result

      ````
      ```ruby
      p 1
      ```
      ````
    MARKDOWN
  end

  def test_list_and_show_and_grep_remove_tags_around_pasted_texts
    write_pasted_session

    assert_equal([0, "#{ID_A}:cc\t2026-01-01 09:00\tPasted title\n", ""], cq("list"))
    _status, stdout, _stderr = cq("show", ID_A)
    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## User

      Pasted title
      pasted body

      See below:
      Pasted again
    MARKDOWN
    assert_equal([1, "", ""], cq("grep", "pasted_content"))
  end

  def test_show_shifts_headings_in_utterances_to_start_from_level3
    write_session(
      ID_A,
      [
        user("## Goal\n### Detail\n# Top\n```\n# not a heading\n```\n#hashtag", at: "2026-01-01T00:00:00Z"),
        assistant([{type: "text", text: "# Answer\n###### Deep"}], at: "2026-01-01T00:01:00Z"),
      ],
    )

    _status, stdout, _stderr = cq("show", ID_A)

    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## User

      ### Goal
      #### Detail
      ### Top
      ```
      # not a heading
      ```
      #hashtag

      ## Assistant

      ### Answer
      ###### Deep
    MARKDOWN
  end

  def test_show_v_shifts_headings_in_thinkings_to_start_from_level3
    write_session(
      ID_A,
      [assistant([{type: "thinking", thinking: "Plan:\n\n# Steps\n## Step 1"}], at: "2026-01-01T00:00:00Z")],
    )

    _status, stdout, _stderr = cq("show", "-v", ID_A)

    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## Assistant

      > **Thinking:** Plan:
      >
      > ### Steps
      > #### Step 1
    MARKDOWN
  end

  def test_show_v_shows_tags_around_pasted_texts
    write_pasted_session

    _status, stdout, _stderr = cq("show", "-v", ID_A)

    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## User

      <pasted_content id="ab12">
      Pasted title
      pasted body
      </pasted_content id="ab12">

      See below:



      <pasted_content id="cd34">
      Pasted again
      </pasted_content id="cd34">
    MARKDOWN
  end

  def test_show_shows_models_in_the_order_of_their_first_answers_without_synthetic_ones
    write_session(
      ID_A,
      [
        user("Hello", at: "2026-01-01T00:00:00Z"),
        assistant([{type: "text", text: "Hi"}], at: "2026-01-01T00:01:00Z", model: "claude-sonnet-5-5"),
        assistant([{type: "text", text: "Error"}], at: "2026-01-01T00:02:00Z", model: "<synthetic>"),
        assistant([{type: "text", text: "Hi again"}], at: "2026-01-01T00:03:00Z", model: "claude-opus-5-5"),
        assistant([{type: "text", text: "Bye"}], at: "2026-01-01T00:04:00Z", model: "claude-sonnet-5-5"),
      ],
    )

    status, stdout, stderr = cq("show", ID_A)

    assert_equal([0, ""], [status, stderr])
    assert_includes(stdout.lines, "- Model: claude-sonnet-5-5, claude-opus-5-5\n")
  end

  def test_show_shows_unknown_model_without_answers_of_models
    write_session(
      ID_A,
      [
        user("Hello", at: "2026-01-01T00:00:00Z"),
        assistant([{type: "text", text: "Error"}], at: "2026-01-01T00:01:00Z", model: "<synthetic>"),
      ],
    )

    status, stdout, stderr = cq("show", ID_A)

    assert_equal([0, ""], [status, stderr])
    assert_includes(stdout.lines, "- Model: (unknown)\n")
  end

  def test_show_accepts_a_prefix_of_id
    write_three_sessions

    status, stdout, stderr = cq("show", "cccc")

    assert_equal([0, ""], [status, stderr])
    assert_equal("# Session: #{ID_C}:cc\n", stdout.lines.first)
  end

  def test_show_fails_for_unknown_id
    write_three_sessions

    assert_equal([2, "", "cq: session not found: dddd\n"], cq("show", "dddd"))
  end

  def test_show_fails_for_ambiguous_id
    write_three_sessions

    assert_equal(
      [
        2,
        "",
        "cq: ambiguous session ID: aaaa\n" \
        "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n" \
        "#{ID_B}:cc\t2026-01-03 09:00\tHello B\n",
      ],
      cq("show", "aaaa"),
    )
  end

  def test_show_fails_for_empty_id
    write_three_sessions

    assert_equal([2, "", "cq: empty session ID\n"], cq("show", ""))
  end

  def test_grep_shows_matched_lines_of_utterances
    write_three_sessions

    assert_equal(
      [
        0,
        "#{ID_A}:cc:Hello Claude\n" \
        "#{ID_C}:cc:Hello C\n" \
        "#{ID_B}:cc:Hello B\n",
        "",
      ],
      cq("grep", "Hello"),
    )
  end

  def test_grep_searches_neither_thinkings_nor_tools_nor_meta_utterances
    write_conversation_session

    assert_equal([1, "", ""], cq("grep", "think|\\bls\\b|a\\.txt|Meta"))
  end

  def test_grep_l_shows_only_ids
    write_conversation_session

    assert_equal([0, "#{ID_A}:cc\n", ""], cq("grep", "-l", "e"))
  end

  def test_grep_distinguishes_case_by_default
    write_conversation_session

    assert_equal([1, "", ""], cq("grep", "hello"))
  end

  def test_grep_i_ignores_case
    write_conversation_session

    assert_equal([0, "#{ID_A}:cc:Hello Claude\n", ""], cq("grep", "-i", "hello"))
  end

  def test_grep_searches_only_specified_sessions
    write_three_sessions

    assert_equal(
      [
        0,
        "#{ID_A}:cc:Hello Claude\n" \
        "#{ID_C}:cc:Hello C\n",
        "",
      ],
      cq("grep", "Hello", "aaaa1", ID_C, ID_A),
    )
  end

  def test_grep_fails_for_unknown_id_without_searching
    write_three_sessions

    assert_equal([2, "", "cq: session not found: dddd\n"], cq("grep", "Hello", ID_A, "dddd"))
  end

  def test_grep_fails_for_invalid_pattern
    write_three_sessions

    status, stdout, stderr = cq("grep", "(")

    assert_equal([2, ""], [status, stdout])
    assert_match(/\Acq: invalid pattern: /, stderr)
  end

  def test_resume_executes_claude_in_the_project_path
    project_path = @config_path / "project"
    project_path.mkpath
    write_session(ID_A, [user("Hello", at: "2026-01-01T00:00:00Z", cwd: project_path.to_s)])

    assert_equal(
      ["claude\n#{project_path.realpath}\n--model\nopus\n--resume\n#{ID_A}\n", "", 0],
      cq_process("resume", "--model", "opus", "aaaa1"),
    )
  end

  def test_resume_fails_for_unknown_id_without_executing_claude
    write_three_sessions

    assert_equal(["", "cq: session not found: dddd\n", 2], cq_process("resume", "dddd"))
  end

  def test_resume_fails_for_ambiguous_id_without_executing_claude
    write_three_sessions

    stdout, stderr, status = cq_process("resume", "aaaa")

    assert_equal(["", 2], [stdout, status])
    assert_match(/\Acq: ambiguous session ID: aaaa\n/, stderr)
  end

  def test_resume_fails_for_unknown_project_path_without_executing_claude
    write_session(ID_A, [{type: "user", timestamp: "2026-01-01T00:00:00Z", message: {role: "user", content: "Hello"}}])

    assert_equal(["", "cq: unknown project path: #{ID_A}:cc\n", 2], cq_process("resume", ID_A))
  end

  def test_resume_fails_for_missing_project_path_without_executing_claude
    project_path = @config_path / "missing"
    write_session(ID_A, [user("Hello", at: "2026-01-01T00:00:00Z", cwd: project_path.to_s)])

    assert_equal(["", "cq: project path not found: #{project_path}\n", 2], cq_process("resume", ID_A))
  end

  def test_resume_executes_claude_in_the_worktree_if_it_exists
    original_path = @config_path / "project"
    worktree_path = original_path / ".claude/worktrees/feature"
    worktree_path.mkpath
    write_worktree_session(ID_A, original_path:, worktree_path:)

    assert_equal(["claude\n#{worktree_path.realpath}\n--resume\n#{ID_A}\n", "", 0], cq_process("resume", ID_A))
  end

  def test_resume_executes_claude_in_the_original_project_path_if_the_worktree_is_removed
    original_path = @config_path / "project"
    original_path.mkpath
    worktree_path = original_path / ".claude/worktrees/feature"
    write_worktree_session(ID_A, original_path:, worktree_path:)

    assert_equal(
      [
        "claude\n#{original_path.realpath}\n--resume\n#{ID_A}\n",
        "cq: warning: project path not found: #{worktree_path}; resuming in #{original_path}\n",
        0,
      ],
      cq_process("resume", ID_A),
    )
  end

  def test_resume_fails_if_both_the_worktree_and_the_original_project_path_are_missing
    original_path = @config_path / "missing"
    worktree_path = original_path / ".claude/worktrees/feature"
    write_worktree_session(ID_A, original_path:, worktree_path:)

    assert_equal(["", "cq: project path not found: #{worktree_path}\n", 2], cq_process("resume", ID_A))
  end

  def test_resume_fails_without_claude_in_path
    write_session(ID_A, [user("Hello", at: "2026-01-01T00:00:00Z", cwd: @config_path.to_s)])

    stdout, stderr, status = cq_process("resume", ID_A, path: (@config_path / "empty").to_s)

    assert_equal(["", 2], [stdout, status])
    assert_match(/\Acq: cannot execute claude: /, stderr)
  end

  data("short", "-h")
  data("long", "--help")
  def test_resume_help_shows_usage(data)
    status, stdout, stderr = cq("resume", data)

    assert_equal([0, ""], [status, stderr])
    assert_match(/\AUsage: cq resume \[AGENT_ARGS\.\.\.\] ID\n/, stdout)
  end

  def test_list_shows_sessions_of_all_agents
    write_three_sessions
    write_agy_conversation_session
    write_agy_conversation(ID_C, [agy_user("Hello agy C", at: "2026-01-04T00:00:00Z")])

    assert_equal(
      [
        0,
        "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n" \
        "#{ID_C}:cc\t2026-01-02 09:00\tHello C\n" \
        "#{ID_A}:agy\t2026-01-02 09:05\tGreeting\n" \
        "#{ID_B}:cc\t2026-01-03 09:00\tHello B\n" \
        "#{ID_C}:agy\t2026-01-04 09:00\tHello agy C\n",
        "",
      ],
      cq("list"),
    )
  end

  def test_list_l_shows_the_first_workspace_of_agy_as_the_project_path
    write_agy_conversation(
      ID_A,
      [agy_user("Hello", at: "2026-01-01T00:00:00Z"), agy_response(at: "2026-01-01T00:01:00Z", text: "Hi")],
      summary: {workspace_uris: JSON.generate(%w[file:///work/my%20proj file:///work/other])},
    )

    assert_equal([0, "#{ID_A}:agy\t2026-01-01 09:01\t2026-01-01 09:00\t/work/my proj\tHello\n", ""], cq("list", "-l"))
  end

  data("empty title", {title: " "})
  data("no summary", nil)
  def test_list_uses_the_first_user_input_as_the_title_of_agy_without_the_title_of_the_summary(data)
    write_agy_conversation(
      ID_A,
      [
        agy_response(at: "2026-01-01T00:00:00Z", text: "Hi"),
        agy_user("\nHello agy\nsecond", at: "2026-01-01T00:01:00Z"),
      ],
      summary: data,
    )

    assert_equal([0, "#{ID_A}:agy\t2026-01-01 09:01\tHello agy\n", ""], cq("list"))
  end

  def test_list_ignores_conversations_of_agy_without_steps_or_of_subagents
    write_agy_conversation_session
    write_agy_conversation(ID_B, [])
    write_agy_conversation(
      ID_C,
      [agy_user("Hello subagent", at: "2026-01-05T00:00:00Z")],
      summary: {parent_conversation_id: ID_A, nesting_depth: 1},
    )

    assert_equal([0, "#{ID_A}:agy\t2026-01-02 09:05\tGreeting\n", ""], cq("list"))
  end

  def test_list_warns_about_unreadable_conversations_of_agy_and_continues
    write_conversation_session
    path = agy_data_path / "conversations/#{ID_B}.db"
    path.dirname.mkpath
    path.write("not a database" * 100)

    status, stdout, stderr = cq("list")

    assert_equal([0, "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n"], [status, stdout])
    assert_match(/\Acq: warning: cannot read #{Regexp.escape(path.to_s)}: [^\n]+\n\z/, stderr)
  end

  def test_show_shows_utterances_of_agy
    write_agy_conversation_session

    assert_equal(
      [
        0,
        <<~MARKDOWN,
          # Session: #{ID_A}:agy

          - Title: Greeting
          - Project Path: /work/proj
          - Model: gemini-3.8-flash, claude-opus-5-5
          - Started: 2026-01-02 09:00
          - Last Updated: 2026-01-02 09:05

          ---

          ## User

          Hello agy

          ## Assistant

          Hi there

          Done.
        MARKDOWN
        "",
      ],
      cq("show", "#{ID_A}:agy"),
    )
  end

  def test_show_v_shows_also_details_of_agy
    write_agy_conversation_session

    status, stdout, stderr = cq("show", "-v", ID_A)

    assert_equal([0, ""], [status, stderr])
    assert_equal(<<~MARKDOWN, stdout.split("---\n\n", 2).last)
      ## User

      Hello agy

      ## Assistant

      > **Thinking:** Let me think

      Hi there

      ### Tool Call: run_command

      ```json
      {
        "CommandLine": "ls"
      }
      ```

      ### Tool Result

      ```
      a.txt
      ```

      ## Assistant

      Done.
    MARKDOWN
  end

  def test_grep_searches_utterances_of_agy
    write_conversation_session
    write_agy_conversation_session

    assert_equal([0, "#{ID_A}:cc:Hello Claude\n#{ID_A}:agy:Hello agy\n", ""], cq("grep", "Hello"))
  end

  def test_show_accepts_a_prefix_of_id_with_an_agent
    write_conversation_session
    write_agy_conversation_session

    status, stdout, stderr = cq("show", "aaaa1:cc")

    assert_equal([0, ""], [status, stderr])
    assert_equal("# Session: #{ID_A}:cc\n", stdout.lines.first)
  end

  def test_show_fails_for_id_ambiguous_between_agents
    write_conversation_session
    write_agy_conversation_session

    assert_equal(
      [
        2,
        "",
        "cq: ambiguous session ID: #{ID_A}\n" \
        "#{ID_A}:cc\t2026-01-01 09:05\tHello Claude\n" \
        "#{ID_A}:agy\t2026-01-02 09:05\tGreeting\n",
      ],
      cq("show", ID_A),
    )
  end

  def test_show_fails_for_unknown_agent
    write_conversation_session

    assert_equal([2, "", "cq: unknown agent: foo\n"], cq("show", "aaaa:foo"))
  end

  def test_show_fails_for_id_of_another_agent
    write_conversation_session

    assert_equal([2, "", "cq: session not found: aaaa:agy\n"], cq("show", "aaaa:agy"))
  end

  def test_resume_executes_agy_in_the_project_path
    project_path = @config_path / "project"
    project_path.mkpath
    write_agy_conversation(
      ID_A,
      [agy_user("Hello", at: "2026-01-01T00:00:00Z")],
      summary: {workspace_uris: JSON.generate(["file://#{project_path}"])},
    )

    assert_equal(
      ["agy\n#{project_path.realpath}\n--model\nflash\n--conversation\n#{ID_A}\n", "", 0],
      cq_process("resume", "--model", "flash", "aaaa1:agy"),
    )
  end

  def test_resume_fails_for_unknown_project_path_of_agy_without_executing_agy
    write_agy_conversation(ID_A, [agy_user("Hello", at: "2026-01-01T00:00:00Z")], summary: nil)

    assert_equal(["", "cq: unknown project path: #{ID_A}:agy\n", 2], cq_process("resume", ID_A))
  end

  def test_skill_shows_a_skill_file_for_ai_agents
    status, stdout, stderr = cq("skill")

    assert_equal([0, ""], [status, stderr])
    match_data = stdout.match(/\A---\n(?<front_matter>.*?)\n---\n(?<body>.*)\z/m)
    assert_not_nil(match_data)
    front_matter = YAML.safe_load(match_data[:front_matter])
    assert_equal("cq", front_matter["name"])
    assert_match(/\S/, front_matter["description"])
    assert_include(match_data[:body], "cq #{Cq::VERSION}")
  end

  data("list", "cq list")
  data("show", "cq show")
  data("grep", "cq grep")
  data("resume", "cq resume")
  def test_skill_describes_every_command(data)
    assert_include(cq("skill")[1], "`#{data}")
  end

  def test_help_shows_usage
    status, stdout, stderr = cq("--help")

    assert_equal([0, ""], [status, stderr])
    assert_match(/\AUsage: cq COMMAND/, stdout)
  end

  def test_command_help_shows_usage_of_the_command
    status, stdout, stderr = cq("grep", "--help")

    assert_equal([0, ""], [status, stderr])
    assert_match(/\AUsage: cq grep \[-l\] \[-i\] PATTERN \[ID\.\.\.\]\n/, stdout)
  end

  def test_version_shows_version
    assert_equal([0, "#{Cq::VERSION}\n", ""], cq("--version"))
  end

  data("missing command", [[], "cq: missing command\nUsage: cq COMMAND"])
  data("unknown command", [%w[gemini], "cq: unknown command: gemini\nUsage: cq COMMAND"])
  data("unknown option", [%w[list -f], "cq: invalid option: -f\nUsage: cq list [-l]"])
  data("option before command", [%w[-l list], "cq: unknown command: -l\nUsage: cq COMMAND"])
  data("extra argument", [%w[list extra], "cq: wrong number of arguments\nUsage: cq list [-l]"])
  data("extra argument of skill", [%w[skill extra], "cq: wrong number of arguments\nUsage: cq skill"])
  data("missing argument", [%w[show], "cq: wrong number of arguments\nUsage: cq show [-v] ID"])
  data("missing argument of resume", [%w[resume], "cq: wrong number of arguments\nUsage: cq resume"])
  def test_usage_error(data)
    args, expected_stderr_head = data

    status, stdout, stderr = cq(*args)

    assert_equal([2, ""], [status, stdout])
    assert_equal(expected_stderr_head, stderr[0, expected_stderr_head.size])
  end

  private

  def cq(*args)
    stdout = StringIO.new
    stderr = StringIO.new
    env = {"CLAUDE_CONFIG_DIR" => @config_path.to_s, "HOME" => @home_path.to_s} # rubocop:disable Style/StringHashKeys -- like ENV
    status = Cq::Cli.new(stdout:, stderr:, env:).run(args)
    [status, stdout.string, stderr.string]
  end

  # Runs cq in another process because "cq resume" replaces the process with
  # claude or agy. The fake commands print the working directory and the
  # arguments. Under "bundle exec", Bundler would be loaded through RUBYOPT
  # and RubyGems, and fail to run git in cq.gemspec when PATH does not include
  # git. So the process runs without RubyGems, and loads sqlite3, the only gem
  # that cq uses, from the load path of this process.
  def cq_process(*, path: "#{fake_agent_bin_path}:#{ENV.fetch('PATH', nil)}")
    # rubocop:disable-next Style/StringHashKeys -- like ENV
    env = {"CLAUDE_CONFIG_DIR" => @config_path.to_s, "HOME" => @home_path.to_s, "PATH" => path, "RUBYOPT" => nil}
    sqlite3_options = Gem.loaded_specs["sqlite3"].full_require_paths.map { |require_path| "-I#{require_path}" }
    stdout, stderr, status =
      Open3.capture3(env, RbConfig.ruby, "--disable-gems", "-I#{LIB_PATH}", *sqlite3_options, EXE_PATH.to_s, *)
    [stdout, stderr, status.exitstatus]
  end

  def fake_agent_bin_path
    bin_path = @config_path / "bin"
    bin_path.mkpath
    %w[claude agy].each do |command|
      path = bin_path / command
      path.write(<<~SH)
        #!/bin/sh
        echo #{command}
        pwd -P
        printf '%s\\n' "$@"
      SH
      path.chmod(0o755)
    end
    bin_path
  end

  def write_session(id, records)
    path = @config_path / "projects/-work-proj/#{id}.jsonl"
    path.dirname.mkpath
    path.open("w") do |file|
      records.each do |record|
        file.puts(JSON.generate(record))
      end
    end
  end

  # Writes a session started with "claude -w" like Claude Code does: the
  # session starts in the worktree, and the original project path is in
  # "worktree-state" records.
  def write_worktree_session(id, original_path:, worktree_path:)
    worktree_state = {
      type: "worktree-state",
      worktreeSession: {
        originalCwd: original_path.to_s,
        worktreePath: worktree_path.to_s,
        worktreeName: worktree_path.basename.to_s,
        sessionId: id,
      },
      sessionId: id,
    }
    write_session(id, [worktree_state, user("Hello", at: "2026-01-01T00:00:00Z", cwd: worktree_path.to_s)])
  end

  def write_three_sessions
    write_conversation_session
    write_session(ID_B, [user("Hello B", at: "2026-01-03T00:00:00Z")])
    write_session(ID_C, [user("Hello C", at: "2026-01-02T00:00:00Z")])
  end

  def write_conversation_session
    write_session(
      ID_A,
      [
        {type: "permission-mode", permissionMode: "default", sessionId: ID_A},
        user("Meta note", at: "2026-01-01T00:00:00.000Z", isMeta: true),
        user("\nHello Claude\nsecond line", at: "2026-01-01T00:00:01.000Z"),
        assistant(
          [{type: "thinking", thinking: "Let me think\n\nhard"}, {type: "text", text: "Hi there"}],
          at: "2026-01-01T00:01:00.000Z",
        ),
        assistant(
          [{type: "tool_use", id: "t1", name: "Bash", input: {command: "ls"}}],
          at: "2026-01-01T00:02:00.000Z",
        ),
        user([{type: "tool_result", tool_use_id: "t1", content: "a.txt"}], at: "2026-01-01T00:03:00.000Z"),
        assistant([{type: "text", text: "Done."}], at: "2026-01-01T00:04:00.000Z"),
        assistant([{type: "text", text: "Anything else?"}], at: "2026-01-01T00:05:00.000Z"),
      ],
    )
  end

  def write_pasted_session
    write_session(
      ID_A,
      [
        user(
          "\n\n<pasted_content id=\"ab12\">\nPasted title\npasted body\n</pasted_content id=\"ab12\">\n",
          at: "2026-01-01T00:00:00Z",
        ),
        user(
          "See below:\n\n\n\n<pasted_content id=\"cd34\">\nPasted again\n</pasted_content id=\"cd34\">\n",
          at: "2026-01-01T00:00:00Z",
        ),
      ],
    )
  end

  def agy_data_path
    @home_path / ".gemini/antigravity-cli"
  end

  # Writes a conversation of Antigravity like Antigravity CLI does: steps and
  # generations in conversations/UUID.db, and a summary in
  # conversation_summaries.db. Only the tables and the columns that cq reads
  # are written.
  def write_agy_conversation(uuid, steps, models: [], summary: {})
    path = agy_data_path / "conversations/#{uuid}.db"
    path.dirname.mkpath
    SQLite3::Database.new(path.to_s) do |db|
      db.execute("CREATE TABLE steps (idx integer PRIMARY KEY, step_type integer, step_payload blob)")
      db.execute("CREATE TABLE gen_metadata (idx integer PRIMARY KEY, data blob)")
      steps.each_with_index do |step, index|
        db.execute("INSERT INTO steps VALUES (?, ?, ?)", [index, 0, SQLite3::Blob.new(step)])
      end
      models.each_with_index do |model, index|
        db.execute("INSERT INTO gen_metadata VALUES (?, ?)", [index, SQLite3::Blob.new(protobuf({1 => {19 => model}}))])
      end
    end
    write_agy_summary(uuid, summary) if summary
  end

  def write_agy_summary(uuid, summary)
    SQLite3::Database.new((agy_data_path / "conversation_summaries.db").to_s) do |db|
      db.execute(<<~SQL)
        CREATE TABLE IF NOT EXISTS conversation_summaries (
          conversation_id text PRIMARY KEY, title text NOT NULL DEFAULT "", workspace_uris text NOT NULL,
          parent_conversation_id text NOT NULL DEFAULT "", nesting_depth integer NOT NULL DEFAULT 0
        )
      SQL
      row = {conversation_id: uuid, workspace_uris: JSON.generate(%w[file:///work/proj]), **summary}
      db.execute(
        "INSERT INTO conversation_summaries (#{row.keys.join(', ')}) VALUES (#{(['?'] * row.size).join(', ')})",
        row.values,
      )
    end
  end

  def write_agy_conversation_session
    write_agy_conversation(
      ID_A,
      [
        agy_user("Hello agy", at: "2026-01-02T00:00:00Z"),
        agy_response(
          at: "2026-01-02T00:01:00Z",
          thinking: "Let me think",
          text: "Hi there",
          tool_calls: [{name: "run_command", input: {CommandLine: "ls"}}],
        ),
        agy_tool("a.txt", at: "2026-01-02T00:02:00Z"),
        protobuf({1 => 17, 5 => {1 => agy_timestamp("2026-01-02T00:03:00Z")}, 24 => "An error"}),
        "broken step",
        agy_response(at: "2026-01-02T00:05:00Z", text: "Done."),
      ],
      models: ["gemini-3.8-flash", "", "claude-opus-5-5", "gemini-3.8-flash"],
      summary: {title: "Greeting"},
    )
  end

  def agy_user(text, at:)
    protobuf({1 => 14, 5 => {1 => agy_timestamp(at)}, 19 => {2 => text}})
  end

  def agy_response(at:, text: nil, thinking: nil, tool_calls: [])
    response = {
      1 => text,
      3 => thinking,
      7 => tool_calls.map.with_index { |tool_call, index|
        {1 => "toolu_#{index}", 2 => tool_call[:name], 3 => JSON.generate(tool_call[:input])}
      },
    }.compact
    protobuf({1 => 15, 5 => {1 => agy_timestamp(at)}, 20 => response})
  end

  def agy_tool(result, at:)
    protobuf({1 => 132, 5 => {1 => agy_timestamp(at)}, 140 => {2 => {1 => result}}})
  end

  def agy_timestamp(at)
    time = Time.iso8601(at)
    {1 => time.tv_sec, 2 => time.nsec}
  end

  # Encodes a message of Protocol Buffers. Values are integers, strings,
  # hashes (nested messages) or arrays of them (repeated fields).
  def protobuf(fields)
    fields.flat_map { |number, value|
      (value.is_a?(Array) ? value : [value]).map { |element| protobuf_field(number, element) }
    }.join.b
  end

  def protobuf_field(number, value)
    case value
    when Integer
      protobuf_varint(number << 3) + protobuf_varint(value)
    when String
      protobuf_varint((number << 3) | 2) + protobuf_varint(value.bytesize) + value.b
    when Hash
      protobuf_field(number, protobuf(value))
    end
  end

  def protobuf_varint(value)
    bytes = []
    loop do
      byte = value & 0x7f
      value >>= 7
      return [*bytes, byte].pack("C*") if value.zero?

      bytes << (byte | 0x80)
    end
  end

  def user(content, at:, **attributes)
    {type: "user", timestamp: at, cwd: "/work/proj", message: {role: "user", content:}, **attributes}
  end

  def assistant(content, at:, model: "claude-opus-5-5")
    {type: "assistant", timestamp: at, cwd: "/work/proj", message: {role: "assistant", model:, content:}}
  end
end
