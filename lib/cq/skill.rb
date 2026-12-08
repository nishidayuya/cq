# frozen_string_literal: true

require "pathname"
require_relative "version"

module Cq
  # Skill file (SKILL.md) that teaches AI agents how to use cq
  SKILL = ((Pathname(__dir__) / "skill.md").read(encoding: Encoding::UTF_8) % {VERSION:}).freeze
end
