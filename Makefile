# Everyday commands, so nobody has to remember xcodebuild's flags.
# -skipPackagePluginValidation: mlx-swift ships a build plugin that xcodebuild would otherwise ask to trust.

DESTINATION := -destination 'platform=macOS,arch=arm64,name=My Mac'
XCODEBUILD := xcodebuild -skipPackagePluginValidation $(DESTINATION) -quiet
APP := .derived/app/Build/Products/Release/BonsaiAgent.app
BENCH := .derived/kit/Build/Products/Release/BonsaiBench
EVAL := .derived/kit/Build/Products/Release/AgentEval

.PHONY: check test eval eval-baseline bench app run

check:
	cd App/AgentKit && swift package dump-package > /dev/null && echo "dependency rules: OK"

# Tests build into their own folder, with coverage.
test:
	cd App/AgentKit && $(XCODEBUILD) -scheme AgentKit-Package -derivedDataPath ../../.derived/test test

# Agent evaluation with the real model: every scenario in Evals/scenarios, graded and traced into
# eval-results/<time>/, compared with Evals/baseline.json. Extra flags: make eval ARGS="--filter write --trials 3"
eval:
	cd App/AgentKit && $(XCODEBUILD) -scheme AgentEval -configuration Release -derivedDataPath ../../.derived/kit CLANG_COVERAGE_MAPPING=NO build
	cd App && ../$(EVAL) --out ../eval-results $(ARGS)

# Accept the current behavior as the new baseline (run after reviewing a good eval).
eval-baseline:
	$(MAKE) eval ARGS="$(ARGS) --write-baseline"

# xcodebuild instruments package builds for coverage even in Release (it writes default.profraw on
# exit); CLANG_COVERAGE_MAPPING=NO keeps the benchmark binary clean so the numbers are real.
bench:
	cd App/AgentKit && $(XCODEBUILD) -scheme BonsaiBench -configuration Release -derivedDataPath ../../.derived/kit CLANG_COVERAGE_MAPPING=NO build
	mkdir -p bench-results
	$(BENCH) chat | tee bench-results/chat-$$(date +%Y%m%d-%H%M).log

app:
	$(XCODEBUILD) -project App/BonsaiAgent.xcodeproj -scheme BonsaiAgent -configuration Release -derivedDataPath .derived/app build

run: app
	open $(APP)
