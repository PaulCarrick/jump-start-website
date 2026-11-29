# Sections no longer store a content type (they belong to a page by page_id;
# see 20261129120000_link_records_by_id), so new sections are saved without
# one. Some databases, including the live site's, still require
# sections.content_type, and adding a section there failed with a NOT NULL
# error. This lets it be empty, as the earlier migration did for
# pages.section and cells.section_name. Where it is already allowed to be
# empty, this changes nothing.
class AllowEmptySectionContentType < ActiveRecord::Migration[8.1]
  def up
    %i[sections sections_history].each { |table| change_column_null table, :content_type, true }
  end

  def down
    # Leave it optional: sections saved since have no content type.
  end
end
