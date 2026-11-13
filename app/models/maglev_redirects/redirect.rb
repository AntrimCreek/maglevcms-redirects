module MaglevRedirects
  # An old URL path that sends visitors on to a new path or URL with a 301 or 302, like
  # WordPress's Redirection plugin. RedirectMiddleware follows them ahead of all routes,
  # Maglev's catch-all included, so a redirect wins over a live page at the same path.
  #
  # source_key and target_key are the downcased, normalized paths used for matching, so
  # lookups ignore case and the checks stay plain equality on every database.
  class Redirect < ActiveRecord::Base
    self.table_name = "maglev_redirects"

    STATUS_CODES = [ 301, 302 ].freeze
    MAX_LENGTH = 2000

    validates :source_path, presence: true, length: { maximum: MAX_LENGTH }
    validates :target, presence: true, length: { maximum: MAX_LENGTH }
    validates :status_code, inclusion: { in: STATUS_CODES }
    validate :source_path_allowed
    validate :source_path_unique
    validate :target_is_path_or_url
    validate :not_to_itself
    validate :not_chained

    before_validation :strip_attributes
    before_validation :normalize_source_path
    before_validation :set_target_key

    after_commit { self.class.clear_cache }
    after_rollback { self.class.clear_cache }

    scope :active, -> { where(active: true) }
    scope :ordered, -> { order(:source_key) }
    scope :search, ->(query) {
      next all if query.blank?

      pattern = "%#{sanitize_sql_like(query.strip)}%"
      where(arel_table[:source_path].matches(pattern, "\\")).or(where(arel_table[:target].matches(pattern, "\\")))
    }

    class << self
      # The active redirect for a request path, as { id:, target:, status_code: }, or nil
      def lookup(path)
        lookup_table[MaglevRedirects.path_key(path)]
      end

      # Count a followed redirect without touching updated_at (one UPDATE, safe under load)
      def record_hit(id)
        where(id:).update_all([ "hits_count = hits_count + 1, last_hit_at = ?", Time.current ])
      end

      def clear_cache
        cache_lock.synchronize { @lookup_table = nil }
      end

      private

      def lookup_table
        cache_lock.synchronize do
          if @lookup_table.nil? || @lookup_table_loaded_at < MaglevRedirects.config.cache_ttl.ago
            @lookup_table = active.pluck(:id, :source_key, :target, :status_code).to_h do |id, key, target, status_code|
              [ key, { id:, target:, status_code: }.freeze ]
            end.freeze
            @lookup_table_loaded_at = Time.current
          end
          @lookup_table
        end
      end

      def cache_lock
        @cache_lock ||= Mutex.new
      end
    end

    # Whether the target is on this site (a path) rather than a full URL
    def internal_target?
      target.to_s.start_with?("/") && !target.to_s.start_with?("//")
    end

    private

    def strip_attributes
      self.source_path = source_path.to_s.strip.presence
      self.target = target.to_s.strip.presence
      self.notes = notes.to_s.strip.presence
    end

    def normalize_source_path
      self.source_path = MaglevRedirects.normalize_path(source_path)
      self.source_key = source_path&.downcase
    end

    def set_target_key
      self.target_key = internal_target? ? MaglevRedirects.path_key(target) : nil
    end

    def others
      self.class.where.not(id:)
    end

    def source_path_allowed
      return if source_path.blank?

      if source_path == "/"
        errors.add(:source_path, :root)
      elsif MaglevRedirects.reserved_path?(source_path)
        errors.add(:source_path, :reserved)
      end
    end

    def source_path_unique
      errors.add(:source_path, :taken) if source_key.present? && others.exists?(source_key:)
    end

    def target_is_path_or_url
      return if target.blank? || internal_target?

      uri = URI.parse(target)
      errors.add(:target, :invalid_target) unless uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      errors.add(:target, :invalid_target)
    end

    def not_to_itself
      errors.add(:target, :itself) if source_key.present? && target_key == source_key
    end

    # A → B and B → C would send visitors through two hops (or round in a loop), so each
    # redirect must point straight at the final page.
    def not_chained
      return if source_key.blank? || target.blank? || target_key == source_key

      errors.add(:target, :chained) if target_key && others.exists?(source_key: target_key)
      errors.add(:source_path, :chained) if others.exists?(target_key: source_key)
    end
  end
end
