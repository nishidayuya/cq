# frozen_string_literal: true

# Sessions under a configuration directory of Claude Code
class Cq::History
  def initialize(config_path, stderr:)
    @config_path = config_path
    @stderr = stderr
  end

  # Returns sessions, the most recently updated first.
  def sessions
    @sessions ||=
      @config_path.glob("projects/*/*.jsonl").select(&:file?).
        filter_map { |path| load(path) }.
        sort { |a, b| [b.updated_at, a.id] <=> [a.updated_at, b.id] }
  end

  # Finds a session by its ID or a prefix of its ID.
  def find(id)
    raise(Cq::Error, "empty session ID") if id.empty?

    exact_match = sessions.find { |session| session.id == id }
    return exact_match if exact_match

    matches = sessions.select { |session| session.id.start_with?(id) }
    raise(Cq::Error, "session not found: #{id}") if matches.empty?
    if matches.size > 1
      raise(Cq::Error, ["ambiguous session ID: #{id}", *matches.reverse.map(&:summary_line)].join("\n"))
    end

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
