# frozen_string_literal: true

# Sessions under a configuration directory of Claude Code
class Cq::ClaudeCode::History
  def initialize(config_path, stderr:)
    @config_path = config_path
    @stderr = stderr
  end

  # Returns sessions in no particular order.
  def sessions
    @config_path.glob("projects/*/*.jsonl").select(&:file?).filter_map { |path| load(path) }
  end

  private

  def load(path)
    Cq::ClaudeCode::Session.load(path)
  rescue SystemCallError => e
    @stderr.puts("cq: warning: #{e.message}")
    nil
  end
end
