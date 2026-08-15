module FormsHelper
  # A floating-label field: a bordered .float-field box with the label pinned at
  # the top and the input (transparent) below. For simple inputs pass the
  # FormBuilder method; for anything custom (selects, autocomplete) pass a block
  # that renders the input with class "float-input".
  #
  #   <%= float_field f, :name, "Name", placeholder: "e.g. Rome" %>
  #   <%= float_field f, :parent_id, "Part of a place" do %>
  #     <%= f.select :parent_id, options, {}, class: "float-input" %>
  #   <% end %>
  def float_field(form, field, label = nil, method = :text_field, wrapper: nil, **options, &block)
    label ||= form.object.class.human_attribute_name(field)
    input =
      if block
        capture(&block)
      else
        options[:class] = [ "float-input", options[:class] ].compact.join(" ")
        form.public_send(method, field, options)
      end
    content_tag(:div, class: [ "float-field", wrapper ].compact.join(" ")) do
      safe_join([ form.label(field, label, class: "float-label"), input ])
    end
  end

  # Same floating-label box for inputs built without a FormBuilder (tag helpers,
  # plain <input>). Pass the input's id as +for_id+ so the label still targets it.
  #
  #   <%= float_box "Friend code", for_id: "code" do %>
  #     <%= text_field_tag :code, nil, class: "float-input" %>
  #   <% end %>
  def float_box(label, for_id: nil, wrapper: nil, &block)
    content_tag(:div, class: [ "float-field", wrapper ].compact.join(" ")) do
      safe_join([ label_tag(for_id, label, class: "float-label"), capture(&block) ])
    end
  end
end
