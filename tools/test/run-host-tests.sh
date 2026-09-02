#!/usr/bin/env bash
set -uo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TEST_TIMEOUT_SECONDS="${TEST_TIMEOUT_SECONDS:-120}"
COVERAGE="${COVERAGE:-false}"

if [[ "$(uname -s)" == "Linux" ]]; then
  cat >&2 <<'EOF'
HarmonyOS Local Test cannot run with the current Linux Previewer.
Hvigor can compile the test ArkTS sources, but GenerateUnitTestResult starts
Previewer, which exits with "Linux is not supported" and leaves the task waiting.
Run Local Test from a Windows or macOS DevEco Studio environment instead.
EOF
  exit 2
fi

if [[ -z "${DEVECO_SDK_HOME:-}" ]]; then
  echo "DEVECO_SDK_HOME must point to the HarmonyOS SDK root." >&2
  exit 2
fi

if [[ "${COVERAGE}" != "true" && "${COVERAGE}" != "false" ]]; then
  echo "COVERAGE must be true or false." >&2
  exit 2
fi

if [[ -n "${HVIGORW_PATH:-}" ]]; then
  HVIGOR_EXECUTABLE="${HVIGORW_PATH}"
else
  SDK_PARENT="$(dirname "${DEVECO_SDK_HOME}")"
  HVIGOR_EXECUTABLE="${SDK_PARENT}/hvigor/bin/hvigorw"
fi

if [[ ! -x "${HVIGOR_EXECUTABLE}" ]]; then
  echo "hvigorw is not executable: ${HVIGOR_EXECUTABLE}" >&2
  exit 2
fi

COMMAND_LINE_TOOLS_HOME="$(dirname "$(dirname "${HVIGOR_EXECUTABLE}")")"
BUNDLED_NODE_HOME="${COMMAND_LINE_TOOLS_HOME}/tool/node"
if [[ -x "${BUNDLED_NODE_HOME}/bin/node" ]]; then
  HVIGOR_ENV=(env DEVECO_SDK_HOME="${DEVECO_SDK_HOME}" NODE_HOME="${BUNDLED_NODE_HOME}")
else
  HVIGOR_ENV=(env DEVECO_SDK_HOME="${DEVECO_SDK_HOME}")
fi

if [[ $# -gt 0 ]]; then
  MODULES=("$@")
else
  MODULES=(hm_core hm_flow entry)
fi

RESULT=0
for MODULE_NAME in "${MODULES[@]}"; do
  echo "Running ${MODULE_NAME} host tests (timeout ${TEST_TIMEOUT_SECONDS}s)..."
  if command -v timeout >/dev/null 2>&1; then
    timeout "${TEST_TIMEOUT_SECONDS}s" "${HVIGOR_ENV[@]}" \
      "${HVIGOR_EXECUTABLE}" test -p "module=${MODULE_NAME}" \
      -p "coverage=${COVERAGE}" --no-daemon
  else
    "${HVIGOR_ENV[@]}" "${HVIGOR_EXECUTABLE}" test \
      -p "module=${MODULE_NAME}" -p "coverage=${COVERAGE}" --no-daemon
  fi
  STATUS=$?
  if [[ ${STATUS} -eq 124 ]]; then
    echo "${MODULE_NAME}: Local Test timed out." >&2
    RESULT=124
  elif [[ ${STATUS} -ne 0 ]]; then
    echo "${MODULE_NAME}: failed with status ${STATUS}." >&2
    RESULT=${STATUS}
  else
    echo "${MODULE_NAME}: passed."
  fi
done

exit ${RESULT}
