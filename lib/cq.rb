# frozen_string_literal: true

require "pathname"

# Cq lists, shows and searches conversation histories of AI coding agents.
module Cq
  TIME_FORMAT = "%Y-%m-%d %H:%M"

  # Base error class for Cq
  class Error < StandardError
  end

  # Histories of Claude Code
  module ClaudeCode
  end

  # Histories of Google Antigravity
  module Antigravity
  end

  class << self
    # Returns the skill file (SKILL.md) that teaches AI agents how to use cq.
    def skill
      (Pathname(__dir__) / "cq/skill.md").read(encoding: Encoding::UTF_8) % {VERSION:}
    end
  end
end

require_relative "cq/cli"
require_relative "cq/entry"
require_relative "cq/history"
require_relative "cq/markdown"
require_relative "cq/protobuf"
require_relative "cq/session"
require_relative "cq/version"

require_relative "cq/antigravity/database"
require_relative "cq/antigravity/entries"
require_relative "cq/antigravity/history"
require_relative "cq/antigravity/session"
require_relative "cq/claude_code/entries"
require_relative "cq/claude_code/history"
require_relative "cq/claude_code/session"
