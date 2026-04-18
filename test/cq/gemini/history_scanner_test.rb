# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require "json"
require "fileutils"

class Cq::Gemini::HistoryScannerTest < Test::Unit::TestCase
  def setup
    @tmpdir = Dir.mktmpdir
    @gemini_dir = Pathname.new(@tmpdir)
    @chats_dir = @gemini_dir.join("tmp/proj1/chats")
    FileUtils.mkdir_p(@chats_dir)

    @session_data = {
      "sessionId" => "uuid-1",
      "startTime" => "2026-04-18T08:00:00Z",
      "lastUpdated" => "2026-04-18T09:00:00Z",
      "projectHash" => "proj1-hash",
      "messages" => []
    }
    File.write(@chats_dir.join("s1.json"), JSON.generate(@session_data))

    @projects_data = {
      "projects" => {
        "/path/to/proj1" => "proj1"
      }
    }
    File.write(@gemini_dir.join("projects.json"), JSON.generate(@projects_data))
  end

  def teardown
    FileUtils.remove_entry(@tmpdir)
  end

  def test_sessions
    scanner = Cq::Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
    assert_equal 1, scanner.sessions.size
    assert_equal "uuid-1", scanner.sessions.first.session_id
  end

  def test_project_path
    scanner = Cq::Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
    session = scanner.sessions.first
    # proj1-hash is not in projects.json (keys are paths), but dir name "proj1" is value in projects.json
    assert_equal "/path/to/proj1", scanner.project_path(session)
  end
end
