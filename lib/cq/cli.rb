# frozen_string_literal: true

require "optparse"

# Command line interface for Cq
class Cq::Cli
  class << self
    # Start the CLI
    def start(args, gemini_dir: nil)
      new(gemini_dir:).start(args)
    end
  end

  # Initialize the CLI
  def initialize(gemini_dir: nil)
    @gemini_dir = gemini_dir
    @options = {}
  end

  # Process the arguments and start the command execution
  def start(args)
    subcommand = args.shift
    case subcommand
    when "gemini", "g"
      handle_gemini(args)
    when "claudecode", "cc"
      handle_claudecode(args)
    else
      puts("Unknown subcommand: #{subcommand}") if subcommand
      puts("Usage: cq [gemini|g|claudecode|cc] [list|ls|show|grep]")
    end
  end

  private

  def handle_gemini(args)
    @gemini_dir ||= nil
    parse_options(args, "gemini")

    scanner = Cq::Gemini::HistoryScanner.new(gemini_dir: @gemini_dir)
    execute_action(args, scanner)
  end

  def handle_claudecode(args)
    @claude_dir ||= nil
    parse_options(args, "claudecode")

    scanner = Cq::Claudecode::HistoryScanner.new(claude_dir: @claude_dir)
    execute_action(args, scanner)
  end

  def parse_options(args, command_name)
    parser =
      OptionParser.new do |opts|
        opts.banner = "Usage: cq #{command_name} [command] [options]"
        opts.on("-l", "Long format / UUID only for grep") do
          @options[:long] = true
        end
        opts.on("-f", "Do not sort") do
          @options[:no_sort] = true
        end
        opts.on("-v", "Verbose output") { @options[:verbose] = true }
      end

    begin
      parser.parse!(args)
    rescue OptionParser::InvalidOption => e
      warn(e.message)
      exit(1)
    end
  end

  def execute_action(args, scanner)
    action = args.shift
    case action
    when "list", "ls"
      execute_list(scanner)
    when "show"
      execute_show(scanner, args.shift)
    when "grep"
      execute_grep(scanner, args.shift)
    else
      puts("Unknown action: #{action}")
    end
  end

  def execute_list(scanner)
    sessions = scanner.sessions
    sessions = sessions.sort_by(&:last_updated).reverse unless @options[:no_sort]

    if @options[:long]
      print_long_list(sessions, scanner)
    else
      sessions.each { |s| puts(s.session_id) }
    end
  end

  def print_long_list(sessions, scanner)
    sessions.each do |s|
      path = scanner.project_path(s)
      puts("#{s.session_id} | #{s.last_updated} | #{s.start_time} | #{path} | #{s.title}")
    end
  end

  def execute_show(scanner, id)
    if id.nil?
      puts("Usage: cq show UUID")
      return
    end

    session = scanner.find_by_id(id)
    if session
      puts(session.to_markdown(project_path: scanner.project_path(session), verbose: @options[:verbose]))
    else
      puts("Session not found: #{id}")
    end
  end

  def execute_grep(scanner, phrase)
    if phrase.nil?
      puts("Usage: cq grep PHRASE")
      return
    end

    sessions = scanner.sessions
    sessions = sessions.sort_by(&:last_updated).reverse unless @options[:no_sort]

    sessions.each do |s|
      if @options[:long]
        puts(s.session_id) if s.match?(phrase)
      else
        lines = s.matching_lines(phrase)
        lines.each do |line|
          puts("#{s.session_id}: #{line}")
        end
      end
    end
  end
end
