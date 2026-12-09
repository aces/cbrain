module CbrainOpenapiMetadata
  Tasks = {
    ["index", "get"] => {"summary" => "Get the list of Tasks.",
     "tags" => ["Tasks"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("List of all accessible Tasks.", schema: "CbrainTask", formats: JSON_XML, array: true),
       "401" => response("No Session created yet.")},
     "operationId" => "get_tasks"},
    ["create", "post"] => {"summary" => "Create a new Task.",
     "tags" => ["Tasks"],
     "requestBody" =>
      request_body("CbrainTaskModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The task to create."),
     "responses" =>
      {"200" =>
        response("Task created successfully.", schema: "CbrainTask", formats: JSON_XML, array: true),
       "401" => response("No Session created yet.")},
     "operationId" => "post_tasks"},
    ["show", "get"] => {"summary" => "Get information on a Task.",
     "tags" => ["Tasks"],
     "parameters" => [path_id(description: "The ID number of the Task to delete.")],
     "responses" =>
      {"200" => response("Information about a Task.", schema: "CbrainTask", formats: JSON_XML),
       "401" => response("No Session created yet.")},
     "operationId" => "get_tasks_id"},
    ["operation", "post"] => {"summary" => "Control and apply operation to a set of tasks",
     "tags" => ["Tasks"],
     "parameters" =>
      [{"name" => "operation",
        "in" => "query",
        "description" => "The operation to perform on the selected tasks",
        "required" => true,
        "schema" =>
         {"type" => "string",
          "enum" =>
           ["delete",
            "terminate",
            "archive",
            "unarchive",
            "zap_wd",
            "recover",
            "restart_setup",
            "restart_cluster",
            "restart_postprocess"]}}],
     "requestBody" =>
      request_body("BatchTaskModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs or batch IDs of the tasks"),
     "responses" =>
      {"200" =>
        {"description" => "A short JSON structure with counts",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "401" =>
        {"description" => "No session reated yet",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}}},
     "operationId" => "post_tasks_operation"},
  }.freeze
end
