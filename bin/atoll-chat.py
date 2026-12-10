#!/usr/bin/env python3
"""
Fast SSE streaming backend for Atoll Notch AI Chat.
Reads a JSON payload from stdin:
{
  "model": "groq:openai/gpt-oss-120b" | "gemini:gemini-2.5-flash",
  "messages": [{"role": "user"|"assistant", "content": "..."}]
}
Streams newline-delimited JSON events to stdout:
  {"type": "delta", "text": "..."}
  {"type": "done"}
  {"type": "error", "message": "..."}
"""

import json
import os
import sys
import urllib.error
import urllib.request

CONFIG_DIR = os.path.expanduser("~/.config/atoll")
KEYS_FILE = os.path.join(CONFIG_DIR, "ai_keys.json")

DEFAULT_KEYS = {
    "groq": os.environ.get("GROQ_API_KEY", ""),
    "gemini": os.environ.get("GEMINI_API_KEY", ""),
}

SYSTEM_PROMPT = (
    "You are a fast, concise, and helpful assistant embedded in the user's Linux desktop notch. "
    "Give direct, accurate answers without filler, fluff, or excessive emojis. "
    "Format code or shell commands cleanly."
)


def load_keys():
    os.makedirs(CONFIG_DIR, exist_ok=True)
    if not os.path.exists(KEYS_FILE):
        try:
            with open(KEYS_FILE, "w", encoding="utf-8") as f:
                json.dump(DEFAULT_KEYS, f, indent=2)
            os.chmod(KEYS_FILE, 0o600)
        except Exception:
            pass
        return dict(DEFAULT_KEYS)
    try:
        with open(KEYS_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
        merged = dict(DEFAULT_KEYS)
        merged.update({k: v for k, v in data.items() if v})
        return merged
    except Exception:
        return dict(DEFAULT_KEYS)


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def stream_groq(model_name, messages, api_key):
    url = "https://api.groq.com/openai/v1/chat/completions"
    payload = {
        "model": model_name,
        "messages": [{"role": "system", "content": SYSTEM_PROMPT}] + messages,
        "stream": True,
        "temperature": 0.5,
        "max_tokens": 2048,
    }
    # Lower reasoning overhead for snappy responses on gpt-oss models
    if "gpt-oss" in model_name:
        payload["reasoning_effort"] = "low"

    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
            "Accept": "text/event-stream",
            "User-Agent": "Atoll-Linux/1.0",
        },
        method="POST",
    )

    in_think = False
    with urllib.request.urlopen(req, timeout=45) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line or not line.startswith("data:"):
                continue
            data_str = line[5:].strip()
            if data_str == "[DONE]":
                break
            try:
                chunk = json.loads(data_str)
            except json.JSONDecodeError:
                continue
            choices = chunk.get("choices") or []
            if not choices:
                continue
            delta = choices[0].get("delta") or {}
            content = delta.get("content")
            if not content:
                continue

            # Strip <think>...</think> blocks if emitted inline (e.g. Qwen)
            if "<think>" in content:
                in_think = True
                before, _, after = content.partition("<think>")
                if before:
                    emit({"type": "delta", "text": before})
                if "</think>" in after:
                    _, _, rest = after.partition("</think>")
                    in_think = False
                    if rest:
                        emit({"type": "delta", "text": rest.lstrip("\n")})
                continue
            if in_think:
                if "</think>" in content:
                    _, _, rest = content.partition("</think>")
                    in_think = False
                    if rest:
                        emit({"type": "delta", "text": rest.lstrip("\n")})
                continue

            emit({"type": "delta", "text": content})

    emit({"type": "done"})


def stream_gemini(model_name, messages, api_key):
    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{model_name}:streamGenerateContent?alt=sse&key={api_key}"
    )
    contents = []
    for m in messages:
        role = "model" if m.get("role") == "assistant" else "user"
        contents.append({"role": role, "parts": [{"text": m.get("content", "")}]})

    payload = {
        "system_instruction": {"parts": [{"text": SYSTEM_PROMPT}]},
        "contents": contents,
        "generationConfig": {"temperature": 0.5, "maxOutputTokens": 2048},
    }

    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "User-Agent": "Atoll-Linux/1.0",
        },
        method="POST",
    )

    with urllib.request.urlopen(req, timeout=45) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line or not line.startswith("data:"):
                continue
            data_str = line[5:].strip()
            try:
                chunk = json.loads(data_str)
            except json.JSONDecodeError:
                continue
            candidates = chunk.get("candidates") or []
            if not candidates:
                continue
            parts = (candidates[0].get("content") or {}).get("parts") or []
            for p in parts:
                txt = p.get("text")
                if txt:
                    emit({"type": "delta", "text": txt})

    emit({"type": "done"})


def main():
    raw = ""
    if len(sys.argv) >= 3 and sys.argv[1] == "--payload":
        raw = sys.argv[2]
    else:
        raw = sys.stdin.read()
    try:
        req = json.loads(raw)
    except Exception as e:
        emit({"type": "error", "message": f"Invalid input: {e}"})
        return

    model_spec = req.get("model", "groq:openai/gpt-oss-120b")
    messages = req.get("messages", [])
    if not messages:
        emit({"type": "error", "message": "Empty prompt."})
        return

    keys = load_keys()
    provider, _, model_name = model_spec.partition(":")
    if not model_name:
        provider = "groq"
        model_name = model_spec

    try:
        if provider == "gemini":
            key = keys.get("gemini", "")
            if not key:
                emit({"type": "error", "message": "Gemini API key missing."})
                return
            stream_gemini(model_name, messages, key)
        else:
            key = keys.get("groq", "")
            if not key:
                emit({"type": "error", "message": "Groq API key missing."})
                return
            stream_groq(model_name, messages, key)
    except urllib.error.HTTPError as e:
        err_body = ""
        try:
            err_body = e.read().decode("utf-8", errors="replace")
            err_json = json.loads(err_body)
            msg = err_json.get("error", {}).get("message") or str(e)
        except Exception:
            msg = err_body or str(e)
        emit({"type": "error", "message": f"HTTP {e.code}: {msg}"})
    except Exception as e:
        emit({"type": "error", "message": str(e)})


if __name__ == "__main__":
    main()
