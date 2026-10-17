# Files are uploaded through authenticated admin forms. Keep download routes intact.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.prepend_before_action do
    head :not_found
  end

  ActiveStorage::DiskController.prepend_before_action only: :update do
    head :not_found
  end
end
