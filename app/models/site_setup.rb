# /app/models/site_setup.rb
class SiteSetup < CatalogRecord
  include Enableable
  include BitemporalRecord
  validates :configuration_name, :site_name, :site_domain, :site_host, :site_url,  presence: true
  # Where the site's menu sits: along the top, as a left or right sidebar, or
  # as a bar along the bottom of the screen.
  MENU_POSITIONS = { "top" => "Top", "left" => "Left sidebar", "right" => "Right sidebar", "bottom" => "Bottom bar" }.freeze
  validates :menu_position, inclusion: { in: MENU_POSITIONS.keys, message: "must be top, left, right or bottom" }, if: -> { has_attribute?(:menu_position) }
  # The Google tag (Analytics or Tag Manager) ID added to every public page.
  # Only the ID shapes Google issues are accepted, because the ID is written
  # into the page's script.
  GOOGLE_TAG_ID_FORMAT = /\A(GTM|GT|G|AW|DC)-[A-Z0-9]{4,20}\z/
  normalizes :google_tag_id, with: ->(value) { value.to_s.strip.upcase.presence }
  validates :google_tag_id, format: { with: GOOGLE_TAG_ID_FORMAT, message: "must look like GTM-XXXXXXX or G-XXXXXXXXXX" }, allow_blank: true, if: -> { has_attribute?(:google_tag_id) }
  validates :contact_email_from, format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }, allow_blank: true
  validates :contact_email_to, format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }, allow_blank: true

  # Allow the pre-migration schema to boot for migration/rehearsal only.
  validates :database, presence: true, if: -> { has_attribute?(:database) }

  validates :database, format: { with: /\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,62}\z/, message: 'must contain only letters, numbers, hyphens, or underscores (up to 63 characters)' }, if: -> { has_attribute?(:database) }
  validates :database, uniqueness: { conditions: -> { working_or_live } }, if: -> { has_attribute?(:database) }

  before_validation :derive_routing_fields
  validate :unique_routing_destination
  validate :only_one_default_allowed

  private

  def derive_routing_fields
    return unless has_attribute?(:routing_host)
    self.routing_host, self.routing_path = SiteUrl.parts(site_url)
  rescue SiteUrl::Invalid => error
    errors.add(:site_url, error.message)
  end

  def unique_routing_destination
    return unless has_attribute?(:routing_host) && routing_host.present? && enabled?
    if SiteSetup.where(routing_host: routing_host, routing_path: routing_path, enabled: true).where.not(id: id).exists?
      errors.add(:site_url, 'already maps to another enabled site setup')
    end
  end

  def only_one_default_allowed
    if self.default_setup && SiteSetup.where(default_setup: true).where.not(id: self.id).exists?
      errors.add(:default, 'There can only be one default site setup.')
    end
  end

  # Fields the admin list's search box may use.
  def self.ransackable_attributes(auth_object = nil)
    %w[configuration_name site_name site_domain owner_name]
  end

  def self.ransackable_associations(auth_object = nil)
    []
  end
end
