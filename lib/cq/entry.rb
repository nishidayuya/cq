# frozen_string_literal: true

# A piece of a conversation: an utterance, a thinking, a tool call or a tool
# result.
Cq::Entry =
  Data.define(:kind, :text, :tool_name) {
    class << self
      # Returns an entry of a text, or nil if the text is not a string or is
      # blank.
      def from_text(kind, text)
        return if !text.is_a?(String) || text.strip.empty?

        new(kind:, text: text.strip)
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
