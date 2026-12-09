# The site's Google tag (Google Analytics / Tag Manager) ID, such as
# GTM-KWCZZW6Z or G-XXXXXXXXXX. Each site setup has its own, so a second site
# served by the same install reports to its own analytics account. Empty (the
# default) means no tag is added to the pages.
class AddGoogleTagIdToSiteSetups < ActiveRecord::Migration[8.1]
  def up
    execute "SET LOCAL lock_timeout = '10s'"
    add_column :site_setups, :google_tag_id, :string
    add_column :site_setups_history, :google_tag_id, :string
    rebuild_history_hook
  end

  def down
    execute "SET LOCAL lock_timeout = '10s'"
    drop_versioning_hook :site_setups, :site_setups_history, primary_key: [ :id, :version ]
    remove_column :site_setups, :google_tag_id
    remove_column :site_setups_history, :google_tag_id
    create_versioning_hook :site_setups, :site_setups_history, primary_key: [ :id, :version ]
  end

  private

  def rebuild_history_hook
    # The history hooks list the columns, so they are made again to record the new one.
    drop_versioning_hook :site_setups, :site_setups_history, primary_key: [ :id, :version ]
    create_versioning_hook :site_setups, :site_setups_history, primary_key: [ :id, :version ]
  end
end
