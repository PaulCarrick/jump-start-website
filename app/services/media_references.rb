# Sections and columns name media files in their text: "ImageFile:name" or
# "ImageSection:name" in the image field, "[name, name]" for a list of
# pictures, and 'VideoImage:"name"' (or 'VideoImage:"name|link text"') in the
# image field or the text. When a media file is renamed, these references are
# rewritten to the new name, so nothing that shows the file breaks. Each
# changed section or column is saved like any edit (a draft in the admin).
class MediaReferences
  def self.rename!(old_name, new_name)
    new(old_name, new_name).rename!
  end

  def initialize(old_name, new_name)
    @old_name = old_name.to_s
    @new_name = new_name.to_s
  end

  # Returns how many sections and columns were changed.
  def rename!
    return 0 if @old_name.blank? || @old_name == @new_name

    [ [ Cell, :content ], [ Section, :description ] ].sum do |model, text_column|
      candidates(model, text_column).count do |record|
        image = rewrite_image(record.image)
        text = rewrite_video_tags(record.public_send(text_column))
        next false if image == record.image && text == record.public_send(text_column)

        record.update!(:image => image, text_column => text)
        true
      end
    end
  end

  private

  def candidates(model, text_column)
    table = model.arel_table
    term = "%#{ActiveRecord::Base.sanitize_sql_like(@old_name)}%"
    model.where(table[:image].matches(term).or(table[text_column].matches(term))).to_a
  end

  def name_pattern
    Regexp.escape(@old_name)
  end

  def rewrite_image(image)
    return image if image.blank?

    value = image.sub(/\A(\s*Image(?:File|Section):\s*)#{name_pattern}(\s*)\z/) { "#{Regexp.last_match(1)}#{@new_name}#{Regexp.last_match(2)}" }
    value = rewrite_list(value)
    rewrite_video_tags(value)
  end

  # "[first, second]": a list of pictures by name.
  def rewrite_list(image)
    match = image.match(/\A(\s*\[)(.*?)(\]\s*)\z/m)
    return image unless match

    names = match[2].split(",").map { |name| name.strip == @old_name ? name.sub(@old_name, @new_name) : name }
    "#{match[1]}#{names.join(',')}#{match[3]}"
  end

  # VideoImage:"name" or VideoImage:"name|link text"; the rich-text editor
  # saves the quote marks as &quot;.
  def rewrite_video_tags(text)
    return text if text.blank?

    text.gsub(/(VideoImage:\s*(?:"|&quot;)\s*)#{name_pattern}(\s*(?:\||"|&quot;))/) { "#{Regexp.last_match(1)}#{@new_name}#{Regexp.last_match(2)}" }
  end
end
