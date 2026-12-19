# frozen_string_literal: true

# Markdown representation of a session
class Cq::Markdown
  SPEAKERS = {
    user: "User",
    meta: "User (meta)",
    assistant: "Assistant",
    thinking: "Assistant",
    tool_call: "Assistant",
  }.freeze
  SUBSECTION_KINDS = %i[tool_call tool_result].freeze

  def initialize(session, verbose: false)
    @session = session
    @verbose = verbose
  end

  # Returns the Markdown text.
  def to_s
    "#{[*header, *body].join("\n\n")}\n"
  end

  private

  def header
    [
      "# Session: #{@session.id}",
      [
        "- Title: #{@session.title}",
        "- Project Path: #{@session.project_path}",
        "- Model: #{@session.model_names}",
        "- Started: #{@session.started_at.strftime(Cq::TIME_FORMAT)}",
        "- Last Updated: #{@session.updated_at.strftime(Cq::TIME_FORMAT)}",
      ].join("\n"),
      "---",
    ]
  end

  def body
    speaker = nil
    in_subsection = false
    @session.entries(verbose: @verbose).flat_map { |entry|
      previous_speaker = speaker
      was_in_subsection = in_subsection
      speaker = SPEAKERS.fetch(entry.kind, speaker)
      in_subsection = SUBSECTION_KINDS.include?(entry.kind)
      heading_needed = speaker != previous_speaker || (was_in_subsection && !in_subsection)
      [*("## #{speaker}" if heading_needed), *blocks(entry)]
    }
  end

  def blocks(entry)
    case entry.kind
    when :thinking
      ["**Thinking:** #{shift_headings(entry.text)}".gsub(/^/, "> ").gsub(/[ \t]+$/, "")]
    when :tool_call
      ["### Tool Call: #{entry.tool_name}", fenced(entry.text, "json")]
    when :tool_result
      ["### Tool Result", fenced(entry.text)]
    else
      [shift_headings(entry.text)]
    end
  end

  # Shifts ATX headings outside fenced code blocks so that the first one is
  # level 3, below the "## User" and "## Assistant" headings, keeping the
  # relative levels of the others between 3 and 6.
  def shift_headings(text)
    offset = nil
    fence = nil
    text.each_line.map { |line|
      if fence
        fence = nil if line.match?(/\A {0,3}#{Regexp.escape(fence)}#{Regexp.escape(fence.chr)}*[ \t]*$/)
        next line
      end

      fence = line[/\A {0,3}(`{3,}|~{3,})/, 1]
      next line if fence

      match = line.match(/\A( {0,3})(\#{1,6})(?=[ \t]|$)/)
      next line if !match

      offset ||= 3 - match[2].size
      "#{match[1]}#{"#" * (match[2].size + offset).clamp(3, 6)}#{match.post_match}"
    }.join
  end

  def fenced(text, language = "")
    fence = "`" * ([2, *text.scan(/`+/).map(&:size)].max + 1)
    "#{fence}#{language}\n#{text.chomp}\n#{fence}"
  end
end
