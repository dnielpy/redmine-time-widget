.PHONY: project open build test clean

project: ## Genera RedmineTimeWidget.xcodeproj con XcodeGen
	@command -v xcodegen >/dev/null || { echo "Instala XcodeGen: brew install xcodegen"; exit 1; }
	xcodegen generate

open: project
	open RedmineTimeWidget.xcodeproj

build: project
	xcodebuild -project RedmineTimeWidget.xcodeproj -scheme RedmineTimeWidget -configuration Release \
		-derivedDataPath build -allowProvisioningUpdates build
	@echo "\nApp: build/Build/Products/Release/Redmine Time Widget.app"

test: project
	xcodebuild -project RedmineTimeWidget.xcodeproj -scheme RedmineTimeWidget -derivedDataPath build test

clean:
	rm -rf build RedmineTimeWidget.xcodeproj
