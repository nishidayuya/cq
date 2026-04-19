# frozen_string_literal: true

# Cq is a tool for managing Gemini history
module Cq
  # Gemini related functionality
  module Gemini
  end

  # Base error class for Cq
  class Error < StandardError
  end
end

require_relative "cq/cli"
require_relative "cq/gemini/history_scanner"
require_relative "cq/gemini/session"
require_relative "cq/version"
