targetScope = 'subscription'

@description('Array of policy assignment objects. Each item requires name and policyDefinitionId. Parameters/enforcement are optional.')
param policyAssignments array = []

resource assignments 'Microsoft.Authorization/policyAssignments@2022-06-01' = [for assignment in policyAssignments: {
  name: assignment.name
  properties: {
    displayName: contains(assignment, 'displayName') ? assignment.displayName : assignment.name
    description: contains(assignment, 'description') ? assignment.description : ''
    policyDefinitionId: assignment.policyDefinitionId
    enforcementMode: contains(assignment, 'enforcementMode') ? assignment.enforcementMode : 'Default'
    parameters: contains(assignment, 'parameters') ? assignment.parameters : {}
  }
}]

output assignmentIds array = [for (assignment, i) in policyAssignments: assignments[i].id]
