# frozen_string_literal: true

require "json"
require "time"

# Representation of a Claude Code session
class Cq::Claudecode::Session
  attr_reader :file_path, :session_id, :start_time, :last_updated, :project_path, :messages

  # Initialize a session with a file path
  def initialize(file_path)
    @file_path = file_path
    @messages = []
    load_data
  end

  # Get the title of the session
  def title
    @title ||=
      begin
        custom_title_msg = messages.find { |m| m["type"] == "custom-title" }
        return custom_title_msg["title"] if custom_title_msg && custom_title_msg["title"]

        first_user_msg = messages.find { |m| m["type"] == "user" && !m["isMeta"] }
        content = first_user_msg ? message_content(first_user_msg) : ""
        content ? content.strip.gsub(/\n.*/m, "")[0...100] : "No Title"
      end
  end

  # Convert the session to markdown format
  def to_markdown(project_path: nil, verbose: false)
    lines = []
    lines << "# Session: #{session_id}"
    lines << "- **Project Path:** #{project_path || @project_path}"
    lines << "- **Date:** #{start_time}"
    lines << ""
    lines << "---"
    lines << ""

    messages.each do |msg|
      formatted = format_message(msg, verbose:)
      next if formatted.nil? || formatted.empty?

      lines << formatted
      lines << ""
    end

    lines.join("\n")
  end

  # Check if the session matches a search phrase
  def match?(phrase)
    regex = Regexp.new(phrase.to_s, Regexp::IGNORECASE)
    messages.any? { |msg| message_content(msg).match?(regex) }
  end

  # Get all lines in the session that match a search phrase
  def matching_lines(phrase)
    regex = Regexp.new(phrase.to_s, Regexp::IGNORECASE)
    results = []
    messages.each do |msg|
      content = message_content(msg)
      content.split("\n").each do |line|
        results << line if line.match?(regex)
      end
    end
    results
  end

  private

  def load_data
    lines = File.readlines(file_path, encoding: "UTF-8")
    lines.each do |line|
      data = JSON.parse(line)
      @session_id ||= data["sessionId"]
      @project_path ||= data["cwd"]

      timestamp = data["timestamp"]
      if timestamp
        begin
          time = timestamp.is_a?(Numeric) ? Time.at(timestamp / 1000.0) : Time.parse(timestamp)
          @start_time ||= time
          @last_updated = time
        rescue ArgumentError
          # Ignore invalid time
        end
      end

      @messages << data if %w[user assistant system custom-title].include?(data["type"])
    rescue JSON::ParserError
      # Skip invalid JSON
    end
  end

  def message_content(msg)
    case msg["type"]
    when "user", "system"
      msg.dig("message", "content") || ""
    when "assistant"
      content = msg.dig("message", "content")
      if content.is_a?(Array)
        content.map { |c|
          case c["type"]
          when "text" then c["text"]
          when "thinking" then c["thinking"]
          when "tool_use" then "Tool Use: #{c['name']}(#{c['input'].to_json})"
          else ""
          end
        }.join("\n")
      else
        content.to_s
      end
    else
      ""
    end
  end

  def format_message(msg, verbose: false)
    case msg["type"]
    when "user"
      return if msg["isMeta"] && !verbose

      "### User\n#{message_content(msg)}"
    when "assistant"
      format_assistant_message(msg, verbose:)
    when "system"
      verbose ? "### System\n#{message_content(msg)}" : nil
    end
  end

  def format_assistant_message(msg, verbose: false)
    sections = ["### Assistant"]
    content = msg.dig("message", "content")

    if content.is_a?(Array)
      content.each do |c|
        case c["type"]
        when "thinking"
          if verbose && c["thinking"] && !c["thinking"].empty?
            sections << "> **Thinking:** #{c['thinking'].gsub("\n", "\n> ")}"
          end
        when "text"
          sections << c["text"] if c["text"] && !c["text"].empty?
        when "tool_use"
          if verbose
            sections << "#### 🛠 Tool Call: `#{c['name']}`"
            sections << "```json\n#{JSON.pretty_generate(c['input'])}\n```"
          end
        end
      end
    else
      sections << content.to_s
    end

    sections.join("\n\n")
  end
end
