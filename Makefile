SHELL := /bin/sh
TERRAFORM_BIN ?= terraform
TFPOLICY_BIN ?= tfpolicy

.PHONY: help validate adoption-validate test-lambda ci

help:
	@printf '%s\n' 'Terraform demo validation' '' '  make validate          Check Terraform formatting (no cloud access)' '  make adoption-validate Run mocked Terraform and policy tests (provider/schema downloads may be needed)' '  make test-lambda       Run separate ECS verifier unit tests' '  make ci                Run active adoption checks' '' 'Adoption setup/rehearsal: docs/infrastructure-adoption/runbook.md' 'Repository scope: docs/repository-scope-audit.md'

validate:
	$(TERRAFORM_BIN) fmt -check -recursive -diff terraform

adoption-validate:
	TERRAFORM_BIN="$(TERRAFORM_BIN)" TFPOLICY_BIN="$(TFPOLICY_BIN)" terraform/infrastructure-adoption/validate.sh

test-lambda:
	python3 -m unittest discover -s terraform/app-platform/lambda/verify_ecs_health/tests -v

ci: validate adoption-validate
