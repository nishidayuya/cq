# frozen_string_literal: true

# Common methods of sessions of AI coding agents. A class including this
# module defines uuid, agent, title, project_path, original_project_path,
# models, started_at, updated_at, all_entries and resume_command.
module Cq::Session
  NO_TITLE = "(no title)"
  UNKNOWN_PROJECT_PATH = "(unknown)"
  UNKNOWN_MODEL = "(unknown)"

  # Returns the session ID: the UUID and the agent name separated by a colon,
  # such as "851394d9-d9d5-4511-bb66-53cf9403ac46:cc".
  def id
    "#{uuid}:#{agent}"
  end

  # Returns the names of the models that answered, in the order of their first
  # answers, or "(unknown)" if no model is recorded.
  def model_names
    return UNKNOWN_MODEL if models.empty?

    models.join(", ")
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
    return all_entries if verbose

    all_entries.select(&:utterance?).map(&:without_paste_tags)
  end

  # Returns lines of utterances.
  def utterance_lines
    entries.flat_map { |entry| entry.text.lines(chomp: true) }
  end

  private

  def first_line(text)
    return if !text.is_a?(String)

    text.each_line.map(&:strip).find { |line| !line.empty? }
  end
end
