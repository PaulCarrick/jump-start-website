# app/models/cell.rb
class Cell < ApplicationRecord
  include Enableable
  include BitemporalRecord
  # A column's section is its section_id. Its own copy of the section's name
  # is no longer stored (the column is removed in a later release):
  # section_name reads the section's current name, and a name given without a
  # section_id (older API clients, imports) is used once, to find the section.
  self.ignored_columns += %w[section_name]
  attribute :section_name, :string

  belongs_to :section, primary_key: :id, foreign_key: :section_id, inverse_of: :cells

  before_validation :find_section_by_name

  after_find :verify_checksum, unless: -> { Thread.current[:skip_checksum_verification] }

  include Checksum
  include Validation

  validates :cell_name, presence: true, uniqueness: { conditions: -> { working_or_live } }
  validate :content_is_valid
  # "auto", or a CSS size such as 100%, 41%, 300px or 20rem.
  validates :width, format: { with: /\A(auto|\d{1,4}(\.\d+)?(%|px|rem|em|vw))\z/, message: "must be auto or a size such as 100% or 300px" },
                    allow_blank: true

  scope :for_section, ->(section_id) { where(section_id: section_id).order(:cell_order) }

  # Searching columns by section name ("section_name_cont") searches their
  # section's current name (its newest version), not the old stored copy.
  ransacker :section_name do
    Arel.sql(<<~SQL.squish)
      (SELECT sections.section_name FROM sections
       WHERE sections.id = cells.section_id AND NOT sections.temporal_deleted
       ORDER BY sections.version DESC LIMIT 1)
    SQL
  end

  def self.ransackable_attributes(auth_object = nil)
    %w[cell_name section_name image link content]
  end

  def self.ransackable_associations(auth_object = nil)
    %w[section]
  end

  def section_name
    section&.section_name || super
  end

  # Pages and editors read a column's section name from its JSON.
  def serializable_hash(options = nil)
    super.merge("section_name" => section_name)
  end

  def self.generate_unique_name(prefix = "new-column_")
    existing_names = Cell.where("cell_name ~ ?", "^#{prefix}\\d+$").pluck(:cell_name)

    max_number = existing_names
                   .map { |name| name[/\d+\z/].to_i }
                   .max || 0

    "#{prefix}#{max_number + 1}"
  end

  private

  def find_section_by_name
    return if section_id.present? || section.present?

    name = attributes["section_name"]
    self.section = Section.find_by(section_name: name) if name.present?
  end

  def verify_checksum
    verify_checksum_for(content, :content)
  end

  def content_is_valid
    return unless content.present?

    skip_check = content =~ /^\s*<title>/

    unless skip_check || validate_html(content, :content)
      error       = "Invalid HTML in Content."

      errors.add(:content, error)
      Rails.logger.error error
    end
  end
end
