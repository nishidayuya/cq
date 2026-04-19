# frozen_string_literal: true

require "fileutils"
require "stringio"
require "test_helper"
require "tmpdir"

class Cq::CliTest < Test::Unit::TestCase
  def setup
    @tmpdir = Dir.mktmpdir
    @gemini_dir = Pathname.new(@tmpdir)
    @chats_dir = @gemini_dir.join("tmp/proj1/chats")
    FileUtils.mkdir_p(@chats_dir)

    # Session 1 (newer)
    File.write(
      @chats_dir.join("s1.json"),
      JSON.generate(
        {
          sessionId: "uuid-1",
          startTime: "2026-04-18T08:00:00Z",
          lastUpdated: "2026-04-18T10:00:00Z",
          projectHash: "proj1-hash",
          messages: [{type: "user", content: "Msg 1"}],
        },
      ),
    )

    # Session 2 (older)
    File.write(
      @chats_dir.join("s2.json"),
      JSON.generate(
        {
          sessionId: "uuid-2",
          startTime: "2026-04-18T08:00:00Z",
          lastUpdated: "2026-04-18T09:00:00Z",
          projectHash: "proj1-hash",
          messages: [{type: "user", content: "Msg 2"}],
        },
      ),
    )

    @original_stdout = $stdout
    $stdout = StringIO.new
  end

  def teardown
    $stdout = @original_stdout
    FileUtils.remove_entry(@tmpdir)
  end

  def test_gemini_list_sorts_by_last_updated_by_default
    Cq::Cli.start(%w[gemini list], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    assert_equal("uuid-1", output.first)
    assert_equal("uuid-2", output[1])
  end

  def test_gemini_list_no_sort_with_f_option
    # Glob order is not guaranteed, but usually it's alphabetical or inode order.
    # In this test, s1.json and s2.json might come in any order if -f is specified.
    Cq::Cli.start(["gemini", "list", "-f"], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    assert_equal(2, output.size)
    assert(output.include?("uuid-1"))
    assert(output.include?("uuid-2"))
  end

  def test_gemini_list_long_format
    Cq::Cli.start(["gemini", "-l", "list"], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    # Format: UUID | lastUpdated | startTime | Path | Title
    assert_match(/uuid-1 \| .* \| .* \| Unknown \| Msg 1/, output.first)
  end

  def test_gemini_show_default
    # Add a more complex session for testing show
    complex_data = {
      sessionId: "uuid-complex",
      startTime: "2026-04-18T08:00:00Z",
      lastUpdated: "2026-04-18T10:00:00Z",
      projectHash: "proj1-hash",
      messages: [
        {type: "user", content: "How to use?"},
        {
          type: "gemini",
          thoughts: [{description: "Need to explain."}],
          content: "Use like this.",
          toolCalls: [
            {
              name: "ls",
              args: {dir: "."},
              result: [{functionResponse: {response: {output: "file1"}}}],
            },
          ],
        },
      ],
    }
    File.write(@chats_dir.join("complex.json"), JSON.generate(complex_data))

    $stdout = StringIO.new # reset
    Cq::Cli.start(%w[gemini show uuid-complex], gemini_dir: @gemini_dir)
    output = $stdout.string
    assert_match(/# Session: uuid-complex/, output)
    assert_match(/### User\nHow to use\?/, output)
    assert_match(/### Model\n\nUse like this\./, output)
    assert_no_match(/> \*\*Thought:\*\*/, output)
    assert_no_match(/#### 🛠 Tool Call/, output)
  end

  def test_gemini_show_verbose
    complex_data = {
      sessionId: "uuid-verbose",
      startTime: "2026-04-18T08:00:00Z",
      lastUpdated: "2026-04-18T10:00:00Z",
      projectHash: "proj1-hash",
      messages: [
        {
          type: "gemini",
          thoughts: [{description: "Need to explain."}],
          content: "Use like this.",
          toolCalls: [
            {
              name: "ls",
              args: {dir: "."},
              result: [{functionResponse: {response: {output: "file1"}}}],
            },
          ],
        },
      ],
    }
    File.write(@chats_dir.join("verbose.json"), JSON.generate(complex_data))

    $stdout = StringIO.new # reset
    Cq::Cli.start(%w[gemini -v show uuid-verbose], gemini_dir: @gemini_dir)
    output = $stdout.string
    assert_match(/> \*\*Thought:\*\* Need to explain\./, output)
    assert_match(/#### 🛠 Tool Call: `ls`/, output)
    assert_match(/file1/, output)
  end

  def test_gemini_grep
    Cq::Cli.start(["gemini", "grep", "Msg 1"], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    assert_match(/uuid-1: Msg 1/, output.first)
  end

  def test_gemini_grep_uuid_only
    Cq::Cli.start(["gemini", "-l", "grep", "Msg 2"], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    assert_equal("uuid-2", output.first)
  end

  def test_gemini_g_alias
    Cq::Cli.start(%w[g list], gemini_dir: @gemini_dir)
    output = $stdout.string.split("\n")
    assert_equal("uuid-1", output.first)
  end
end
