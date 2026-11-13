require "csv"

module MaglevRedirects
  # Exports Redirects to CSV and imports them back. Imports match rows to existing redirects by
  # source path (ignoring case) and update them; new paths are created. A file with any bad row
  # changes nothing, so it can be fixed and uploaded again.
  #
  # Columns: source, target, code, active, notes (hits and last_hit_at are export-only).
  # Header names are matched loosely ("from"/"to", "status_code"...), and a WordPress Redirection
  # export's "title" and "status" (enabled/disabled) columns are read as notes and active.
  class RedirectCsv
    EXPORT_HEADERS = %w[source target code active notes hits last_hit_at].freeze
    MAX_FILE_SIZE = 5.megabytes

    HEADER_ALIASES = {
      source: %w[source source_path source_url from old old_url url],
      target: %w[target target_url to new new_url destination],
      status_code: %w[code status_code http_code redirect_code],
      active: %w[active enabled status],
      notes: %w[notes note title description],
      regex: %w[regex]
    }.freeze

    TRUE_VALUES = %w[1 true yes y enabled active].freeze
    FALSE_VALUES = %w[0 false no n disabled inactive].freeze

    Result = Data.define(:created, :updated, :unchanged, :errors) do
      def success? = errors.empty?
    end

    def self.export(redirects = Redirect.ordered)
      CSV.generate do |csv|
        csv << EXPORT_HEADERS
        redirects.each do |redirect|
          csv << [ redirect.source_path, redirect.target, redirect.status_code, redirect.active,
                   redirect.notes, redirect.hits_count, redirect.last_hit_at&.iso8601 ]
        end
      end
    end

    def initialize(file)
      @file = file
    end

    # => Result; errors are [line number, message] pairs
    def import
      rows = parse
      return rows if rows.is_a?(Result)

      counts = { created: 0, updated: 0, unchanged: 0 }
      errors = []

      Redirect.transaction do
        rows.each do |line, row|
          message = import_row(row, counts)
          errors << [ line, message ] if message
        end
        raise ActiveRecord::Rollback if errors.any?
      end

      errors.any? ? Result.new(created: 0, updated: 0, unchanged: 0, errors:) : Result.new(**counts, errors: [])
    end

    private

    def t(key, **options) = I18n.t("maglev_redirects.redirect_csv.errors.#{key}", **options)

    def failure(message, line: nil) = Result.new(created: 0, updated: 0, unchanged: 0, errors: [ [ line, message ] ])

    # => [[line number, { source:, target:, ... }], ...] or a failed Result
    def parse
      return failure(t(:no_file)) if @file.blank?
      return failure(t(:too_large, size: "5 MB")) if @file.size > MAX_FILE_SIZE

      csv = CSV.new(File.read(@file.path, mode: "r:bom|utf-8"), headers: true, return_headers: true)
      columns = map_headers(csv.shift&.headers.to_a)
      missing = %i[source target] - columns.keys
      return failure(t(:missing_columns, columns: missing.join(", "))) if missing.any?

      # Line numbers as a spreadsheet shows them (the header is line 1); blank lines are skipped
      csv.filter_map do |csv_row|
        row = columns.transform_values { |header| csv_row[header].to_s.strip.presence }
        [ csv.lineno, row ] if row.values.any?
      end
    rescue CSV::MalformedCSVError, ArgumentError, Encoding::CompatibilityError => error
      failure(t(:unreadable, message: error.message))
    end

    # { attribute => the file's header for it }
    def map_headers(headers)
      normalized = headers.compact.index_by { |header| header.to_s.strip.downcase.tr(" -", "__") }
      HEADER_ALIASES.filter_map do |attribute, aliases|
        header = aliases.lazy.filter_map { |name| normalized[name] }.first
        [ attribute, header ] if header
      end.to_h
    end

    # Returns an error message, or nil when the row was saved (or already matched)
    def import_row(row, counts)
      return t(:regex) if truthy?(row[:regex])

      source_path = MaglevRedirects.normalize_path(row[:source])
      redirect = Redirect.find_or_initialize_by(source_key: source_path.to_s.downcase)
      # An existing redirect keeps its own capitalization of the path
      redirect.source_path = source_path if redirect.new_record?
      redirect.target = row[:target]
      redirect.status_code = row[:status_code].presence || redirect.status_code
      redirect.active = boolean(row[:active]) unless row[:active].nil?
      redirect.notes = row[:notes] if row.key?(:notes)

      return t(:active, value: row[:active]) if redirect.active.nil?

      if redirect.persisted? && !redirect.changed?
        counts[:unchanged] += 1
        return
      end

      new_record = redirect.new_record?
      return redirect.errors.full_messages.to_sentence unless redirect.save

      counts[new_record ? :created : :updated] += 1
      nil
    end

    def boolean(value)
      downcased = value.to_s.downcase
      return true if downcased.in?(TRUE_VALUES)
      false if downcased.in?(FALSE_VALUES)
    end

    def truthy?(value) = boolean(value) == true
  end
end
