module PublishingRequests
  extend ActiveSupport::Concern
  included do
    prepend_around_action :use_publishing_context
    helper_method :publishing_draft_editor?
    rescue_from ActiveRecord::StaleObjectError do
      message = 'This record changed after you opened it. Reopen its current draft before saving again.'
      if request.media_type == 'application/json'
        render json: { errors: [ message ] }, status: :conflict
      else
        redirect_to admin_publishing_path, alert: message, status: :see_other
      end
    end
  end

  def publishing_draft_editor?
    PublishingContext.editing
  end

  private

  # "Publish" ticked beside an editor's Save: the save is published straight
  # away. Only what this request saved is published (drafts changed since it
  # began); other waiting drafts are left alone.
  def publish_requested?(user)
    ActiveModel::Type::Boolean.new.cast(params[:publish]) &&
      PublishingContext.editing && user&.admin? &&
      !request.get? && !request.head? && response.status < 400
  end

  def publish_saved_changes(started_at, user)
    changes = Publishing.pending.select { |draft| draft.updated_at && draft.updated_at >= started_at }
    return if changes.empty?

    contents = PublishingReview.groups(changes).map(&:summary).join(", ")
    Publishing.deploy!(actor: user, summary: "Saved and published from the editor",
                       only: changes.map { |draft| [ draft.class.name, draft.id ] }, contents: contents)
    flash[:notice] = [ flash[:notice], "Published: #{contents}.".truncate(300) ].compact_blank.join(" ")
  rescue Publishing::Conflict, ActiveRecord::ActiveRecordError => error
    Rails.logger.warn("Publishing after save failed: #{error.message}")
    message = error.is_a?(Publishing::Conflict) ? error.message : "a database error prevented it"
    flash[:alert] = "Saved as a draft, but not published: #{message.truncate(240)} Publish it from Review and publish."
  end

  def expected_temporal_versions(values, model_name = nil, result = {})
    return result unless values.respond_to?(:each_pair)
    if model_name && BitemporalRecord::MODELS.include?(model_name) && values[:id].present? && values[:version].present?
      result[[ model_name, values[:id].to_i ]] = [ values[:version].to_i, values[:updated_at] ]
    end
    values.each_pair do |key, value|
      nested_model = key.to_s.delete_suffix('_attributes').singularize.classify
      if value.is_a?(Array)
        value.each { |child| expected_temporal_versions(child, nested_model, result) }
      elsif value.respond_to?(:each_pair)
        expected_temporal_versions(value, BitemporalRecord::MODELS.include?(nested_model) ? nested_model : model_name, result)
      end
    end
    # Standard Rails edit forms carry the ID in the route rather than the form.
    if model_name.nil? && params[:id].present?
      root = controller_name.classify
      fields = values[root.underscore]
      if BitemporalRecord::MODELS.include?(root) && fields.respond_to?(:[]) && fields[:version].present?
        result[[ root, params[:id].to_i ]] = [ fields[:version].to_i, fields[:updated_at] ]
      end
    end
    result
  end

  def use_publishing_context
    previous = PublishingContext.attributes
    unless User.columns_hash.key?('validity')
      if request.get? || request.head?
        yield
      else
        message = 'Publishing upgrade pending: run the database migration and restart the application before saving.'
        if request.media_type == 'application/json'
          render json: { errors: [ message ] }, status: :service_unavailable
        else
          render plain: message, status: :service_unavailable
        end
      end
      return
    end
    PublishingContext.live = true
    # Resolve authentication from the live user before entering the workspace.
    # Devise must verify CSRF before Warden authenticates posted credentials.
    # Eager current_user here can authenticate and reset the token before that
    # verification, causing every browser login to fail with a 422 response.
    user = current_user if respond_to?(:current_user) && !devise_controller?
    if controller_path.start_with?('api/') && %w[create update destroy].include?(action_name)
      permitted = case controller_name
                  when 'blog_posts' then user&.blogs?
                  when 'post_comments' then user.present? && !user.read_only?
                  else user&.admin?
                  end
      unless permitted
        render json: { errors: [ 'You are not permitted to change this content.' ] }, status: :forbidden
        return
      end
    end
    # Some legacy editor links mutate data through GET requests, including
    # cancellation cleanup. Protect those as well as normal form submissions.
    admin_write = !request.get? && !request.head?
    admin_write ||= %w[create update destroy duplicate rename_group add_section_to_page add_cell_to_section reorder add_column].include?(action_name)
    admin_write ||= %w[edit editor editor_done].include?(action_name) && params[:canceled] == 'true'
    if controller_path.start_with?('admin/') && admin_write && !user&.admin?
      user ? head(:forbidden) : authenticate_user!
      return
    end
    admin_request = (controller_path.start_with?('admin/') || (controller_path.start_with?('api/') && (%w[create update destroy].include?(action_name) || params[:public_view] != 'true'))) && user&.admin?
    PublishingContext.preview = params[:preview] == 'draft' && user&.admin?
    PublishingContext.live = !admin_request
    PublishingContext.editing = admin_request && controller_name != 'publishing'
    PublishingContext.expected_versions = expected_temporal_versions(params) if PublishingContext.editing
    started_at = Time.current
    yield
    publish_saved_changes(started_at, user) if publish_requested?(user)
  ensure
    PublishingContext.reset
    previous&.each { |key, value| PublishingContext.public_send("#{key}=", value) }
  end
end
