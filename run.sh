#!/usr/bin/env bash
#
# Quick Board — Flutter 앱 실행 스크립트
#
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPS_DIR="$ROOT_DIR/quick-board-flutter/apps"
MODE="${MODE:-debug}"
SHOW_ADMOB="${SHOW_ADMOB:-}"
# 비어 있으면 실행 방식 질문에서 정한다. demo.sh와 기존 환경 변수도 지원한다.
DEMO_DATA="${DEMO_DATA:-}"

# 셸에서 설정한 Flutter를 우선 사용하고, 일반적인 설치 경로를 보완한다.
export PATH="$PATH:$HOME/Programs/flutter/bin:/opt/homebrew/bin"

info() { printf "\033[1;34m[run]\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[run] ! %s\033[0m\n" "$*"; }
err()  { printf "\033[1;31m[run] x %s\033[0m\n" "$*"; }

usage() {
  cat <<'EOF'
Quick Board — Flutter 앱 실행 스크립트

사용법:
  ./run.sh                         게임 → 플랫폼 → 실행 방식 → 광고 여부 선택
  ./run.sh <앱> <대상> [dev|demo|release]  생략한 항목만 질문
  ./run.sh --help                  도움말

앱:
  skulking | yacht                 생략하면 실행할 때 물어봅니다

대상:
  android | ios | web              Web은 Chrome 브라우저로 실행
  auto | all | <deviceId>          기존 자동 선택·동시 실행·기기 ID도 지원

실행 방식:
  dev                              개발: 직접 플레이어와 점수 입력
  demo                             데모: 요트다이스 샘플 이름·점수 자동 입력
  release                          출시 모드: 샘플 데이터 없이 release 빌드로 실행
                                   스컬킹은 dev / release 지원

예:
  ./run.sh
  ./run.sh yacht ios dev            광고 여부를 고른 뒤 iOS 개발 실행
  ./run.sh yacht web demo           광고 여부를 고른 뒤 Web 데모 실행
  ./run.sh skulking android dev
  ./run.sh yacht ios release        광고 여부를 고른 뒤 iOS release 실행
  SHOW_ADMOB=true ./run.sh yacht ios release  질문 없이 광고를 켜고 실행

환경 변수:
  APP=skulking|yacht                앱 선택. 지정하면 묻지 않습니다
  DEMO_DATA=true|false              데모/개발 선택. 지정하면 묻지 않습니다
  MODE=debug|profile|release        dev/demo의 빌드 모드. 기본 debug
                                   release 선택 시에는 항상 release 모드
  SHOW_ADMOB=true|false             광고 ON/OFF. 지정하면 묻지 않습니다

터미널 없이 실행할 때는 앱을 지정해야 합니다. 대상 생략 시 auto,
실행 방식 생략 시 dev, 광고 여부 생략 시 OFF로 실행합니다.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

case "$MODE" in
  debug|profile|release) ;;
  *) err "알 수 없는 MODE: $MODE (debug | profile | release)"; usage; exit 1 ;;
esac

case "$SHOW_ADMOB" in
  '') ;;
  true|TRUE|True|yes|YES|Yes|y|Y|1) SHOW_ADMOB=true ;;
  false|FALSE|False|no|NO|No|n|N|0) SHOW_ADMOB=false ;;
  *) err "SHOW_ADMOB는 true 또는 false여야 합니다: $SHOW_ADMOB"; exit 1 ;;
esac

command -v flutter >/dev/null 2>&1 || { err "flutter 명령을 찾을 수 없습니다"; exit 1; }

# ---------------------------------------------------------------------------
# 어떤 앱을 실행할지 가장 먼저 정한다.
# 순서: APP 환경변수 -> 첫 인자 -> 대화형 선택
# ---------------------------------------------------------------------------

app_exists() { [ -f "$APPS_DIR/$1/pubspec.yaml" ]; }

app_label() {
  case "$1" in
    skulking) printf "스컬킹" ;;
    yacht)    printf "요트다이스" ;;
    *)        printf "%s" "$1" ;;
  esac
}

list_apps() {
  for dir in "$APPS_DIR"/*/; do
    name="$(basename "$dir")"
    app_exists "$name" && printf "%s\n" "$name"
  done
}

prompt_app() {
  local apps=() choice i
  while IFS= read -r name; do apps+=("$name"); done < <(list_apps)
  [ "${#apps[@]}" -gt 0 ] || { err "실행할 앱을 찾을 수 없습니다: $APPS_DIR"; exit 1; }

  if [ "${#apps[@]}" -eq 1 ]; then
    APP="${apps[0]}"
    return
  fi

  info "[1/4] 어떤 게임을 실행할까요?"
  for i in "${!apps[@]}"; do
    printf "  %d) %s (%s)\n" "$((i + 1))" "$(app_label "${apps[$i]}")" "${apps[$i]}"
  done

  while true; do
    printf "앱 선택 [1-%d]: " "${#apps[@]}"
    read_choice choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#apps[@]}" ]; then
      APP="${apps[$((choice - 1))]}"
      return
    fi
    warn "1부터 ${#apps[@]} 사이의 숫자를 입력하세요."
  done
}

# Ctrl-D나 닫힌 입력에서는 반복하지 않고 종료한다.
read_choice() {
  if ! IFS= read -r "$1"; then
    printf '\n'
    info "입력이 종료되어 실행을 취소했습니다."
    exit 1
  fi
}

prompt_target() {
  local choice
  info "[2/4] 어디에서 실행할까요?"
  printf '  1) Android (연결된 기기/에뮬레이터)\n'
  printf '  2) iOS (연결된 iPhone/iPad 또는 시뮬레이터)\n'
  printf '  3) Web (Chrome 브라우저)\n'
  while true; do
    printf '플랫폼 선택 [1-3]: '
    read_choice choice
    case "$choice" in
      1) TARGET=android; return ;;
      2) TARGET=ios; return ;;
      3) TARGET=web; return ;;
      *) warn "1부터 3 사이의 숫자를 입력하세요." ;;
    esac
  done
}

prompt_run_kind() {
  local choice
  info "[3/4] 어떤 방식으로 실행할까요?"
  printf '  1) 개발 (직접 플레이어와 점수 입력)\n'
  if [ "$APP" = yacht ]; then
    printf '  2) 데모 (샘플 이름·점수 자동 입력)\n'
  else
    info "$(app_label "$APP")에는 아직 데모 데이터가 없어 dev / release를 지원합니다."
  fi
  printf '  3) release (샘플 데이터 없이 출시 모드로 실행, 모바일은 실기기 필요)\n'
  while true; do
    printf '실행 방식 선택: '
    read_choice choice
    case "$choice" in
      1) RUN_KIND=dev; return ;;
      2)
        if [ "$APP" = yacht ]; then
          RUN_KIND=demo
          return
        fi
        warn "이 게임은 1) 개발 또는 3) release를 선택하세요."
        ;;
      3) RUN_KIND=release; return ;;
      *) warn "목록에 있는 숫자를 입력하세요." ;;
    esac
  done
}

prompt_ads() {
  local choice
  info "[4/4] 광고를 표시할까요?"
  printf '  1) 광고 ON\n'
  printf '  2) 광고 OFF\n'
  while true; do
    printf '광고 선택 [1-2]: '
    read_choice choice
    case "$choice" in
      1) SHOW_ADMOB=true; return ;;
      2) SHOW_ADMOB=false; return ;;
      *) warn "1 또는 2를 입력하세요." ;;
    esac
  done
}

APP="${APP:-}"
# APP 환경 변수를 우선하되, 앱 인자가 있으면 소비해 플랫폼으로 오해하지 않는다.
if [ -n "${1:-}" ] && app_exists "$1"; then
  APP="${APP:-$1}"
  shift
fi
if [ -n "$APP" ]; then
  app_exists "$APP" || { err "알 수 없는 앱: $APP (가능: $(list_apps | tr '\n' ' '))"; exit 1; }
elif [ -t 0 ]; then
  prompt_app
else
  err "앱을 지정하세요. 예: ./run.sh yacht ios dev"
  exit 1
fi

[ "$#" -le 2 ] || { err "인자가 너무 많습니다."; usage; exit 1; }
TARGET="${1:-}"
if [ -z "$TARGET" ]; then
  if [ -t 0 ]; then prompt_target; else TARGET=auto; fi
fi

RUN_KIND="${2:-}"
if [ -z "$RUN_KIND" ] && [ -n "$DEMO_DATA" ]; then
  case "$DEMO_DATA" in
    true|TRUE|True|yes|YES|Yes|y|Y|1) RUN_KIND=demo ;;
    false|FALSE|False|no|NO|No|n|N|0) RUN_KIND=dev ;;
    *) err "DEMO_DATA는 true 또는 false여야 합니다: $DEMO_DATA"; exit 1 ;;
  esac
fi
if [ -z "$RUN_KIND" ]; then
  if [ -t 0 ]; then prompt_run_kind; else RUN_KIND=dev; fi
fi
case "$RUN_KIND" in
  dev) DEMO_DATA=false; run_kind_label="개발" ;;
  demo)
    [ "$APP" = yacht ] || { err "데모 데이터는 현재 요트다이스만 지원합니다."; exit 1; }
    DEMO_DATA=true
    run_kind_label="데모"
    ;;
  release)
    MODE=release
    DEMO_DATA=false
    run_kind_label="release"
    ;;
  *) err "실행 방식은 dev, demo 또는 release를 지정하세요: $RUN_KIND"; exit 1 ;;
esac

if [ -z "$SHOW_ADMOB" ]; then
  if [ -t 0 ]; then prompt_ads; else SHOW_ADMOB=false; fi
fi

APP_DIR="$APPS_DIR/$APP"
[ -d "$APP_DIR" ] || { err "앱 경로를 찾을 수 없습니다: $APP_DIR"; exit 1; }
info "실행 설정: $(app_label "$APP") / $TARGET / $run_kind_label (mode=$MODE, 광고=$SHOW_ADMOB)"
cd "$APP_DIR" || exit 1

mode_flag() {
  case "$MODE" in
    debug|profile|release) printf -- "--%s" "$MODE" ;;
    *) err "알 수 없는 MODE: $MODE (debug | profile | release)"; exit 1 ;;
  esac
}

DEVICE_LIST=""
load_devices() {
  command -v python3 >/dev/null 2>&1 || { err "기기 검색에 필요한 python3를 찾을 수 없습니다."; exit 1; }
  info "연결된 기기를 찾고 있습니다..."
  DEVICE_LIST="$(flutter devices --machine)" || { err "기기 목록을 가져오지 못했습니다."; exit 1; }
  if ! printf '%s\n' "$DEVICE_LIST" | python3 -c 'import json, sys; assert isinstance(json.load(sys.stdin), list)' 2>/dev/null; then
    err "Flutter 기기 목록을 읽지 못했습니다. flutter devices로 확인하세요."
    exit 1
  fi
}

pick_device() {
  printf '%s\n' "$DEVICE_LIST" | python3 -c '
import json
import sys

platform = sys.argv[1]
devices = json.load(sys.stdin)
# 시뮬레이터보다 실제 연결된 단말을 우선한다.
for device in sorted(devices, key=lambda d: bool(d.get("emulator"))):
    target = str(device.get("targetPlatform", ""))
    if target.startswith(platform) and device.get("isSupported", True):
        print(device["id"])
        break
' "$1"
}

is_emulator() {
  printf '%s\n' "$DEVICE_LIST" | python3 -c '
import json
import sys

for device in json.load(sys.stdin):
    if device.get("id") == sys.argv[1]:
        sys.exit(0 if device.get("emulator") else 1)
sys.exit(1)
' "$1"
}

# 로컬 실행에는 출시 버전을 붙이지 않는다.
# flutter run 은 --build-name / --build-number 를 받지 않는다 (flutter build 전용).
run_device() {
  local device_id="$1" label="$2"
  local -a run_args

  # 시뮬레이터/에뮬레이터는 AOT 컴파일이 안 되어 release·profile 실행이 불가능하다.
  if [ "$MODE" != "debug" ] && [ -n "$DEVICE_LIST" ] && is_emulator "$device_id"; then
    err "$label 대상이 시뮬레이터/에뮬레이터라 $MODE 모드로 실행할 수 없습니다."
    err "MODE=debug ./run.sh $APP $TARGET dev 로 실행하거나 실기기를 연결하세요."
    return 1
  fi

  run_args=("$(mode_flag)" "--dart-define=SHOW_ADMOB=$SHOW_ADMOB" "--dart-define=DEMO_DATA=$DEMO_DATA" -d "$device_id")
  info "$label 실행: mode=$MODE, SHOW_ADMOB=$SHOW_ADMOB, DEMO_DATA=$DEMO_DATA, device=$device_id"
  flutter run "${run_args[@]}"
}

case "$TARGET" in
  auto)
    info "연결된 첫 기기에서 실행: mode=$MODE, SHOW_ADMOB=$SHOW_ADMOB, DEMO_DATA=$DEMO_DATA"
    flutter run "$(mode_flag)" "--dart-define=SHOW_ADMOB=$SHOW_ADMOB" "--dart-define=DEMO_DATA=$DEMO_DATA"
    ;;
  ios|android)
    [ -d "$APP_DIR/$TARGET" ] || {
      err "$(app_label "$APP")에는 $TARGET 폴더가 없습니다."
      exit 1
    }
    load_devices
    device="$(pick_device "$TARGET")"
    [ -n "$device" ] || { err "$TARGET 기기를 찾을 수 없습니다. flutter devices로 확인하세요."; exit 1; }
    run_device "$device" "$TARGET"
    ;;
  web|chrome)
    [ -d "$APP_DIR/web" ] || { err "$(app_label "$APP")에는 web 폴더가 없습니다."; exit 1; }
    run_device chrome "Web (Chrome)"
    ;;
  all)
    load_devices
    ios_device=""
    android_device=""
    [ -d "$APP_DIR/ios" ] && ios_device="$(pick_device ios)"
    [ -d "$APP_DIR/android" ] && android_device="$(pick_device android)"
    [ -n "${ios_device}${android_device}" ] || { err "실행할 iOS/Android 기기가 없습니다"; exit 1; }

    log_dir="$ROOT_DIR/build/run-logs/$APP"
    mkdir -p "$log_dir"
    pids=()
    if [ -n "$ios_device" ]; then
      info "iOS 백그라운드 실행 -> build/run-logs/$APP/ios.log"
      (run_device "$ios_device" "ios") >"$log_dir/ios.log" 2>&1 &
      pids+=("$!")
    else
      warn "iOS 기기 없음"
    fi

    if [ -n "$android_device" ]; then
      info "Android 백그라운드 실행 -> build/run-logs/$APP/android.log"
      (run_device "$android_device" "android") >"$log_dir/android.log" 2>&1 &
      pids+=("$!")
    else
      warn "Android 기기 없음"
    fi

    info "로그 확인: tail -f build/run-logs/$APP/*.log"
    all_status=0
    for pid in "${pids[@]}"; do
      if ! wait "$pid"; then
        all_status=1
        warn "백그라운드 실행 프로세스 실패: pid=$pid"
      fi
    done
    exit "$all_status"
    ;;
  *)
    load_devices
    run_device "$TARGET" "지정 기기"
    ;;
esac
