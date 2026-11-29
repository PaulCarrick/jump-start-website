class ImageFile < ApplicationRecord
  include Enableable
  include BitemporalRecord
  after_save :retain_temporal_upload
  # Pages name media in their text, so a rename rewrites those references.
  after_update :rewrite_media_references, if: :saved_change_to_name?
  after_find :verify_checksum, unless: -> { Thread.current[:skip_checksum_verification] }

  include Rails.application.routes.url_helpers
  include Checksum
  include Validation

  has_one_attached :image
  reflect_on_association(:image_attachment).tap do |reflection|
    reflection.options[:primary_key] = :id
    reflection.options[:foreign_key] = 'record_id'
    %i[@foreign_key @active_record_primary_key].each { |cache| reflection.remove_instance_variable(cache) if reflection.instance_variable_defined?(cache) }
  end


  # Keep draft uploads separate from the stable live Active Storage attachment.
  def image=(value)
    return super unless PublishingContext.editing && !PublishingContext.deploying
    return if value.blank?
    blob = if value.respond_to?(:tempfile)
      ActiveStorage::Blob.create_and_upload!(io: value.tempfile, filename: value.original_filename, content_type: value.content_type)
    elsif value.is_a?(Hash)
      ActiveStorage::Blob.create_and_upload!(**value)
    elsif value.is_a?(ActiveStorage::Blob)
      value
    else
      ActiveStorage::Blob.find_signed!(value)
    end
    self.attachment_blob_id = blob.id
  end

  def image
    return DraftImageAttachment.new(self) if has_attribute?(:attachment_blob_id) && attachment_blob_id.present?
    super
  end

  # The files the media library takes. Videos and MP3s play in a player and
  # PDFs open in a viewer; pages show all three (the "viewer types") rather
  # than a picture.
  PICTURE_TYPES = %w[
    image/jpeg image/png image/gif image/bmp image/webp image/svg+xml image/tiff
    image/x-icon image/vnd.microsoft.icon image/heic
  ].freeze
  VIDEO_TYPE = "video/mp4".freeze
  AUDIO_TYPE = "audio/mpeg".freeze
  PDF_TYPE = "application/pdf".freeze
  PLAYABLE_TYPES = [ VIDEO_TYPE, AUDIO_TYPE ].freeze
  VIEWER_TYPES = (PLAYABLE_TYPES + [ PDF_TYPE ]).freeze
  MEDIA_TYPES = (PICTURE_TYPES + VIEWER_TYPES).freeze

  before_validation :set_mime_type_from_file

  # Two live media items may not share a name (the database refuses to
  # publish the second one), so a clash is reported when the draft is saved.
  validates :name, presence: true, uniqueness: { conditions: -> { working_or_live }, message: "is already used by another file in the media library" }
  validates :image, presence: true
  validate :description_is_valid
  validate :file_type_is_supported

  scope :jpegs_with_captions_in_an_image_group, ->() { where.not(group: nil).where.not(caption: nil).where(mime_type: 'image/jpeg') }
  scope :by_image_group, ->(group) { where(group: group).order(:slide_order) }
  scope :by_name, ->(name) { where(name: name) }
  scope :images, ->() { where.not(mime_type: VIEWER_TYPES).distinct.order(:name).pluck(:name) }
  scope :groups, ->() { all.distinct.order(:group).pluck(:group) }
  # Videos, MP3s and PDFs: all are chosen as VideoImage:"name" and open in the
  # page's player (a PDF in its viewer).
  scope :videos, ->() { where(mime_type: VIEWER_TYPES).distinct.order(:name).pluck(:name) }

  def self.ransackable_attributes(auth_object = nil)
    %w[ name group caption description ]
  end

  def self.ransackable_associations(auth_object = nil)
    %w[ image_attachment image_blob ]
  end

  def video? = mime_type == VIDEO_TYPE

  def audio? = mime_type == AUDIO_TYPE

  def pdf? = mime_type == PDF_TYPE

  def playable? = PLAYABLE_TYPES.include?(mime_type)

  def opens_in_viewer? = VIEWER_TYPES.include?(mime_type)

  def image_url
    rails_blob_path(image.respond_to?(:blob) ? image.blob : image, only_path: true, script_name: SiteContext.mount_path.to_s) if image.attached?
  end

  def as_json(options = {})
    super(options).merge({ image_url: image_url })
  end

  private

  def rewrite_media_references
    old_name, new_name = saved_change_to_name
    MediaReferences.rename!(old_name, new_name)
  end

  def retain_temporal_upload
    return unless has_attribute?(:attachment_blob_id) && attachment_blob_id.present?
    ActiveStorage::Attachment.find_or_create_by!(record: self, name: "temporal_upload_#{version}", blob_id: attachment_blob_id)
  end

  # The type comes from the uploaded file (ActiveStorage reads it from the
  # file's contents and name), so the form does not ask for it. A type given
  # with the file (the media library's upload area, the API) is kept.
  def set_mime_type_from_file
    return unless image.attached?
    return if mime_type.present? && (mime_type_changed? || !new_file?)

    detected = image.blob&.content_type
    self.mime_type = detected if detected.present?
  end

  def new_file?
    attachment_changes.key?("image") || (has_attribute?(:attachment_blob_id) && attachment_blob_id_changed?)
  end

  def file_type_is_supported
    return unless image.attached? && new_file?
    return if MEDIA_TYPES.include?(mime_type)

    errors.add(:base, "The file must be a picture, an MP4 video, an MP3 or a PDF.")
  end

  def verify_checksum
    verify_checksum_for([ description, caption ].compact.join)
  end

  def description_is_valid
    return unless description.present?

    unless validate_html(description, :description)
      errors.add(:base, "Invalid HTML in Description.")
    end
  end
end
