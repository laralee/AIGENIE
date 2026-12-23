# tests/testthat/test-validation.R
# ============================================================
# Unit tests for input validation (no API keys required)
# ============================================================

test_that("item.attributes must be a named list of character vectors", {

  # Should fail: unnamed list
  expect_error(
    AIGENIE:::items.attributes_validate(list(c("a", "b"))),
    regexp = "named"
  )

  # Should fail: single-element sublists
  expect_error(
    AIGENIE:::items.attributes_validate(list(trait = "only_one")),
    regexp = "two"
  )

})

test_that("embedding.model_validate recognises known providers", {

  expect_equal(
    AIGENIE:::embedding.model_validate("text-embedding-3-small"),
    "openai"
  )

  expect_equal(
    AIGENIE:::embedding.model_validate("jina-embeddings-v3"),
    "jina"
  )

  expect_equal(
    AIGENIE:::embedding.model_validate("BAAI/bge-small-en-v1.5"),
    "huggingface"
  )

})

test_that("detect_llm_provider resolves aliases correctly", {

  # Sonnet alias → full Anthropic model string
  result <- AIGENIE:::detect_llm_provider(
    "sonnet", anthropic.API = "fake-key-for-test"
  )
  expect_equal(result$provider, "anthropic")
  expect_match(result$model, "claude-sonnet")

  # gpt4o alias → gpt-4o
  result <- AIGENIE:::detect_llm_provider(
    "gpt4o", openai.API = "fake-key-for-test"
  )
  expect_equal(result$provider, "openai")
  expect_equal(result$model, "gpt-4o")

  # llama3 alias → groq
  result <- AIGENIE:::detect_llm_provider(
    "llama3", groq.API = "fake-key-for-test"
  )
  expect_equal(result$provider, "groq")

})

test_that("detect_llm_provider errors without the required API key", {

  expect_error(
    AIGENIE:::detect_llm_provider("gpt-4o"),
    regexp = "API key"
  )

  expect_error(
    AIGENIE:::detect_llm_provider("sonnet"),
    regexp = "API key"
  )

})

test_that("detect_llm_provider preserves OpenAI model names and dated snapshots", {

  models <- c(
    "gpt-4o-2024-08-06",
    "gpt-4o-mini",
    "gpt-4o-mini-2024-07-18",
    "gpt-4.1",
    "gpt-4.1-mini",
    "gpt-4-turbo-2024-04-09",
    "gpt-5",
    "gpt-5.4-mini-2026-03-17",
    "o3-mini"
  )

  for (m in models) {
    res <- AIGENIE:::detect_llm_provider(m, openai.API = "fake-key-for-test")
    expect_equal(res$provider, "openai", info = m)
    expect_equal(res$model, m, info = m)
  }

  # Explicit OpenAI/ prefix is stripped without altering the model name
  prefixed <- AIGENIE:::detect_llm_provider(
    "OpenAI/gpt-4o-2024-08-06",
    openai.API = "fake-key-for-test"
  )
  expect_equal(prefixed$provider, "openai")
  expect_equal(prefixed$model, "gpt-4o-2024-08-06")

  # Exact official model names normalize casing
  cased <- AIGENIE:::detect_llm_provider("GPT-4o", openai.API = "fake-key-for-test")
  expect_equal(cased$provider, "openai")
  expect_equal(cased$model, "gpt-4o")

})

test_that("detect_llm_provider routes future GPT and o-series models to OpenAI", {

  for (m in c("gpt-5.4-mini-2026-03-17", "gpt-6-sol", "gpt-6", "o3-mini", "o4-mini")) {
    only_openai <- AIGENIE:::detect_llm_provider(m, openai.API = "fake-key-for-test")
    both_keys <- AIGENIE:::detect_llm_provider(
      m,
      openai.API = "fake-key-for-test",
      groq.API = "fake-groq-key"
    )
    expect_equal(only_openai$provider, "openai", info = m)
    expect_equal(both_keys$provider, "openai", info = m)
    expect_equal(both_keys$model, m, info = m)
  }

  # Should error for missing openai.API rather than falling back to Groq
  expect_error(
    AIGENIE:::detect_llm_provider("gpt-6-sol", groq.API = "fake-groq-key"),
    regexp = "openai\\.API"
  )

  # Groq-hosted OpenAI open-weight models must still route to Groq
  for (m in c("openai/gpt-oss-120b", "Groq/openai/gpt-oss-120b")) {
    res <- AIGENIE:::detect_llm_provider(
      m,
      openai.API = "fake-key-for-test",
      groq.API = "fake-groq-key"
    )
    expect_equal(res$provider, "groq", info = m)
    expect_equal(res$model, "openai/gpt-oss-120b", info = m)
  }

})

test_that("create_system.role returns a non-empty string", {

  sr <- AIGENIE:::create_system.role(
    domain = "psychology", scale.title = "Test",
    audience = NULL, response.options = NULL, system.role = NULL
  )
  expect_type(sr, "character")
  expect_true(nchar(sr) > 0)

})

test_that("create_main.prompts returns a named list matching item.attributes", {

  attrs <- list(trait_a = c("x", "y"), trait_b = c("a", "b"))
  prompts <- AIGENIE:::create_main.prompts(
    item.attributes = attrs,
    item.type.definitions = NULL,
    domain = "test", scale.title = "Test",
    prompt.notes = list(trait_a = "", trait_b = ""),
    audience = NULL, item.examples = NULL
  )

  expect_type(prompts, "list")
  expect_named(prompts, names(attrs))
  expect_true(all(nchar(unlist(prompts)) > 0))

})

