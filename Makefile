# =============================================================================
# Crystal Godot Addon Template Makefile
# =============================================================================

ADDON_NAME      ?= crshader
ADDON_DIR       = addons/$(ADDON_NAME)
ADDON_BIN_DIR   = $(ADDON_DIR)/bin

ifeq ($(OS),Windows_NT)
	PLATFORM        = windows
	SO_EXT          = dll
	EXE_EXT         = .exe
	GODOT           ?= $(if $(wildcard ./godot.exe),./godot.exe,$(if $(wildcard ../godot.exe),../godot.exe,godot.exe))
	LINK_FLAGS      ?= /DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init
else
	UNAME_S := $(shell uname -s 2>/dev/null)
	ifeq ($(UNAME_S),Darwin)
		PLATFORM        = macos
		SO_EXT          = dylib
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -dynamiclib
	else
		PLATFORM        = linux
		SO_EXT          = so
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -shared
	endif
endif

ENTRY           ?= src/main.cr
LAPIS           ?= $(if $(wildcard ./bin/lapis$(EXE_EXT)),./bin/lapis$(EXE_EXT),$(if $(wildcard ../bin/lapis$(EXE_EXT)),../bin/lapis$(EXE_EXT),$(if $(wildcard ../../bin/lapis$(EXE_EXT)),../../bin/lapis$(EXE_EXT),$(if $(wildcard ./lib/lapis/bin/lapis$(EXE_EXT)),./lib/lapis/bin/lapis$(EXE_EXT),lapis$(EXE_EXT)))))
CARBON          ?= $(if $(wildcard ./bin/carbon$(EXE_EXT)),./bin/carbon$(EXE_EXT),$(if $(wildcard ../bin/carbon$(EXE_EXT)),../bin/carbon$(EXE_EXT),carbon$(EXE_EXT)))
JASPER          ?= $(if $(wildcard ./bin/jasper$(EXE_EXT)),./bin/jasper$(EXE_EXT),$(if $(wildcard ../bin/jasper$(EXE_EXT)),../bin/jasper$(EXE_EXT),jasper$(EXE_EXT)))
GAME_LIB        = $(ADDON_BIN_DIR)/game.$(SO_EXT)
BRIDGE_SRC      = ../bin/crystal_bridge.$(SO_EXT)
SOURCE_DIR      = $(if $(wildcard ../src),../src,lib)

CRYSTAL_FLAGS   =
ifeq ($(strip $(RELEASE)),1)
	CRYSTAL_FLAGS += --release
endif

.PHONY: all build deps bridge extension_list addons project_bindings project-bindings bindings package package_addon package-addon export export_release export-release rebuild run editor run_editor run-editor viewer build_viewer build-viewer package_viewer package-viewer sandbox build_sandbox build-sandbox package_sandbox package-sandbox package_all package-all test spec docs setup_dev setup-dev clean help

all: dirs deps bridge extension_list addons project_bindings build
	@echo ===================================================================
	@echo   Crystal Godot Addon '$(ADDON_NAME)' built successfully!
	@echo   Run 'make editor' to test in editor or 'make package' to create zip.
	@echo ===================================================================

dirs:
	@$(LAPIS) dirs

deps: dirs
	@$(LAPIS) deps -t $(ADDON_BIN_DIR)

bridge: dirs
	@$(LAPIS) sync

extension_list: dirs
	@$(LAPIS) sync

addons: dirs
	@$(LAPIS) sync --addons-only

project_bindings project-bindings: dirs
	@echo [Addon] Dumping project custom GDScript and plugin nodes...
	@$(LAPIS) bind project -p .

bindings: project_bindings

build: dirs deps bridge extension_list addons project_bindings
	@echo [Addon] Compiling $(GAME_LIB) from $(ENTRY)...
	@$(LAPIS) build -e $(ENTRY) -o $(GAME_LIB) -l '$(LINK_FLAGS)' $(if $(filter 1,$(RELEASE)),-r,) -s $(SOURCE_DIR) --flags "-Dlibgodot_addon"
	@$(LAPIS) sync

package package_addon package-addon: all
	@echo [Addon] Packaging distributable zip for '$(ADDON_NAME)'...
	@$(LAPIS) package addon -p . -n $(ADDON_NAME) $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

export: package

export_release export-release:
	@echo [Addon] Packaging release optimized distributable zip for '$(ADDON_NAME)'...
	@$(MAKE) package RELEASE=1

rebuild: clean all

editor: all
	@echo [Addon] Launching Godot Editor to test addon...
	$(GODOT) --editor --path .

run: all
	@echo [Addon] Running Godot project with addon...
	$(GODOT) --path .

run_editor run-editor: all
	@$(LAPIS) editor -p . $(if $(or $(QUIT),$(QUIT_AFTER)),--quit-after $(or $(QUIT),$(QUIT_AFTER)),)

setup_dev setup-dev: setup_hooks
	@$(LAPIS) setup $(if $(VERSION),-v "$(VERSION)",)

setup_hooks setup-hooks:
	@git config core.hookspath .githooks 2>/dev/null || true
	@echo [Git] Enabled pre-commit version auto-increment hook (.githooks/pre-commit)

bump_version bump-version bump:
	@if [ -f "$(CARBON)" ]; then $(CARBON) bump; else sh .githooks/pre-commit; fi

tag release_tag release-tag:
	@if [ -f "$(CARBON)" ]; then $(CARBON) tag $(if $(TAG),$(TAG),) --push; else \
	VER=$$(awk '/^version:/ {print $$2}' shard.yml 2>/dev/null | tr -d ' "\r\n'); \
	if [ -z "$$VER" ]; then VER="0.1.0"; fi; \
	TAG=$${TAG:-v$$VER}; \
	echo "Tagging release $$TAG..."; \
	git tag -a "$$TAG" -m "Release $$TAG" && \
	echo "Release tag '$$TAG' created successfully! Push it to trigger release with: git push origin $$TAG"; fi

viewer: all
	@echo [CRShader] Launching interactive Shader Viewer...
	@$(MAKE) -C examples/shader_viewer run

build_viewer build-viewer: all
	@echo [CRShader] Building Shader Viewer target...
	@$(MAKE) -C examples/shader_viewer build

package_viewer package-viewer: all
	@echo [CRShader] Packaging Standalone Shader Viewer archive (viewer-$(PLATFORM).zip)...
	@$(MAKE) -C examples/shader_viewer package RELEASE=1
	@$(if $(filter Windows_NT,$(OS)),cmd /c "if exist examples\shader_viewer\dist\viewer-*.zip copy /Y examples\shader_viewer\dist\viewer-*.zip dist\ >nul 2>&1",cp -f examples/shader_viewer/dist/viewer-*.zip dist/ 2>/dev/null || true)
	@echo [CRShader] Standalone Shader Viewer ready at dist/viewer-$(PLATFORM).zip

sandbox: all
	@echo [CRShader] Launching interactive Shader Sandbox...
	@$(MAKE) -C examples/shader_sandbox run

build_sandbox build-sandbox: all
	@echo [CRShader] Building Shader Sandbox target...
	@$(MAKE) -C examples/shader_sandbox build

package_sandbox package-sandbox: all
	@echo [CRShader] Packaging Standalone Shader Sandbox archive (sandbox-$(PLATFORM).zip)...
	@$(MAKE) -C examples/shader_sandbox package RELEASE=1
	@$(if $(filter Windows_NT,$(OS)),cmd /c "if exist examples\shader_sandbox\dist\sandbox-*.zip copy /Y examples\shader_sandbox\dist\sandbox-*.zip dist\ >nul 2>&1",cp -f examples/shader_sandbox/dist/sandbox-*.zip dist/ 2>/dev/null || true)
	@echo [CRShader] Standalone Shader Sandbox ready at dist/sandbox-$(PLATFORM).zip

package_all package-all: package package-viewer package-sandbox
	@echo [CRShader] All release artifacts packaged in dist/

clean:
	@$(LAPIS) clean
	@$(MAKE) -C examples/shader_viewer clean 2>/dev/null || true
	@$(MAKE) -C examples/shader_sandbox clean 2>/dev/null || true

test spec:
	@echo [Addon] Running Crystal specifications...
	@crystal spec

docs:
	@echo [CRShader] Compiling Jasper guides and generating HTML API documentation...
	@$(LAPIS) docs -p . --github=sol-vin/crshader

benchmark bench:
	@echo [CRShader] Running performance benchmarks...
	@$(LAPIS) benchmarks run html

help:
	@echo ===================================================================
	@echo   CRShader - Build and Export Commands
	@echo ===================================================================
	@echo   make                Build addon library and sync dependencies
	@echo   make build          Compile addon Crystal library (game.$(SO_EXT))
	@echo   make package        Create redistributable plugin zip in dist/
	@echo   make export-release Build optimized release zip in dist/
	@echo   make viewer         Launch interactive Shader Viewer showcase
	@echo   make build-viewer   Compile Shader Viewer target example
	@echo   make package-viewer Package standalone viewer-$(PLATFORM).zip
	@echo   make sandbox        Launch interactive Shader Sandbox
	@echo   make build-sandbox  Compile Shader Sandbox target example
	@echo   make package-sandbox Package standalone sandbox-$(PLATFORM).zip
	@echo   make package-all    Package all release targets (addon, viewer, sandbox)
	@echo   make test           Run Crystal specifications (spec/)
	@echo   make docs           Generate offline HTML API documentation in docs/
	@echo   make editor         Launch Godot Editor with addon loaded
	@echo   make run            Run local project with Godot
	@echo   make setup-dev      Download and install Godot engine
	@echo   make setup-hooks    Configure git pre-commit auto-increment hook
	@echo   make bump-version   Increment patch version in shard.yml
	@echo   make tag            Create git release tag from current shard.yml version
	@echo   make clean          Remove built binaries and distribution zips
	@echo ===================================================================

# --- Lapis WebAssembly & Android Targets ---
.PHONY: web wasm build-web package_web package-web
web wasm build-web:
	@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,)

package_web package-web: web
	@$(LAPIS) package addon -p . -n crshader --platform web $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

.PHONY: android build-android package_android package-android
android build-android:
	@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)

package_android package-android: android
	@$(LAPIS) package addon -p . -n crshader --platform android $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)
