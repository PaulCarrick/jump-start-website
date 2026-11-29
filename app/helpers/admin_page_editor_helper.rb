# Short names for the page editor's outline and lists (the overlay on the page).
module AdminPageEditorHelper
  # What a column shows, in a few words: its text, else its media.
  def editor_cell_label(cell)
    text = strip_tags(cell.content.to_s.gsub(/<\/?(p|div|h[1-6]|li|br)[^>]*>/i, " ")).squish
    return truncate(text, length: 40) if text.present?

    image = cell.image.to_s.sub(/\A\s*(ImageFile|ImageGroup|ImageSection):\s*/, "").delete('"').strip
    return "Media: #{truncate(image, length: 32)}" if image.present?

    cell.cell_name
  end
end
