require 'rails_helper'

RSpec.describe "Admin Blog Posts", type: :system do
  def submit_blog_search
    click_button "Search Blogs"
    # URL checks do not retain DOM nodes from the outgoing document.
    expect(page).to have_current_path(%r{\A/admin/blog_posts\?.*q%5B})
  end

  def search_blog_posts(content)
    visit admin_blog_posts_path

    expect(page).to have_field(name: 'q[content_cont]')
    fill_in "q[content_cont]", with: content
    submit_blog_search
  end

  let(:admin_user) { create(:user, access: "super") }
  let!(:blog_post) { create(:blog_post) }
  let!(:site_setup) { SiteSetup.find_by(configuration_name: 'default') }
  let!(:blog_post_1) { create(:blog_post, author: "Author One", title: "Title One", posted: 1.day.ago, content: "Content One") }
  let!(:blog_post_2) { create(:blog_post, author: "Author Two", title: "Title Two", posted: 2.days.ago, content: "Content Two") }

  before do
    if ENV["DEBUG"].present? || ENV["RSPEC_DEBUG"].present?
      driven_by(:selenium_chrome)
    else
      driven_by(:selenium_chrome_headless)
    end

    login_as(admin_user)
  end

  describe "Search for title" do
    before do
      blog_post_1.save!
    end

    it "finds a Post with a given title" do
      visit admin_blog_posts_path

      expect(page).to have_field(name: 'q[title_cont]')
      fill_in "q[title_cont]", with: "Title One"
    submit_blog_search

      expect(page).to have_content("Title One")
    end

    it "finds a Post with a given author" do
      visit admin_blog_posts_path

      expect(page).to have_field(name: 'q[author_cont]')
      fill_in "q[author_cont]", with: "Author One"
    submit_blog_search

      expect(page).to have_content("Author One")
    end

    it "finds a Post with a given content" do
      visit admin_blog_posts_path

      expect(page).to have_field(name: 'q[content_cont]')
      fill_in "q[content_cont]", with: "Content One"
    submit_blog_search

      expect(page).to have_content("Content One")
    end

    it "finds a Post with a given posted date" do
      # The search compares the date the database stores (UTC), which is not
      # the computer's own date in the evening west of Greenwich.
      formatted_date = blog_post.posted.utc.to_date.iso8601

      visit admin_blog_posts_path

      expect(page).to have_field(name: 'q[posted_date_eq]')
      fill_in "q[posted_date_eq]", with: formatted_date
    submit_blog_search

      expect(page).to have_content("Test Blog")
    end
  end

  describe "New/Edit page" do
    it "renders the blog form with all fields" do
      visit new_admin_blog_post_path

      sleep 3

      expect(page).to have_field("Author*", with: admin_user.name)
      expect(page).to have_field("Title*", placeholder: "Enter the title")
      expect(page).to have_select("Visibility", options: %w[Public Private])
      expect(page).to have_select("Blog Type", options: %w[Personal Professional])
      expect(page).to have_button("Switch to HTML View **")
      expect(page).to have_button("Save Blog")
      expect(page).to have_link("Cancel", href: %r{/admin/blog_posts})
    end

    it "renders the HTML Editor and raw text editor for content" do
      visit new_admin_blog_post_path

      sleep 3

      # Click the button to toggle the visibility of the raw text editor
      click_button "Switch to HTML View **"

      # Now, check for the visibility of the raw content textarea
      expect(page).to have_selector('textarea.form-control[placeholder="Edit raw HTML here"][rows="10"]')
    end

    it "submits the form successfully" do
      visit new_admin_blog_post_path
      sleep 2
      fill_in "blog_post[author]", with: "Test Author"
      fill_in "blog_post[title]", with: "Test Title"
      select "Public", from: "blog_post[visibility]"
      select "Personal", from: "blog_post[blog_type]"
      fill_in_quill_editor("blog-post-content", with: "Test Content")
      sleep 1
      click_button "Save Blog"
      sleep 2
      expect(page).to have_content("Blog Post created successfully")
      expect(page).to have_current_path(admin_blog_posts_path)
    end
  end

  describe "Show Page" do
    let!(:blog_post) do
      create(:blog_post,
             title:   "Latest Blog Title",
             posted:  "2024-12-15",
             author:  "Jane Doe",
             content: "<p>This is the content of the latest blog post.</p>")
    end

    before do
      driven_by(:selenium_chrome_headless) # Use JavaScript-enabled driver
    end
  end

  describe "Index page" do
    before do
      visit admin_blog_posts_path
    end

    it "displays the correct title" do
      expect(page).to have_title("#{site_setup.site_name} - Admin Dashboard: Blog Post")
    end

    it "renders the sortable cells" do
      expect(page).to have_link("Author", href: /sort=author/)
      expect(page).to have_link("Title", href: /sort=title/)
      expect(page).to have_link("Posted", href: /sort=posted/)
    end

    it "lists all blog posts" do
      [ blog_post, blog_post_1, blog_post_2 ].each do |post|
        expect(page).to have_link("Edit", href: edit_admin_blog_post_path(post))
      end
      open_row_menu(edit_admin_blog_post_path(blog_post_1))
      expect(page).to have_link("View", href: admin_blog_post_path(blog_post_1))
      expect(page).to have_button("Delete")
    end


    it "renders action links for each blog post" do
      search_blog_posts("Content One")
      expect(page).to have_link("Edit", href: edit_admin_blog_post_path(blog_post_1))
      open_row_menu(edit_admin_blog_post_path(blog_post_1))
      expect(page).to have_link("View", href: admin_blog_post_path(blog_post_1))
      expect(page).to have_css("form[action='#{admin_blog_post_path(blog_post_1)}'] button", text: "Delete")
    end

    it "renders disabled boundaries and navigates while preserving sorting" do
      within('nav[aria-label="Pagination"]') do
        expect(page).to have_text('Page 1 of 1')
        expect(page).to have_css('[aria-disabled="true"]', count: 4)
        expect(page).to have_no_link('Next')
      end
      # The list shows 20 posts a page; three exist already.
      create_list(:blog_post, 18)
      visit admin_blog_posts_path(sort: 'title', direction: 'asc')
      within('nav[aria-label="Pagination"]') { click_link 'Next' }
      expect(page).to have_current_path(admin_blog_posts_path(sort: 'title', direction: 'asc', page: 2))
      within('nav[aria-label="Pagination"]') do
        expect(page).to have_text('Page 2 of 2')
        expect(page).to have_link('First', href: /page=1/)
        expect(page).to have_link('Previous')
        expect(page).to have_no_link('Next')
        expect(page).to have_no_link('Last')
      end
    end

    it "navigates to the new blog page" do
      sleep 1
      click_link "New Blog"
      sleep 2
      expect(page).to have_current_path(new_admin_blog_post_path)
    end

    it "performs a search with the form" do
      fill_in "Author", with: "Author One"
    submit_blog_search


      expect(page).to have_content("Author One")
      expect(page).not_to have_content("Author Two")
    end

    it "clears the search results" do
      fill_in "Author", with: "Author One"
    submit_blog_search


      # The old page still has a Clear Search link while navigation is in flight.
      # Wait for the filtered document before locating the link to click.
      expect(page).to have_current_path(/q%5Bauthor_cont%5D=Author(?:\+|%20)One/)
      expect(page).to have_no_content("Author Two")
      expect(page).to have_link("Edit", href: edit_admin_blog_post_path(blog_post_1))
      click_link "Clear Search"

      expect(page).to have_current_path(admin_blog_posts_path(clear_search: true))
      expect(page).to have_field("Author", with: "")
      within ".admin-table-box" do
        expect(page).to have_content("Author One")
        expect(page).to have_content("Author Two")
        [ blog_post, blog_post_1, blog_post_2 ].each do |post|
          expect(page).to have_link("Edit", href: edit_admin_blog_post_path(post))
        end
      end
    end
  end

  describe "Sorting functionality" do
    it "sorts by posted date" do
      visit admin_blog_posts_path(sort: "posted", direction: "desc")
      posted_dates = page.all(".admin-table tbody td:nth-child(4)").map(&:text)
      expect(posted_dates.size).to eq(3)
      expect(posted_dates).to eq(posted_dates.sort.reverse)
    end
  end

  describe "Action links" do
    it "redirects to the edit page when clicking Edit" do
      search_blog_posts("Content One")
      sleep 1
      click_link "Edit", href: edit_admin_blog_post_path(blog_post_1)
      sleep 2
      expect(page).to have_current_path(edit_admin_blog_post_path(blog_post_1))
      expect(page).to have_content("Edit Blog Post")
    end

    it "deletes a blog post when clicking Delete" do
      search_blog_posts("Content One")

      expect {
        sleep 1
        open_row_menu(edit_admin_blog_post_path(blog_post_1))
        find("form[action='#{admin_blog_post_path(blog_post_1)}'] button", text: "Delete").click
        sleep 2
        page.driver.browser.switch_to.alert.accept # Confirm the alert
      }.not_to raise_error
      expect(page).to have_content("Blog Post deleted successfully.")
    end
  end
end
