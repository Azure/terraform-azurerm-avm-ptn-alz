module "avm_interfaces" {
  source   = "Azure/avm-utl-interfaces/azure"
  version  = "0.10.0"
  for_each = var.management_group_role_assignments

  enable_telemetry                          = var.enable_telemetry
  location                                  = var.location
  role_assignment_definition_lookup_enabled = var.role_assignment_definition_lookup_enabled
  role_assignment_definition_scope          = time_sleep.after_management_groups.id != null && local.role_assignment_definition_lookup_ready[each.key] ? provider::azapi::tenant_resource_id("Microsoft.Management/managementGroups", [each.value.management_group_name]) : null
  role_assignments = {
    this = {
      role_definition_id_or_name             = length(local.role_assignment_owned_role_definition_ids[each.key]) == 1 ? local.role_assignment_owned_role_definition_ids[each.key][0] : each.value.role_definition_id_or_name
      principal_id                           = each.value.principal_id
      description                            = each.value.description
      skip_service_principal_aad_check       = each.value.skip_service_principal_aad_check
      condition                              = each.value.condition
      condition_version                      = each.value.condition_version
      delegated_managed_identity_resource_id = each.value.delegated_managed_identity_resource_id
      principal_type                         = each.value.principal_type
    }
  }
}

resource "azapi_resource" "management_group_role_assignments" {
  for_each = module.avm_interfaces

  name = var.role_assignment_name_use_random_uuid ? each.value.role_assignments_azapi.this.name : uuidv5("url", format(
    "%s%s",
    each.value.role_assignments_azapi.this.body.properties.principalId,
    each.value.role_assignments_azapi.this.body.properties.roleDefinitionId
  ))
  parent_id              = provider::azapi::tenant_resource_id("Microsoft.Management/managementGroups", [var.management_group_role_assignments[each.key].management_group_name])
  type                   = var.resource_types.role_assignment
  body                   = each.value.role_assignments_azapi.this.body
  response_export_values = []
  retry = {
    error_message_regex  = var.retries.role_assignments.error_message_regex
    interval_seconds     = var.retries.role_assignments.interval_seconds
    max_interval_seconds = var.retries.role_assignments.max_interval_seconds
    multiplier           = var.retries.role_assignments.multiplier
    randomization_factor = var.retries.role_assignments.randomization_factor
  }
  schema_validation_enabled = var.schema_validation_enabled.role_assignments

  timeouts {
    create = var.timeouts.role_assignment.create
    delete = var.timeouts.role_assignment.delete
    read   = var.timeouts.role_assignment.read
    update = var.timeouts.role_assignment.update
  }

  lifecycle {
    precondition {
      condition     = length(local.role_assignment_owned_role_definition_ids[each.key]) <= 1
      error_message = "Role assignment ${each.key} matches multiple root-owned role definitions named ${var.management_group_role_assignments[each.key].role_definition_id_or_name} at its management group scope."
    }
  }
  depends_on = [
    azapi_resource.role_definitions,
  ]
}
