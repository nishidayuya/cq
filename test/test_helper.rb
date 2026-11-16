# frozen_string_literal: true

# Fix the time zone to test that times are shown in the local time zone.
ENV["TZ"] = "JST-9"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "cq"

require "test-unit"
