# A menu or footer item that goes to one of the site's pages keeps that page's
# id, and its link is the page's address under its current name, so renaming
# a page does not break its menu items. Any other link (a web address,
# /blogs?blog_type=Personal, /admin/...) is kept as typed.
module PageLink
  extend ActiveSupport::Concern

  PAGE_ADDRESS = %r{\A/([^/?#\s]+)\z}

  included do
    before_validation :link_to_page, if: -> { new_record? || will_save_change_to_attribute?("link") }
  end

  def link
    page_id.present? && page.present? ? "/#{page.name}" : super
  end

  private

  # A link typed as "/<page name>" is linked to that page. Any other link is
  # not linked to a page, unless the page was chosen along with it.
  def link_to_page
    name = read_attribute("link").to_s.strip[PAGE_ADDRESS, 1]
    named_page = Page.find_by(name: name) if name.present?
    return self.page = named_page if named_page
    return if will_save_change_to_attribute?("page_id") && page_id.present?

    self.page = nil
  end
end
