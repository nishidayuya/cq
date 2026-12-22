# frozen_string_literal: true

require "json"
require "uri"

# A conversation of Google Antigravity stored as a SQLite database
class Cq::Antigravity::Session
  include Cq::Session

  FILE_URI_PREFIX = "file://"

  class << self
    # Returns nil if the file is not a session. summary is the row of the
    # conversation in conversation_summaries.db, or nil.
    def load(path, summary:)
      session = new(path, summary:)
      return if !session.updated_at

      session
    end
  end

  attr_reader :path, :started_at, :updated_at, :models

  def initialize(path, summary:)
    @path = path
    @summary = summary
    each_step do |step|
      read_time(Cq::Protobuf.dig(step, 5, 1))
      @first_user_line ||= first_line(Cq::Antigravity::Entries.user_input_text(step))
    end
    @models = read_models
  end

  # Returns the UUID of the conversation.
  def uuid
    path.basename(".db").to_s.dup.force_encoding(Encoding::UTF_8)
  end

  # Returns the agent name.
  def agent
    "agy"
  end

  # Returns the title of the summary or the first line of the first user input.
  def title
    summary_title = @summary&.fetch("title")
    return summary_title if summary_title.is_a?(String) && !summary_title.strip.empty?

    @first_user_line || NO_TITLE
  end

  # Returns the path of the first workspace.
  def project_path
    s_uris = @summary&.fetch("workspace_uris")
    s_uri = s_uris.is_a?(String) ? JSON.parse(s_uris).first : nil
    return UNKNOWN_PROJECT_PATH if !s_uri.is_a?(String) || !s_uri.start_with?(FILE_URI_PREFIX)

    URI.decode_uri_component(s_uri.delete_prefix(FILE_URI_PREFIX))
  rescue JSON::ParserError
    UNKNOWN_PROJECT_PATH
  end

  # Antigravity does not make worktrees.
  def original_project_path
    nil
  end

  # Returns the command to resume the conversation.
  def resume_command(args)
    ["agy", *args, "--conversation", uuid]
  end

  private

  def all_entries
    to_enum(:each_step).flat_map { |step| Cq::Antigravity::Entries.from_step(step) }
  end

  # Yields steps. Ignores broken steps.
  def each_step
    rows = query("SELECT step_payload FROM steps ORDER BY idx")
    rows.each do |(step)|
      next if !step.is_a?(String)

      yield(step)
    rescue Cq::Protobuf::Error
      next
    end
  end

  def read_models
    query("SELECT data FROM gen_metadata ORDER BY idx").
      filter_map { |(data)| model_name(data) }.
      uniq
  end

  # Returns the name of the model of a generation, or nil if it is unknown.
  def model_name(data)
    name = Cq::Protobuf.dig(data, 1, 19)
    return if !name.is_a?(String) || name.empty?

    name.dup.force_encoding(Encoding::UTF_8).scrub
  rescue Cq::Protobuf::Error
    nil
  end

  def query(sql)
    Cq::Antigravity::Database.query(path, sql)
  end

  def read_time(timestamp)
    return if !timestamp.is_a?(String)

    fields = Cq::Protobuf.parse(timestamp)
    time = Time.at(fields[1].first || 0, fields[2].first || 0, :nsec).localtime
    @started_at = [@started_at, time].compact.min
    @updated_at = [@updated_at, time].compact.max
  end
end
