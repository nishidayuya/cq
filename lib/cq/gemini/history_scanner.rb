# frozen_string_literal: true

require "json"
require "pathname"

module Cq
  module Gemini
    class HistoryScanner
      GEMINI_DIR = Pathname.new(Dir.home).join(".gemini")

      def initialize(gemini_dir: nil)
        @gemini_dir = Pathname.new(gemini_dir || GEMINI_DIR)
      end

      def sessions
        @sessions ||= scan_sessions
      end

      def find_by_id(id)
        sessions.find { |s| s.session_id == id || s.session_id.start_with?(id) }
      end

      def project_path(session)
        projects[session.project_hash] || projects_by_name[session_project_dir_name(session)] || "Unknown"
      end

      private

      def scan_sessions
        session_files = Dir.glob(@gemini_dir.join("tmp/*/chats/*.json"))
        session_files.map do |file|
          Session.new(file)
        rescue StandardError => e
          warn "Failed to load session #{file}: #{e.message}"
          nil
        end.compact
      end

      def session_project_dir_name(session)
        Pathname.new(session.file_path).parent.parent.basename.to_s
      end

      def projects
        @projects ||= begin
          path = @gemini_dir.join("projects.json")
          return {} unless path.exist?

          JSON.parse(path.read(encoding: "UTF-8"))["projects"] || {}
        rescue StandardError
          {}
        end
      end

      def projects_by_name
        @projects_by_name ||= projects.invert
      end
    end
  end
end
