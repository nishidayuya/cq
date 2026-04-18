# frozen_string_literal: true

require "optparse"

module Cq
  class Cli
    def self.start(args, gemini_dir: nil)
      new(gemini_dir:).start(args)
    end

    def initialize(gemini_dir: nil)
      @gemini_dir = gemini_dir
      @options = {}
    end

    def start(args)
      subcommand = args.shift
      case subcommand
      when "gemini"
        handle_gemini(args)
      else
        if subcommand
          puts "Unknown subcommand: #{subcommand}"
        end
        puts "Usage: cq gemini [list|ls|show|grep]"
      end
    end

    private

    def handle_gemini(args)
      parser = OptionParser.new do |opts|
        opts.banner = "Usage: cq gemini [command] [options]"
        opts.on("-l", "Long format / UUID only for grep") { @options[:long] = true }
        opts.on("-f", "Do not sort") { @options[:no_sort] = true }
      end

      begin
        parser.parse!(args)
      rescue OptionParser::InvalidOption => e
        warn e.message
        exit 1
      end

      action = args.shift
      case action
      when "list", "ls"
        execute_list
      when "show"
        execute_show(args.shift)
      when "grep"
        execute_grep(args.shift)
      else
        puts "Unknown gemini action: #{action}"
      end
    end

    def execute_list
      scanner = Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
      sessions = scanner.sessions

      unless @options[:no_sort]
        sessions = sessions.sort_by(&:last_updated).reverse
      end

      if @options[:long]
        print_long_list(sessions, scanner)
      else
        sessions.each { |s| puts s.session_id }
      end
    end

    def print_long_list(sessions, scanner)
      sessions.each do |s|
        path = scanner.project_path(s)
        puts "#{s.session_id} | #{s.last_updated} | #{s.start_time} | #{path} | #{s.title}"
      end
    end

    def execute_show(id)
      if id.nil?
        puts "Usage: cq gemini show UUID"
        return
      end

      scanner = Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
      session = scanner.find_by_id(id)

      if session
        puts session.to_markdown(project_path: scanner.project_path(session))
      else
        puts "Session not found: #{id}"
      end
    end

    def execute_grep(phrase)
      if phrase.nil?
        puts "Usage: cq gemini grep PHRASE"
        return
      end

      scanner = Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
      sessions = scanner.sessions

      unless @options[:no_sort]
        sessions = sessions.sort_by(&:last_updated).reverse
      end

      sessions.each do |s|
        if @options[:long]
          puts s.session_id if s.match?(phrase)
        else
          lines = s.matching_lines(phrase)
          lines.each do |line|
            puts "#{s.session_id}: #{line}"
          end
        end
      end
    end
  end
end
