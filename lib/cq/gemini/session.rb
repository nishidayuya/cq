# frozen_string_literal: true

require "json"
require "time"

module Cq
  module Gemini
    class Session
      attr_reader :file_path, :session_id, :start_time, :last_updated, :project_hash, :messages

      def initialize(file_path)
        @file_path = file_path
        load_data
      end

      def title
        @title ||= begin
          first_user_msg = messages.find { |m| m["type"] == "user" }
          content = first_user_msg ? message_content(first_user_msg) : messages.first&.dig("content")
          content ? content.strip.gsub(/\n.*/m, "")[0...100] : "No Title"
        end
      end

      def to_markdown(project_path: "Unknown")
        lines = []
        lines << "# Session: #{session_id}"
        lines << "- **Project Path:** #{project_path}"
        lines << "- **Date:** #{start_time}"
        lines << ""
        lines << "---"
        lines << ""

        messages.each do |msg|
          lines << format_message(msg)
          lines << ""
        end

        lines.join("\n")
      end

      def match?(phrase)
        regex = Regexp.new(phrase.to_s.force_encoding("UTF-8"), Regexp::IGNORECASE)
        messages.any? do |msg|
          message_content(msg).match?(regex)
        end
      end

      def matching_lines(phrase)
        regex = Regexp.new(phrase.to_s.force_encoding("UTF-8"), Regexp::IGNORECASE)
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
        data = JSON.parse(File.read(file_path, encoding: "UTF-8"))
        @session_id = data["sessionId"]
        @start_time = Time.parse(data["startTime"]) if data["startTime"]
        @last_updated = Time.parse(data["lastUpdated"]) if data["lastUpdated"]
        @project_hash = data["projectHash"]
        @messages = data["messages"] || []
      end

      def message_content(msg)
        content = msg["content"]
        if content.is_a?(Array)
          content.map { |c| c["text"] }.join("\n")
        else
          content.to_s
        end
      end

      def format_message(msg)
        case msg["type"]
        when "user"
          "### User\n#{message_content(msg)}"
        when "gemini", "model"
          format_gemini_message(msg)
        when "info"
          "_Info: #{message_content(msg)}_"
        else
          "### #{msg['type'].capitalize}\n#{message_content(msg)}"
        end
      end

      def format_gemini_message(msg)
        sections = ["### Model"]
        if msg["thoughts"] && !msg["thoughts"].empty?
          thought_text = msg["thoughts"].map { |t| t["description"] }.join("\n\n")
          sections << "> **Thought:** #{thought_text.gsub("\n", "\n> ")}"
        end
        sections << message_content(msg)

        if msg["toolCalls"]
          msg["toolCalls"].each do |tc|
            sections << "#### 🛠 Tool Call: `#{tc['name']}`"
            sections << "```json\n#{JSON.pretty_generate(tc['args'])}\n```"
            if tc["result"]
              sections << "#### 📥 Tool Response"
              tc["result"].each do |res|
                response_data = res.dig("functionResponse", "response") || res
                output = response_data["output"] || response_data.to_s
                sections << "```text\n#{output}\n```"
              end
            end
          end
        end

        sections.join("\n\n")
      end
    end
  end
end
