# Server-side validation for uploaded images. The client-side cropper downscales
# and re-encodes before upload, but that's only UX — a request can bypass it, so
# every image attachment is validated here for type and size.
module ImageValidatable
  extend ActiveSupport::Concern

  ALLOWED_TYPES = %w[image/png image/jpeg image/webp image/gif].freeze
  MAX_BYTES = 8.megabytes

  class_methods do
    # Declares one or more image attachments (has_one_attached or
    # has_many_attached) to validate.
    def validates_image(*names)
      validate do
        names.each do |name|
          attached = public_send(name)
          blobs = attached.respond_to?(:blobs) ? attached.blobs : [ attached.blob ].compact
          blobs.each do |blob|
            unless ImageValidatable::ALLOWED_TYPES.include?(blob.content_type)
              errors.add(name, "must be a PNG, JPEG, WebP or GIF image")
            end
            if blob.byte_size.to_i > ImageValidatable::MAX_BYTES
              errors.add(name, "is too large (max #{ImageValidatable::MAX_BYTES / 1.megabyte} MB)")
            end
          end
        end
      end
    end
  end
end
