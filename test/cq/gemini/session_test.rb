# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require "json"

class Cq::Gemini::SessionTest < Test::Unit::TestCase
  def setup
    @tmpdir = Dir.mktmpdir
    @json_path = File.join(@tmpdir, "session.json")
    @data = {
      "sessionId" => "uuid-123",
      "startTime" => "2026-04-18T08:21:45Z",
      "lastUpdated" => "2026-04-18T09:00:00Z",
      "projectHash" => "hash-456",
      "messages" => [
        { "type" => "user", "content" => "Hello world\nHow are you?" },
        { "type" => "model", "content" => "I am fine." }
      ]
    }
    File.write(@json_path, JSON.generate(@data))
  end

  def teardown
    FileUtils.remove_entry(@tmpdir)
  end

  def test_initialize_and_attributes
    session = Cq::Gemini::Session.new(@json_path)
    assert_equal "uuid-123", session.session_id
    assert_equal Time.parse("2026-04-18T08:21:45Z"), session.start_time
    assert_equal Time.parse("2026-04-18T09:00:00Z"), session.last_updated
    assert_equal "hash-456", session.project_hash
    assert_equal 2, session.messages.size
  end

  def test_title
    session = Cq::Gemini::Session.new(@json_path)
    assert_equal "Hello world", session.title
  end
end
