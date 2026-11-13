module MaglevRedirects
  # Deletes 404 paths not seen for config.not_found_retention, so bot traffic can't grow the
  # table forever. Schedule it daily (the install generator adds it to config/recurring.yml).
  class NotFoundPathCleanupJob < ActiveJob::Base
    queue_as :default

    def perform
      NotFoundPath.stale.in_batches(of: 1000).delete_all
    end
  end
end
