# The page editor opens in an overlay over the page (page_editing_controller.js),
# with the admin editor in a frame inside it.
module PageEditorOverlay
  # Right-clicks an element of the page and chooses an item of the small menu.
  def right_click_and_choose(element, label)
    element.right_click
    expect(page).to have_css('.page-edit-menu-item', text: label)
    find('.page-edit-menu-item', text: label).click
  end

  # Runs the block inside the overlay's frame, once its editor has loaded.
  def within_page_editor(&block)
    expect(page).to have_css('dialog.page-editor-overlay[open] iframe.page-editor-overlay-frame')
    within_frame(find('dialog.page-editor-overlay iframe.page-editor-overlay-frame')) do
      expect(page).to have_css('.admin-overlay-main')
      yield
    end
  end

  # Waits for the overlay to close and the page under it to reload.
  def expect_page_editor_closed
    expect(page).to have_no_css('dialog.page-editor-overlay')
  end
end

RSpec.configure { |config| config.include PageEditorOverlay, type: :system }
