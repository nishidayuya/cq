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
          content = first_user_msg ? first_user_msg["content"] : messages.first&.dig("content")
          content ? content.strip.gsub(/\n.*/m, "")[0...100] : "No Title"
        end
      end

      private

      def load_data
        data = JSON.parse(File.read(file_path))
        @session_id = data["sessionId"]
        @start_time = Time.parse(data["startTime"]) if data["startTime"]
        @last_updated = Time.parse(data["lastUpdated"]) if data["lastUpdated"]
        @project_hash = data["projectHash"]
        @messages = data["messages"] || []
      end
    end
  end
end
