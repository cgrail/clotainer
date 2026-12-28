# clotainer shows the text after ## as the name of the button.
.PHONY: run test install dmg release

run: ## Build the app, quit the running copy and start the new one
	scripts/build-app.sh Debug
	@echo "clotainer quits now and starts again. Log: DerivedData/run.log"
	@# This can run in a terminal of clotainer, which ends with the app. So the rest runs on its own.
	@nohup sh -c 'if scripts/quit-app.sh; then open DerivedData/Build/Products/Debug/clotainer.app; else echo "clotainer did not quit, so the new build did not start."; fi' >DerivedData/run.log 2>&1 </dev/null &

# In a Mac Sandbox, /tmp is not writable. Swift cannot start its own sandbox there, and only the native build system keeps TMPDIR for the linker.
test: ## Run the tests
	cd WorkspaceCore && swift test --enable-code-coverage $(shell [ -w /tmp ] || echo --disable-sandbox --build-system native)

install: ## Build the app and replace the installed version
	scripts/install-app.sh

dmg: ## Build the dmg
	scripts/make-dmg.sh build

release: ## Publish a new version on GitHub
	scripts/make-dmg.sh
