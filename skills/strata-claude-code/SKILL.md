---
name: strata-claude-code
description: 로컬 Strata 서버(127.0.0.1:8080 등)에 Claude Code를 연결하고, PowerShell에서 `claude --strata` 플래그 하나로 로컬 모델 모드를 켜게 셋업한다. 평소 `claude`(구독/API)는 그대로 둔다. "스트라타로 클로드코드 연결", "claude --strata 만들어줘", "로컬 모델로 claude code 돌리기", "strata connect claude-code 적용", "Strata 플래그 셋업", "set up Claude Code with Strata", "run Claude Code on a local Strata model" 요청에 사용. Windows PowerShell 전용.
---

# Strata → Claude Code (`claude --strata`)

로컬에서 돌고 있는 Strata 서버에 Claude Code를 붙이고, PowerShell 프로필에 `--strata` 플래그를 추가한다.

- `claude --strata ...`: Strata 서버로 실행 (환경변수는 그 실행 동안에만 설정되고 끝나면 되돌린다)
- `claude ...`: 지금까지와 똑같이 실행 (프로필에 이미 `claude` 함수가 있으면 그 함수로 넘긴다)

`~/.claude/settings.json`은 건드리지 않는다. 거기에 넣으면 모든 `claude` 실행이 로컬 모델로 바뀐다.

## 순서

1. **확인**: Strata가 설치돼 있고 모델이 서빙 중인지 본다.
   ```powershell
   Get-Command strata, claude
   strata launch --status        # "ready at http://127.0.0.1:8080" 이 보여야 함
   ```
   서빙 중이 아니면 사용자에게 `strata launch`로 먼저 모델을 띄우라고 안내하고 멈춘다(모델·컨텍스트 선택은 사용자 몫).

2. **설치**: 이 스킬의 `scripts/install.ps1`을 실행한다. 값은 `strata connect claude-code` 출력에서 읽어 오므로 손으로 넣지 않는다.
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>\scripts\install.ps1" -Check
   ```
   - `-Check`: 설치 후 `claude --strata -p "Reply with exactly: STRATA OK"`로 한 번 시험한다.
   - `-ServerDefaults`: Strata의 `%APPDATA%\Strata\run-defaults.json`에 `"anthropic_thinking": "on_request"`를 넣는다(Claude Code의 짧은 보조 요청·자동 요약이 출력 여유를 생각(thinking)에 쓰지 않게 함). **다음 `strata launch`부터 적용**되므로, 적용하려면 `strata launch --stop` 후 같은 설정으로 다시 띄워야 한다. 서버 재시작은 진행 중인 답변을 끊으므로 사용자에게 먼저 묻는다.
   - `-Flag --local` 처럼 플래그 이름을 바꿀 수 있다.
   - `-ProfilePath`로 다른 프로필 파일에 쓸 수 있다(기본 `$PROFILE`).
   - 프로필은 바꾸기 전에 `.bak-<시각>`으로 백업된다. 다시 실행하면 표시된 블록만 교체된다.

3. **안내**: 새 PowerShell 창을 열거나 `. $PROFILE` 후 `claude --strata`.

## 모델을 바꿨을 때

Strata에서 다른 모델이나 컨텍스트로 띄웠다면 `install.ps1`을 다시 실행한다. 모델 이름·`CLAUDE_CODE_MAX_CONTEXT_TOKENS` 등이 새 값으로 바뀐다.

## 제거

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>\scripts\install.ps1" -Uninstall
```

## 알아둘 것

- `ANTHROPIC_BASE_URL`에는 `/v1`을 붙이지 않는다(Claude Code가 `/v1/messages`를 붙인다). 스크립트가 붙어 있으면 떼어 낸다.
- 실행 시 stderr에 나오는 `[claude-code:unrecognized_model]`은 무해하다.
- 컨텍스트가 32K 정도로 작으면 Strata가 `CLAUDE_CODE_SIMPLE=1`(도구 3개)을 함께 출력한다. 전체 도구 세트는 프롬프트만 15K 토큰 이상이라 작은 창에 맞지 않는다.
- `ANTHROPIC_API_KEY`가 설정돼 있으면 로컬 토큰보다 우선하므로, `--strata` 실행 동안에는 비우고 끝나면 되돌린다.
- Strata 안내의 `--conversation-cache-min-tokens 2048`은 엔진의 대화 캐시(`--conversation-cache-mib`)가 켜져 있을 때만 의미가 있다. 꺼져 있으면 건너뛴다. 확인: 엔진 프로세스 명령줄에 `--conversation-cache-mib`가 있는지.
- cmd, Git Bash, macOS/Linux 셸에는 설치하지 않는다(이 스킬은 PowerShell 전용).
