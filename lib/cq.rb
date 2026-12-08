# frozen_string_literal: true

# Cq lists, shows and searches conversation histories of AI coding agents.
module Cq
  TIME_FORMAT = "%Y-%m-%d %H:%M"

  # Base error class for Cq
  class Error < StandardError
  end
end

require_relative "cq/cli"
require_relative "cq/entry"
require_relative "cq/history"
require_relative "cq/markdown"
require_relative "cq/session"
require_relative "cq/skill"
require_relative "cq/version"
