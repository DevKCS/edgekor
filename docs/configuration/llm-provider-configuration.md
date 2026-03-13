# LLM Provider 설정 가이드

EdgeQuake에서 LLM Provider를 설정하는 방법은 **우선순위**에 따라 다음 세 단계로 적용됩니다.

---

## 1. 서버 기본값 (Server defaults)

서버 기동 시 한 번 정해지며, 워크스페이스/요청에서 지정하지 않으면 이 값이 사용됩니다.

### 1-1. 환경 변수 (권장)

`.env` 또는 셸에서 설정합니다. **models.toml 기본값보다 우선**합니다.

| 변수 | 설명 | 예시 |
|------|------|------|
| `EDGEQUAKE_DEFAULT_LLM_PROVIDER` | 기본 LLM 프로바이더 | `openai`, `ollama`, `lmstudio`, `mock` |
| `EDGEQUAKE_DEFAULT_LLM_MODEL` | 기본 LLM 모델 | `gpt-4o-mini`, `gemma3:12b` |
| `EDGEQUAKE_DEFAULT_EMBEDDING_PROVIDER` | 기본 임베딩 프로바이더 | `openai`, `ollama` |
| `EDGEQUAKE_DEFAULT_EMBEDDING_MODEL` | 기본 임베딩 모델 | `text-embedding-3-small`, `embeddinggemma` |
| `EDGEQUAKE_DEFAULT_EMBEDDING_DIMENSION` | 임베딩 차원 | `1536`, `768` |

**OpenAI 사용 예:**

```bash
export EDGEQUAKE_DEFAULT_LLM_PROVIDER=openai
export EDGEQUAKE_DEFAULT_LLM_MODEL=gpt-4o-mini
export EDGEQUAKE_DEFAULT_EMBEDDING_PROVIDER=openai
export EDGEQUAKE_DEFAULT_EMBEDDING_MODEL=text-embedding-3-small
export EDGEQUAKE_DEFAULT_EMBEDDING_DIMENSION=1536
export OPENAI_API_KEY=sk-...
```

**Ollama 사용 예 (로컬):**

```bash
export EDGEQUAKE_DEFAULT_LLM_PROVIDER=ollama
export EDGEQUAKE_DEFAULT_LLM_MODEL=gemma3:12b
export OLLAMA_HOST=http://localhost:11434
```

### 1-2. models.toml 기본값

환경 변수가 없으면 `edgequake/models.toml`의 `[defaults]` 섹션이 사용됩니다.

```toml
[defaults]
llm_provider = "openai"
llm_model = "gpt-4o-mini"
embedding_provider = "openai"
embedding_model = "text-embedding-3-small"
```

설정 파일 경로 우선순위:

1. `EDGEQUAKE_MODELS_CONFIG` 환경 변수에 지정한 경로
2. 현재 작업 디렉터리 `./models.toml`
3. `~/.edgequake/models.toml`
4. 바이너리에 포함된 기본값

### 1-3. 서버에서 실제로 쓰는 값

- **AppState 생성 시**: `ProviderFactory::from_env()`로 위 1-1/1-2를 반영해 LLM/임베딩 프로바이더를 생성합니다.
- **헬스 체크**: `GET /health` 응답의 `llm_provider_name`으로 현재 서버 기본 LLM 프로바이더를 확인할 수 있습니다.

---

## 2. 워크스페이스별 설정 (Workspace overrides)

테넌트/워크스페이스 단위로 LLM·임베딩을 다르게 쓰고 싶을 때 사용합니다.

- **워크스페이스 생성/수정 시** `llm_provider`, `llm_model`, `embedding_provider`, `embedding_model` 등을 지정합니다.
- **쿼리/채팅 실행 시** `X-Workspace-ID`로 워크스페이스를 지정하면, 해당 워크스페이스에 설정된 LLM이 사용됩니다.
- 워크스페이스에 값이 비어 있으면, 서버 기본값(1번)으로 폴백됩니다.

**워크스페이스 기본값의 출처:**

- 새 워크스페이스: `Workspace::default_llm_config()` → `EDGEQUAKE_DEFAULT_LLM_PROVIDER`, `EDGEQUAKE_DEFAULT_LLM_MODEL` (없으면 코드 상 기본값 `openai` / `gpt-4o-mini`).
- 테넌트/워크스페이스 API에서 `default_llm_provider`, `default_llm_model` 등을 넘겨서 덮어쓸 수 있습니다.

관련 타입: `edgequake_core::Workspace` (`llm_provider`, `llm_model`), `edgequake_core::types::DEFAULT_LLM_PROVIDER` / `DEFAULT_LLM_MODEL`.

---

## 3. 요청 단위 오버라이드 (Request overrides)

개별 API 요청 body에 LLM 프로바이더/모델을 넣으면, 해당 요청에 한해 서버/워크스페이스 기본값을 무시합니다.

### 3-1. Query API

`POST /api/v1/query` 또는 `POST /api/v1/query/sources` 요청 body:

```json
{
  "query": "질문 내용",
  "llm_provider": "openai",
  "llm_model": "gpt-4o-mini"
}
```

- `llm_provider`, `llm_model`이 있으면 `ProviderFactory::create_llm_provider(provider, model)`로 해당 요청 전용 LLM이 생성되어 사용됩니다.
- 없으면 워크스페이스 → 서버 기본값 순으로 적용됩니다.

### 3-2. Chat Completions API

`POST /api/v1/chat/completions` 요청 body에서도 동일하게 `llm_provider`, `llm_model`(또는 채팅용 필드)를 줄 수 있으며, `WorkspaceProviderResolver::resolve_llm_provider_with_workspace`로 해석됩니다.

- 요청에 provider/model 지정 → 해당 LLM 사용
- 없으면 워크스페이스 설정 → 서버 기본값 순서로 결정됩니다.

---

## 적용 우선순위 요약

| 우선순위 | 적용 범위 | 설정 방법 |
|----------|-----------|-----------|
| 1 (최우선) | 해당 요청만 | Query/Chat 요청 body의 `llm_provider`, `llm_model` |
| 2 | 해당 워크스페이스 | 워크스페이스의 `llm_provider`, `llm_model` (API로 설정) |
| 3 | 서버 전체 | `EDGEQUAKE_DEFAULT_LLM_PROVIDER`, `EDGEQUAKE_DEFAULT_LLM_MODEL` |
| 4 | 서버 전체 (폴백) | `models.toml` [defaults] 또는 코드 기본값 (`openai`, `gpt-4o-mini`) |

---

## 프로바이더별 필요 설정

| 프로바이더 | 필요 환경 변수 / 설정 | 비고 |
|------------|------------------------|------|
| **OpenAI** | `OPENAI_API_KEY` | 서버 기본 또는 요청에서 `llm_provider: "openai"` 사용 시 |
| **Ollama** | `OLLAMA_HOST` (선택, 기본 `http://localhost:11434`) | 로컬/원격 Ollama 주소 |
| **LM Studio** | `LMSTUDIO_HOST` (선택, 기본 `http://localhost:1234`) | OpenAI 호환 API |
| **Mock** | 없음 | 테스트/CI용 |

---

## 참고 코드 위치

- 서버 기본 LLM 생성: `edgequake-api/src/state/postgres.rs` → `ProviderFactory::from_env()`
- 워크스페이스 기본값: `edgequake-core/src/types/multitenancy/workspace.rs` → `default_llm_config()`, `DEFAULT_LLM_PROVIDER` / `DEFAULT_LLM_MODEL`
- 쿼리 시 요청 오버라이드: `edgequake-api/src/handlers/query/query_execute.rs` → `request.llm_provider`, `request.llm_model` → `ProviderFactory::create_llm_provider()`
- 채팅 시 해석: `edgequake-api/src/providers/resolver.rs` → `resolve_llm_provider`, `resolve_llm_provider_with_workspace`
- 모델/기본값 로드: `edgequake-api/src/handlers/models.rs` → `config.defaults.llm_provider` / `llm_model` (ModelsConfig는 `models.toml` 또는 builtin)
