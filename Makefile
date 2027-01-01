# Usage: make help
# Checks need terraform; `make lint` needs tflint; `make scan` needs checkov (pip install checkov).

.PHONY: help bootstrap init fmt validate test lint scan check plan apply destroy

help: ## List targets
	@grep -E '^[a-z]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-10s %s\n", $$1, $$2}'

bootstrap: ## One time: create the S3 state bucket (local state)
	cd bootstrap && terraform init && terraform apply

init: ## Connect to the S3 backend described in backend.hcl
	terraform init -backend-config=backend.hcl

fmt: ## Fail if any .tf file is not formatted
	terraform fmt -check -recursive

validate: ## Validate the stack and bootstrap/ without touching the backend
	@set -e; for d in . bootstrap; do echo "==> $$d"; \
	  terraform -chdir=$$d init -backend=false -input=false >/dev/null; terraform -chdir=$$d validate; done

test: ## Module tests against a mocked AWS provider
	@set -e; for d in $(patsubst %/tests/,%,$(wildcard modules/*/tests/)); do echo "==> $$d"; \
	  terraform -chdir=$$d init -backend=false -input=false >/dev/null; terraform -chdir=$$d test; done

lint: ## tflint with the AWS ruleset
	tflint --init
	tflint --recursive

scan: ## Checkov static security scan (reviewed skips in .checkov.yaml)
	checkov -d . --framework terraform --config-file .checkov.yaml --compact --quiet

check: fmt validate test lint scan ## Every check, no AWS credentials needed

plan: ## Plan against your AWS account
	terraform plan -out=tfplan

apply: ## Apply the saved plan
	terraform apply tfplan

destroy: ## Delete everything this stack created
	terraform destroy
