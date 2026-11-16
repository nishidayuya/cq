# frozen_string_literal: true

require "fileutils"
require "test_helper"
require "tmpdir"

class Cq::Claudecode::HistoryScannerTest < Test::Unit::TestCase
  def setup
    @tmpdir = Dir.mktmpdir
    project_dir = File.join(@tmpdir, "projects", "test-project")
    FileUtils.mkdir_p(project_dir)

    File.write(
      File.join(project_dir, "session1.jsonl"),
      "#{JSON.generate(
        {
          type: "user",
          sessionId: "session-1",
          timestamp: "2026-04-19T12:00:00Z",
          cwd: "/workspaces/test",
          message: {role: "user", content: "Session 1"},
        },
      )}\n",
    )

    @scanner = Cq::Claudecode::HistoryScanner.new(claude_dir: @tmpdir)
  end

  def teardown
    FileUtils.remove_entry(@tmpdir)
  end

  def test_sessions
    assert_equal(1, @scanner.sessions.size)
    assert_equal("session-1", @scanner.sessions.first.session_id)
  end

  def test_find_by_id
    assert_equal("session-1", @scanner.find_by_id("session-1").session_id)
    assert_equal("session-1", @scanner.find_by_id("sess").session_id)
    assert_nil(@scanner.find_by_id("non-existent"))
  end

  def test_project_path
    session = @scanner.sessions.first
    assert_equal("/workspaces/test", @scanner.project_path(session))
  end
end
