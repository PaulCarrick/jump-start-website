require 'rails_helper'
require Rails.root.join('db/migrate/20261129120000_link_records_by_id')

# The schema in these tests is already migrated, so these examples put the
# old name-based values back with SQL and run the migration's data steps.
RSpec.describe LinkRecordsById do
  let(:migration) { described_class.new.tap { |instance| instance.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let!(:garden) { create(:page, name: 'garden') }
  let!(:kitchen) { create(:page, name: 'kitchen') }

  def set_column(table, column, value, id)
    connection.execute("UPDATE #{table} SET #{column} = #{connection.quote(value)} WHERE id = #{Integer(id)}")
  end

  it 'points each section at the page that shows it and switches off sections no page shows' do
    set_column(:pages, :section, 'Garden', garden.id)
    set_column(:pages, :section, 'Kitchen', kitchen.id)
    kept = create(:section, page: garden, section_name: 'tulips')
    set_column(:sections, :content_type, 'Garden', kept.id)
    shown_elsewhere = create(:section, page: garden, section_name: 'pans')
    set_column(:sections, :content_type, 'Kitchen', shown_elsewhere.id)
    hidden = create(:section, page: garden, section_name: 'forgotten')
    set_column(:sections, :content_type, 'No page has this', hidden.id)

    migration.send(:link_sections_to_pages)
    migration.send(:switch_off_sections_no_page_shows)

    expect(Section.find(kept.id)).to have_attributes(page_id: garden.id, enabled: true)
    expect(Section.find(shown_elsewhere.id)).to have_attributes(page_id: kitchen.id, enabled: true)
    expect(Section.find(hidden.id)).to have_attributes(page_id: garden.id, enabled: false)
  end

  it 'links menu and footer items to the page their link goes to, and unlinks the rest' do
    to_garden = create(:menu_item, label: 'Garden', link: ' /garden ')
    elsewhere = create(:menu_item, label: 'Blogs', link: '/blogs?blog_type=Personal')
    footer = create(:footer_item, label: 'Kitchen', link: '/kitchen')
    set_column(:menu_items, :page_id, nil, to_garden.id)
    set_column(:menu_items, :page_id, kitchen.id, elsewhere.id)
    set_column(:footer_items, :page_id, nil, footer.id)

    migration.send(:link_navigation_items_to_pages, :menu_items)
    migration.send(:link_navigation_items_to_pages, :footer_items)

    expect(MenuItem.find(to_garden.id).page_id).to eq(garden.id)
    expect(MenuItem.find(elsewhere.id)).to have_attributes(page_id: nil, link: '/blogs?blog_type=Personal')
    expect(FooterItem.find(footer.id).page_id).to eq(kitchen.id)
  end

  it 'leaves the old name columns optional and a column name unique within its section by id' do
    expect(connection.columns(:pages).find { |column| column.name == 'section' }.null).to be(true)
    expect(connection.columns(:cells).find { |column| column.name == 'section_name' }.null).to be(true)
    constraints = connection.select_values("SELECT conname FROM pg_constraint WHERE conrelid IN ('pages'::regclass, 'cells'::regclass)")
    expect(constraints).to include('index_cells_on_cell_name_and_section_id_period')
    expect(constraints).not_to include('index_pages_on_section_period', 'index_cells_on_cell_name_and_section_name_period')
  end
end
