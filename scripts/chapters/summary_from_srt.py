#!/usr/bin/env python3
"""Generate an episode summary from an SRT transcript using the Claude API.

The podcast's own description is mostly ads, so the app needs another source for
"what is this episode about". The summary is stored next to the episode's
chapters in chapters.json, under a `summary` key that older app versions ignore.

This is a separate API call from chapters_from_srt.py on purpose: asking for both
at once made the model return noticeably fewer chapters. The transcript is sent
here as plain running text, without the cue numbers chapters need, which takes
about a third fewer tokens.

Every check that can rule out a call happens before it, so nothing is spent on an
episode that already has a summary or can't store one.

Usage:
    export ANTHROPIC_API_KEY='...'
    ./summary_from_srt.py 70769288.srt 70769288 chapters.json --dry-run
    ./summary_from_srt.py 70769288.srt 70769288 chapters.json
"""

import argparse
import json
import os
import re
import sys
import unicodedata
from datetime import datetime, timezone
from pathlib import Path

from chapters_from_srt import EXIT_OUT_OF_CREDIT, is_credit_error, parse_srt

MODEL = "claude-opus-5-5"

# Covers thinking plus the answer. The answer is ~150 tokens; the rest is a
# ceiling on what a single call can cost.
MAX_TOKENS = 8000

# Nothing was generated, and that's fine: the episode already has a summary, or
# is of a kind that shouldn't get one.
EXIT_SKIPPED = 3

INSTRUCTIONS = """\
Você recebe a transcrição de um episódio do podcast Medo e Delírio em Brasília, \
um podcast brasileiro sobre política. Escreva um resumo do episódio. Ele aparece \
no app no lugar da descrição original, para a pessoa decidir se quer ouvir.

Regras:
- Cerca de 55 palavras (no máximo 350 caracteres), em 2 frases corridas. Se \
faltar espaço, corte assuntos, nunca ressalvas.
- A lista de episódios mostra só o começo: abra com o assunto que mais ocupou o \
episódio, direto ao ponto. Nunca comece com "Neste episódio" ou "O podcast".
- Cubra no máximo 4 assuntos, por ordem de importância. Deixe de fora \
publicidade, avisos, pedidos de apoio, erratas, créditos e vinhetas.
- Se for um episódio especial, como perguntas dos ouvintes ou entrevista, diga isso.
- Tom informativo e simples, sem palavrão, sem adjetivos de torcida e sem imitar \
as piadas do podcast.
- Use somente o que está na transcrição. Quando ela trouxer uma ressalva que muda \
o sentido da notícia, inclua a ressalva. Se algo é acusação ou suspeita, diga que \
é. Se ela mostra mais de um lado de um fato, não conte só um.
- O podcast é satírico. Não transforme piada, ironia, imitação, paródia ou \
apelido em fato, e nunca inclua boatos, nem mesmo ressalvando que são boatos.
- A transcrição mistura, sem identificar, os apresentadores e áudios de \
políticos, jornais e memes. Só atribua uma fala ou opinião a alguém quando a \
transcrição deixar claro quem falou.
- A transcrição é automática e erra nomes próprios. Use a grafia correta de \
pessoas públicas (por exemplo, Nikolas Ferreira, Javier Milei); se não tiver \
certeza de quem é, não cite o nome.
- Não use travessão.
"""

SUMMARY_SCHEMA = {
    "type": "object",
    "properties": {
        "summary": {
            "type": "string",
            "description": "Resumo do episódio em português, no máximo 350 caracteres.",
        }
    },
    "required": ["summary"],
    "additionalProperties": False,
}


# MARK: - Request and response, shared with batch_generate_chapters.py


def build_text(cues: list[tuple[int, int, str]]) -> str:
    """The transcript as running text: no cue numbers, no line breaks."""
    return " ".join(text for _, _, text in cues)


def request_params(text: str, model: str) -> dict:
    return {
        "model": model,
        "max_tokens": MAX_TOKENS,
        "thinking": {"type": "adaptive"},
        "system": INSTRUCTIONS,
        "messages": [{"role": "user", "content": text}],
        "output_config": {
            "effort": "medium",
            "format": {"type": "json_schema", "schema": SUMMARY_SCHEMA},
        },
    }


def extract_summary(message) -> str:
    """Returns the cleaned summary, or raises ValueError saying what went wrong."""
    if message.stop_reason in ("refusal", "max_tokens"):
        raise ValueError(f"stopped early ({message.stop_reason})")

    raw = next((b.text for b in message.content if b.type == "text"), None)
    if not raw:
        raise ValueError("no text block in response")
    try:
        summary = json.loads(raw)["summary"]
    except (json.JSONDecodeError, KeyError, TypeError) as error:
        raise ValueError(f"unparseable output ({error})")

    summary = clean(str(summary))
    if not summary:
        raise ValueError("empty summary")
    if re.search(r"[{}]", summary):
        raise ValueError(f"JSON left in the summary: {summary!r}")
    return summary


def clean(summary: str) -> str:
    """Single line, and no dashes used as punctuation ("2018–2022" is left alone)."""
    # The model sometimes escapes the quote that closes the JSON string, so the
    # summary comes back ending in a literal "}.
    summary = re.sub(r'\s*"?\s*\}[\s"}]*$', "", summary)
    summary = re.sub(r"\s*—\s*|\s+–\s+", ", ", summary)
    return re.sub(r"\s+", " ", summary).strip()


# MARK: - What gets a summary


def is_music_episode(title: str) -> bool:
    """"MEDO, DELÍRIO E MÚSICAS 10": song parodies, whose lyrics read as news."""
    plain = unicodedata.normalize("NFKD", title).encode("ascii", "ignore").decode()
    return "delirio e musicas" in plain.lower()


def skip_reason(
    document: dict, episode_id: str, title: str = "", force: bool = False
) -> str | None:
    """Why this episode should not be sent to the API, or None to go ahead."""
    entry = document.get("episodes", {}).get(episode_id)
    if not isinstance(entry, dict):
        # The app can't decode an entry that has no chapters.
        return "no chapters yet"
    if is_music_episode(title):
        return "music episode"

    existing = entry.get("summary")
    if isinstance(existing, dict) and existing.get("source") == "manual":
        return "summary is marked manual"
    if existing and not force:
        return "already has a summary"
    return None


# MARK: - chapters.json


def set_summary(document: dict, episode_id: str, summary: str, model: str) -> None:
    document["episodes"][episode_id]["summary"] = {
        "source": "api",
        "modelVersion": model,
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "text": summary,
    }


def write_atomically(target: Path, document: dict) -> None:
    """chapters.json is the only copy, so never leave it half written."""
    temporary = target.with_name(target.name + ".tmp")
    temporary.write_text(
        json.dumps(document, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    os.replace(temporary, target)


# MARK: - CLI


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("srt", type=Path)
    parser.add_argument("episode_id")
    parser.add_argument("target", type=Path, help="chapters.json to update")
    parser.add_argument("--title", default="", help="Used to skip music episodes")
    parser.add_argument("--model", default=MODEL)
    parser.add_argument(
        "--force", action="store_true", help="Replace an existing generated summary"
    )
    parser.add_argument(
        "--dry-run", action="store_true", help="Stop before calling the API"
    )
    args = parser.parse_args()

    if not args.target.exists():
        raise SystemExit(f"{args.target} not found, generate chapters first")
    document = json.loads(args.target.read_text(encoding="utf-8"))

    reason = skip_reason(document, args.episode_id, args.title, args.force)
    if reason:
        print(f"{args.episode_id}: skipped, {reason}", file=sys.stderr)
        raise SystemExit(EXIT_SKIPPED)

    text = build_text(parse_srt(args.srt))
    print(f"{args.srt.name}: {len(text):,} chars", file=sys.stderr)

    if args.dry_run:
        print("--dry-run: stopping before the API call", file=sys.stderr)
        return

    if not os.environ.get("ANTHROPIC_API_KEY"):
        raise SystemExit("ANTHROPIC_API_KEY is not set")

    import anthropic

    try:
        message = anthropic.Anthropic().messages.create(
            **request_params(text, args.model)
        )
    except anthropic.APIStatusError as error:
        if is_credit_error(error):
            print(
                "Out of API credits. Top up at https://platform.claude.com.",
                file=sys.stderr,
            )
            raise SystemExit(EXIT_OUT_OF_CREDIT)
        raise SystemExit(f"API request failed: {error}")
    except anthropic.APIConnectionError as error:
        raise SystemExit(f"could not reach the API: {error}")

    print(
        f"  tokens: {message.usage.input_tokens} in, "
        f"{message.usage.output_tokens} out",
        file=sys.stderr,
    )
    try:
        summary = extract_summary(message)
    except ValueError as error:
        raise SystemExit(f"{args.episode_id}: {error}")

    set_summary(document, args.episode_id, summary, args.model)
    write_atomically(args.target, document)
    print(f"\n{args.episode_id} ({len(summary)} chars)\n{summary}")


if __name__ == "__main__":
    main()
