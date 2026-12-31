#!/usr/bin/env bash
#
# Quick Board — 요트다이스 데모 실행 스크립트
#
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  cat <<'EOF'
Quick Board — 요트다이스 데모 실행 스크립트

사용법:
  ./demo.sh                  플랫폼과 광고 여부를 선택해 데모 실행
  ./demo.sh ios              첫 iOS 기기/시뮬레이터에서 실행
  ./demo.sh android          첫 Android 기기/에뮬레이터에서 실행
  ./demo.sh web              Chrome 브라우저에서 실행
  ./demo.sh all              iOS + Android 동시 실행
  ./demo.sh <deviceId>       지정 기기에서 실행

환경 변수:
  MODE=debug|profile|release 기본 debug. 시뮬레이터도 바로 실행 가능
  SHOW_ADMOB=true|false      광고 ON/OFF. 생략하면 질문 (터미널 없으면 OFF)
EOF
  exit 0
fi

# DEMO_DATA는 이 프로세스에만 적용된다. 사용자의 셸 환경은 변경하지 않는다.
APP=yacht DEMO_DATA=true exec "$ROOT_DIR/run.sh" "$@"
