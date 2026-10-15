module StoreAttachmentOwnership
  extend ActiveSupport::Concern

  included do
    validate :attachments_belong_to_store
  end

  private

  def attachments_belong_to_store
    owner = is_a?(Store) ? self : store
    return unless owner

    self.class.reflect_on_all_attachments.each do |reflection|
      attachment = public_send(reflection.name)
      blobs = reflection.macro == :has_many_attached ? attachment.blobs : (attachment.attached? ? [attachment.blob] : [])
      blobs.each do |blob|
        next unless blob.persisted?
        foreign = blob.attachments.any? do |existing|
          record = existing.record
          other_store = record.is_a?(Store) ? record : (record.store if record.respond_to?(:store))
          other_store && other_store.id != owner.id
        end
        errors.add(reflection.name, "принадлежит другому магазину") if foreign
      end
    end
  end
end
