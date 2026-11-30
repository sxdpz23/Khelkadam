Add reviewed quiz_hi.json and quiz_mr.json overlays here. The app uses the original English record for any question without an overlay.

Run `dart tool/verify_question_bank.dart --require-translations` before release to validate both files and require complete coverage. This checks structure and coverage. Review the translated text and answer meaning separately.

If the gated IndicTrans2 checkpoint is unavailable, run `python tool/translate_question_bank.py --opus` to generate drafts with Helsinki-NLP OPUS-MT. The development machine downloads the checkpoints once. Translation inference runs locally and the app only uses the resulting JSON.
