APPLICATION ?= helm/dex-app

.PHONY: test-chart
test-chart: ## Run chart unit and shell regression tests.
	bash $(APPLICATION)/tests/helpers_test.sh $(APPLICATION)
	helm unittest $(APPLICATION)
	$(APPLICATION)/tests/checksum_test.sh $(APPLICATION)
