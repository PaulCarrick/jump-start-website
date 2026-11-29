# Pages, sections, columns and menu items used to find each other by name:
# a page showed the sections whose Content Type matched its Section field, the
# columns API and a uniqueness rule went by the column's copy of its section's
# name, and menu and footer links were typed "/page-name" text. That is why
# names could not be changed once saved.
#
# From now on the record ids (sections.page_id, cells.section_id and
# menu_items/footer_items.page_id) are the only links. This migration:
#
# 1. Points each section at the page that shows it today (its Content Type
#    matches the page's Section field), in every version. A section that no
#    page shows today is switched off, so it does not appear on the page its
#    page_id names.
# 2. Links menu and footer items whose link is "/<page name>" to that page,
#    and unlinks items whose page_id names a page their link does not go to,
#    so every link keeps going where it goes today.
# 3. Drops the name-based uniqueness rules (a page's Section, a column's name
#    within its section's name) and makes a column's name unique within its
#    section by id instead.
# 4. Lets pages.section and cells.section_name be empty. The application no
#    longer reads or writes them (nor sections.content_type); they stay in the
#    tables, and in their history, until a later release removes them.
class LinkRecordsById < ActiveRecord::Migration[8.1]
  def up
    execute "SET LOCAL lock_timeout = '10s'"

    link_sections_to_pages
    switch_off_sections_no_page_shows
    link_navigation_items_to_pages(:menu_items)
    link_navigation_items_to_pages(:footer_items)

    remove_exclusion_constraint :pages, name: "index_pages_on_section_period"
    remove_exclusion_constraint :cells, name: "index_cells_on_cell_name_and_section_name_period"
    add_exclusion_constraint :cells, "cell_name WITH =, section_id WITH =, validity WITH &&",
                             using: :gist, where: "NOT temporal_deleted", name: "index_cells_on_cell_name_and_section_id_period"

    %i[pages pages_history].each { |table| change_column_null table, :section, true }
    %i[cells cells_history].each { |table| change_column_null table, :section_name, true }
  end

  def down
    raise ActiveRecord::IrreversibleMigration,
          "Names may have been changed since; restore the backup taken before this migration instead."
  end

  private

  # The page each Content Type belongs to, when exactly one page has it.
  PAGES_BY_SECTION = <<~SQL.squish
    SELECT section, MIN(id) AS page_id
    FROM pages
    WHERE NOT temporal_deleted AND section IS NOT NULL
    GROUP BY section
    HAVING COUNT(DISTINCT id) = 1
  SQL

  PAGES_BY_NAME = <<~SQL.squish
    SELECT name, MIN(id) AS page_id
    FROM pages
    WHERE NOT temporal_deleted
    GROUP BY name
    HAVING COUNT(DISTINCT id) = 1
  SQL

  def link_sections_to_pages
    changed = update(<<~SQL.squish)
      UPDATE sections
      SET page_id = owners.page_id
      FROM (#{PAGES_BY_SECTION}) AS owners
      WHERE sections.content_type = owners.section
        AND sections.page_id IS DISTINCT FROM owners.page_id
    SQL
    say "Sections moved to the page that shows them: #{changed}"
  end

  def switch_off_sections_no_page_shows
    hidden = select_rows(<<~SQL.squish)
      SELECT DISTINCT id, section_name
      FROM sections
      WHERE enabled
        AND NOT EXISTS (SELECT 1 FROM pages WHERE pages.section = sections.content_type AND NOT pages.temporal_deleted)
      ORDER BY id
    SQL
    return say("Every section is shown by a page.") if hidden.empty?

    execute(<<~SQL.squish)
      UPDATE sections
      SET enabled = FALSE
      WHERE enabled
        AND NOT EXISTS (SELECT 1 FROM pages WHERE pages.section = sections.content_type AND NOT pages.temporal_deleted)
    SQL
    say "Sections no page showed, now switched off: #{hidden.map { |id, name| "#{name} (#{id})" }.join(', ')}"
  end

  def link_navigation_items_to_pages(table)
    linked = update(<<~SQL.squish)
      UPDATE #{table}
      SET page_id = targets.page_id
      FROM (#{PAGES_BY_NAME}) AS targets
      WHERE BTRIM(#{table}.link) = '/' || targets.name
        AND #{table}.page_id IS DISTINCT FROM targets.page_id
    SQL
    unlinked = update(<<~SQL.squish)
      UPDATE #{table}
      SET page_id = NULL
      WHERE page_id IS NOT NULL
        AND NOT EXISTS (
          SELECT 1 FROM pages
          WHERE pages.id = #{table}.page_id AND BTRIM(#{table}.link) = '/' || pages.name
        )
    SQL
    say "#{table}: linked to their page #{linked}, unlinked #{unlinked}"
  end
end
