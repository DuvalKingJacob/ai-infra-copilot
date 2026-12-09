# Terraform MCP configuration example

[terraform-mcp.example.json](terraform-mcp.example.json) contains a Docker-based configuration example for the official HashiCorp Terraform MCP Server. Configure the endpoint and token in your AI client; do not commit credentials. The example pins a server image version, and its compatibility with each client must be checked before reuse.

This configuration is independent of the retired Node application. The earlier simulated gateway and local/SpiceDB authorization examples have been removed; they did not implement the official server.

The active adoption workflow uses Terraform CLI/provider discovery and HCP policy enforcement. MCP is optional assistance for Registry documentation and authorized HCP context/actions. Server availability alone does not establish authentication or permission to mutate infrastructure. Preserve the workflow's explicit approval boundaries.
