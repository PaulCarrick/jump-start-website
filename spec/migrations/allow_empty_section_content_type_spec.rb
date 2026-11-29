require 'rails_helper'
require Rails.root.join('db/migrate/20261129220000_allow_empty_section_content_type')

# The live site's sections table still required a content type, which the
# application no longer sets, so "+ Add section" failed there. These examples
# put that rule back (inside the test's transaction), run the migration and
# add a section the way the page editor does.
RSpec.describe AllowEmptySectionContentType do
  let(:migration) { described_class.new.tap { |instance| instance.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }

  def require_content_type
    %w[sections sections_history].each do |table|
      connection.execute("UPDATE #{table} SET content_type = 'old' WHERE content_type IS NULL")
      connection.execute("ALTER TABLE #{table} ALTER COLUMN content_type SET NOT NULL")
    end
  end

  def content_type_required?(table)
    connection.select_value(<<~SQL.squish) == 'NO'
      SELECT is_nullable FROM information_schema.columns
      WHERE table_schema = current_schema() AND table_name = #{connection.quote(table)} AND column_name = 'content_type'
    SQL
  end

  it 'lets sections and their history be saved without a content type' do
    require_content_type
    page_record = create(:page, name: 'garden')

    expect { create(:section, page: page_record, section_name: 'before') }.to raise_error(ActiveRecord::NotNullViolation)

    migration.up

    expect(content_type_required?('sections')).to be(false)
    expect(content_type_required?('sections_history')).to be(false)
    expect(create(:section, page: page_record, section_name: 'after')).to be_persisted
  end

  it 'changes nothing where a content type is already optional' do
    migration.up

    expect(content_type_required?('sections')).to be(false)
  end
end
