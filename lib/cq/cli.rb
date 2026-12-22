# frozen_string_literal: true

require "optparse"
require "pathname"

# Command line interface of cq
class Cq::Cli
  USAGE = <<~USAGE
    Usage: cq COMMAND [OPTIONS] [ARGUMENTS]

    Commands:
        list, ls [-l]                    List sessions
        show [-v] ID                     Show a session in Markdown
        grep [-l] [-i] PATTERN [ID...]   Search utterances of sessions
        skill                            Show a skill file (SKILL.md) for AI agents
        resume [AGENT_ARGS...] ID        Resume a session with its agent

    Options:
        -h, --help                       Show this help
            --version                    Show the version
  USAGE
  RESUME_USAGE = <<~USAGE
    Usage: cq resume [AGENT_ARGS...] ID
    Runs the agent of the session in its project path:
      "claude AGENT_ARGS... --resume UUID" for Claude Code (ID ending with ":cc")
      "agy AGENT_ARGS... --conversation UUID" for Google Antigravity (ID ending with ":agy")
        -h, --help                       Show this help (only when given alone)
  USAGE
  EXIT_STATUS_SUCCESS = 0
  EXIT_STATUS_NO_MATCH = 1
  EXIT_STATUS_ERROR = 2

  # Error of command line usage
  class UsageError < Cq::Error
    attr_reader :usage

    def initialize(message, usage)
      super(message)
      @usage = usage
    end
  end

  def initialize(stdout: $stdout, stderr: $stderr, env: ENV)
    @stdout = stdout
    @stderr = stderr
    @env = env
  end

  # Runs a command and returns its exit status.
  def run(argv)
    catch(:exit) do
      dispatch(argv.map { |arg| arg.dup.force_encoding(Encoding::UTF_8) })
    end
  rescue UsageError => e
    @stderr.puts("cq: #{e.message}", e.usage)
    EXIT_STATUS_ERROR
  rescue Cq::Error => e
    @stderr.puts("cq: #{e.message}")
    EXIT_STATUS_ERROR
  rescue Errno::EPIPE
    EXIT_STATUS_SUCCESS
  end

  private

  def dispatch(args)
    command = args.shift
    case command
    when "list", "ls"
      list(args)
    when "show"
      show(args)
    when "grep"
      grep(args)
    when "skill"
      skill(args)
    when "resume"
      resume(args)
    when "-h", "--help"
      @stdout.puts(USAGE)
      EXIT_STATUS_SUCCESS
    when "--version"
      @stdout.puts(Cq::VERSION)
      EXIT_STATUS_SUCCESS
    when nil
      raise(UsageError.new("missing command", USAGE))
    else
      raise(UsageError.new("unknown command: #{command}", USAGE))
    end
  end

  def list(args)
    options = parse_options(args, "Usage: cq list [-l]", {l: "Show also the start time and the project path"}, 0..0)
    history.sessions.each do |session|
      @stdout.puts(options.include?(:l) ? session.long_summary_line : session.summary_line)
    end
    EXIT_STATUS_SUCCESS
  end

  def show(args)
    options = parse_options(
      args,
      "Usage: cq show [-v] ID",
      {v: "Show also thinkings, tool calls, tool results and meta utterances"},
      1..1,
    )
    session = history.find(args.first)
    @stdout.print(Cq::Markdown.new(session, verbose: options.include?(:v)))
    EXIT_STATUS_SUCCESS
  end

  def grep(args)
    options = parse_options(
      args,
      "Usage: cq grep [-l] [-i] PATTERN [ID...]",
      {l: "Show only IDs of matched sessions", i: "Ignore case"},
      1..,
    )
    pattern, *ids = args
    regexp = compile(pattern, ignore_case: options.include?(:i))
    exit_status = EXIT_STATUS_NO_MATCH
    target_sessions(ids).each do |session|
      lines = session.utterance_lines.grep(regexp)
      next if lines.empty?

      exit_status = EXIT_STATUS_SUCCESS
      @stdout.puts(options.include?(:l) ? session.id : lines.map { |line| "#{session.id}:#{line}" })
    end
    exit_status
  end

  def skill(args)
    parse_options(args, "Usage: cq skill", {}, 0..0)
    @stdout.print(Cq.skill)
    EXIT_STATUS_SUCCESS
  end

  # Does not parse options because they are for the agent.
  def resume(args)
    raise(UsageError.new("wrong number of arguments", RESUME_USAGE)) if args.empty?

    if [%w[-h], %w[--help]].include?(args)
      @stdout.puts(RESUME_USAGE)
      return EXIT_STATUS_SUCCESS
    end

    *agent_args, id = args
    session = history.find(id)
    exec_agent(*session.resume_command(agent_args), chdir: resume_path(session))
  end

  # Returns the project path, or the original project path if the project path
  # is a removed worktree.
  def resume_path(session)
    raise(Cq::Error, "unknown project path: #{session.id}") if session.project_path == Cq::Session::UNKNOWN_PROJECT_PATH

    project_path = Pathname(session.project_path)
    return project_path if project_path.directory?

    original_path = session.original_project_path
    raise(Cq::Error, "project path not found: #{project_path}") if !original_path&.directory?

    @stderr.puts("cq: warning: project path not found: #{project_path}; resuming in #{original_path}")
    original_path
  end

  def exec_agent(command, *, chdir:)
    Kernel.exec(command, *, chdir: chdir.to_s)
  rescue SystemCallError => e
    raise(Cq::Error, "cannot execute #{command}: #{e.message}")
  end

  def parse_options(args, banner, flags, arity)
    options = Set.new
    parser = OptionParser.new(banner)
    # Remove predefined options because they write to $stdout and exit.
    parser.base.long.clear
    parser.base.short.clear
    flags.each do |flag, description|
      parser.on("-#{flag}", description) { options << flag }
    end
    parser.on("-h", "--help", "Show this help") do
      @stdout.puts(parser.help)
      throw(:exit, EXIT_STATUS_SUCCESS)
    end
    parser.parse!(args)
    raise(UsageError.new("wrong number of arguments", parser.help)) if !arity.cover?(args.size)

    options
  rescue OptionParser::ParseError => e
    raise(UsageError.new(e.message, parser.help))
  end

  def compile(pattern, ignore_case:)
    raise(Cq::Error, "invalid pattern: #{pattern.scrub}") if !pattern.valid_encoding?

    Regexp.new(pattern, ignore_case ? Regexp::IGNORECASE : nil)
  rescue RegexpError => e
    raise(Cq::Error, "invalid pattern: #{e.message}")
  end

  def target_sessions(ids)
    return history.sessions if ids.empty?

    specified_sessions = ids.map { |id| history.find(id) }
    history.sessions.select { |session| specified_sessions.include?(session) }
  end

  def history
    @history ||= Cq::History.new(
      [
        Cq::ClaudeCode::History.new(claude_config_path, stderr: @stderr),
        Cq::Antigravity::History.new(home_path / ".gemini/antigravity-cli", stderr: @stderr),
      ],
    )
  end

  def claude_config_path
    s_config_path = @env["CLAUDE_CONFIG_DIR"]
    return home_path / ".claude" if s_config_path.nil? || s_config_path.empty?

    Pathname(s_config_path)
  end

  def home_path
    s_home_path = @env["HOME"]
    return Pathname(Dir.home) if s_home_path.nil? || s_home_path.empty?

    Pathname(s_home_path)
  end
end
