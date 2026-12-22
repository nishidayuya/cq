# frozen_string_literal: true

require "json"

# Converts steps of conversations of Google Antigravity to entries. A step is
# a message of Protocol Buffers. Its schema is not published, so the field
# numbers below are what Antigravity CLI recorded.
module Cq::Antigravity::Entries
  STEP_TYPE_USER_INPUT = 14
  STEP_TYPE_PLANNER_RESPONSE = 15
  STEP_TYPE_TOOL = 132

  class << self
    # Converts a step to entries.
    def from_step(step)
      fields = Cq::Protobuf.parse(step)
      case fields[1].first
      when STEP_TYPE_USER_INPUT
        [Cq::Entry.from_text(:user, user_input_text(step))].compact
      when STEP_TYPE_PLANNER_RESPONSE
        from_planner_response(fields[20].first)
      when STEP_TYPE_TOOL
        from_tool(step)
      else
        []
      end
    end

    # Returns the text of a step of a user input, or nil if the step is not.
    def user_input_text(step)
      return if Cq::Protobuf.dig(step, 1) != STEP_TYPE_USER_INPUT

      utf8(Cq::Protobuf.dig(step, 19, 2))
    end

    private

    def from_planner_response(response)
      return [] if !response.is_a?(String)

      fields = Cq::Protobuf.parse(response)
      [
        Cq::Entry.from_text(:thinking, utf8(fields[3].first)),
        Cq::Entry.from_text(:assistant, utf8(fields[1].first)),
        *fields[7].map { |tool_call| from_tool_call(tool_call) },
      ].compact
    end

    def from_tool_call(tool_call)
      fields = Cq::Protobuf.parse(tool_call)
      Cq::Entry.new(
        kind: :tool_call,
        text: pretty_json(utf8(fields[3].first).to_s),
        tool_name: utf8(fields[2].first).to_s,
      )
    end

    def from_tool(step)
      result = utf8(Cq::Protobuf.dig(step, 140, 2, 1))
      return [] if !result

      [Cq::Entry.new(kind: :tool_result, text: result)]
    end

    def pretty_json(json)
      JSON.pretty_generate(JSON.parse(json))
    rescue JSON::ParserError
      json
    end

    def utf8(bytes)
      return if !bytes.is_a?(String)

      bytes.dup.force_encoding(Encoding::UTF_8).scrub
    end
  end
end
