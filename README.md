# claude-code-strata

로컬 Strata 서버에 Claude Code를 연결해서, PowerShell에서 **`claude --strata`** 한 줄로 로컬 모델 모드를 켜게 해 주는 스크립트와 Claude Code 스킬입니다.

```powershell
claude --strata                 # 로컬 Strata 모델로 Claude Code
claude --strata -p "작업 내용"   # 한 번만 실행
claude                          # 평소처럼 (구독/API) — 바뀌지 않음
```

- 주소·키·모델·컨텍스트 값은 **각자의 `strata connect claude-code` 출력에서 읽어 옵니다.** 손으로 넣을 값이 없습니다.
- 환경변수는 `claude --strata`가 도는 동안에만 설정되고 끝나면 원래대로 돌아갑니다. 같은 창에서 일반 `claude`도 그대로 쓸 수 있습니다.
- `~/.claude/settings.json`은 건드리지 않습니다.
- 프로필에 이미 `claude` 함수(예: 다른 모드 전환)가 있으면 그대로 두고, `--strata`가 아닌 호출은 그 함수로 넘깁니다.

> Windows PowerShell(5.1 / 7) 전용입니다.

## 준비

1. Strata를 설치하고 모델을 띄웁니다: `strata launch`
2. `strata launch --status`에 `ready at http://127.0.0.1:8080` 같은 줄이 보이면 됩니다.
3. Claude Code 설치: `npm i -g @anthropic-ai/claude-code`

## 설치 (스크립트만)

```powershell
git clone https://github.com/jkf87/claude-code-strata
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-code-strata\skills\strata-claude-code\scripts\install.ps1 -Check
```

새 PowerShell 창을 열고 `claude --strata`.

| 옵션 | 뜻 |
| --- | --- |
| `-Check` | 설치 후 테스트 프롬프트 1개를 보내 연결 확인 |
| `-ServerDefaults` | Strata `run-defaults.json`에 `"anthropic_thinking": "on_request"` 추가 (다음 `strata launch`부터 적용) |
| `-Flag --local` | 플래그 이름 바꾸기 (기본 `--strata`) |
| `-ProfilePath <파일>` | 다른 프로필에 설치 (기본 `$PROFILE`) |
| `-Uninstall` | 프로필에서 블록 제거 |

프로필은 바꾸기 전에 `.bak-<시각>`으로 백업됩니다. 다시 실행하면 표시된 블록(`# >>> strata-claude-code >>>`)만 교체되므로, Strata 모델을 바꾼 뒤 다시 실행하면 됩니다.

## 설치 (Claude Code 스킬로)

```powershell
git clone https://github.com/jkf87/claude-code-strata
Copy-Item -Recurse .\claude-code-strata\skills\strata-claude-code "$HOME\.claude\skills\"
```

그다음 Claude Code에서 "스트라타로 클로드코드 연결해줘"라고 하면 스킬이 서버 상태를 확인하고 설치·시험까지 합니다.

## 무엇이 설정되나

`strata connect claude-code`가 출력하는 값 그대로입니다. 예 (32K 컨텍스트 모델):

```
ANTHROPIC_BASE_URL=http://127.0.0.1:8080        # /v1 없이
ANTHROPIC_AUTH_TOKEN=strata-local
ANTHROPIC_MODEL / SMALL_FAST / DEFAULT_{SONNET,OPUS,HAIKU}_MODEL=<서빙 중인 모델>
CLAUDE_CODE_MAX_CONTEXT_TOKENS=32768
CLAUDE_CODE_MAX_OUTPUT_TOKENS=4096
CLAUDE_CODE_SIMPLE=1                            # 작은 창에서 도구 3개만
CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1, DISABLE_AUTOUPDATER=1, DISABLE_TELEMETRY=1
```

`--strata` 실행 동안에는 `ANTHROPIC_API_KEY`를 비웁니다(있으면 로컬 토큰보다 우선하기 때문).

## 참고

- 실행할 때 나오는 `[claude-code:unrecognized_model]`은 무시해도 됩니다.
- `--conversation-cache-min-tokens 2048`은 엔진의 대화 캐시가 켜져 있을 때만 의미가 있습니다.

## License

MIT
