.PHONY: help init plan apply fmt validate lint clean

TF_DIR := terraform

help:
	@echo "Targets:"
	@echo "  init       - terraform init"
	@echo "  plan       - terraform plan"
	@echo "  apply      - terraform apply"
	@echo "  fmt        - terraform fmt"
	@echo "  validate   - terraform validate"
	@echo "  lint       - run yamllint and shellcheck"
	@echo "  clean      - remove local terraform state and artifacts"

init:
	cd $(TF_DIR) && terraform init

plan:
	cd $(TF_DIR) && terraform plan

apply:
	cd $(TF_DIR) && terraform apply

fmt:
	cd $(TF_DIR) && terraform fmt -recursive

validate:
	cd $(TF_DIR) && terraform validate

lint:
	yamllint .
	shellcheck scripts/*.sh

clean:
	rm -rf $(TF_DIR)/.terraform $(TF_DIR)/terraform.tfstate*
