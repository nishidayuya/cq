# frozen_string_literal: true

require "sqlite3"

# Read-only access to SQLite databases of Google Antigravity
module Cq::Antigravity::Database
  class << self
    # Returns the rows of a query. Raises Cq::Error if the database cannot be
    # read.
    def query(path, sql, results_as_hash: false)
      db = SQLite3::Database.new(path.to_s, readonly: true, results_as_hash:)
      db.execute(sql)
    rescue SQLite3::Exception => e
      # The message of SQLite3::Exception ends with ":" and the SQL in the next
      # line.
      raise(Cq::Error, "cannot read #{path}: #{e.message.lines.first.to_s.chomp.delete_suffix(':')}")
    ensure
      db&.close
    end
  end
end
