# frozen_string_literal: true

# Conversations under a data directory of Google Antigravity CLI
class Cq::Antigravity::History
  def initialize(data_path, stderr:)
    @data_path = data_path
    @stderr = stderr
  end

  # Returns sessions in no particular order. Conversations of subagents are not
  # sessions.
  def sessions
    summaries = read_summaries
    @data_path.glob("conversations/*.db").select(&:file?).filter_map { |path|
      summary = summaries[path.basename(".db").to_s]
      next if subagent?(summary)

      load(path, summary)
    }
  end

  private

  def load(path, summary)
    Cq::Antigravity::Session.load(path, summary:)
  rescue SystemCallError, Cq::Error => e
    @stderr.puts("cq: warning: #{e.message}")
    nil
  end

  # Returns a hash from conversation IDs to rows of conversation_summaries.
  def read_summaries
    path = @data_path / "conversation_summaries.db"
    return {} if !path.file?

    Cq::Antigravity::Database.query(path, "SELECT * FROM conversation_summaries", results_as_hash: true).
      to_h { |row| [row["conversation_id"], row] }
  rescue SystemCallError, Cq::Error => e
    @stderr.puts("cq: warning: #{e.message}")
    {}
  end

  def subagent?(summary)
    return false if !summary

    nesting_depth = summary["nesting_depth"]
    (nesting_depth.is_a?(Integer) && nesting_depth.positive?) || !summary["parent_conversation_id"].to_s.empty?
  end
end
