"""Generate draft Hindi and Marathi quiz overlays locally."""

import argparse
import json
from pathlib import Path


LANGUAGES = {"hi": "hin_Deva", "mr": "mar_Deva"}


def translate_texts(texts, target, model, tokenizer, processor, torch, size):
    translations = {"": ""}
    unique = list(dict.fromkeys(text for text in texts if text))
    for start in range(0, len(unique), size):
        batch = unique[start : start + size]
        prepared = batch if processor is None else processor.preprocess_batch(batch, src_lang="eng_Latn", tgt_lang=target)
        tokens = tokenizer(prepared, return_tensors="pt", padding=True).to(model.device)
        with torch.inference_mode():
            output = model.generate(**tokens, max_new_tokens=256, num_beams=4)
        decoded = tokenizer.batch_decode(output, skip_special_tokens=True)
        results = decoded if processor is None else processor.postprocess_batch(decoded, lang=target)
        if len(results) != len(batch) or any(not value.strip() for value in results):
            raise ValueError(f"Incomplete {target} translation at input {start}")
        translations.update(zip(batch, results, strict=True))
        if start % (size * 20) == 0 or start + size >= len(unique):
            print(f"{target}: {min(start + size, len(unique))}/{len(unique)} strings", flush=True)
    return translations


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path, nargs="?", help="Local, trusted IndicTrans2 model snapshot")
    parser.add_argument("--opus", action="store_true", help="Use the public OPUS-MT English-to-Hindi and English-to-Marathi checkpoints")
    parser.add_argument("--source", type=Path, default=Path("assets/quiz_1500.json"))
    parser.add_argument("--output", type=Path, default=Path("quiz_work/translation_drafts"))
    parser.add_argument("--batch-size", type=int, default=16)
    parser.add_argument("--language", choices=LANGUAGES, action="append")
    args = parser.parse_args()
    if (not args.opus and (args.model is None or not args.model.is_dir())) or args.batch_size < 1:
        parser.error("Provide a local model directory and a positive batch size")

    import torch
    from transformers import AutoModelForSeq2SeqLM, AutoTokenizer

    device = "cuda" if torch.cuda.is_available() else "cpu"
    processor = None
    if not args.opus:
        from IndicTransToolkit.processor import IndicProcessor

        options = {"trust_remote_code": True, "local_files_only": True}
        tokenizer = AutoTokenizer.from_pretrained(str(args.model.resolve()), **options)
        model = AutoModelForSeq2SeqLM.from_pretrained(str(args.model.resolve()), **options)
        model.to(device).eval()
        processor = IndicProcessor(inference=True)
    questions = json.loads(args.source.read_text(encoding="utf-8-sig"))
    texts = [text for row in questions for text in (row["question"], row["hint"], *row["options"])]
    args.output.mkdir(parents=True, exist_ok=True)
    for language in args.language or LANGUAGES:
        if args.opus:
            checkpoint = f"Helsinki-NLP/opus-mt-en-{language}"
            tokenizer = AutoTokenizer.from_pretrained(checkpoint)
            model = AutoModelForSeq2SeqLM.from_pretrained(checkpoint).to(device).eval()
        values = translate_texts(texts, LANGUAGES[language], model, tokenizer, processor, torch, args.batch_size)
        overlay = {
            str(row["id"]): {
                "question": values[row["question"]],
                "hint": values[row["hint"]],
                "options": [values[option] for option in row["options"]],
            }
            for row in questions
        }
        output = args.output / f"quiz_{language}.json"
        output.write_text(json.dumps(overlay, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {len(overlay)} draft questions to {output}")


if __name__ == "__main__":
    main()
