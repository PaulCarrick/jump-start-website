# frozen_string_literal: true

# app/controllers/pages_controller.rb

include HtmlSanitizer

class PagesController < ApplicationController
  # The video tag written in text: VideoImage:"name". The rich-text editor
  # saves quote marks in text as &quot;, so either form is accepted. Styling
  # inside the quotes (a pasted <span style="...">) is read as whole tags, so
  # the quote marks in its attributes do not end the name.
  VIDEO_IMAGE_PATTERN = /VideoImage:\s*(?:"|&quot;)\s*((?:<[^>]*>|[^<])+?)\s*(?:"|&quot;)/
  def show
    load_page
  end

  private

  def load_page
    return if params[:id].present? && params[:id] =~ /^favicon.*$/

    # A hidden (disabled) page is still shown to an administrator editing it,
    # so it can be changed and switched back on.
    pages = @application_user&.admin? && params[:editing].present? ? Page.all : Page.enabled
    @page = pages.by_page_name(params[:id]).first

    if @page.present?
      set_title("#{@site_information.site_name} - #{@page.title}")
      setup_defaults

      @contents = build_contents

      process_video_images

      renderable_contents = []

      @contents.each do |section|
        renderable_contents << section.renderable_section(public_view: true)
      end

      @contents = renderable_contents
    else
      flash[:alert] = "Can't find page for: #{params[:id]}."
      render :show, status: :not_found
    end
  end

  def setup_defaults
    @missing_image ||= view_context.image_path("missing-image.jpg")
  end

  def build_contents
    contents = []
    sections = Section.enabled.for_page(@page.id)

    set_focused_section(sections)

    sections.each do |section|
      next if section.cells.any? && !section.cells.enabled.exists?
      subsection = process_section(section)
      contents << section
      contents << subsection if subsection.present? && !section.cells.present?
    end

    contents
  end

  def set_focused_section(sections)
    return unless params[:section_name].present?

    @focused_section = sections.find { |section| section.section_name == params[:section_name] }
  end

  def process_section(section)
    return unless section.image.present?

    images, description, formatting, subsection = process_image(section)
    section.image                               = images
    section.description                         = description
    section.formatting                          = formatting

    subsection
  end

  def process_image(section)
    images      = section.image.dup.strip
    description = sanitize_html(section.description)
    formatting  = section.formatting
    subsection  = nil

    case images
    when /^\s*ImageGroup:\s*(.+)\s*$/
      images, description, formatting = handle_image_group(Regexp.last_match(1), formatting)
    when /^\s*ImageFile:\s*(.+)\s*$/
      images = handle_single_image_file(section, Regexp.last_match(1))
    when /^\s*ImageSection:\s*(.+)\s*$/
      images, description, subsection, formatting = handle_image_section(section, Regexp.last_match(1), formatting)
    when /^\s*\[\s*(.+?)\s*\]\s*$/m
      images, formatting = handle_image_array(Regexp.last_match(1), formatting)
    else
      images = get_image_path(images)
    end

    [ images, description, formatting, subsection ]
  end

  def handle_image_group(group_name, formatting)
    image_files = ImageFile.enabled.by_image_group(group_name)

    if image_files.present?
      formatting = add_images_to_formatting(formatting, image_files)

      [ nil, "", formatting ]
    else
      [ @missing_image, "", formatting ]
    end
  end

  def get_image_url(image_file)
    image_file&.image_url.presence || @missing_image
  end

  def handle_single_image_file(section, file_name)
    image_file   = ImageFile.enabled.find_by(name: file_name)
    results      = get_image_url(image_file)
    section.link = results

    results
  end

  def handle_image_section(section, file_name, formatting)
    image_file = ImageFile.enabled.find_by(name: file_name)
    return [ nil, "", nil, formatting ] unless image_file
    image_url  = get_image_url(image_file)

    if image_url.present?
      section.link = image_url
      caption      = image_file&.caption.to_s

      # Check if caption contains only <p> tags or no HTML
      if caption.match?(/\A(\s*<p>.*?<\/p>\s*)*\z/i)
        description = sanitize_html("<div class='display-4 fw-bold mb-1 text-dark'>#{caption}</div>")
      else
        description = caption
      end

      subsection, formatting = build_subsection(section, image_file, formatting)

      [ image_url, description, subsection, formatting ]
    else
      [ @missing_image, "", nil, nil ]
    end
  end

  def build_subsection(section, image_file, formatting)
    subsection             = section.deep_dup
    subsection.link        = nil
    subsection.image       = nil
    subsection.formatting  = flip_formatting_side(formatting)
    subsection.description = image_file.description

    if formatting.include?('expanding_rows')
      formatting.delete("expanding_rows")
    end

    [ subsection, formatting ]
  end

  def handle_image_array(image_list, formatting)
    images = image_list.split(",").map { |image_name| ImageFile.enabled.find_by_name(image_name) }.compact
    [ nil, add_images_to_formatting(formatting, images) ]
  end

  def process_video_images
    @contents.each do |content|
      next unless content.description =~ VIDEO_IMAGE_PATTERN

      replace_video_image_tag(content, view_context.strip_tags(Regexp.last_match(1)).strip)
    end
  end

  def replace_video_image_tag(content, file_name)
    image_file = ImageFile.enabled.find_by(name: file_name)
    image_url  = get_image_url(image_file)

    if image_url.present?
      # Captions are rich text; use their plain text so no paragraph ends up
      # inside the link.
      label = view_context.strip_tags(image_file&.caption.to_s).squish
      label = image_file&.name unless label.present?

      # The link goes to the file; utilities.js opens it in the player over
      # the page (data-media-player names its type). The old href="#" with an
      # onclick jumped to the top of the page instead.
      video_tag = view_context.link_to(label,
                                       image_url,
                                       data:   { media_player: image_file&.mime_type.to_s },
                                       target: "_blank",
                                       rel:    "noopener")
      content.description.gsub!(VIDEO_IMAGE_PATTERN, video_tag)
    end
  end

  def get_image_path(image_url)
    image_url.strip!

    if image_url =~ /^\s*http/i
      image_url
    else
      view_context.image_path(image_url)
    end
  rescue
    @missing_image
  end

  def flip_formatting_side(formatting)
    return { row_style: "text-right" } unless formatting.present?

    new_formatting = formatting.deep_dup

    if new_formatting['row_style'] == "text-left"
      new_formatting['row_style'] = "text-right"
      swap_classes!(new_formatting)
    else
      new_formatting['row_style'] = "text-left"
      swap_classes!(new_formatting)
    end
  end

  def swap_classes!(formatting)
    if formatting["text_classes"].present? && formatting["image_classes"].present?
      formatting["image_classes"].gsub!(/w-\d\d|w-\d\d\d/, "")
      formatting["text_classes"], formatting["image_classes"] = formatting["image_classes"],
        formatting["text_classes"]
    end

    if formatting["row_classes"].present?
      formatting["row_classes"].gsub!(/mt-\d|pt-\d/, "")
    end

    formatting
  end

  def add_images_to_formatting(formatting, images)
    formatting["slide_show_images"] = images.map do |image|
      {
        image_url:   image.image_url,
        caption:     image.caption,
        description: image.description
      }
    end

    formatting
  end
end
