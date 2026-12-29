APPLICATION ?= helm/dex-app

.PHONY: test-chart
test-chart: ## Run chart unit and shell regression tests.
	helm unittest $(APPLICATION)
	$(APPLICATION)/tests/checksum_test.sh $(APPLICATION)
	bash $(APPLICATION)/tests/authenticator_checksum_test.sh $(APPLICATION)
