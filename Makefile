# kube-effect — todo lo comprueba `lint`.
QML_DIR := package
# /usr/bin/qmllint y /usr/bin/qmlformat son de qt5-declarative en esta distro:
# los de Qt 6 viven en /usr/lib/qt6/bin y son los que entienden QtQuick3D.
QT6_BIN ?= /usr/lib/qt6/bin
QMLLINT ?= $(QT6_BIN)/qmllint
QMLFORMAT ?= $(QT6_BIN)/qmlformat
QML_IMPORT ?= /usr/lib/qt6/qml
# Rules expected to fire on any KWin effect: context properties (effect,
# modelData, i18nd), KWin types that qmllint cannot resolve without KWin's own
# qmltypes (org.kde.kwin: SceneView/Workspace/ScreenEdgeHandler ->
# unresolved-type / missing-property), and Loader patterns / upstream naming
# that trip the type checks. Anything else fails the gate.
QMLLINT_ALLOWED ?= unqualified missing-property import unused-imports incompatible-type id-shadows-member property-override unresolved-type
SONAR_URL := http://localhost:9000
SONAR_CONTAINER := kkube-sonar
SONAR_COMPOSE := docker-compose.sonar.yml

# La versión que ve Sonar es la del paquete, nunca una copia a mano: con
# sonar-project.properties clavada en 0.0.0.3 TODAS las analíticas eran la misma
# versión, así que no existía "versión anterior" (New Code = PREVIOUS_VERSION) y
# las métricas new_* salían sin valor => gate en ERROR permanente.
KUBE_PKG_VERSION := $(shell python3 -c "import json;print(json.load(open('$(QML_DIR)/metadata.json'))['KPlugin']['Version'])" 2>/dev/null)

# Token local (secrets/ está prohibido para reales): env gana, si no .sonar-token (600, gitignored).
SONAR_TOKEN ?= $(shell cat .sonar-token 2>/dev/null)
export SONAR_TOKEN

space := $(subst ,, )

NATIVE_DIR := native
NATIVE := $(NATIVE_DIR)/build.sh
# Sources shipped inside the package so a store install can compile Plus on
# demand (ADR-018). native/ stays the source of truth; rsync keeps them equal.
NATIVE_PACKAGE_DIR := $(QML_DIR)/contents/native
# Anchored on the transfer root so build.sh is copied: only build trees are excluded.
NATIVE_SYNC_EXCLUDES := --exclude '/build/' --exclude '/build-system/' --exclude '*.o' --exclude 'CMakeFiles' --exclude '.cache'

.PHONY: lint lint-ci check quality sonar-scan sonar-up sonar-down deps format install nested \
	sync-package-native native native-install native-clean native-status

# Gate obligatorio en local: checks + análisis en el Sonar de localhost:9000.
lint: check sonar-scan

# Mismo gate sin Sonar: es lo que corre CI, donde no hay servidor.
lint-ci: check

# Comprobaciones sin servidor: qmllint, formato, esquema KCM, catálogo y
# el oráculo de capas (la feature viva). qmlformat no tiene modo "solo
# comprobar": formatea y git dice si cambió.
# check-schema.py cruza main.xml <-> config.ui <-> constants.js (defaults,
# orden de enums, un widget por entry, tipo KConfigXT y celdas sin solape).
# check-ui.py instancia el formulario con QUiLoader y comprueba la propiedad
# USER de cada widget; se salta sin PySide6.
# check-layers.py instancia el Cube.qml REAL contra el stub compartido y su
# oráculo (layers_contract.py + slab_contract.py) verifica la familia de
# capas: ladder por rank incondicional, huecos/LOD, materiales Mask/Blend,
# placa, clamps, recorte por fórmula con inset %/px, facing y marcador.
# Su --selftest valida el oráculo sin motor. Se salta sin PySide6.
# check-features.py valida features.json (campos, ids únicos, estados y since).
# Los gates de formas ya cerradas (cilindro, tapas, vídeo, entorno y
# constantes) se retiraron al terminar esas features; el código QML sigue
# intacto y lo cubre el propio qmllint + el gate de capas.

check:
	@files=$$(find $(QML_DIR) -name '*.qml'); \
	if [ -n "$$files" ]; then \
		qmllint_log=$$(mktemp "$${TMPDIR:-/tmp}/kube-effect-qmllint.XXXXXX") || exit 1; \
		$(QMLLINT) -I $(QML_IMPORT) $$files > "$$qmllint_log" 2>&1 || true; \
		bad=$$(grep -oE '\[[a-z-]+\]$$' "$$qmllint_log" | tr -d '[]' | sort -u \
			| grep -vE "^($(subst $(space),|,$(QMLLINT_ALLOWED)))$$" || true); \
		if [ -n "$$bad" ]; then echo "qmllint: reglas nuevas sin revisar: $$bad"; cat "$$qmllint_log"; rm -f "$$qmllint_log"; exit 1; fi; \
		rm -f "$$qmllint_log"; \
		$(QMLFORMAT) -i $$files; \
		untracked=$$(git ls-files --others --exclude-standard -- $(QML_DIR) | grep -E '\.qml$$' || true); \
		if ! git diff --exit-code -- $$files || [ -n "$$untracked" ]; then \
			echo "qmlformat: el árbol no está formateado o hay QML nuevos sin trackear (git add):"; \
			git diff --stat -- $$files; \
			if [ -n "$$untracked" ]; then echo "$$untracked"; fi; \
			exit 1; \
		fi; \
	fi
	@python3 scripts/check-schema.py
	@if [ -f $(QML_DIR)/contents/ui/config.ui ]; then python3 scripts/check-ui.py; else echo "check-ui: skipped (no config.ui, generic KCM)"; fi
	@python3 scripts/check-layers.py
	@python3 scripts/check-layers.py --selftest
	@python3 scripts/check-features.py
	@python3 scripts/check-features.py --selftest
	@if [ ! -d $(NATIVE_PACKAGE_DIR) ]; then \
		echo "native: falta $(NATIVE_PACKAGE_DIR) (run: make sync-package-native)"; exit 1; \
	fi; \
	changes=$$(rsync -a --delete --dry-run --itemize-changes $(NATIVE_SYNC_EXCLUDES) \
		$(NATIVE_DIR)/ $(NATIVE_PACKAGE_DIR)/); \
	if [ -n "$$changes" ]; then \
		echo "native: $(NATIVE_PACKAGE_DIR) diverge de $(NATIVE_DIR):"; echo "$$changes"; \
		echo "run: make sync-package-native"; exit 1; \
	fi
	python3 -c "import json;json.load(open('$(QML_DIR)/metadata.json'))"
	python3 -c "import yaml;yaml.safe_load(open('.github/workflows/ci.yml'))"

# Sin token o sin servidor el gate falla con mensaje claro, no avisa y sigue.
sonar-scan:
	@if [ -z "$${SONAR_TOKEN:-}" ]; then \
		echo 'error: falta SONAR_TOKEN (env o .sonar-token con permisos 600)' >&2; exit 1; fi
	@curl -sf $(SONAR_URL)/api/system/status | grep -q '"status":"UP"' || \
		{ echo 'error: SonarQube no responde en localhost:9000; ejecuta make sonar-up' >&2; exit 1; }
	@python3 scripts/qmllint-sonar.py . build/qmllint-sonar.json
	@sonar-scanner -Dsonar.host.url=$(SONAR_URL) \
		-Dsonar.projectVersion=$(KUBE_PKG_VERSION) \
		-Dsonar.externalIssuesReportPaths=build/qmllint-sonar.json

# SonarQube local COMPARTIDO (contenedores kkube-sonar + kkube-sonar-db — el
# nombre del recurso es literal, no una referencia de proyecto —, una única
# instancia en localhost:9000). kube-effect es un proyecto MÁS en esa instancia;
# no crea una propia. Los contenedores se crean/gestionan fuera de este repo;
# aquí solo se arrancan/paran.
sonar-up:
	@if ! docker inspect kkube-sonar >/dev/null 2>&1; then \
		echo 'error: no existe la instancia compartida kkube-sonar (contenedores definidos fuera de este repo)' >&2; exit 1; fi
	@docker start kkube-sonar-db kkube-sonar >/dev/null 2>&1 || true
	@echo 'esperando a SonarQube en $(SONAR_URL) (máx. 120 s)...'; \
	for i in $$(seq 1 60); do \
		if curl -sf $(SONAR_URL)/api/system/status | grep -q '"status":"UP"'; then \
			echo "sonar: $(SONAR_URL) UP"; exit 0; fi; \
		sleep 2; \
	done; \
	echo 'error: SonarQube no llegó a UP en 120 s; revisa: docker logs kkube-sonar' >&2; exit 1

# Para los contenedores compartidos (sin borrar volumen ni índice).
sonar-down:
	@docker stop kkube-sonar kkube-sonar-db >/dev/null 2>&1 || true

format:
	@files=$$(find $(QML_DIR) -name '*.qml'); if [ -n "$$files" ]; then $(QMLFORMAT) -i $$files; fi

# Optional quality extras. Each tool runs only if installed, so a clean
# machine still passes; `make deps` lists what is missing.
quality:
	@echo "quality: optional checks (skipped when the tool is absent)"
	@command -v shfmt >/dev/null && shfmt -d scripts/*.sh $(NATIVE) || echo "  shfmt: omitido"
	@for f in package/contents/config/main.xml package/contents/ui/config.ui; do \
		command -v xmllint >/dev/null && xmllint --noout "$$f" || echo "  xmllint: omitido"; \
	done
	@command -v jq >/dev/null && jq -e . package/metadata.json >/dev/null || echo "  jq: omitido"
	@command -v yamllint >/dev/null && yamllint -d relaxed .github/workflows/ci.yml || echo "  yamllint: omitido"
	@command -v reuse >/dev/null && reuse lint || echo "  reuse: omitido"
	@if command -v codespell >/dev/null; then codespell package docs scripts README.md; \
	elif command -v typos >/dev/null; then typos; else echo "  codespell/typos: omitido"; fi

# Re-check required/optional dependencies at any time.
deps:
	@./scripts/check-deps.sh

# Copy native/ (source of truth) into the package, without build trees. Safe to
# run repeatedly; `make install` does it first so the shipped sources never go
# stale (ADR-018).
sync-package-native:
	@mkdir -p $(NATIVE_PACKAGE_DIR)
	@rsync -a --delete $(NATIVE_SYNC_EXCLUDES) $(NATIVE_DIR)/ $(NATIVE_PACKAGE_DIR)/
	@echo "native: fuentes sincronizadas en $(NATIVE_PACKAGE_DIR)"

install: sync-package-native
	kpackagetool6 --type KWin/Effect --upgrade $(QML_DIR)/ || \
		kpackagetool6 --type KWin/Effect --install $(QML_DIR)/

# Optional Kube Effect Plus KCM (ADR-011/ADR-012/ADR-018). Never needed for the
# QML effect: its settings menu is the generic KCM and always works without
# compiling anything.
# `make native` installs into ~/.local (no root) and writes
# ~/.local/share/kube-effect/{native-stamp.json,prefix.sh}.
native:
	@./$(NATIVE)

# System-wide install: one sudo, and only for the install step. The stamp is
# written as the calling user so `make native-status` keeps working.
native-install:
	@./$(NATIVE) --system

native-clean:
	@rm -rf $(NATIVE_DIR)/build $(NATIVE_DIR)/build-system
	@echo "native: build trees removed"

# Exit 1 when the stamp is missing or the compiled Plasma/Qt no longer matches.
native-status:
	@./scripts/native-status.sh

# Arnés de prueba anidado: delega en el script (bus y config aislados, logs en
# vivo, Ctrl+C para parar). Sin --xwayland: el proyecto es solo Wayland.
nested:
	@./scripts/kwin-nested-test.sh --no-native
