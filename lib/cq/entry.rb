# frozen_string_literal: true

require "json"

# A piece of a conversation: an utterance, a thinking, a tool call or a tool
# result.
Cq::Entry =
  Data.define(:kind, :text, :tool_name) {
    class << self
      # Converts a record (a line of a session file) to entries.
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
        return [text_entry(kind, content)].compact if content.is_a?(String)

        elements(content).filter_map { |element|
          case element["type"]
          when "text"
            text_entry(kind, element["text"])
          when "tool_result"
            new(kind: :tool_result, text: result_text(element["content"]))
          end
        }
      end

      def from_assistant(content)
        return [text_entry(:assistant, content)].compact if content.is_a?(String)

        elements(content).filter_map { |element|
          case element["type"]
          when "text"
            text_entry(:assistant, element["text"])
          when "thinking"
            text_entry(:thinking, element["thinking"])
          when "tool_use"
            new(kind: :tool_call, text: JSON.pretty_generate(element["input"]), tool_name: element["name"].to_s)
          end
        }
      end

      def elements(content)
        return [] if !content.is_a?(Array)

        content.grep(Hash)
      end

      def text_entry(kind, text)
        return if !text.is_a?(String) || text.strip.empty?

        new(kind:, text: text.strip)
      end

      def result_text(content)
        return content if content.is_a?(String)

        elements(content).map { |element|
          element["type"] == "text" ? element["text"].to_s : "[#{element['type']}]"
        }.join("\n")
      end
    end

    def initialize(kind:, text:, tool_name: nil)
      super
    end

    # Returns whether this is what a user or an assistant said.
    def utterance?
      %i[user assistant].include?(kind)
    end

    # Returns the entry without lines of tags around pasted texts, and line
    # breaks around the tags, if this is what a user said.
    def without_paste_tags
      return self if kind != :user

      with(text: text.gsub(%r{\n*^</?pasted_content id="[^"\n]*">$\n*}, "\n").strip)
    end
  }
