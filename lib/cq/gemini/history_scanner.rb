# frozen_string_literal: true

require "json"
require "pathname"

# Scanner for Gemini history files
class Cq::Gemini::HistoryScanner
  GEMINI_DIR = Pathname.new(Dir.home).join(".gemini")

  # Initialize the scanner
  def initialize(gemini_dir: nil)
    @gemini_dir = Pathname.new(gemini_dir || GEMINI_DIR)
  end

  # Get all sessions
  def sessions
    @sessions ||= scan_sessions
  end

  # Find a session by ID or prefix
  def find_by_id(id)
    sessions.find { |s| s.session_id == id || s.session_id.start_with?(id) }
  end

  # Get the project path for a session
  def project_path(session)
    projects[session.project_hash] || projects_by_name[session_project_dir_name(session)] || "Unknown"
  end

  private

  def scan_sessions
    session_files = Dir.glob(@gemini_dir.join("tmp/*/chats/*.json"))
    session_files.map { |file|
      begin
        Cq::Gemini::Session.new(file)
      rescue
        warn("Failed to load session #{file}: #{$ERROR_INFO.message}")
        nil
      end
    }.compact
  end

  def session_project_dir_name(session)
    Pathname.new(session.file_path).parent.parent.basename.to_s
  end

  def projects
    @projects ||=
      begin
        path = @gemini_dir.join("projects.json")
        return {} unless path.exist?

        JSON.parse(path.read(encoding: "UTF-8"))["projects"] || {}
      rescue
        {}
      end
  end

  def projects_by_name
    @projects_by_name ||= projects.invert
  end
end
