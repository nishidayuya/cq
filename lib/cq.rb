# frozen_string_literal: true

require "pathname"

# Cq lists, shows and searches conversation histories of AI coding agents.
module Cq
  TIME_FORMAT = "%Y-%m-%d %H:%M"

  # Base error class for Cq
  class Error < StandardError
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
require_relative "cq/session"
require_relative "cq/version"
