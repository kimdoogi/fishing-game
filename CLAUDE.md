# CLAUDE.md

이 저장소의 작업 안내는 [AGENTS.md](AGENTS.md)에 있다. 먼저 그 파일과 [docs/wiki/README.md](docs/wiki/README.md)를 읽는다.

Claude Code 전용 메모:
- 이미지 생성은 codex CLI(`codex exec`)로 한다. ElevenLabs creative 이미지 도구는 쓰지 않는다.
- 3D 모델은 Tripo MCP 도구로 만들고, 내보낸 GLB는 `assets/ref/tools/unmeshopt.py`로 디코드한다.
- 오래 걸리는 에셋 생성은 서브에이전트에 맡기고, 같은 idempotency key 규칙(`fishing-<id>-v1`)을 지키게 한다.
- 작업을 마치면 `docs/wiki/status.md`, `docs/wiki/history.md`를 고친다.
