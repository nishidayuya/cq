# frozen_string_literal: true

require "pathname"

# Scanner for Claude Code history files
class Cq::Claudecode::HistoryScanner
  CLAUDE_DIR = Pathname.new(Dir.home).join(".claude")

  # Initialize the scanner
  def initialize(claude_dir: nil)
    @claude_dir = Pathname.new(claude_dir || CLAUDE_DIR)
  end

  # Get all sessions
  def sessions
    @sessions ||= scan_sessions
  end

  # Find a session by ID or prefix
  def find_by_id(id)
    sessions.find { |s| s.session_id == id || s.session_id&.start_with?(id) }
  end

  # Get the project path for a session
  def project_path(session)
    session.project_path || "Unknown"
  end

  private

  def scan_sessions
    return [] unless @claude_dir.exist?

    session_files = Dir.glob(@claude_dir.join("projects/**/*.jsonl"))
    session_files.map { |file|
      begin
        Cq::Claudecode::Session.new(file)
      rescue => e
        warn("Failed to load session #{file}: #{e.message}")
        nil
      end
    }.compact
  end
end
