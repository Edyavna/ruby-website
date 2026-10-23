# Public storefront photos are immutable blobs. Serve their bytes at a stable URL
# with Active Storage's public cache headers instead of redirecting to an expiring
# Disk service URL (which also requires revalidation on every visit).
Rails.application.config.active_storage.resolve_model_to_route = :rails_storage_proxy
