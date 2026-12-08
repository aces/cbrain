module CbrainOpenapiMetadata
  Tasks = {
    ["index", "get"] => {"summary" => "Get the list of Tasks.",
     "tags" => ["Tasks"],
     "parameters" =>
      [{"name" => "page",
        "in" => "query",
        "description" => "Page number when paginating. See also the per_page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}},
       {"name" => "per_page",
        "in" => "query",
        "description" => "Size of each page when paginating. See also the page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "List of all accessible Tasks.",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/CbrainTask"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/CbrainTask"}}}}},
       "401" => {"description" => "No Session created yet."}},
     "operationId" => "get_tasks"},
    ["create", "post"] => {"summary" => "Create a new Task.",
     "tags" => ["Tasks"],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/CbrainTaskModReq"}},
         "application/x-www-form-urlencoded" =>
          {"schema" => {"$ref" => "#/components/schemas/CbrainTaskModReq"}},
         "multipart/form-data" => {"schema" => {"$ref" => "#/components/schemas/CbrainTaskModReq"}}},
       "description" => "The task to create."},
     "responses" =>
      {"200" =>
        {"description" => "Task created successfully.",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/CbrainTask"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/CbrainTask"}}}}},
       "401" => {"description" => "No Session created yet."}},
     "operationId" => "post_tasks"},
    ["show", "get"] => {"summary" => "Get information on a Task.",
     "tags" => ["Tasks"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID number of the Task to delete.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "Information about a Task.",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/CbrainTask"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/CbrainTask"}}}},
       "401" => {"description" => "No Session created yet."}},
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
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/BatchTaskModReq"}},
         "application/x-www-form-urlencoded" =>
          {"schema" => {"$ref" => "#/components/schemas/BatchTaskModReq"}},
         "multipart/form-data" => {"schema" => {"$ref" => "#/components/schemas/BatchTaskModReq"}}},
       "description" => "The IDs or batch IDs of the tasks"},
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
