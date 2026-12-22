# frozen_string_literal: true

# Sessions of all AI coding agents
class Cq::History
  AGENTS = %w[cc agy].freeze

  # histories: histories of agents, such as Cq::ClaudeCode::History
  def initialize(histories)
    @histories = histories
  end

  # Returns sessions, the least recently updated first. Sessions updated at the
  # same time are sorted by their IDs.
  def sessions
    @sessions ||= @histories.flat_map(&:sessions).sort_by { |session| [session.updated_at, session.id] }
  end

  # Finds a session by "PREFIX[:AGENT]": a prefix of the UUID of the session,
  # optionally followed by a colon and the agent name.
  def find(id)
    raise(Cq::Error, "empty session ID") if id.empty?

    exact_match = sessions.find { |session| session.id == id }
    return exact_match if exact_match

    uuid_prefix, agent = id.split(":", 2)
    raise(Cq::Error, "unknown agent: #{agent}") if agent && !AGENTS.include?(agent)

    matches =
      sessions.select { |session|
        session.uuid.start_with?(uuid_prefix) && (agent.nil? || session.agent == agent)
      }
    raise(Cq::Error, "session not found: #{id}") if matches.empty?
    raise(Cq::Error, ["ambiguous session ID: #{id}", *matches.map(&:summary_line)].join("\n")) if matches.size > 1

    matches.first
  end
end
