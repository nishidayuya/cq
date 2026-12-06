# frozen_string_literal: true

# Sessions under a configuration directory of Claude Code
class Cq::History
  def initialize(config_path, stderr:)
    @config_path = config_path
    @stderr = stderr
  end

  # Returns sessions, the least recently updated first. Sessions updated at the
  # same time are sorted by their IDs.
  def sessions
    @sessions ||=
      @config_path.glob("projects/*/*.jsonl").select(&:file?).
        filter_map { |path| load(path) }.
        sort_by { |session| [session.updated_at, session.id] }
  end

  # Finds a session by its ID or a prefix of its ID.
  def find(id)
    raise(Cq::Error, "empty session ID") if id.empty?

    exact_match = sessions.find { |session| session.id == id }
    return exact_match if exact_match

    matches = sessions.select { |session| session.id.start_with?(id) }
    raise(Cq::Error, "session not found: #{id}") if matches.empty?
    raise(Cq::Error, ["ambiguous session ID: #{id}", *matches.map(&:summary_line)].join("\n")) if matches.size > 1

    matches.first
  end

  private

  def load(path)
    Cq::Session.load(path)
  rescue SystemCallError => e
    @stderr.puts("cq: warning: #{e.message}")
    nil
  end
end
