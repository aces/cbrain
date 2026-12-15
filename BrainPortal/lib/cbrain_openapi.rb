require_relative "cbrain_openapi_metadata"

module CbrainOpenapi
  MODEL_RESPONSE_SCHEMAS = %w[Bourreau Group Tag Tool ToolConfig User].freeze

  def self.document
    routes = Rails.application.routes.routes.group_by do |route|
      [route.defaults[:controller], route.defaults[:action], route.verb.downcase]
    end
    paths = {}

    CbrainOpenapiMetadata.each_operation do |controller_name, action, verb, metadata|
      implementation = "#{controller_name}##{action}"
      controller = controller_name.constantize
      unless controller.api_actions.include?(action.to_sym)
        raise ArgumentError, "#{implementation} is unavailable to the API"
      end

      matches = routes.fetch([controller.controller_path, action, verb], [])
      candidates = matches.map { |route| route_path(route) }.uniq
      candidates &= [metadata["route"]] if metadata.key?("route")
      unless candidates.one?
        raise ArgumentError, "Expected one #{verb.upcase} route for #{implementation}, found #{candidates.inspect}"
      end

      path = candidates.first
      parameters = metadata.fetch("parameters", []).select { |param| param["in"] == "path" }
      unless parameters.all? { |param| param["required"] } &&
             parameters.map { |param| param.fetch("name") }.sort == path.scan(/\{(\w+)\}/).flatten.sort
        raise ArgumentError, "Path parameters for #{verb.upcase} #{path} differ from Rails"
      end

      methods = paths[path] ||= {}
      raise ArgumentError, "Duplicate OpenAPI route #{verb.upcase} #{path}" if methods.key?(verb)

      description = [action_description(controller, action), metadata["description"]].compact.join("\n\n")
      operation = metadata.except("route").merge(
        "description" => description,
        "x-cbrain-action" => implementation
      )
      if controller.respond_to?(:api_session_required?) && !controller.api_session_required?(action)
        operation["security"] = []
      end
      methods[verb] = operation
    end

    {
      "openapi" => "3.0.3",
      "info" => CbrainOpenapiMetadata::INFO.merge("version" => CbrainOpenapiMetadata::VERSION),
      "servers" => [{ "url" => "/" }],
      "paths" => paths,
      "components" => CbrainOpenapiMetadata::COMPONENTS.merge(
        "schemas" => CbrainOpenapiMetadata::COMPONENTS.fetch("schemas").merge(
          MODEL_RESPONSE_SCHEMAS.to_h { |name| [name, model_schema(name.constantize)] }
        )
      ),
      "security" => [{ "BrainPortalSession" => [] }, { "BrainPortalSessionHeader" => [] }]
    }
  end

  def self.model_schema(model)
    properties = model.cumulative_api_attr_visible.to_h do |name|
      column = model.columns_hash.fetch(name)
      schema = case column.type
      when :string, :text
        { "type" => "string" }
      when :integer, :bigint
        format = name == "id" || name.end_with?("_id") || column.limit.to_i >= 8 ? "int64" : "int32"
        { "type" => "integer", "format" => format }
      when :boolean
        { "type" => "boolean" }
      when :datetime
        { "type" => "string", "format" => "date-time" }
      else
        raise ArgumentError, "Unsupported OpenAPI type #{column.type} for #{model.name}.#{name}"
      end
      schema["nullable"] = true if column.null
      description = model::API_FIELD_DESCRIPTIONS[name]
      schema["description"] = description if description
      [name, schema]
    end
    { "type" => "object", "properties" => properties }
  end
  private_class_method :model_schema

  def self.route_path(route)
    route.path.spec.to_s.sub(/\(\.:format\)\z/, "").gsub(/:(\w+)/, '{\1}')
  end
  private_class_method :route_path

  # Read the first paragraph of an action's ordinary Ruby documentation comment.
  def self.action_description(controller, action)
    file, line = controller.instance_method(action).source_location
    comments = File.readlines(file).take(line - 1).reverse.take_while { |text| text.lstrip.start_with?("#") }
    prose = comments.reverse.map { |text| text.sub(/\A\s*# ?/, "").strip }
    description = prose.drop_while(&:empty?).take_while { |text| !text.empty? }.join(" ")
    if description.empty?
      raise ArgumentError, "Missing API description comment for #{controller.name}##{action}"
    end

    description
  end
  private_class_method :action_description

  def self.guide(document)
    schemes = document.dig("components", "securitySchemes")
    query = schemes.fetch("BrainPortalSession").fetch("name")
    header = schemes.fetch("BrainPortalSessionHeader").fetch("name")
    sections = [
      "# CBRAIN HTTP API",
      "For authenticated operations, send the session token in the `#{header}` header or the `#{query}` query parameter. See `POST /session` for examples."
    ]
    document.fetch("paths").each do |path, methods|
      methods.each do |verb, operation|
        sections << "## `#{verb.upcase} #{path}`"
        sections << "**#{operation.fetch('summary')}**"
        sections << operation["description"].strip if operation["description"]
        sections << "This operation can be called without an API token." if operation["security"] == []

        parameters = operation.fetch("parameters", [])
        unless parameters.empty?
          sections << "### Parameters"
          sections << parameters.map do |parameter|
            required = parameter["required"] ? "required" : "optional"
            detail = parameter["description"].to_s.strip
            "- `#{parameter.fetch('name')}` (#{required} #{parameter.fetch('in')}, #{parameter.dig('schema', 'type')}) #{detail}".rstrip
          end.join("\n")
        end
        if (body = operation["requestBody"])
          formats = body.fetch("content").keys.map { |format| "`#{format}`" }
          sections << "### Request body"
          sections << "The body is #{body['required'] ? 'required' : 'optional'}. Supported formats are #{formats.join(', ')}."
          sections << body["description"].strip if body["description"]
        end

        sections << "### Responses"
        sections << operation.fetch("responses").map do |status, response|
          formats = response.fetch("content", {}).keys.map { |format| "`#{format}`" }
          details = formats.empty? ? "" : " (#{formats.join(', ')})"
          "- `#{status}` — #{response.fetch('description').strip.gsub(/\s+/, ' ')}#{details}"
        end.join("\n")
        action = operation.fetch("x-cbrain-action")
        sections << "See [#{action}](rdoc-ref:#{action}) for the implementation."
      end
    end

    sections.join("\n\n") + "\n"
  end
end
