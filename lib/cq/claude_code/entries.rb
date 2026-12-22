# frozen_string_literal: true

require "json"

# Converts records (lines of a session file) of Claude Code to entries.
module Cq::ClaudeCode::Entries
  class << self
    # Converts a record to entries.
    def from_record(record)
      message = record["message"]
      return [] if !message.is_a?(Hash)

      case record["type"]
      when "user"
        from_user(message["content"], record["isMeta"] ? :meta : :user)
      when "assistant"
        from_assistant(message["content"])
      else
        []
      end
    end

    private

    def from_user(content, kind)
      return [Cq::Entry.from_text(kind, content)].compact if content.is_a?(String)

      elements(content).filter_map { |element|
        case element["type"]
        when "text"
          Cq::Entry.from_text(kind, element["text"])
        when "tool_result"
          Cq::Entry.new(kind: :tool_result, text: result_text(element["content"]))
        end
      }
    end

    def from_assistant(content)
      return [Cq::Entry.from_text(:assistant, content)].compact if content.is_a?(String)

      elements(content).filter_map { |element|
        case element["type"]
        when "text"
          Cq::Entry.from_text(:assistant, element["text"])
        when "thinking"
          Cq::Entry.from_text(:thinking, element["thinking"])
        when "tool_use"
          Cq::Entry.new(kind: :tool_call, text: JSON.pretty_generate(element["input"]), tool_name: element["name"].to_s)
        end
      }
    end

    def elements(content)
      return [] if !content.is_a?(Array)

      content.grep(Hash)
    end

    def result_text(content)
      return content if content.is_a?(String)

      elements(content).map { |element|
        element["type"] == "text" ? element["text"].to_s : "[#{element['type']}]"
      }.join("\n")
    end
  end
end
