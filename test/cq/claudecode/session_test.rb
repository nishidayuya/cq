# frozen_string_literal: true

require "tempfile"
require "test_helper"

class Cq::Claudecode::SessionTest < Test::Unit::TestCase
  def setup
    @tmpfile = Tempfile.new(["session", ".jsonl"])
    @tmpfile.write(
      "#{JSON.generate(
        {
          type: "user",
          sessionId: "test-session-id",
          timestamp: "2026-04-19T12:00:00Z",
          cwd: "/workspaces/test",
          message: {role: "user", content: "Hello Claude"},
        },
      )}\n",
    )
    @tmpfile.write(
      "#{JSON.generate(
        {
          type: "assistant",
          timestamp: "2026-04-19T12:00:05Z",
          message: {
            role: "assistant",
            content: [{type: "text", text: "Hello User"}],
          },
        },
      )}\n",
    )
    @tmpfile.close
    @session = Cq::Claudecode::Session.new(@tmpfile.path)
  end

  def teardown
    @tmpfile.unlink
  end

  def test_session_id
    assert_equal("test-session-id", @session.session_id)
  end

  def test_project_path
    assert_equal("/workspaces/test", @session.project_path)
  end

  def test_title
    assert_equal("Hello Claude", @session.title)
  end

  def test_match
    assert(@session.match?("Claude"))
    assert(@session.match?("User"))
    assert(!@session.match?("Gemini"))
  end

  def test_matching_lines
    lines = @session.matching_lines("Claude")
    assert_equal(1, lines.size)
    assert_match(/Hello Claude/, lines.first)
  end
end
