# frozen_string_literal: true

require "json"
require "time"

# A session of Claude Code stored as a JSON Lines file
class Cq::Session
  NO_TITLE = "(no title)"
  UNKNOWN_PROJECT_PATH = "(unknown)"
  UNKNOWN_MODEL = "(unknown)"
  SYNTHETIC_MODEL = "<synthetic>"

  class << self
    # Returns nil if the file is not a session.
    def load(path)
      session = new(path)
      return if !session.updated_at

      session
    end
  end

  attr_reader :path, :started_at, :updated_at

  def initialize(path)
    @path = path
    @models = []
    each_record do |record|
      read_time(record["timestamp"])
      @project_path ||= record["cwd"]
      @original_project_path ||= original_cwd(record)
      @custom_title = first_line(record["customTitle"]) || @custom_title if record["type"] == "custom-title"
      @first_user_line ||= first_user_line(record)
      add_model(record)
    end
  end

  # Returns the session ID.
  def id
    path.basename(".jsonl").to_s.dup.force_encoding(Encoding::UTF_8)
  end

  # Returns the custom title or the first line of the first user utterance.
  def title
    @custom_title || @first_user_line || NO_TITLE
  end

  # Returns the working directory where the session started.
  def project_path
    @project_path || UNKNOWN_PROJECT_PATH
  end

  # Returns the working directory where a worktree of Claude Code (such as
  # "claude -w") was made from, or nil if the session has not used a worktree.
  def original_project_path
    @original_project_path && Pathname(@original_project_path)
  end

  # Returns the names of the models that answered, in the order of their first
  # answers, or "(unknown)" if no model is recorded.
  def model_names
    return UNKNOWN_MODEL if @models.empty?

    @models.join(", ")
  end

  # Returns a line for the default format of "cq list".
  def summary_line
    [id, updated_at.strftime(Cq::TIME_FORMAT), title].join("\t")
  end

  # Returns a line for the long format of "cq list".
  def long_summary_line
    [id, updated_at.strftime(Cq::TIME_FORMAT), started_at.strftime(Cq::TIME_FORMAT), project_path, title].join("\t")
  end

  # Returns utterances. When verbose, returns also thinkings, tool calls, tool
  # results and meta utterances.
  def entries(verbose: false)
    all_entries = to_enum(:each_record).flat_map { |record| Cq::Entry.from_record(record) }
    return all_entries if verbose

    all_entries.select(&:utterance?).map(&:without_paste_tags)
  end

  # Returns lines of utterances.
  def utterance_lines
    entries.flat_map { |entry| entry.text.lines(chomp: true) }
  end

  private

  def original_cwd(record)
    return if record["type"] != "worktree-state"

    worktree_session = record["worktreeSession"]
    return if !worktree_session.is_a?(Hash)

    original_cwd = worktree_session["originalCwd"]
    return if !original_cwd.is_a?(String) || original_cwd.empty?

    original_cwd
  end

  def add_model(record)
    return if record["type"] != "assistant"

    message = record["message"]
    return if !message.is_a?(Hash)

    model = message["model"]
    return if !model.is_a?(String) || model.empty? || model == SYNTHETIC_MODEL || @models.include?(model)

    @models << model
  end

  def first_user_line(record)
    user_entry = Cq::Entry.from_record(record).find { |entry| entry.kind == :user }
    first_line(user_entry&.without_paste_tags&.text)
  end

  def each_record
    path.each_line(encoding: Encoding::UTF_8) do |line|
      record = parse(line)
      yield(record) if record.is_a?(Hash)
    end
  end

  def parse(line)
    JSON.parse(line.scrub)
  rescue JSON::ParserError
    nil
  end

  def read_time(timestamp)
    return if !timestamp.is_a?(String)

    time = Time.iso8601(timestamp).localtime
    @started_at ||= time
    @updated_at = time
  rescue ArgumentError
    nil
  end

  def first_line(text)
    return if !text.is_a?(String)

    text.each_line.map(&:strip).find { |line| !line.empty? }
  end
end
