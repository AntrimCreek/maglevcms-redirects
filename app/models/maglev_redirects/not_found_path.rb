module MaglevRedirects
  # A path that answered 404, with a hit count, so editors can spot old URLs that still get
  # traffic and redirect them. NotFoundMiddleware records them; one row per path, matched
  # ignoring case through path_key.
  class NotFoundPath < ActiveRecord::Base
    self.table_name = "maglev_not_found_paths"

    MAX_LENGTH = 2000
    MAX_DETAIL_LENGTH = 500

    scope :ignored, -> { where(ignored: true) }
    scope :not_ignored, -> { where(ignored: false) }
    # Paths an active redirect now handles
    scope :redirected, -> { where(path_key: Redirect.active.select(:source_key)) }
    scope :unresolved, -> { where.not(path_key: Redirect.active.select(:source_key)) }
    scope :search, ->(query) {
      next all if query.blank?

      where(arel_table[:path].matches("%#{sanitize_sql_like(query.strip)}%", "\\"))
    }
    scope :stale, -> { where(last_seen_at: ...MaglevRedirects.config.not_found_retention.ago) }

    class << self
      # Counts a 404 for a request path. Never raises: logging must not break the 404 page.
      def record(path, referrer: nil, user_agent: nil)
        path = MaglevRedirects.normalize_path(path.to_s.delete("\u0000"))
        return if skip?(path)

        count_hit(path, referrer: detail(referrer), user_agent: detail(user_agent))
      rescue ActiveRecord::ActiveRecordError => error
        Rails.logger.warn("[MaglevRedirects::NotFoundPath] couldn't record #{path.inspect}: #{error.message}")
        nil
      end

      def skip?(path)
        ignored = MaglevRedirects.config.ignored_not_found_paths

        path.blank? || path == "/" || path.length > MAX_LENGTH || ignored&.match?(path) ||
          MaglevRedirects.reserved_path?(path)
      end

      private

      # Bumps the path's row, or creates it on its first 404. If another request creates it
      # in between, the unique index stops the duplicate and the bump is retried.
      def count_hit(path, referrer:, user_agent:)
        now = Time.current
        key = path.downcase
        details = { last_referrer: referrer, last_user_agent: user_agent }.compact
        retried = false

        begin
          assignments = [ "hits_count = hits_count + 1", "last_seen_at = :now", "updated_at = :now" ]
          assignments += details.keys.map { |column| "#{column} = :#{column}" }
          updated = where(path_key: key).update_all([ assignments.join(", "), { now:, **details } ])

          updated.positive? || create!(path:, path_key: key, hits_count: 1, first_seen_at: now, last_seen_at: now, **details)
        rescue ActiveRecord::RecordNotUnique
          raise if retried

          retried = true
          retry
        end
      end

      def detail(value)
        value.to_s.delete("\u0000").scrub.truncate(MAX_DETAIL_LENGTH, omission: "").presence
      end
    end

    # The active redirect that now handles this path, if any
    def redirect
      Redirect.active.find_by(source_key: path_key)
    end
  end
end
