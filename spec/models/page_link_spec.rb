require 'rails_helper'

RSpec.describe PageLink do
  let!(:garden) { create(:page, name: 'garden') }

  it 'links a menu item typed as /<page name> to that page' do
    item = create(:menu_item, link: '/garden')
    expect(item.page_id).to eq(garden.id)
    expect(item.link).to eq('/garden')
  end

  it 'follows the page when the page is renamed' do
    menu = create(:menu_item, link: '/garden')
    footer = create(:footer_item, link: '/garden')
    garden.update!(name: 'flower-garden')

    expect(MenuItem.find(menu.id).link).to eq('/flower-garden')
    expect(FooterItem.find(footer.id).link).to eq('/flower-garden')
  end

  it 'stays linked when the item is saved again after the page was renamed' do
    menu = create(:menu_item, link: '/garden')
    garden.update!(name: 'flower-garden')
    item = MenuItem.find(menu.id)
    item.update!(label: 'Flowers')

    expect(MenuItem.find(menu.id)).to have_attributes(page_id: garden.id, link: '/flower-garden', label: 'Flowers')
  end

  it 'keeps any other link as typed, with no page' do
    item = create(:menu_item, link: '/blogs?blog_type=Personal')
    expect(item.page_id).to be_nil
    expect(item.link).to eq('/blogs?blog_type=Personal')
    expect(create(:menu_item, link: 'https://example.com').page_id).to be_nil
    expect(create(:menu_item, link: '/no-such-page').page_id).to be_nil
  end

  it 'unlinks the page when the link is changed to something else' do
    item = create(:menu_item, link: '/garden')
    item.update!(link: 'https://example.com/garden')
    expect(MenuItem.find(item.id)).to have_attributes(page_id: nil, link: 'https://example.com/garden')
  end
end
